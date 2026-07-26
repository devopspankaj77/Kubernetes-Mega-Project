import { useEffect, useState } from 'react';

// In-cluster this is empty and the Ingress routes /api/* to the backend
// Service (see kubernetes/base/ingress). For local `npm run dev` outside
// Docker, set VITE_API_BASE_URL in a .env.local file.
const API_BASE_URL = import.meta.env.VITE_API_BASE_URL || '';

function App() {
  const [status, setStatus] = useState('checking...');

  useEffect(() => {
    fetch(`${API_BASE_URL}/api/health`)
      .then((res) => res.json())
      .then((data) => setStatus(data.status))
      .catch(() => setStatus('unreachable'));
  }, []);

  return (
    <main style={{ fontFamily: 'system-ui, sans-serif', padding: '2rem' }}>
      <h1>Webapp Platform</h1>
      <p>Frontend: React (Vite) served by nginx-unprivileged</p>
      <p>Backend API status: <strong>{status}</strong></p>
    </main>
  );
}

export default App;
