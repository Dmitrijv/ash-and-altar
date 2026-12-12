import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { extname } from 'node:path';
import { execFile } from 'node:child_process';

const types = {
  '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript',
  '.png': 'image/png', '.ttf': 'font/ttf', '.svg': 'image/svg+xml',
};

export function serve(port) {
  const server = createServer(async (req, res) => {
    const path = req.url.split('?')[0];
    const file = path === '/' ? '/index.html' : path;
    const mime = types[extname(file)];
    if (mime && /^\/(index\.html|artist\.html|style\.css|(?:src|assets)\/[a-zA-Z0-9_/-]+\.[a-z]+)$/.test(file)) {
      try {
        const data = await readFile(new URL('..' + file, import.meta.url));
        res.writeHead(200, { 'Content-Type': mime, 'Cache-Control': 'no-cache' });
        res.end(data);
        return;
      } catch {
        if (file === '/assets/sprites.png' || file === '/assets/terrain.png') {
          res.writeHead(204).end();
          return;
        }
      }
    }
    res.writeHead(404).end();
  });
  return server.listen(port, '127.0.0.1');
}

if (fileURLToPath(import.meta.url) === process.argv[1]) {
  const port = Number(process.env.PORT || 4173);
  const url = 'http://127.0.0.1:' + port;
  const server = serve(port);
  const open = () => execFile('rundll32.exe', ['url.dll,FileProtocolHandler', url]);
  server.on('error', async error => {
    // Double-clicking Play.cmd again should reopen the same local game.
    if (error.code === 'EADDRINUSE') {
      const current = await fetch(url, { signal: AbortSignal.timeout(2000) }).then(r => r.text()).catch(() => '');
      if (current.includes('<title>Ash &amp; Altar</title>')) {
        console.log('Ash & Altar is already running at ' + url);
        if (process.argv.includes('--open')) open();
        return;
      }
    }
    console.error(error.message);
    process.exitCode = 1;
  });
  server.on('listening', () => {
    console.log('Ash & Altar   ' + url + '\nKeep this window open while playing. Press Ctrl+C to stop.');
    if (process.argv.includes('--open')) open();
  });
}
