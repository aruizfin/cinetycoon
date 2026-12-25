// film-render/render: draws the frames export.luau wrote (the game's own
// FilmPlayer shapes) the way Roblox lays out a SurfaceGui, in Chromium, and
// saves them as pictures: a contact sheet per film, one JPEG per frame, or a
// video of a whole film.
//
//   lune run tools/film-render/export /tmp/frames.json            (sheet times)
//   node tools/film-render/render.mjs /tmp/frames.json /tmp/out sheet
//
//   lune run tools/film-render/export /tmp/all.json "Captain Shush" all
//   node tools/film-render/render.mjs /tmp/all.json /tmp/out video
//
// Modes: sheet (default), frames, video (needs ffmpeg). Fonts: the open
// fonts Roblox's Enum.Font uses, as .ttf files in $FILM_FONTS (default
// /tmp/film-render-fonts: fetch-fonts.sh); a missing one falls back to a
// plain sans. A preview, not Roblox: text sizes and strokes are close, not
// exact.
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

// Playwright is installed globally (not a repo dependency): require finds it.
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const [input, outDir = '/tmp/film-render-out', mode = 'sheet', heightArg] = process.argv.slice(2);
if (!input) {
  console.error('usage: node render.mjs <frames.json> [outDir] [sheet|frames|video] [height]');
  process.exit(1);
}
const data = JSON.parse(fs.readFileSync(input, 'utf8'));
const fontDir = process.env.FILM_FONTS || '/tmp/film-render-fonts';
fs.mkdirSync(outDir, { recursive: true });

// Enum.Font name -> the font file Roblox draws it with (or the nearest open one).
const FONT_FILES = {
  FredokaOne: ['Fredoka', 600],
  Bangers: ['Bangers'],
  Creepster: ['Creepster'],
  LuckiestGuy: ['LuckiestGuy'],
  Kalam: ['Kalam'],
  Michroma: ['Michroma'],
  Oswald: ['Oswald', 500],
  GothamBlack: ['Montserrat', 900],
  Antique: ['Balthazar'],
  Arcade: ['PressStart2P'],
  PermanentMarker: ['PermanentMarker'],
  SpecialElite: ['SpecialElite'],
  Fondamento: ['Fondamento'],
  GrenzeGotisch: ['GrenzeGotisch', 700],
  DenkOne: ['DenkOne'],
  PatrickHand: ['PatrickHand'],
  AmaticSC: ['AmaticSC'],
  IndieFlower: ['IndieFlower'],
};

function fontFaces() {
  let css = '';
  for (const [name, [file]] of Object.entries(FONT_FILES)) {
    const where = path.join(fontDir, `${file}.ttf`);
    if (fs.existsSync(where)) {
      // As a data URL: a page set with setContent may not load file:// fonts.
      const data = fs.readFileSync(where).toString('base64');
      css += `@font-face { font-family: "rbx-${name}"; src: url("data:font/ttf;base64,${data}"); }\n`;
    }
  }
  return css;
}

const PAGE = `<!doctype html><html><head><style>
${fontFaces()}
html, body { margin: 0; background: #111; }
#film { position: relative; overflow: hidden; background: #000; }
.n { position: absolute; box-sizing: border-box; transform-origin: 50% 50%; }
.t { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center;
     text-align: center; line-height: 1; white-space: pre-wrap; overflow: visible; }
</style></head><body><div id="film"></div></body></html>`;

