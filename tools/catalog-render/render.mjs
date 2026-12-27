// catalog-render/render: draws a picture of every build item for its catalog
// card (docs/21-CATALOG-EXPANSION.md section 6), from the JSON that
// export.luau writes. three.js in headless Chromium (Playwright).
//
//   node tools/catalog-render/render.mjs <items.json> <out dir> [size]
//
// Needs Playwright (installed globally here) and three.js: set THREE_DIR to a
// folder holding three.module.js (for example node_modules/three/build after
// `npm install three@0.170.0` in a scratch folder). Writes <id>.png, a
// transparent picture `size` px square (default 512), the item seen from the
// front-right and above. post.py adds the outline and packs the pages.
//
// The items with Blender meshes (D-102) also need MODELS_DIR (models.mjs).

import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { createRequire } from "node:module";
import { loadModels } from "./models.mjs";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");

const [itemsPath, outDir, sizeArg] = process.argv.slice(2);
if (!itemsPath || !outDir) {
	console.error("usage: node render.mjs <items.json> <out dir> [size]");
	process.exit(1);
}
const size = Number(sizeArg || 512);
const threeDir = process.env.THREE_DIR;
if (!threeDir) {
	console.error("set THREE_DIR to the folder with three.module.js");
	process.exit(1);
}
const items = JSON.parse(readFileSync(itemsPath, "utf8"));
mkdirSync(outDir, { recursive: true });

