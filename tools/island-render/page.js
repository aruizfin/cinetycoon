// island-render/page: the page render.mjs opens in headless Chromium. It
// draws the island scene (export.luau's JSON): every part, the sand and the
// sea from the terrain fills, each plot's land tiles, the starter cinema on
// plot 1 (layout-render's scene), a stand-in Pellicano on the statue's
// plinth, and a few stand-in guests. renderView returns one view as a JPEG
// data URL. render.mjs puts catalog-render's materials and meshFor in place
// of the marker below.

import * as THREE from "three";

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

__MATERIALS__

// More of Roblox's materials than the catalog cards need.
Object.assign(PATTERNS, {
	Asphalt: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.28); },
	Pavement: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.12);
		g.fillStyle = "rgba(0,0,0,0.14)";
		for (let y = 0; y < n; y += 16) { g.fillRect(0, y, n, 1); for (let x = (y / 16) % 2 ? 0 : 16; x < n; x += 32) g.fillRect(x, y, 1, 16); }
	},
	RoofShingles: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.1);
		g.fillStyle = "rgba(0,0,0,0.3)";
		for (let y = 0; y < n; y += 12) { g.fillRect(0, y, n, 2); for (let x = (y / 12) % 2 ? 0 : 10; x < n; x += 20) g.fillRect(x, y, 1, 12); }
	},
	ClayRoofTiles: (g, n) => {
		g.fillStyle = "#fff"; g.fillRect(0, 0, n, n);
		for (let x = 0; x < n; x += 16) {
			const grad = g.createLinearGradient(x, 0, x + 16, 0);
			grad.addColorStop(0, "rgba(0,0,0,0.28)"); grad.addColorStop(0.5, "rgba(255,255,255,0.1)"); grad.addColorStop(1, "rgba(0,0,0,0.28)");
			g.fillStyle = grad; g.fillRect(x, 0, 16, n);
		}
		g.fillStyle = "rgba(0,0,0,0.25)";
		for (let y = 0; y < n; y += 21) g.fillRect(0, y, n, 2);
	},
	Limestone: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.1); g.fillStyle = "rgba(0,0,0,0.1)"; for (let y = 0; y < n; y += 32) g.fillRect(0, y, n, 1); },
	Sandstone: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.12); g.fillStyle = "rgba(90,50,0,0.1)"; for (let y = 0; y < n; y += 9) g.fillRect(0, y + Math.random() * 3, n, 1); },
	Granite: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.3); },
	Pebble: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); for (let i = 0; i < 200; i++) { g.fillStyle = "rgba(0,0,0," + 0.2 * Math.random() + ")"; g.beginPath(); g.arc(Math.random() * n, Math.random() * n, 2 + Math.random() * 3, 0, 7); g.fill(); } },
	Rock: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); noise(g, n, 0.3); },
	Metal: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); for (let i = 0; i < 60; i++) { g.fillStyle = "rgba(0,0,0,0.05)"; g.fillRect(0, Math.random() * n, n, 1); } },
	DiamondPlate: (g, n) => { g.fillStyle = "#fff"; g.fillRect(0, 0, n, n); g.fillStyle = "rgba(0,0,0,0.2)"; for (let y = 0; y < n; y += 10) for (let x = (y / 10) % 2 ? 0 : 5; x < n; x += 10) g.fillRect(x, y, 4, 1); },
});