// In the page: lays out one frame's tree like Roblox (Sibling ZIndex,
// UDim2 sizes, anchor points, rotation about the middle, UICorner,
// UIStroke, UIGradient, TextScaled).
function drawInPage({ tree, width, height, px, weights }) {
  const film = document.getElementById('film');
  film.style.width = `${width}px`;
  film.style.height = `${height}px`;
  film.innerHTML = '';
  const canvas = document.createElement('canvas');
  const ctx = canvas.getContext('2d');

  const lerp = (a, b, k) => a + (b - a) * k;
  function sample(points, t) {
    if (points.length === 1) return points[0].slice(1);
    for (let i = 1; i < points.length; i++) {
      if (t <= points[i][0]) {
        const a = points[i - 1], b = points[i];
        const k = b[0] > a[0] ? (t - a[0]) / (b[0] - a[0]) : 0;
        return a.slice(1).map((v, j) => lerp(v, b[j + 1], k));
      }
    }
    return points[points.length - 1].slice(1);
  }
  function background(node) {
    const [r, g, b] = node.bg;
    const base = 1 - node.bt;
    if (!node.grad) return `rgba(${r},${g},${b},${base})`;
    const times = new Set();
    node.grad.c.forEach((p) => times.add(p[0]));
    node.grad.tr.forEach((p) => times.add(p[0]));
    const stops = [...times].sort((x, y) => x - y).map((t) => {
      const [cr, cg, cb] = sample(node.grad.c, t);
      const [tr] = sample(node.grad.tr, t);
      const a = base * (1 - tr);
      return `rgba(${Math.round((r * cr) / 255)},${Math.round((g * cg) / 255)},${Math.round((b * cb) / 255)},${a.toFixed(3)}) ${(t * 100).toFixed(2)}%`;
    });
    return `linear-gradient(${90 + node.grad.r}deg, ${stops.join(', ')})`;
  }
  function fitText(text, family, weight, w, h) {
    const words = text.split(' ');
    let best = { size: 0, lines: [text] };
    for (let count = 1; count <= Math.min(3, words.length); count++) {
      // Greedy split into `count` lines of about equal length.
      const per = Math.ceil(text.length / count);
      const lines = [];
      let line = '';
      for (const word of words) {
        if (line && (line + ' ' + word).length > per && lines.length < count - 1) {
          lines.push(line);
          line = word;
        } else {
          line = line ? line + ' ' + word : word;
        }
      }
      lines.push(line);
      ctx.font = `${weight} 100px ${family}`;
      const widest = Math.max(...lines.map((l) => ctx.measureText(l).width)) / 100;
      const size = Math.min(h / (lines.length * 1.0), w / Math.max(widest, 0.01), 100 * px);
      if (size > best.size * 1.05) best = { size, lines };
    }
    return best;
  }
  function build(node, parent, pw, ph) {
    const w = node.s[0] * pw + node.s[1] * px;
    const h = node.s[2] * ph + node.s[3] * px;
    const x = node.p[0] * pw + node.p[1] * px - node.a[0] * w;
    const y = node.p[2] * ph + node.p[3] * px - node.a[1] * h;
    const el = document.createElement('div');
    el.className = 'n';
    el.style.left = `${x}px`;
    el.style.top = `${y}px`;
    el.style.width = `${w}px`;
    el.style.height = `${h}px`;
    el.style.zIndex = String(node.z);
    if (node.r) el.style.transform = `rotate(${node.r}deg)`;
    if (node.clip) el.style.overflow = 'hidden';
    el.style.background = background(node);
    if (node.corner) {
      const radius = Math.min(node.corner[0] * Math.min(w, h) + node.corner[1] * px, Math.min(w, h) / 2);
      el.style.borderRadius = `${radius}px`;
    }
    if (node.stroke && !node.stroke.text) {
      const [r, g, b] = node.stroke.c;
      el.style.boxShadow = `0 0 0 ${node.stroke.t * px}px rgba(${r},${g},${b},${1 - node.stroke.tr})`;
    }
    if (node.text && node.text.t) {
      const family = `"rbx-${node.text.font}", "Arial Black", sans-serif`;
      const weight = weights[node.text.font] || 400;
      const fit = fitText(node.text.t, family, weight, w, h);
      const t = document.createElement('div');
      t.className = 't';
      const [r, g, b] = node.text.c;
      t.style.color = `rgba(${r},${g},${b},${1 - node.text.tt})`;
      t.style.fontFamily = family;
      t.style.fontWeight = String(weight);
      t.style.fontSize = `${fit.size}px`;
      t.textContent = fit.lines.join('\n');
      if (node.stroke && node.stroke.text) {
        const [sr, sg, sb] = node.stroke.c;
        t.style.webkitTextStroke = `${node.stroke.t * px * 2}px rgba(${sr},${sg},${sb},${(1 - node.stroke.tr) * (1 - node.text.tt)})`;
        t.style.paintOrder = 'stroke fill';
      }
      el.appendChild(t);
    }
    parent.appendChild(el);
    for (const kid of node.k || []) build(kid, el, w, h);
  }
  build(tree, film, width, height);
}

