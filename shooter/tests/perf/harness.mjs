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
export async function openBrowser() {
  const launchArgs = ['--enable-precise-memory-info', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', ...(process.getuid?.() === 0 ? ['--no-sandbox'] : [])];
  try {
    const { chromium } = await import('playwright');
    const browser = await chromium.launch({ headless: true, args: launchArgs });
    return { close: () => browser.close(), async page() {
      const context = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 3, isMobile: true, hasTouch: true });
      const page = await context.newPage(), cdp = await context.newCDPSession(page);
      return { page, cdp, close: () => context.close() };
    } };
  } catch (error) {
    if (error.code !== 'ERR_MODULE_NOT_FOUND') throw error;
    const puppeteer = (await import('puppeteer')).default;
    const browser = await puppeteer.launch({ headless: true, args: launchArgs });
    return { close: () => browser.close(), async page() {
      const page = await browser.newPage(); await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 3, isMobile: true, hasTouch: true });
      return { page, cdp: await page.createCDPSession(), close: () => page.close() };
    } };
  }
}
