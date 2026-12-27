// layout-render/render: draws a whole cinema layout (export.luau's scene
// JSON) the way a player first sees it, before it goes into Studio
// (docs/25-STARTER-CINEMA.md). three.js in headless Chromium (Playwright),
// like catalog-render, whose materials it reuses so items look the same.
//
//   lune run tools/layout-render/export /tmp/scene.json [layout.json]
//   THREE_DIR=... node tools/layout-render/render.mjs /tmp/scene.json <out dir> [views]
//
// THREE_DIR: a folder holding three.module.js (node_modules/three/build after
// `npm install three@0.170.0` in a scratch folder). MODELS_DIR: the booths'
// Blender models (catalog-render/models.mjs). views: a comma list of
// spawn, street, front, overview, plan, side, inside, showroom (default
// spawn,street,overview,plan). Writes <view>.jpg, 1600 x 640. The spawn view
// copies Roblox's default camera: 12.5 studs behind the owner's head, a
// little above, 70 degree field of view. GUESTS=n stands n guests in each
// line (default 6), and every seat gets someone.

import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { createRequire } from "node:module";
import { loadModels } from "../catalog-render/models.mjs";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");

const [scenePath, outDir, viewsArg] = process.argv.slice(2);
if (!scenePath || !outDir) {
	console.error("usage: node render.mjs <scene.json> <out dir> [views]");
	process.exit(1);
}
const threeDir = process.env.THREE_DIR;
if (!threeDir) {
	console.error("set THREE_DIR to the folder with three.module.js");
	process.exit(1);
}
const scene = JSON.parse(readFileSync(scenePath, "utf8"));
const views = (viewsArg || "spawn,street,overview,plan").split(",");
mkdirSync(outDir, { recursive: true });
const W = 1600, H = 640;
// catalog-render's procedural materials and part meshes (meshFor), cut out of its page.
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

// Roblox's default camera at spawn: 12.5 studs from the head, a little down.
const pitch = (12 * Math.PI) / 180;
const head = { x: scene.spawn.x, y: 4.6, z: scene.spawn.z };
scene.cameras = {
	spawn: { pos: [head.x, head.y + 12.5 * Math.sin(pitch), head.z - 12.5 * Math.cos(pitch)], at: [head.x, head.y, head.z] },
	street: { pos: [-30, 14, -100], at: [0, 6, -45] },
	front: { pos: [0, 9, -92], at: [0, 6, -40] },
	overview: { pos: [-75, 78, -125], at: [0, 0, -30] },
	side: { pos: [70, 30, -40], at: [0, 4, -30] },
	inside: { pos: [0, 12, -30], at: [0, 6, 0] },
	showroom: { pos: [0, 12, -84], at: [0, 4, -52], fov: 50 },
};
scene.guests = Number(process.env.GUESTS || 6);

const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
page.on("console", (msg) => { if (msg.type() === "error") console.error("[page]", msg.text()); });
page.on("pageerror", (err) => console.error("[page error]", err.message));
await page.route("http://render.local/**", async (route) => {
	const url = new URL(route.request().url());
	if (url.pathname === "/" || url.pathname === "/index.html") return route.fulfill({ contentType: "text/html", body: PAGE });
	if (url.pathname === "/three.module.js") return route.fulfill({ contentType: "text/javascript", path: join(threeDir, "three.module.js") });
	if (url.pathname === "/three.core.js") return route.fulfill({ contentType: "text/javascript", path: join(threeDir, "three.core.js") });
	return route.fulfill({ status: 404, body: "" });
});
await page.goto("http://render.local/index.html");
await page.waitForFunction(() => window.ready === true, null, { timeout: 30000 });
await loadModels(page, scene.parts);
for (const view of views) {
	const url = await page.evaluate(([d, v, w, h]) => window.renderView(d, v, w, h), [scene, view, W, H]);
	writeFileSync(join(outDir, view + ".jpg"), Buffer.from(url.split(",")[1], "base64"));
	console.log("wrote", view);
}
await browser.close();
