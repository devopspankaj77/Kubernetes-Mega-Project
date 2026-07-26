// Plain-JS "build" step: copies src/ -> dist/. Kept as a real script (not a
// no-op) so this Dockerfile pattern also works unmodified if you later
// migrate this service to TypeScript (swap this file's body for `tsc`).
const fs = require('fs');
fs.rmSync('dist', { recursive: true, force: true });
fs.cpSync('src', 'dist', { recursive: true });
console.log('Copied src/ -> dist/');