const PAGE = `<!doctype html><html><head>
<script type="importmap">{"imports":{"three":"http://render.local/three.module.js"}}</script>
</head><body style="margin:0;background:transparent">
<script type="module">
import * as THREE from "three";

const SIZE = ${size};
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1);
renderer.setSize(SIZE, SIZE);
renderer.setClearColor(0x000000, 0);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

// Small procedural textures standing in for Roblox's materials: just enough
// that wood, brick, tiles and marble read as such on a card.
const textureCache = new Map();
function canvasTexture(key, draw) {
	if (textureCache.has(key)) return textureCache.get(key);
	const canvas = document.createElement("canvas");
	canvas.width = canvas.height = 128;
	const g = canvas.getContext("2d");
	draw(g, 128);
	const texture = new THREE.CanvasTexture(canvas);
	texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
	texture.colorSpace = THREE.SRGBColorSpace;
	textureCache.set(key, texture);
	return texture;
}
function noise(g, n, alpha) {
	for (let i = 0; i < 900; i++) {
		const v = Math.random() < 0.5 ? 0 : 255;
		g.fillStyle = "rgba(" + v + "," + v + "," + v + "," + alpha * Math.random() + ")";
		g.fillRect(Math.random() * n, Math.random() * n, 2, 2);
	}
}
const PATTERNS = {
	WoodPlanks: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		for (let y = 0; y < n; y += 32) {
			g.fillStyle = "rgba(0,0,0,0.28)"; g.fillRect(0, y, n, 2);
			const off = (y / 32) % 2 ? 40 : 90;
			g.fillRect(off, y, 2, 32);
		}
		for (let i = 0; i < 40; i++) {
			g.fillStyle = "rgba(60,30,0,0.08)";
			g.fillRect(0, Math.random() * n, n, 1);
		}
	},
	Wood: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		for (let i = 0; i < 50; i++) { g.fillStyle = "rgba(60,30,0,0.1)"; g.fillRect(0, Math.random() * n, n, 1); }
	},
	Brick: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		g.fillStyle = "rgba(0,0,0,0.3)";
		for (let y = 0; y < n; y += 16) {
			g.fillRect(0, y, n, 2);
			const off = (y / 16) % 2 ? 0 : 16;
			for (let x = off; x < n; x += 32) g.fillRect(x, y, 2, 16);
		}
	},
	CeramicTiles: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		g.fillStyle = "rgba(0,0,0,0.22)";
		for (let i = 0; i < n; i += 32) { g.fillRect(i, 0, 2, n); g.fillRect(0, i, n, 2); }
	},
	Marble: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		g.strokeStyle = "rgba(0,0,0,0.16)"; g.lineWidth = 1.5;
		for (let i = 0; i < 7; i++) {
			g.beginPath(); let x = Math.random() * n, y = 0; g.moveTo(x, y);
			while (y < n) { x += (Math.random() - 0.5) * 30; y += 12; g.lineTo(x, y); }
			g.stroke();
		}
	},
	Fabric: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.12); },
	Carpet: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.16); },
	Concrete: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.2); },
	Slate: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.25);
		g.fillStyle = "rgba(0,0,0,0.18)";
		for (let i = 0; i < n; i += 43) { g.fillRect(i, 0, 2, n); g.fillRect(0, i, n, 2); }
	},
	Grass: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		for (let i = 0; i < 500; i++) { g.fillStyle = "rgba(0,60,0," + 0.25 * Math.random() + ")"; g.fillRect(Math.random() * n, Math.random() * n, 1, 4); }
	},
	Plaster: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.06); },
	Leather: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.08); },
	Cobblestone: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		g.strokeStyle = "rgba(0,0,0,0.35)"; g.lineWidth = 2;
		for (let y = 0; y < n; y += 21) for (let x = (y / 21) % 2 ? 0 : 10; x < n; x += 21) { g.beginPath(); g.arc(x + 10, y + 10, 9, 0, 7); g.stroke(); }
	},
	Sand: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.12); },
	Rubber: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.05); },
};
const ROUGH = { SmoothPlastic: 0.55, Plastic: 0.6, Metal: 0.32, DiamondPlate: 0.35, Foil: 0.25, Marble: 0.22, Glass: 0.05, CeramicTiles: 0.3, Leather: 0.5 };
// Metals stay light, as Roblox draws them: there is no sky here to reflect.
const METAL = { Metal: 0.4, DiamondPlate: 0.4, Foil: 0.5 };

function materialFor(part, faceIndex) {
	const color = new THREE.Color().setRGB(part.color[0], part.color[1], part.color[2], THREE.SRGBColorSpace);
	const params = {
		color,
		roughness: ROUGH[part.material] ?? 0.85,
		metalness: METAL[part.material] ?? 0,
	};
	const pattern = PATTERNS[part.material];
	if (pattern) {
		params.map = canvasTexture(part.material, pattern);
	}
	if (part.material === "Neon") {
		params.emissive = color.clone();
		params.emissiveIntensity = 1.6;
		params.roughness = 1;
	}
	let transparency = part.transparency || 0;
	if (part.material === "Glass") transparency = Math.max(transparency, 0.35);
	if (transparency > 0) {
		params.transparent = true;
		params.opacity = 1 - transparency;
		params.depthWrite = false;
	}
	return new THREE.MeshStandardMaterial(params);
}

// Text from a SurfaceGui, drawn on the face it sits on (Roblox NormalId ->
// three's BoxGeometry group order: +X, -X, +Y, -Y, +Z, -Z).
const FACE_INDEX = { Right: 0, Left: 1, Top: 2, Bottom: 3, Back: 4, Front: 5 };
function textMaterial(part, gui, faceW, faceH) {
	const canvas = document.createElement("canvas");
	const scale = 64;
	canvas.width = Math.max(8, Math.round(faceW * scale));
	canvas.height = Math.max(8, Math.round(faceH * scale));
	const g = canvas.getContext("2d");
	g.fillStyle = "rgb(" + part.color.map((c) => Math.round(c * 255)).join(",") + ")";
	g.fillRect(0, 0, canvas.width, canvas.height);
	const words = gui.text;
	let fontSize = canvas.height * 0.8;
	g.font = "900 " + fontSize + "px Arial Black, Arial, sans-serif";
	while (g.measureText(words).width > canvas.width * 0.92 && fontSize > 6) {
		fontSize -= 2;
		g.font = "900 " + fontSize + "px Arial Black, Arial, sans-serif";
	}
	g.fillStyle = "rgb(" + gui.color.map((c) => Math.round(c * 255)).join(",") + ")";
	g.textAlign = "center";
	g.textBaseline = "middle";
	g.fillText(words, canvas.width / 2, canvas.height / 2);
	const texture = new THREE.CanvasTexture(canvas);
	texture.colorSpace = THREE.SRGBColorSpace;
	return new THREE.MeshStandardMaterial({ map: texture, roughness: 0.7, emissive: 0xffffff, emissiveMap: texture, emissiveIntensity: 0.35 });
}

function wedgeGeometry(sx, sy, sz) {
	// Roblox WedgePart: full bottom and back (+Z); the slope runs from the
	// top of the back down to the bottom of the front (-Z).
	const x = sx / 2, y = sy / 2, z = sz / 2;
	const v = [
		[-x, -y, -z], [x, -y, -z], [x, -y, z], [-x, -y, z],
		[-x, y, z], [x, y, z],
	];
	const tris = [
		[0, 2, 1], [0, 3, 2], // bottom
		[3, 5, 2], [3, 4, 5], // back
		[0, 1, 5], [0, 5, 4], // slope
		[0, 4, 3], [1, 2, 5], // sides
	];
	const pos = [];
	// Each is listed clockwise seen from outside; three.js draws the side
	// that is counter-clockwise, so the last two corners swap.
	for (const [a, b, c] of tris) for (const i of [a, c, b]) pos.push(...v[i]);
	const geo = new THREE.BufferGeometry();
	geo.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3));
	geo.computeVertexNormals();
	return geo;
}

const linear = (v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);

// The booths' meshes, their pictures and the fonts of the signs and posters.
let meshes = {};
const pictures = new Map();
window.loadModels = async (ids, fonts) => {
	const face = new FontFace("Sign", "url(http://render.local/models/LuckiestGuy-Regular.ttf)");
	document.fonts.add(await face.load());
	for (const font of fonts) {
		// One that isn't in the folder is drawn in the signs' font.
		const other = new FontFace(font, "url(http://render.local/models/" + font + ".ttf)");
		await other.load().then((loaded) => document.fonts.add(loaded), () => {});
	}
	meshes = await (await fetch("http://render.local/models/meshes.json")).json();
	for (const id of ids) {
		const picture = await new THREE.TextureLoader().loadAsync("http://render.local/models/" + id + ".png");
		picture.colorSpace = THREE.SRGBColorSpace;
		picture.anisotropy = 8;
		pictures.set(id, picture);
	}
};

// Where a part is: its CFrame as a matrix.
function placeOf(part) {
	const c = part.cframe;
	return new THREE.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
}

// A Blender mesh, drawn as Roblox does: round its own middle, stretched to
// the part's size.
function blenderMesh(part) {
	const data = meshes[part.mesh];
	const geometry = new THREE.BufferGeometry();
	geometry.setAttribute("position", new THREE.Float32BufferAttribute(data.p, 3));
	geometry.setAttribute("normal", new THREE.Float32BufferAttribute(data.n, 3));
	if (data.u.length > 0) geometry.setAttribute("uv", new THREE.Float32BufferAttribute(data.u, 2));
	geometry.center();
	const made = geometry.boundingBox.getSize(new THREE.Vector3());
	geometry.scale(part.size[0] / made.x, part.size[1] / made.y, part.size[2] / made.z);
	const material = materialFor(part);
	material.side = THREE.FrontSide;
	if (part.picture) {
		material.map = pictures.get(part.picture);
		material.roughness = 0.6;
	} else if (data.c.length > 0) {
		const shade = new Float32Array(data.c.length * 3);
		data.c.forEach((c, i) => shade.fill(linear(c), i * 3, i * 3 + 3));
		geometry.setAttribute("color", new THREE.BufferAttribute(shade, 3));
		material.vertexColors = true;
	} else if (part.material === "Neon" && part.mesh.endsWith("/Face")) {
		material.emissiveIntensity = 0.7; // a lit sign, not a lamp
	}
	const mesh = new THREE.Mesh(geometry, material);
	mesh.matrixAutoUpdate = false;
	mesh.matrix.copy(placeOf(part));
	mesh.castShadow = part.material !== "Glass" && part.material !== "Neon";
	mesh.receiveShadow = true;
	return mesh;
}

// The words of a label in lines, as big as its box lets them be (Roblox's
// TextScaled; with TextWrapped it breaks between words).
function fitText(g, entry, w, h) {
	const lines = entry.text.split(String.fromCharCode(10));
	const font = (size) => size + "px '" + (entry.font ?? "Sign") + "', Sign";
	const fits = (size) => {
		g.font = font(size);
		const out = [];
		for (const line of lines) {
			let row = "";
			for (const word of entry.wrap ? line.split(" ") : [line]) {
				const longer = row ? row + " " + word : word;
				if (row && g.measureText(longer).width > w) {
					out.push(row);
					row = word;
				} else row = longer;
			}
			out.push(row);
		}
		return out.length * size <= h && out.every((row) => g.measureText(row).width <= w) ? out : null;
	};
	let low = 1;
	let high = h;
	for (let i = 0; i < 14; i++) {
		const middle = (low + high) / 2;
		if (fits(middle)) low = middle;
		else high = middle;
	}
	const rows = fits(low) ?? lines;
	g.font = font(low);
	return { rows, size: low };
}

// What a board shows on its faces: words and frames on clear ground.
function boardMeshes(part) {
	const [sx, sy, sz] = part.size;
	const place = placeOf(part);
	const css = (rgb) => "rgb(" + rgb.map((v) => Math.round(v * 255)).join(",") + ")";
	return ["Front", "Back"].filter((face) => part.board.some((entry) => entry.face === face)).map((face) => {
		const canvas = document.createElement("canvas");
		const scale = Math.min(200, 2000 / sx);
		canvas.width = Math.round(sx * scale);
		canvas.height = Math.round(sy * scale);
		const g = canvas.getContext("2d");
		for (const entry of part.board) {
			if (entry.face !== face) continue;
			const [x, y, w, h] = [entry.box[0] * canvas.width, entry.box[1] * canvas.height, entry.box[2] * canvas.width, entry.box[3] * canvas.height];
			if (entry.fill) {
				const ramp = g.createLinearGradient(0, y, 0, y + h);
				ramp.addColorStop(0, css(entry.fill));
				ramp.addColorStop(1, css(entry.fillTo ?? entry.fill));
				g.fillStyle = ramp;
				g.fillRect(x, y, w, h);
			} else if (entry.text) {
				const { rows, size } = fitText(g, entry, w, h);
				g.fillStyle = css(entry.color);
				g.textAlign = "center";
				rows.forEach((line, i) => {
					const m = g.measureText(line);
					const middle = y + h / 2 + (i - (rows.length - 1) / 2) * size;
					g.fillText(line, x + w / 2, middle + (m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 2);
				});
			}
		}
		const texture = new THREE.CanvasTexture(canvas);
		texture.colorSpace = THREE.SRGBColorSpace;
		texture.anisotropy = 8;
		const material = new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false });
		const mesh = new THREE.Mesh(new THREE.PlaneGeometry(sx, sy), material);
		const turn = new THREE.Matrix4().makeTranslation(0, 0, face === "Front" ? -sz / 2 - 0.01 : sz / 2 + 0.01);
		if (face === "Front") turn.multiply(new THREE.Matrix4().makeRotationY(Math.PI));
		mesh.matrixAutoUpdate = false;
		mesh.matrix.copy(place).multiply(turn);
		return mesh;
	});
}

function meshFor(part) {
	if (part.mesh) return blenderMesh(part);
	const [sx, sy, sz] = part.size;
	let geometry, material;
	if (part.shape === "Cylinder") {
		geometry = new THREE.CylinderGeometry(Math.min(sy, sz) / 2, Math.min(sy, sz) / 2, sx, 32);
		geometry.rotateZ(-Math.PI / 2); // Roblox cylinders lie along X
		material = materialFor(part);
	} else if (part.shape === "Ball") {
		geometry = new THREE.SphereGeometry(Math.min(sx, sy, sz) / 2, 32, 20);
		material = materialFor(part);
	} else if (part.shape === "Wedge") {
		geometry = wedgeGeometry(sx, sy, sz);
		material = materialFor(part);
	} else {
		geometry = new THREE.BoxGeometry(sx, sy, sz);
		const base = materialFor(part);
		const gui = Array.isArray(part.gui) ? part.gui : [];
		if (gui.length > 0) {
			material = [base, base, base, base, base, base];
			for (const label of gui) {
				const index = FACE_INDEX[label.face];
				const dims = [[sz, sy], [sz, sy], [sx, sz], [sx, sz], [sx, sy], [sx, sy]][index];
				material[index] = textMaterial(part, label, dims[0], dims[1]);
			}
		} else {
			material = base;
		}
		const pattern = PATTERNS[part.material];
		if (pattern && base.map) {
			const repeat = base.map.clone();
			repeat.needsUpdate = true;
			repeat.repeat.set(Math.max(sx, sz) / 8, Math.max(sy, 1) / 8);
			if (sy < 0.5) repeat.repeat.set(sx / 8, sz / 8);
			base.map = repeat;
		}
	}
	const mesh = new THREE.Mesh(geometry, material);
	mesh.matrixAutoUpdate = false;
	mesh.matrix.copy(placeOf(part));
	const see = (part.transparency || 0) < 0.9;
	mesh.castShadow = see && part.material !== "Glass" && part.material !== "Neon";
	mesh.receiveShadow = true;
	return mesh;
}

window.renderItem = (item) => {
	const scene = new THREE.Scene();
	const group = new THREE.Group();
	for (const part of item.parts) {
		if (part.unseen) continue;
		if (part.board) group.add(...boardMeshes(part));
		if ((part.transparency || 0) >= 0.99) continue;
		group.add(meshFor(part));
	}
	scene.add(group);
	group.updateMatrixWorld(true);
	const box = new THREE.Box3().setFromObject(group);
	const centre = box.getCenter(new THREE.Vector3());
	const extent = box.getSize(new THREE.Vector3());

	// The view: from in front (-Z), a little to the right, from above.
	// Flat things are seen more from above.
	const flat = extent.y < 0.6;
	const dir = flat ? new THREE.Vector3(0.55, 1.25, -1) : new THREE.Vector3(0.78, 0.62, -1);
	dir.normalize();
	const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 1000);
	camera.position.copy(centre).addScaledVector(dir, 300);
	camera.up.set(0, 1, 0);
	camera.lookAt(centre);
	camera.updateMatrixWorld(true);
	// Fit the box's corners into the frame, 6% margin.
	let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
	const inv = camera.matrixWorldInverse;
	for (const x of [box.min.x, box.max.x]) for (const y of [box.min.y, box.max.y]) for (const z of [box.min.z, box.max.z]) {
		const p = new THREE.Vector3(x, y, z).applyMatrix4(inv);
		minX = Math.min(minX, p.x); maxX = Math.max(maxX, p.x);
		minY = Math.min(minY, p.y); maxY = Math.max(maxY, p.y);
	}
	const half = Math.max(maxX - minX, maxY - minY) / 2 * 1.06;
	const cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
	camera.left = cx - half; camera.right = cx + half;
	camera.top = cy + half; camera.bottom = cy - half;
	camera.updateProjectionMatrix();

	scene.add(new THREE.HemisphereLight(0xfff6ea, 0x40304a, 1.25));
	const key = new THREE.DirectionalLight(0xffffff, 2.1);
	key.position.copy(centre).add(new THREE.Vector3(-30, 60, -45));
	key.target.position.copy(centre);
	key.castShadow = true;
	const reach = Math.max(extent.x, extent.y, extent.z) * 1.2 + 4;
	key.shadow.camera.left = -reach; key.shadow.camera.right = reach;
	key.shadow.camera.top = reach; key.shadow.camera.bottom = -reach;
	key.shadow.camera.near = 1; key.shadow.camera.far = 400;
	key.shadow.mapSize.set(1024, 1024);
	key.shadow.radius = 4;
	key.shadow.bias = -0.0006;
	scene.add(key, key.target);
	const fill = new THREE.DirectionalLight(0xd8e4ff, 0.7);
	fill.position.copy(centre).add(new THREE.Vector3(60, 20, -10));
	scene.add(fill);
	// A soft shadow on an unseen floor under the item.
	if (!flat) {
		const ground = new THREE.Mesh(new THREE.PlaneGeometry(400, 400), new THREE.ShadowMaterial({ opacity: 0.22 }));
		ground.rotation.x = -Math.PI / 2;
		ground.position.set(centre.x, box.min.y + 0.01, centre.z);
		ground.receiveShadow = true;
		scene.add(ground);
	}
	renderer.render(scene, camera);
	const url = renderer.domElement.toDataURL("image/png");
	scene.traverse((o) => { if (o.geometry) o.geometry.dispose(); });
	return url;
};
window.ready = true;
</script></body></html>`;