// The sky's colours, for the background and the glass's reflections.
const SKY_TOP = new THREE.Color().setRGB(0.36, 0.6, 0.9, THREE.SRGBColorSpace);
const SKY_LOW = new THREE.Color().setRGB(0.76, 0.86, 0.95, THREE.SRGBColorSpace);
function skyTexture() {
	const canvas = document.createElement("canvas");
	canvas.width = 8; canvas.height = 256;
	const g = canvas.getContext("2d");
	const grad = g.createLinearGradient(0, 0, 0, 256);
	grad.addColorStop(0, "#" + SKY_TOP.getHexString(THREE.SRGBColorSpace));
	grad.addColorStop(0.55, "#" + SKY_LOW.getHexString(THREE.SRGBColorSpace));
	grad.addColorStop(1, "#dce8f2");
	g.fillStyle = grad; g.fillRect(0, 0, 8, 256);
	const texture = new THREE.CanvasTexture(canvas);
	texture.colorSpace = THREE.SRGBColorSpace;
	return texture;
}
let environment = null;
function skyEnvironment() {
	if (environment) return environment;
	const pmrem = new THREE.PMREMGenerator(renderer);
	const sky = new THREE.Scene();
	const geo = new THREE.SphereGeometry(100, 32, 16);
	const colors = [];
	const pos = geo.attributes.position;
	for (let i = 0; i < pos.count; i++) {
		const t = THREE.MathUtils.clamp(pos.getY(i) / 100, -1, 1);
		const c = t > 0 ? SKY_LOW.clone().lerp(SKY_TOP, t) : new THREE.Color(0.42, 0.45, 0.4);
		colors.push(c.r, c.g, c.b);
	}
	geo.setAttribute("color", new THREE.Float32BufferAttribute(colors, 3));
	sky.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.BackSide })));
	environment = pmrem.fromScene(sky, 0.02).texture;
	return environment;
}

// Text as Roblox's TextScaled draws it: the biggest that fits its box, at
// most line.most studs. A line is taller than its letters: `tall` is a
// font's line in ems, `foot` how much of it is under the letters' feet. A
// font that isn't here (a film's own) is drawn in a stand-in.
const FONTS = { Oswald: { css: "700 #px Oswald", tall: 1.482, foot: 0.195 } };
const STAND_IN = { css: "900 #px Arial Black, Arial, sans-serif", tall: 1.41, foot: 0.22 };
function drawText(g, w, h, studPixels, line) {
	const font = FONTS[line.font] || STAND_IN;
	const rows = String(line.text).split("\n");
	const set = (size) => { g.font = font.css.replace("#", size / font.tall); };
	let size = Math.min(h / rows.length, line.most * studPixels);
	const fits = () => { set(size); return rows.every((row) => g.measureText(row).width <= w); };
	while (!fits() && size > 6) size -= 2;
	g.fillStyle = "rgb(" + line.color.map((c) => Math.round(c * 255)).join(",") + ")";
	g.textAlign = "center"; g.textBaseline = "alphabetic";
	const top = (h - rows.length * size) / 2;
	rows.forEach((row, i) => g.fillText(row, w / 2, top + (i + 1 - font.foot) * size));
}
function faceCanvas(faceW, faceH) {
	const canvas = document.createElement("canvas");
	const scale = Math.min(64, 2048 / Math.max(faceW, faceH));
	canvas.width = Math.max(8, Math.round(faceW * scale));
	canvas.height = Math.max(8, Math.round(faceH * scale));
	return canvas;
}
function guiMaterial(part, gui, faceW, faceH) {
	const canvas = faceCanvas(faceW, faceH);
	const g = canvas.getContext("2d");
	const W = canvas.width, H = canvas.height;
	if (gui.kind === "board") {
		const grad = g.createLinearGradient(0, 0, 0, H);
		grad.addColorStop(0, "rgb(" + gui.top.map((c) => Math.round(c * 255)).join(",") + ")");
		grad.addColorStop(1, "rgb(" + gui.bottom.map((c) => Math.round(c * 255)).join(",") + ")");
		g.fillStyle = grad; g.fillRect(0, 0, W, H);
		g.strokeStyle = "rgb(212,170,70)"; g.lineWidth = Math.max(4, W * 0.02); g.strokeRect(0, 0, W, H);
		for (const line of gui.lines) {
			g.save(); g.translate(W * 0.06, line.y * H);
			drawText(g, W * 0.88, line.h * H, H / faceH, line);
			g.restore();
		}
	} else {
		g.fillStyle = "rgb(" + part.color.map((c) => Math.round(c * 255)).join(",") + ")";
		g.fillRect(0, 0, W, H);
		if (gui.kind === "pieces") {
			for (const piece of gui.pieces) {
				g.save(); g.translate(piece.x * W, piece.y * H);
				if (piece.fill) {
					g.fillStyle = "rgb(" + piece.fill.map((c) => Math.round(c * 255)).join(",") + ")";
					g.beginPath(); g.roundRect(0, 0, piece.w * W, piece.h * H, piece.round * Math.min(piece.w * W, piece.h * H)); g.fill();
				} else {
					g.globalAlpha = piece.alpha;
					drawText(g, piece.w * W, piece.h * H, H / faceH, piece);
				}
				g.restore();
			}
		} else for (const line of gui.lines) {
			g.save(); g.translate(0, line.y * H);
			drawText(g, W, line.h * H, H / faceH, line);
			g.restore();
		}
	}
	const texture = new THREE.CanvasTexture(canvas);
	texture.colorSpace = THREE.SRGBColorSpace;
	texture.anisotropy = 4;
	return new THREE.MeshStandardMaterial({ map: texture, roughness: 0.7, emissive: 0xffffff, emissiveMap: texture, emissiveIntensity: 0.45 });
}

