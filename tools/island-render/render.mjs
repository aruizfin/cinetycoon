// island-render/render: draws the greybox island (export.luau's scene JSON)
// from where players stand, before it goes into Studio (D-074,
// docs/13-CITY-ISLAND-MAP.md section 11). three.js in headless Chromium
// (Playwright), with catalog-render's materials, like layout-render.
//
//   lune run tools/island-render/export /tmp/island.json
//   lune run tools/layout-render/export /tmp/starter.json
//   THREE_DIR=... node tools/island-render/render.mjs /tmp/island.json /tmp/starter.json <out dir> [views]
//
// THREE_DIR: a folder holding three.module.js (node_modules/three/build after
// `npm install three@0.170.0` in a scratch folder). FONTS_DIR (optional): a
// folder with Oswald.ttf (Google Fonts), the signs' letters; without it they
// are drawn in a stand-in. views: a comma list of
// spawn, back, plaza, statue, tower, mouth, street, aerial, overview (default all). Writes
// <view>.jpg, 1600 x 760 (a phone held sideways). The spawn and back views
// copy Roblox's default camera on plot 1: 12.5 studs behind the owner's head,
// a little above, 70 degree field of view. The starter JSON is optional
// (pass - to leave the cinema out).

import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");

const [islandPath, starterPath, outDir, viewsArg] = process.argv.slice(2);
if (!islandPath || !starterPath || !outDir) {
	console.error("usage: node render.mjs <island.json> <starter.json | -> <out dir> [views]");
	process.exit(1);
}
const threeDir = process.env.THREE_DIR;
if (!threeDir) {
	console.error("set THREE_DIR to the folder with three.module.js");
	process.exit(1);
}
const scene = JSON.parse(readFileSync(islandPath, "utf8"));
if (starterPath !== "-") scene.starter = JSON.parse(readFileSync(starterPath, "utf8"));
const views = (viewsArg || "spawn,back,plaza,statue,tower,mouth,street,aerial,overview").split(",");
mkdirSync(outDir, { recursive: true });
const W = Number(process.env.WIDTH || 1600), H = Number(process.env.HEIGHT || 760);

const catalogPage = readFileSync(new URL("../catalog-render/render.mjs", import.meta.url), "utf8");
const materialsFrom = catalogPage.indexOf("// Small procedural textures standing in for Roblox's materials");
const materialsTo = catalogPage.indexOf("window.renderItem = (item) => {");
if (materialsFrom < 0 || materialsTo < materialsFrom) {
	console.error("can't find the materials in tools/catalog-render/render.mjs");
	process.exit(1);
}
const materials = catalogPage.slice(materialsFrom, materialsTo);
const pageJs = readFileSync(new URL("./page.js", import.meta.url), "utf8").replace("__MATERIALS__", materials);
const PAGE = `<!doctype html><html><head>
<script type="importmap">{"imports":{"three":"http://render.local/three.module.js"}}</script>
</head><body style="margin:0;background:#000">
<script type="module">
${pageJs}
</script></body></html>`;

// CFrame components (x, y, z, then the rotation's rows) to points.
function apply(c, x, y, z) {
	return [c[0] + c[3] * x + c[4] * y + c[5] * z, c[1] + c[6] * x + c[7] * y + c[8] * z, c[2] + c[9] * x + c[10] * y + c[11] * z];
}
function onCircle(angle, radius, y) {
	return [Math.sin(angle) * radius, y, Math.cos(angle) * radius];
}

// Roblox's default camera: 12.5 studs from the head, a little down.
const plot1 = scene.plots[0];
const spawn = plot1.spawn;
const look = [-spawn[5], 0, -spawn[11]];
const head = [spawn[0], spawn[1] + 4.6, spawn[2]];
const pitch = (12 * Math.PI) / 180;
const back = 12.5 * Math.cos(pitch), up = 12.5 * Math.sin(pitch);
const lot1 = scene.lots[0];
const wedge1 = scene.wedges[0];
const corner = scene.apothem / Math.cos(Math.PI / scene.lots.length);
const plaque = scene.parts.find((part) => part.name === "Plaque");
scene.cameras = {
	spawn: { pos: [head[0] - look[0] * back, head[1] + up, head[2] - look[2] * back], at: head },
	back: { pos: [head[0] + look[0] * back, head[1] + up, head[2] + look[2] * back], at: [head[0] - look[0] * 40, head[1] + 2, head[2] - look[2] * 40] },
	// On the plaza by the statue (where players appear), looking at the
	// mouth of the town street between lots 1 and 2.
	plaza: { pos: onCircle(lot1.yaw + 0.2, 70, 7), at: onCircle(wedge1, corner + 40, 12), shadowAt: onCircle(wedge1, corner, 0) },
	// In front of the statue, near enough to read its plaque.
	statue: { pos: apply(plaque.cframe, 5, 4, -17), at: apply(plaque.cframe, 0, 5.5, 0), shadowReach: 90 },
	// On the plaza, the cinema tower in front.
	tower: { pos: onCircle(lot1.yaw + 0.35, 88, 7), at: [0, 27, 0], shadowAt: [0, 0, 0] },
	// On the plaza's sidewalk, the street's mouth straight ahead.
	mouth: { pos: onCircle(wedge1, scene.plazaRadius - 6, 6.5), at: onCircle(wedge1, corner + 60, 14), shadowAt: onCircle(wedge1, corner + 40, 0) },
	// Down the middle of the town street, looking out to the beach.
	street: { pos: onCircle(wedge1, corner + 24, 6), at: onCircle(wedge1, scene.islandRadius, 10), shadowAt: onCircle(wedge1, corner + 120, 0), shadowReach: 200 },
	// High over the street in front of plot 1, like build mode's camera.
	aerial: { pos: apply(plot1.base, 0, 62, -150), at: apply(plot1.base, 0, 0, 10), shadowReach: 300 },
	// The plaza and its lots from above the ring road.
	overview: { pos: onCircle(lot1.yaw + Math.PI, 260, 150), at: onCircle(lot1.yaw, 120, 0), shadowAt: [0, 0, 0], shadowReach: 420, fov: 60 },
};

const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
page.on("console", (msg) => { if (msg.type() === "error") console.error("[page]", msg.text()); });
page.on("pageerror", (err) => console.error("[page error]", err.message));
await page.route("http://render.local/**", async (route) => {
	const url = new URL(route.request().url());
	if (url.pathname === "/" || url.pathname === "/index.html") return route.fulfill({ contentType: "text/html", body: PAGE });
	if (url.pathname === "/three.module.js") return route.fulfill({ contentType: "text/javascript", path: join(threeDir, "three.module.js") });
	if (url.pathname === "/three.core.js") return route.fulfill({ contentType: "text/javascript", path: join(threeDir, "three.core.js") });
	if (url.pathname === "/fonts/Oswald.ttf" && process.env.FONTS_DIR) return route.fulfill({ contentType: "font/ttf", path: join(process.env.FONTS_DIR, "Oswald.ttf") });
	return route.fulfill({ status: 404, body: "" });
});
await page.goto("http://render.local/index.html");
await page.waitForFunction(() => window.ready === true, null, { timeout: 60000 });
for (const view of views) {
	const url = await page.evaluate(([d, v, w, h]) => window.renderView(d, v, w, h), [scene, view, W, H]);
	writeFileSync(join(outDir, view + ".jpg"), Buffer.from(url.split(",")[1], "base64"));
	console.log("wrote", view);
}
await browser.close();
