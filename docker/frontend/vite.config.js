import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Output directory is "build" (not Vite's default "dist") so it matches
// docker/frontend/Dockerfile's `COPY --from=builder /app/build ...` line.
export default defineConfig({
  plugins: [react()],
  build: {
    outDir: 'build',
  },
  server: {
    port: 3000,
  },
});
