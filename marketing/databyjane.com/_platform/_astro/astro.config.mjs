import { defineConfig } from 'astro/config';

// Port 4323: niftyedtools.com uses 4321 and veratree.os uses 4322.
export default defineConfig({
  server: {
    host: true,
    port: 4323
  },
  devToolbar: {
    enabled: false
  },
  vite: {
    server: {
      allowedHosts: ['databyjane.com', 'www.databyjane.com'],
      // npm run dev: send the visit beacon to the local API (port 8000)
      proxy: {
        '/api': { target: 'http://localhost:8000', rewrite: (p) => p.replace(/^\/api/, '') }
      }
    },
    preview: {
      allowedHosts: 'all'
    }
  }
});