// Glass with Reflectance mirrors the sky, as Roblox draws it.
function glassMaterial(part) {
	const color = new THREE.Color().setRGB(part.color[0], part.color[1], part.color[2], THREE.SRGBColorSpace);
	const r = part.reflectance || 0;
	const see = part.transparency || 0;
	const params = { color, roughness: 0.12, metalness: 0.15 + r * 1.2, envMap: skyEnvironment(), envMapIntensity: 0.5 + r * 3 };
	if (see > 0) { params.transparent = true; params.opacity = 1 - see; params.depthWrite = false; }
	return new THREE.MeshStandardMaterial(params);
}

function islandMesh(part) {
	const [sx, sy, sz] = part.size;
	if (!Array.isArray(part.gui)) part.gui = []; // an empty Lua table comes out as {}
	let mesh;
	if (part.shape === "Sphere") {
		const geometry = new THREE.SphereGeometry(0.5, 32, 16);
		geometry.scale(sx, sy, sz);
		mesh = new THREE.Mesh(geometry, materialFor(part));
	} else if (part.shape === "CornerWedge") {
		// Roblox CornerWedgePart: the peak over the corner at +X, +Y, -Z... a
		// small pyramid is close enough at a town's distance.
		const geometry = new THREE.ConeGeometry(Math.min(sx, sz) / 2, sy, 4);
		mesh = new THREE.Mesh(geometry, materialFor(part));
	} else if (part.shape === "Block" && (part.gui.length > 0 || part.material === "Glass")) {
		const geometry = new THREE.BoxGeometry(sx, sy, sz);
		const base = part.material === "Glass" ? glassMaterial(part) : materialFor(part);
		const material = [base, base, base, base, base, base];
		for (const label of part.gui) {
			const index = FACE_INDEX[label.face];
			const dims = [[sz, sy], [sz, sy], [sx, sz], [sx, sz], [sx, sy], [sx, sy]][index];
			material[index] = guiMaterial(part, label, dims[0], dims[1]);
		}
		mesh = new THREE.Mesh(geometry, material);
	} else {
		return meshFor(part);
	}
	const c = part.cframe;
	mesh.matrixAutoUpdate = false;
	mesh.matrix.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
	mesh.castShadow = part.shadow !== false && (part.transparency || 0) < 0.9 && part.material !== "Glass";
	mesh.receiveShadow = true;
	return mesh;
}

function rgbColor(r, g, b) {
	return new THREE.Color().setRGB(r / 255, g / 255, b / 255, THREE.SRGBColorSpace);
}

function disc(scene, radius, top, rgb, opacity) {
	const geometry = new THREE.CircleGeometry(radius, 96);
	geometry.rotateX(-Math.PI / 2);
	const material = new THREE.MeshStandardMaterial({ color: rgbColor(...rgb), roughness: 0.95 });
	if (opacity < 1) { material.transparent = true; material.opacity = opacity; material.depthWrite = false; material.roughness = 0.2; material.metalness = 0.1; material.envMap = skyEnvironment(); material.envMapIntensity = 0.8; }
	if (rgb[0] > 200) { material.map = canvasTexture("Sand", PATTERNS.Sand).clone(); material.map.needsUpdate = true; material.map.repeat.set(radius / 6, radius / 6); }
	const mesh = new THREE.Mesh(geometry, material);
	mesh.position.y = top;
	mesh.receiveShadow = opacity >= 1;
	scene.add(mesh);
	return mesh;
}

