// Renders the creature sheets exported by export.luau into PNG concept
// sheets, with three.js in headless Chromium (Playwright). Every part, joint
// and pose comes from the species sheets, built the way Creatures/init.luau
// builds them in Roblox (Motor6D: Part1 = Part0 * C0 * Transform * C1^-1).
//
// Usage, from the repo root (see README.md):
//   lune run tools/creature-render/export -- /tmp/creatures.json
//   node tools/creature-render/render.js /tmp/creatures.json docs/creatures/img/roster
// Writes <SpeciesId>.jpg for each species, <SpeciesId>_MOMENTS.jpg for each
// game creature with gags (its arrival and served poses) and LINEUP.jpg.

const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const [inputPath = "/tmp/creatures.json", outDir = "docs/creatures/img/roster"] = process.argv.slice(2);
// three.js: from the tool's own node_modules (npm install here), else /tmp/render-deps.
const threePath = path.join(
	path.dirname(require.resolve("three", { paths: [__dirname, "/tmp/render-deps"] })),
	"three.module.js"
);

// One line under each name. The full design cards are in docs/creatures/ROSTER.md.
const PITCH = {
	CiakCiakPellicano: "A pelican whose beak is a clapperboard. Served: CIAK!",
	OcchioOcchioTarsio: "A tarsier whose huge eyes are 3D cinema glasses. Served: OCCHIO! They jump off its face at you.",
	BuBuOpossum: "A nervous opossum hugging its popcorn, with a tail of cinema tickets. Served: BU! It plays dead.",
	MahMahVolpe: "A film critic fox nobody can please. Served: MAH! Then a secret sniffle: it loved it.",
	RonfRonfBradipo: "A sleepy sloth whose eye stripes are strips of film. Served: a huge yawn.",
	ClicClicLucciola: "A firefly paparazzo whose glowing tail is a camera flash. Served: CLIC!",
	BeBePecorcorn: "A sheep whose wool is popcorn. Served: BÈÈ!",
	TadaTadaFalena: "A moth whose wings are red velvet theatre curtains. Served: TADÀ!",
	HopHopScoiattolo: "A flying squirrel stunt double whose gliding skin is a cinema screen. Served: HOP!",
	MuahMuahStellina: "A gold starfish movie star in heart shades. Arrives: peeks over them and winks. Served: an air kiss, MUAH!",
	DiamondStellina: "The Mythic Stellina, cut from diamond: ice-blue glass and glowing white sparkles.",
	GluGluTricheco: "A walrus whose tusks are two slushie straws. Served: GLU GLU! Both slushies in one go, then BRAIN FREEZE.",
};

