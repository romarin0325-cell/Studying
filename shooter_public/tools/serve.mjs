// Plays dist-web/ the way the host will serve it, with ranking, counts and notes in this computer's memory.
//   node shooter_public/build.mjs --web && node shooter_public/tools/serve.mjs     then open http://127.0.0.1:4190
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import worker from '../deploy/cloudflare/worker.mjs';
import { HEADERS } from '../build.mjs';
import { localD1, localEnv } from './local-d1.mjs';

const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.txt': 'text/plain; charset=utf-8', '.webp': 'image/webp', '.woff2': 'font/woff2' };
export async function serve(directory, { port = 0 } = {}) {
  const root = path.resolve(directory), { db, DB } = localD1(), env = localEnv(DB);
  const server = http.createServer(async (req, res) => {
    try {
      const url = new URL(req.url, `http://${req.headers.host}`);
      if (url.pathname.startsWith('/api/')) {
        const options = { method: req.method, headers: req.headers }; if (!['GET', 'HEAD'].includes(req.method)) { options.body = req; options.duplex = 'half'; }
        const answer = await worker.fetch(new Request(url, options), env); res.writeHead(answer.status, Object.fromEntries(answer.headers)); return res.end(Buffer.from(await answer.arrayBuffer()));
      }
      const name = url.pathname === '/' ? 'index.html' : decodeURIComponent(url.pathname.slice(1)), file = path.join(root, name);
      const bytes = file.startsWith(root + path.sep) && name !== '_headers' ? await fs.readFile(file).catch(() => null) : null;
      res.writeHead(bytes ? 200 : 404, { ...HEADERS, 'Content-Type': TYPES[path.extname(file)] ?? 'application/octet-stream', 'Cache-Control': name.startsWith('assets/') ? 'public, max-age=31536000, immutable' : 'no-cache' });
      res.end(bytes ?? await fs.readFile(path.join(root, '404.html')));
    } catch { res.writeHead(400); res.end(); }
  });
  await new Promise((resolve, reject) => { server.once('error', reject); server.listen(port, '127.0.0.1', resolve); });
  return { url: `http://127.0.0.1:${server.address().port}/`, db, close: () => new Promise(done => { server.close(() => { db.close(); done(); }); server.closeAllConnections?.(); }) };
}
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { url } = await serve(path.join(path.dirname(fileURLToPath(import.meta.url)), '../dist-web'), { port: Number(process.env.PORT) || 4190 });
  console.log(url);
}