// A plot-local part (layout-render's starter cinema) moved onto a plot.
function onPlot(part, base, lift) {
	const c = part.cframe;
	const local = new THREE.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1] + lift, c[9], c[10], c[11], c[2], 0, 0, 0, 1);
	const b = base;
	const world = new THREE.Matrix4().set(b[3], b[4], b[5], b[0], b[6], b[7], b[8], b[1], b[9], b[10], b[11], b[2], 0, 0, 0, 1).multiply(local);
	const e = world.elements; // column-major
	return { ...part, cframe: [e[12], e[13], e[14], e[0], e[4], e[8], e[1], e[5], e[9], e[2], e[6], e[10]] };
}

function baseMatrix(b) {
	return new THREE.Matrix4().set(b[3], b[4], b[5], b[0], b[6], b[7], b[8], b[1], b[9], b[10], b[11], b[2], 0, 0, 0, 1);
}

// A stand-in guest: legs, body, head, standing, facing `facing` (radians).
function figure(group, x, y, z, facing, rgb) {
	const g = new THREE.Group();
	const legs = new THREE.Mesh(new THREE.BoxGeometry(1.6, 2.4, 0.9), new THREE.MeshStandardMaterial({ color: 0x33415e, roughness: 0.8 }));
	const body = new THREE.Mesh(new THREE.BoxGeometry(2.0, 2.0, 1.0), new THREE.MeshStandardMaterial({ color: rgbColor(...rgb), roughness: 0.8 }));
	const head = new THREE.Mesh(new THREE.BoxGeometry(1.1, 1.1, 1.1), new THREE.MeshStandardMaterial({ color: 0xf2c79a, roughness: 0.8 }));
	legs.position.set(0, 1.2, 0); body.position.set(0, 3.4, 0); head.position.set(0, 5.0, 0);
	for (const m of [legs, body, head]) { m.castShadow = true; m.receiveShadow = true; g.add(m); }
	g.position.set(x, y, z);
	g.rotation.y = facing;
	group.add(g);
}

// The Ciak Ciak Pellicano on its plinth, roughly (Lune has no creature mesh).
function statue(group, plinth) {
	const c = plinth.cframe;
	const at = new THREE.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
	const g = new THREE.Group();
	const white = new THREE.MeshStandardMaterial({ color: 0xf2efe6, roughness: 0.6 });
	const black = new THREE.MeshStandardMaterial({ color: 0x24242c, roughness: 0.5 });
	const orange = new THREE.MeshStandardMaterial({ color: 0xf0a020, roughness: 0.6 });
	const add = (geo, mat, x, y, z) => { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.castShadow = true; g.add(m); };
	add(new THREE.BoxGeometry(1.2, 5, 1.2), orange, -1.6, 4.6, 0);
	add(new THREE.BoxGeometry(1.2, 5, 1.2), orange, 1.6, 4.6, 0);
	add(new THREE.BoxGeometry(6.5, 7, 5), white, 0, 10.5, 0);
	add(new THREE.BoxGeometry(5.4, 5, 5.4), black, 0, 16.5, 0);
	add(new THREE.BoxGeometry(2.4, 1.6, 4), orange, 0, 16, -4.2);
	g.applyMatrix4(at);
	group.add(g);
}