const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage({ viewport: { width: size, height: size }, deviceScaleFactor: 1 });
page.on("console", (msg) => { if (msg.type() === "error") console.error("[page]", msg.text()); });
page.on("pageerror", (err) => console.error("[page error]", err.message));
await page.route("http://render.local/**", async (route) => {
	const url = new URL(route.request().url());
	if (url.pathname === "/" || url.pathname === "/index.html") {
		return route.fulfill({ contentType: "text/html", body: PAGE });
	}
	if (url.pathname === "/three.module.js") {
		return route.fulfill({ contentType: "text/javascript", path: join(threeDir, "three.module.js") });
	}
	if (url.pathname === "/three.core.js") {
		return route.fulfill({ contentType: "text/javascript", path: join(threeDir, "three.core.js") });
	}
	return route.fulfill({ status: 404, body: "" });
});
await page.goto("http://render.local/index.html");
await page.waitForFunction(() => window.ready === true, null, { timeout: 30000 });
await loadModels(page, items.flatMap((item) => item.parts));
let done = 0;
for (const item of items) {
	const url = await page.evaluate((it) => window.renderItem(it), item);
	const data = Buffer.from(url.split(",")[1], "base64");
	writeFileSync(join(outDir, item.id + ".png"), data);
	done++;
}
await browser.close();
console.log(`rendered ${done} items to ${outDir}`);