const PAGE = `<!doctype html><html><body style="margin:0;background:#000">
<script type="module">
import * as THREE from "http://render.local/three.module.js";

const TIER = { Rare: "#50A0FF", Epic: "#B45AFF", Legendary: "#FFC828", Mythic: "#FF5FD2" };
const FONT = '"DejaVu Sans", "Liberation Sans", Arial, sans-serif';
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputColorSpace = THREE.SRGBColorSpace;

const deg = Math.PI / 180;
const v3 = (a) => new THREE.Vector3(a[0], a[1], a[2]);
function restMatrix(part) {
	const m = new THREE.Matrix4();
	const r = part.rotation || [0, 0, 0];
	m.makeRotationFromEuler(new THREE.Euler(r[0] * deg, r[1] * deg, r[2] * deg, "XYZ"));
	m.setPosition(v3(part.position));
	return m;
}

function wedgeGeometry(sx, sy, sz) {
	const x = sx / 2, y = sy / 2, z = sz / 2;
	const A = [-x, -y, -z], B = [-x, -y, z], C = [-x, y, z];
	const A2 = [x, -y, -z], B2 = [x, -y, z], C2 = [x, y, z];
	const tris = [A, B, C, A2, C2, B2, A, A2, B2, A, B2, B, B, B2, C2, B, C2, C, A, C, C2, A, C2, A2];
	const g = new THREE.BufferGeometry();
	g.setAttribute("position", new THREE.Float32BufferAttribute(tris.flat(), 3));
	g.computeVertexNormals();
	return g;
}

function geometryOf(part) {
	const [sx, sy, sz] = part.size;
	if (part.shape === "Ball") return new THREE.SphereGeometry(Math.min(sx, sy, sz) / 2, 28, 18);
	if (part.shape === "Cylinder") {
		const g = new THREE.CylinderGeometry(Math.min(sy, sz) / 2, Math.min(sy, sz) / 2, sx, 36);
		g.rotateZ(-Math.PI / 2); // Roblox cylinders run along X
		return g;
	}
	if (part.shape === "Wedge") return wedgeGeometry(sx, sy, sz);
	return new THREE.BoxGeometry(sx, sy, sz);
}

// Shiny materials (Metal, Foil, Glass) reflect a soft studio around them, as
// Roblox's do the sky; without it metal renders near black. Built once.
let studio = null;
function studioMap() {
	if (studio) return studio;
	const scene = new THREE.Scene();
	const sky = new THREE.Mesh(
		new THREE.SphereGeometry(50, 32, 16),
		new THREE.MeshBasicMaterial({ side: THREE.BackSide, vertexColors: true })
	);
	const colors = [];
	const position = sky.geometry.attributes.position;
	for (let i = 0; i < position.count; i++) {
		const t = (position.getY(i) / 50 + 1) / 2; // 0 at the bottom, 1 at the top
		const c = new THREE.Color("#2E2442").lerp(new THREE.Color("#E8E4FF"), t);
		colors.push(c.r, c.g, c.b);
	}
	sky.geometry.setAttribute("color", new THREE.Float32BufferAttribute(colors, 3));
	scene.add(sky);
	for (const [x, y, z] of [[18, 25, -20], [-25, 15, -10], [10, 8, 30]]) {
		const panel = new THREE.Mesh(new THREE.PlaneGeometry(14, 10), new THREE.MeshBasicMaterial({ color: 0xffffff, side: THREE.DoubleSide }));
		panel.position.set(x, y, z);
		panel.lookAt(0, 0, 0);
		scene.add(panel);
	}
	studio = new THREE.PMREMGenerator(renderer).fromScene(scene, 0.03).texture;
	return studio;
}

function materialOf(part) {
	const color = new THREE.Color("#" + part.color);
	const m = { color, roughness: 0.72, metalness: 0 };
	if (part.material === "Metal") Object.assign(m, { roughness: 0.35, metalness: 0.55, envMap: studioMap() });
	if (part.material === "Foil") Object.assign(m, { roughness: 0.2, metalness: 0.8, envMap: studioMap() });
	if (part.material === "Fabric") m.roughness = 0.95;
	if (part.material === "Glass") Object.assign(m, { roughness: 0.06, metalness: 0.15, envMap: studioMap(), envMapIntensity: 1.4 });
	if (part.material === "Neon") Object.assign(m, { emissive: color, emissiveIntensity: 1.3 });
	return new THREE.MeshStandardMaterial(m);
}

function labelMesh(part, label) {
	const [sx, sy, sz] = part.size;
	const wide = label.face === "Left" || label.face === "Right" ? sz : sx;
	const high = label.face === "Top" || label.face === "Bottom" ? sz : sy;
	const canvas = document.createElement("canvas");
	canvas.width = Math.max(64, Math.round(wide * 120));
	canvas.height = Math.max(32, Math.round(high * 120));
	const c = canvas.getContext("2d");
	c.fillStyle = "#" + label.color;
	c.textAlign = "center";
	c.textBaseline = "middle";
	const fit = (text, box, top) => {
		let size = box * canvas.height;
		c.font = "900 " + size + "px " + FONT;
		while (size > 6 && c.measureText(text).width > canvas.width * 0.88) {
			size -= 2;
			c.font = "900 " + size + "px " + FONT;
		}
		c.fillText(text, canvas.width / 2, (top + box / 2) * canvas.height);
	};
	if (label.subtitle === "") fit(label.title, 0.7, 0.15);
	else {
		fit(label.title, 0.48, 0.2);
		fit(label.subtitle, 0.2, 0.72);
	}
	const texture = new THREE.CanvasTexture(canvas);
	texture.colorSpace = THREE.SRGBColorSpace;
	const mesh = new THREE.Mesh(
		new THREE.PlaneGeometry(wide, high),
		new THREE.MeshStandardMaterial({ map: texture, transparent: true, roughness: 0.9 })
	);
	const e = 0.012;
	const face = {
		Front: [[0, 0, -sz / 2 - e], [0, Math.PI, 0]],
		Back: [[0, 0, sz / 2 + e], [0, 0, 0]],
		Right: [[sx / 2 + e, 0, 0], [0, Math.PI / 2, 0]],
		Left: [[-sx / 2 - e, 0, 0], [0, -Math.PI / 2, 0]],
		Top: [[0, sy / 2 + e, 0], [-Math.PI / 2, 0, 0]],
		Bottom: [[0, -sy / 2 - e, 0], [Math.PI / 2, 0, 0]],
	}[label.face];
	mesh.position.set(...face[0]);
	mesh.rotation.set(...face[1]);
	return mesh;
}

// Poses the rig: world matrix of every part, like Motor6D and Weld do.
function buildCreature(entry, pose, rootY) {
	const s = entry.species;
	const byName = Object.fromEntries(s.parts.map((p) => [p.name, p]));
	const joints = Object.fromEntries(s.joints.map((j) => [j.bone, j]));
	const rest = { HumanoidRootPart: new THREE.Matrix4().makeTranslation(0, entry.rootCentreY, 0) };
	for (const p of s.parts) rest[p.name] = restMatrix(p);
	const world = { HumanoidRootPart: new THREE.Matrix4().makeTranslation(0, rootY, 0) };
	// Props its gag let fall (CreatureSpec.Drop) lie on the floor.
	for (const [name, drop] of Object.entries((pose && pose.dropped) || {})) {
		const r = drop.rotation;
		world[name] = new THREE.Matrix4()
			.makeRotationFromEuler(new THREE.Euler(r[0] * deg, r[1] * deg, r[2] * deg, "XYZ"))
			.multiply(new THREE.Matrix4().extractRotation(rest[name]))
			.setPosition(v3(drop.position));
	}
	const resolve = (name) => {
		if (world[name]) return world[name];
		const joint = joints[name];
		let m;
		if (joint) {
			const j = (pose && pose.joints[name]) || { pitch: 0, yaw: 0, roll: 0, x: 0, y: 0, z: 0 };
			const transform = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(j.pitch, j.yaw, j.roll, "XYZ"));
			transform.setPosition(j.x, j.y, j.z);
			const pivot = new THREE.Matrix4().makeTranslation(...joint.pivot);
			const pivotInv = pivot.clone().invert();
			m = resolve(joint.parent).clone().multiply(rest[joint.parent].clone().invert())
				.multiply(pivot).multiply(transform).multiply(pivotInv).multiply(rest[name]);
		} else {
			const parent = byName[name].attachTo;
			m = resolve(parent).clone().multiply(rest[parent].clone().invert()).multiply(rest[name]);
		}
		world[name] = m;
		return m;
	};
	const group = new THREE.Group();
	// Props its gag hasn't shown yet, or has hidden (an empty Luau table
	// comes out of serde as {} rather than []).
	const hidden = pose && Array.isArray(pose.hidden) ? pose.hidden : [];
	for (const p of s.parts) {
		if (hidden.includes(p.name)) continue;
		const mesh = new THREE.Mesh(geometryOf(p), materialOf(p));
		mesh.castShadow = true;
		mesh.receiveShadow = true;
		mesh.matrixAutoUpdate = false;
		mesh.matrix.copy(resolve(p.name));
		const edges = new THREE.LineSegments(
			new THREE.EdgesGeometry(mesh.geometry, 28),
			new THREE.LineBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.22 })
		);
		mesh.add(edges);
		// An empty Luau table comes out of serde as {} rather than [].
		const labels = Array.isArray(s.labels) ? s.labels : [];
		for (const label of labels.filter((l) => l.part === p.name)) mesh.add(labelMesh(p, label));
		group.add(mesh);
	}
	group.updateMatrixWorld(true);
	return group;
}

function seatModel() {
	const seat = new THREE.Group();
	const box = (size, pos, color) => {
		const m = new THREE.Mesh(new THREE.BoxGeometry(...size), new THREE.MeshStandardMaterial({ color, roughness: 0.9 }));
		m.position.set(...pos);
		m.castShadow = m.receiveShadow = true;
		seat.add(m);
	};
	box([3.6, 0.5, 3.0], [0, 1.25, 0.4], "#B3263A"); // cushion, top at 1.5 like the game's seats
	box([3.6, 3.6, 0.5], [0, 2.6, 2.1], "#B3263A");
	box([0.35, 0.35, 2.8], [2.0, 2.25, 0.55], "#2B2633");
	box([0.35, 0.35, 2.8], [-2.0, 2.25, 0.55], "#2B2633");
	box([3.2, 1.0, 2.6], [0, 0.5, 0.5], "#2B2633");
	return seat;
}

function avatarModel() {
	// A plain blocky avatar for scale: about 5 studs tall.
	const g = new THREE.Group();
	const box = (size, pos) => {
		const m = new THREE.Mesh(new THREE.BoxGeometry(...size), new THREE.MeshStandardMaterial({ color: "#8E8A99", roughness: 0.8 }));
		m.position.set(...pos);
		m.castShadow = true;
		g.add(m);
	};
	box([0.9, 2.0, 0.9], [-0.5, 1.0, 0]);
	box([0.9, 2.0, 0.9], [0.5, 1.0, 0]);
	box([2.0, 2.0, 1.0], [0, 3.0, 0]);
	box([0.9, 2.0, 0.9], [-1.5, 3.0, 0]);
	box([0.9, 2.0, 0.9], [1.5, 3.0, 0]);
	box([1.1, 1.1, 1.1], [0, 4.55, 0]);
	return g;
}

function stage(scene, target, radius) {
	scene.add(new THREE.HemisphereLight(0xffffff, 0x3b2c58, 1.25));
	const sun = new THREE.DirectionalLight(0xffffff, 2.3);
	sun.position.set(target.x + 7, target.y + 14, target.z - 9);
	sun.target.position.copy(target);
	sun.castShadow = true;
	sun.shadow.mapSize.set(2048, 2048);
	const r = radius + 4;
	Object.assign(sun.shadow.camera, { left: -r, right: r, top: r, bottom: -r, near: 0.5, far: 80 });
	sun.shadow.bias = -0.0005;
	scene.add(sun, sun.target);
	const rim = new THREE.DirectionalLight(0xc8b8ff, 0.9);
	rim.position.set(target.x - 8, target.y + 6, target.z + 10);
	scene.add(rim);
	const floor = new THREE.Mesh(
		new THREE.CircleGeometry(radius, 64),
		new THREE.MeshStandardMaterial({ color: "#2E2442", roughness: 0.95 })
	);
	floor.rotation.x = -Math.PI / 2;
	floor.position.set(target.x, 0, target.z);
	floor.receiveShadow = true;
	scene.add(floor);
}

// Renders one view into the 2D canvas at (x, y, w, h).
function view(ctx, entry, pose, dir, x, y, w, h, fov = 30) {
	const seated = pose && pose.seated;
	const rootY = seated ? 1.5 + entry.species.seatHeight : entry.rootCentreY;
	const scene = new THREE.Scene();
	const creature = buildCreature(entry, pose, rootY);
	scene.add(creature);
	if (seated) scene.add(seatModel());
	const box = new THREE.Box3().setFromObject(creature);
	box.expandByPoint(new THREE.Vector3(0, 0, 0));
	const center = box.getCenter(new THREE.Vector3());
	const size = box.getSize(new THREE.Vector3());
	stage(scene, new THREE.Vector3(0, 0, 0), Math.max(5, size.x, size.z));
	const camera = new THREE.PerspectiveCamera(fov, w / h, 0.1, 300);
	const radius = size.length() / 2;
	const distance = (radius / Math.sin((fov * deg) / 2)) * 1.02;
	const d = new THREE.Vector3(...dir).normalize();
	camera.position.copy(center).addScaledVector(d, distance);
	camera.lookAt(center);
	renderer.setSize(w, h, false);
	renderer.render(scene, camera);
	ctx.drawImage(renderer.domElement, x, y, w, h);
	renderer.renderLists.dispose();
}

function background(ctx, w, h) {
	const g = ctx.createLinearGradient(0, 0, 0, h);
	g.addColorStop(0, "#1D1530");
	g.addColorStop(1, "#0E0A18");
	ctx.fillStyle = g;
	ctx.fillRect(0, 0, w, h);
}

function text(ctx, value, x, y, size, color, weight = 600, align = "left") {
	ctx.font = weight + " " + size + "px " + FONT;
	ctx.fillStyle = color;
	ctx.textAlign = align;
	ctx.textBaseline = "alphabetic";
	ctx.fillText(value, x, y);
}

const HERO = [0.55, 0.3, -0.8];
const FRONT = [0, 0.12, -1];
const SIDE = [1, 0.12, 0.02];
const SMALL = [0.4, 0.22, -0.9];

window.sheet = (entry, pitch) => {
	const W = 2400, H = 1500;
	const canvas = document.createElement("canvas");
	canvas.width = W;
	canvas.height = H;
	const ctx = canvas.getContext("2d");
	background(ctx, W, H);
	const s = entry.species;
	const tier = TIER[s.rarity] || "#FFFFFF";
	ctx.fillStyle = tier;
	ctx.fillRect(0, 0, W, 12);
	text(ctx, s.displayName, 60, 105, 72, "#FFFFFF", 800);
	const nameWidth = ctx.measureText(s.displayName).width;
	text(ctx, s.rarity.toUpperCase(), 60 + nameWidth + 36, 100, 40, tier, 800);
	text(ctx, entry.status === "concept" ? "CONCEPT (not in the game yet)" : entry.status.toUpperCase(), W - 60, 96, 30, "#B9AED6", 700, "right");
	text(ctx, pitch, 60, 162, 34, "#E6E0F5", 500);
	const idle = entry.poses.find((p) => p.name === "Idle");
	view(ctx, entry, idle, HERO, 30, 190, 1000, 1180, 28);
	const smalls = [
		["Front", idle, FRONT],
		["Side", idle, SIDE],
		...entry.poses.filter((p) => p.name !== "Idle").map((p) => [p.name, p, p.seated ? [0.45, 0.25, -0.86] : SMALL]),
	].slice(0, 6);
	smalls.forEach(([name, pose, dir], index) => {
		const col = index % 3, row = Math.floor(index / 3);
		const x = 1060 + col * 450, y = 200 + row * 590;
		ctx.fillStyle = "rgba(255,255,255,0.04)";
		ctx.fillRect(x, y, 430, 570);
		view(ctx, entry, pose, dir, x, y, 430, 500, 30);
		const words = name.split(" ");
		let line = "", lines = [];
		ctx.font = "600 24px " + FONT;
		for (const word of words) {
			const next = line ? line + " " + word : word;
			if (ctx.measureText(next).width > 410) { lines.push(line); line = word; } else line = next;
		}
		lines.push(line);
		lines.slice(0, 2).forEach((l, i) => text(ctx, l, x + 215, y + 528 + i * 28, 24, "#F2EEFA", 600, "center"));
	});
	const ok = entry.checks.every((c) => c.ok);
	const facts = entry.checks.filter((c) => /tall|wide|parts/.test(c.detail)).map((c) => c.detail).join("  ·  ");
	text(ctx, facts + "  ·  " + (ok ? "all " + entry.checks.length + " rig checks pass" : "CHECKS FAIL"), 60, H - 40, 28, ok ? "#9FE3B0" : "#FF7A7A", 600);
	return canvas.toDataURL("image/jpeg", 0.88);
};

// A game creature's gags, one panel each, beside its idle pose:
// <SpeciesId>_MOMENTS.jpg (only for sheets with gags).
window.moments = (entry, pitch) => {
	const s = entry.species;
	const shots = entry.poses.filter((p) => /^(Arrival|Served)/.test(p.name)).slice(0, 4);
	const panels = [["Idle", entry.poses.find((p) => p.name === "Idle")], ...shots.map((p) => [p.name, p])];
	const W = 2400, H = 1080, gap = 24, side = 40;
	const w = Math.floor((W - side * 2 - gap * (panels.length - 1)) / panels.length);
	const canvas = document.createElement("canvas");
	canvas.width = W;
	canvas.height = H;
	const ctx = canvas.getContext("2d");
	background(ctx, W, H);
	const tier = TIER[s.rarity] || "#FFFFFF";
	ctx.fillStyle = tier;
	ctx.fillRect(0, 0, W, 12);
	text(ctx, s.displayName + ": its moments", 60, 100, 64, "#FFFFFF", 800);
	text(ctx, pitch, 60, 152, 30, "#E6E0F5", 500);
	panels.forEach(([name, pose], index) => {
		const x = side + index * (w + gap), y = 190;
		ctx.fillStyle = "rgba(255,255,255,0.04)";
		ctx.fillRect(x, y, w, 840);
		view(ctx, entry, pose, [0.3, 0.16, -1], x, y, w, 760, 26);
		const words = name.split(" ");
		let line = "", lines = [];
		ctx.font = "600 26px " + FONT;
		for (const word of words) {
			const next = line ? line + " " + word : word;
			if (ctx.measureText(next).width > w - 30) { lines.push(line); line = word; } else line = next;
		}
		lines.push(line);
		lines.slice(0, 2).forEach((l, i) => text(ctx, l, x + w / 2, y + 790 + i * 30, 26, "#F2EEFA", 600, "center"));
	});
	return canvas.toDataURL("image/jpeg", 0.9);
};

window.lineup = (entries) => {
	const W = 3200, H = 1200;
	const canvas = document.createElement("canvas");
	canvas.width = W;
	canvas.height = H;
	const ctx = canvas.getContext("2d");
	background(ctx, W, H);
	const concepts = entries.filter((entry) => entry.status === "concept").length;
	const inGame = entries.length - concepts;
	// (No backticks here: this page script lives inside a template string.)
	text(ctx, "Creature guests to scale: " + inGame + " from the game, " + concepts + " concepts", 60, 90, 54, "#FFFFFF", 800);
	text(ctx, "Grey figure = a blocky avatar, about 5 studs tall. Seats are 4 studs apart; doorways are 6 wide.", 60, 145, 30, "#B9AED6", 500);
	const scene = new THREE.Scene();
	const spacing = 6.2;
	const xs = [];
	const avatar = avatarModel();
	avatar.position.x = 0;
	scene.add(avatar);
	entries.forEach((entry, i) => {
		const idle = entry.poses.find((p) => p.name === "Idle");
		const creature = buildCreature(entry, idle, entry.rootCentreY);
		const x = -(i + 1) * spacing; // the creature's right is +X, so the row runs to -X to read left to right from the front
		creature.position.x = x;
		creature.updateMatrixWorld(true);
		scene.add(creature);
		xs.push(x);
	});
	const minX = xs[xs.length - 1] - 3, maxX = 3;
	const target = new THREE.Vector3((minX + maxX) / 2, 3.6, 0);
	stage(scene, target, (maxX - minX) / 2 + 4);
	const w = W, h = 900;
	const fov = 9;
	const visibleHeight = ((maxX - minX) * 1.08) / (w / h);
	const distance = visibleHeight / (2 * Math.tan((fov * deg) / 2));
	const camera = new THREE.PerspectiveCamera(fov, w / h, 1, 2000);
	camera.position.set(target.x + distance * 0.12, target.y + distance * 0.1, -distance);
	camera.lookAt(target);
	renderer.setSize(w, h, false);
	renderer.render(scene, camera);
	ctx.drawImage(renderer.domElement, 0, 190, w, h);
	const label = (x, name, tier, color) => {
		const p = new THREE.Vector3(x, 0, -2.5).project(camera);
		const sx = (p.x * 0.5 + 0.5) * w, sy = 190 + (-p.y * 0.5 + 0.5) * h;
		const words = name.split(" ");
		const top = words.length > 2 ? 2 : 1; // two lines, so a two-word name stays clear of its neighbours
		text(ctx, words.slice(0, top).join(" "), sx, sy + 70, 30, "#FFFFFF", 700, "center");
		text(ctx, words.slice(top).join(" "), sx, sy + 106, 30, "#FFFFFF", 700, "center");
		text(ctx, tier, sx, sy + 144, 26, color, 800, "center");
	};
	label(0, "Avatar (for scale)", "COMMON", "#B9AED6");
	entries.forEach((entry, i) => {
		const s = entry.species;
		label(xs[i], s.displayName, s.rarity.toUpperCase(), TIER[s.rarity]);
	});
	return canvas.toDataURL("image/jpeg", 0.88);
};
window.ready = true;
</script></body></html>`;

