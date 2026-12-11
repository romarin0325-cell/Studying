// Shared by run.mjs and compare.mjs: a static file server and a phone-sized headless Chromium.
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.webp': 'image/webp', '.png': 'image/png' };
export async function serve(root) {
  const server = http.createServer(async (req, res) => {
    const file = path.join(root, decodeURIComponent(new URL(req.url, 'http://x').pathname));
    if (!file.startsWith(root)) { res.writeHead(403).end(); return; }
    try { const body = await fs.readFile(file); res.writeHead(200, { 'content-type': TYPES[path.extname(file)] || 'application/octet-stream' }).end(body); }
    catch { res.writeHead(404).end(); }
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  return { origin: `http://127.0.0.1:${server.address().port}`, close: () => server.close() };
}

// Playwright is the repository's own browser driver; Puppeteer works the same way here.
// gpu: draw through a GPU path (SwiftShader, a GPU emulated on the processor) instead of the
// plain software canvas, for machines without a graphics card. Its times show how much GPU-style
// work a frame asks for, not how fast a phone's GPU does it.
export async function openBrowser({ gpu = false } = {}) {
  const launchArgs = ['--enable-precise-memory-info', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', ...(process.getuid?.() === 0 ? ['--no-sandbox'] : []),
    ...(gpu ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-gpu-rasterization', '--ignore-gpu-blocklist'] : [])];
  try {
    const { chromium } = await import('playwright');
    const browser = await chromium.launch({ headless: true, args: launchArgs });
    return { close: () => browser.close(), async page() {
      const context = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 3, isMobile: true, hasTouch: true });
      const page = await context.newPage(), cdp = await context.newCDPSession(page);
      // Playwright takes the wait options third (after an argument); Puppeteer takes them second.
      return { page, cdp, wait: (fn, options) => page.waitForFunction(fn, null, options), close: () => context.close() };
    } };
  } catch (error) {
    if (error.code !== 'ERR_MODULE_NOT_FOUND') throw error;
    const puppeteer = (await import('puppeteer')).default;
    const browser = await puppeteer.launch({ headless: true, args: launchArgs });
    return { close: () => browser.close(), async page() {
      const page = await browser.newPage(); await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 3, isMobile: true, hasTouch: true });
      return { page, cdp: await page.createCDPSession(), wait: (fn, options) => page.waitForFunction(fn, options), close: () => page.close() };
    } };
  }
}