const height = Number(heightArg) || (mode === 'sheet' ? 260 : 360);
const width = Math.round(height * data.aspect);
const px = height / data.pictureH; // one SurfaceGui pixel in this picture's pixels
const weights = Object.fromEntries(Object.entries(FONT_FILES).map(([k, v]) => [k, v[1] || 400]));

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: width + 20, height: height + 20 } });
await page.setContent(PAGE, { waitUntil: 'load' });
await page.evaluate(async () => {
  await document.fonts.ready;
});
// Make sure every font is loaded before the first frame.
await page.evaluate(async (names) => {
  await Promise.all(names.map((n) => document.fonts.load(`40px "rbx-${n}"`).catch(() => null)));
}, Object.keys(FONT_FILES));

const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
const film = page.locator('#film');

async function shoot(frame, file) {
  await page.evaluate(drawInPage, { tree: frame.tree, width, height, px, weights });
  await film.screenshot({ path: file, type: 'jpeg', quality: 90 });
}

const written = [];
for (const reel of data.films) {
  const dir = path.join(outDir, slug(reel.title));
  fs.mkdirSync(dir, { recursive: true });
  const files = [];
  for (const [index, frame] of reel.frames.entries()) {
    const file = path.join(dir, `${String(index).padStart(4, '0')}.jpg`);
    await shoot(frame, file);
    files.push({ file, frame });
  }
  if (mode === 'video') {
    const mp4 = path.join(outDir, `${slug(reel.title)}.mp4`);
    execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(data.fps), '-i', path.join(dir, '%04d.jpg'),
      '-vf', 'pad=ceil(iw/2)*2:ceil(ih/2)*2', '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', mp4]);
    written.push(mp4);
  } else if (mode === 'sheet') {
    written.push(await sheet(reel, files));
  } else {
    written.push(dir);
  }
}

// A contact sheet: the film's frames in a grid, each with its time and part.
async function sheet(reel, files) {
  const columns = 3;
  const tileW = width;
  const cells = files.map(({ file, frame }) => {
    const seconds = frame.t.toFixed(1);
    const img = fs.readFileSync(file).toString('base64');
    return `<figure><img src="data:image/jpeg;base64,${img}"><figcaption>${seconds} s · ${frame.part}</figcaption></figure>`;
  });
  const html = `<!doctype html><html><head><style>${fontFaces()}
    body { margin: 0; background: #17141f; color: #f4efe6; font-family: Arial, sans-serif; padding: 18px; width: ${columns * (tileW + 14)}px; }
    h1 { margin: 0 0 4px; font: 400 34px "rbx-${reel.font}", sans-serif; color: #ffd84a; }
    p { margin: 0 0 12px; font-size: 14px; color: #bdb5c9; }
    .grid { display: grid; grid-template-columns: repeat(${columns}, ${tileW}px); gap: 10px 14px; }
    figure { margin: 0; } img { display: block; width: ${tileW}px; border-radius: 4px; }
    figcaption { font-size: 13px; color: #cfc6da; margin-top: 3px; }
  </style></head><body><h1>${reel.title}</h1>
  <p>Rough preview: the game's own film code (FilmPlayer) drawn outside Studio. Busiest moment: ${reel.mostShapes} shapes (budget 50).</p>
  <div class="grid">${cells.join('')}</div></body></html>`;
  const sheetPage = await browser.newPage({ viewport: { width: columns * (tileW + 14) + 36, height: 400 } });
  await sheetPage.setContent(html, { waitUntil: 'load' });
  await sheetPage.evaluate(async () => { await document.fonts.ready; });
  const file = path.join(outDir, `${slug(reel.title)}-sheet.jpg`);
  await sheetPage.screenshot({ path: file, type: 'jpeg', quality: 86, fullPage: true });
  await sheetPage.close();
  return file;
}

await browser.close();
for (const file of written) console.log(`wrote ${file}`);
