const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const mysql = require('mysql2/promise');
const promClient = require('prom-client');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(helmet());
app.use(cors());
app.use(express.json());

// --- Prometheus metrics ---------------------------------------------------
// Scraped by kubernetes/base/servicemonitor/backend-servicemonitor.yaml at
// /metrics. Default Node.js process metrics (event loop lag, heap, GC
// pauses, open handles) come free via collectDefaultMetrics; the
// http_requests_total counter below is what
// monitoring/prometheus/prometheus-rules.yaml's BackendHighErrorRate alert
// actually queries — closing the gap flagged there in Phase 5.
const metricsRegistry = new promClient.Registry();
promClient.collectDefaultMetrics({ register: metricsRegistry });

const httpRequestsTotal = new promClient.Counter({
  name: 'http_requests_total',
  help: 'Total HTTP requests processed, labeled by method, route, and status code',
  labelNames: ['method', 'route', 'code'],
  registers: [metricsRegistry],
});

const httpRequestDurationSeconds = new promClient.Histogram({
  name: 'http_request_duration_seconds',
  help: 'HTTP request duration in seconds',
  labelNames: ['method', 'route', 'code'],
  buckets: [0.01, 0.05, 0.1, 0.3, 0.5, 1, 2, 5],
  registers: [metricsRegistry],
});

app.use((req, res, next) => {
  const endTimer = httpRequestDurationSeconds.startTimer();
  res.on('finish', () => {
    // req.route.path (not req.path/req.originalUrl) so /api/widgets/123 and
    // /api/widgets/456 both collapse into ONE label value
    // (/api/widgets/:id), not an unbounded cardinality explosion of one
    // Prometheus time series per unique ID ever requested — a classic
    // metrics-instrumentation mistake that silently degrades Prometheus
    // performance over time as it accumulates thousands of stale series.
    const route = req.route ? req.route.path : 'unmatched';
    const labels = { method: req.method, route, code: res.statusCode };
    httpRequestsTotal.inc(labels);
    endTimer(labels);
  });
  next();
});

app.get('/metrics', async (req, res) => {
  res.set('Content-Type', metricsRegistry.contentType);
  res.end(await metricsRegistry.metrics());
});

// Lazily-created connection pool. Values come from ConfigMap (non-secret)
// + Secret (credentials) mounted as env vars — see
// kubernetes/base/configmap and kubernetes/base/secret.
let pool;
function getPool() {
  if (!pool) {
    pool = mysql.createPool({
      host: process.env.DB_HOST,
      port: Number(process.env.DB_PORT || 3306),
      user: process.env.DB_USER,
      password: process.env.DB_PASSWORD,
      database: process.env.DB_NAME,
      waitForConnections: true,
      connectionLimit: 10,
      queueLimit: 0,
    });
  }
  return pool;
}

// Liveness: "is the process alive" — must NEVER depend on the database.
// If this depends on DB connectivity, a DB blip kills every backend pod
// simultaneously via liveness-probe restarts — a self-inflicted outage.
app.get('/healthz', (req, res) => {
  res.status(200).json({ status: 'ok' });
});

// Readiness: "can this pod currently serve traffic" — DB connectivity
// belongs here, not in liveness, so Kubernetes just stops ROUTING traffic
// to this pod (removes it from the Service endpoints) without restarting it.
app.get('/readyz', async (req, res) => {
  try {
    await getPool().query('SELECT 1');
    res.status(200).json({ status: 'ready' });
  } catch (err) {
    res.status(503).json({ status: 'not-ready', error: err.message });
  }
});

// Sample business endpoint the frontend calls.
app.get('/api/health', (req, res) => {
  res.status(200).json({ status: 'ok', service: 'backend-api' });
});

app.get('/api/widgets', async (req, res) => {
  try {
    const [rows] = await getPool().query('SELECT id, name FROM widgets LIMIT 50');
    res.status(200).json(rows);
  } catch (err) {
    res.status(500).json({ error: 'database query failed' });
  }
});

const server = app.listen(PORT, () => {
  console.log(`backend-api listening on port ${PORT}`);
});

// Graceful shutdown: stop accepting new connections, let in-flight requests
// finish, THEN close the DB pool and exit. Paired with preStop hook +
// terminationGracePeriodSeconds in the Deployment so a rolling update never
// drops an in-flight request.
function shutdown(signal) {
  console.log(`${signal} received, shutting down gracefully`);
  server.close(async () => {
    if (pool) await pool.end();
    process.exit(0);
  });
  // Safety net: force-exit if connections don't drain in time.
  setTimeout(() => process.exit(1), 10000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));

module.exports = app;
