// Draws the arrows of ArrowLooks.lua into Arrows/*.tga. Needs Playwright, and three (npm i three@0.160) in this folder:
//   node tools/arrows/render.js && python3 tools/arrows/to_tga.py
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), os = require('os');
(async () => {
  const s = http.createServer((q, r) => { const f = path.join(__dirname, path.normalize(q.url.split('?')[0]));
    r.setHeader('content-type', f.endsWith('js') ? 'text/javascript' : 'text/html');
    fs.createReadStream(f).on('error', () => { r.statusCode = 404; r.end(); }).pipe(r); }).listen(8124, '127.0.0.1');
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage();
  p.on('pageerror', e => console.log(e.message));
  await p.goto('http://127.0.0.1:8124/art.html');
  await p.waitForFunction(() => document.title === 'ok', null, { timeout: 60000 });
  const dir = path.join(os.tmpdir(), 'levelsmith-arrows'); fs.mkdirSync(dir, { recursive: true });
  for (const [n, d] of Object.entries(await p.evaluate(() => window.ART))) fs.writeFileSync(path.join(dir, n + '.png'), Buffer.from(d.split(',')[1], 'base64'));
  await b.close(); s.close();
})();