window.renderView = (data, view, W, H) => {
	renderer.setSize(W, H);
	const scene = new THREE.Scene();
	scene.background = skyTexture();
	scene.fog = new THREE.Fog(rgbColor(200, 216, 236), 320, 1500);

	// Sand and sea from the terrain fills (the beach at -2, shallow and deep water).
	const beach = data.beachRadius;
	disc(scene, 1150, -18, [150, 140, 110], 1);
	disc(scene, beach + 70, -10, [196, 182, 140], 1);
	disc(scene, beach + 30, -6, [214, 196, 152], 1);
	disc(scene, beach - 20, -2, [226, 206, 162], 1);
	disc(scene, 1150, -4, [32, 150, 170], 0.62);

	const group = new THREE.Group();
	for (const part of data.parts) {
		if ((part.transparency || 0) >= 0.99) continue;
		if (part.name === "Base") continue;
		group.add(islandMesh(part));
	}

	// Land tiles on every plot: plot 1 owns its front middle 2 x 2 (the
	// starter cinema stands there); the rest are grass for sale or locked.
	for (const plot of data.plots) {
		const base = baseMatrix(plot.base);
		for (let col = 0; col < 4; col++) {
			for (let row = 0; row < 4; row++) {
				const x = -48 + col * 32, z = -48 + row * 32;
				const owned = plot.index === 1 && (col === 1 || col === 2) && row <= 1;
				const forSale = plot.index === 1 && !owned && row <= 2;
				const rgb = owned ? [91, 93, 105] : forSale ? [120, 180, 95] : [72, 112, 62];
				const tile = new THREE.Mesh(new THREE.BoxGeometry(31.9, 0.2, 31.9), materialFor({ color: rgb.map((v) => v / 255), material: owned ? "SmoothPlastic" : "Grass" }));
				const m = new THREE.Matrix4().makeTranslation(x, 0.1, z);
				tile.matrixAutoUpdate = false;
				tile.matrix.copy(base.clone().multiply(m));
				tile.receiveShadow = true;
				group.add(tile);
			}
		}
	}
	// The starter cinema on plot 1, and a short line of guests at its booth.
	if (data.starter && data.plots[0]) {
		const base = data.plots[0].base;
		for (const part of data.starter.parts) {
			if (part.unseen || (part.transparency || 0) >= 0.99) continue;
			group.add(meshFor(onPlot(part, base, 0.2)));
		}
		const shirts = [[200, 60, 60], [60, 110, 200], [240, 200, 60], [90, 170, 90], [230, 120, 170], [250, 250, 250]];
		const m = baseMatrix(base);
		(data.starter.spots || []).filter((s) => s.kind === "line").slice(0, 6).forEach((s, i) => {
			const p = new THREE.Vector3(s.x, 0.2, s.z).applyMatrix4(m);
			figure(group, p.x, p.y, p.z, Math.atan2(m.elements[8], m.elements[10]) + Math.PI, shirts[i % shirts.length]);
		});
	}
	const plinth = data.parts.find((p) => p.name === "Plinth");
	if (plinth) statue(group, plinth);
	scene.add(group);

	// A sunny afternoon: a warm sun high in the south-west, a blue sky above.
	scene.add(new THREE.HemisphereLight(0xdfeaff, 0x6b6250, 1.15));
	const sun = new THREE.DirectionalLight(0xfff1dc, 2.5);
	const cam = data.cameras[view];
	const focus = new THREE.Vector3(...(cam.shadowAt || cam.at));
	sun.position.copy(focus).add(new THREE.Vector3(-180, 260, 140));
	sun.target.position.copy(focus);
	sun.castShadow = true;
	const reach = cam.shadowReach || 260;
	sun.shadow.camera.left = -reach; sun.shadow.camera.right = reach;
	sun.shadow.camera.top = reach; sun.shadow.camera.bottom = -reach;
	sun.shadow.camera.near = 10; sun.shadow.camera.far = 1200;
	sun.shadow.mapSize.set(4096, 4096);
	sun.shadow.radius = 3;
	sun.shadow.bias = -0.0004;
	scene.add(sun, sun.target);

	const camera = new THREE.PerspectiveCamera(cam.fov || 70, W / H, 0.5, 4000);
	camera.position.set(...cam.pos);
	camera.lookAt(...cam.at);
	renderer.render(scene, camera);
	return renderer.domElement.toDataURL("image/jpeg", 0.9);
};
// The signs' font, if render.mjs was given its folder (FONTS_DIR).
const oswald = new FontFace("Oswald", "url(http://render.local/fonts/Oswald.ttf)", { weight: "200 700" });
oswald.load().then((face) => document.fonts.add(face), () => {}).then(() => { window.ready = true; });