(async () => {
	const entries = JSON.parse(fs.readFileSync(inputPath, "utf8"));
	fs.mkdirSync(outDir, { recursive: true });
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
	const page = await browser.newPage();
	page.on("console", (m) => m.type() === "error" && console.error("page:", m.text()));
	page.on("pageerror", (e) => console.error("page error:", e.message));
	await page.route("http://render.local/**", (route) => {
		const url = route.request().url();
		if (url.endsWith("three.module.js")) {
			return route.fulfill({ body: fs.readFileSync(threePath), contentType: "text/javascript" });
		}
		return route.fulfill({ body: PAGE, contentType: "text/html; charset=utf-8" });
	});
	await page.goto("http://render.local/index.html");
	await page.waitForFunction(() => window.ready === true, null, { timeout: 30000 });
	const save = (name, dataUrl) => {
		const file = path.join(outDir, name);
		fs.writeFileSync(file, Buffer.from(dataUrl.split(",")[1], "base64"));
		console.log("Wrote " + file);
	};
	for (const entry of entries) {
		const url = await page.evaluate(([e, p]) => window.sheet(e, p), [entry, PITCH[entry.species.id] || ""]);
		save(entry.species.id + ".jpg", url);
		if (entry.species.gags) {
			const strip = await page.evaluate(([e, p]) => window.moments(e, p), [entry, PITCH[entry.species.id] || ""]);
			save(entry.species.id + "_MOMENTS.jpg", strip);
		}
	}
	save("LINEUP.jpg", await page.evaluate((e) => window.lineup(e), entries));
	await browser.close();
})().catch((error) => {
	console.error(error);
	process.exit(1);
});
