// layout-render/page: the page render.mjs opens in headless Chromium. It draws
// the plot, the street, stand-in guests and every part of the scene, and
// renderView returns one view as a JPEG data URL. render.mjs puts
// catalog-render's materials and meshFor in place of the marker below.

import * as THREE from "three";

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.0;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

__MATERIALS__

function box(scene, sx, sy, sz, x, y, z, rgb, material) {
	const part = { size: [sx, sy, sz], cframe: [x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1], color: rgb, material: material || "SmoothPlastic", transparency: 0, shape: "Block", gui: [] };
	const mesh = meshFor(part);
	scene.add(mesh);
	return mesh;
}

// A stand-in guest: legs, body, head, in a colour; seated or standing.
function figure(scene, x, z, facing, seated, rgb) {
	const g = new THREE.Group();
	const mat = new THREE.MeshStandardMaterial({ color: new THREE.Color().setRGB(rgb[0], rgb[1], rgb[2], THREE.SRGBColorSpace), roughness: 0.7 });
	const skin = new THREE.MeshStandardMaterial({ color: 0xf2c79a, roughness: 0.7 });
	const legs = new THREE.Mesh(new THREE.BoxGeometry(1.6, 2.2, 0.9), new THREE.MeshStandardMaterial({ color: 0x334466 }));
	const body = new THREE.Mesh(new THREE.BoxGeometry(2.0, 2.0, 1.0), mat);
	const head = new THREE.Mesh(new THREE.BoxGeometry(1.1, 1.1, 1.1), skin);
	if (seated) {
		legs.geometry = new THREE.BoxGeometry(1.6, 0.9, 2.0);
		legs.position.set(0, 1.9, -0.6);
		body.position.set(0, 2.9 + 0.6, 0.2);
		head.position.set(0, 5.1, 0.2);
	} else {
		legs.position.set(0, 1.1, 0);
		body.position.set(0, 3.2, 0);
		head.position.set(0, 4.8, 0);
	}
	for (const m of [legs, body, head]) { m.castShadow = true; m.receiveShadow = true; g.add(m); }
	g.position.set(x, 0, z);
	g.rotation.y = facing;
	scene.add(g);
}

window.renderView = (data, view, W, H) => {
	renderer.setSize(W, H);
	const scene = new THREE.Scene();
	scene.background = new THREE.Color(0x8fc3f0);
	scene.fog = new THREE.Fog(0xbfdcf5, 260, 700);
	// The plot: 4 x 4 tiles of 32 studs, the middle front 2 x 2 owned.
	for (let col = 0; col < 4; col++) {
		for (let row = 0; row < 4; row++) {
			const x = -48 + col * 32, z = -48 + row * 32;
			const owned = (col === 1 || col === 2) && row <= 1;
			const forSale = !owned && ((col >= 0 && col <= 3 && row <= 2));
			const rgb = owned ? [91 / 255, 93 / 255, 105 / 255] : forSale ? [120 / 255, 180 / 255, 95 / 255] : [72 / 255, 112 / 255, 62 / 255];
			box(scene, 32, 0.2, 32, x, -0.1, z, rgb, owned ? "SmoothPlastic" : "Grass");
		}
	}
	// The lot round it, the sidewalk and the street in front.
	box(scene, 600, 0.2, 600, 0, -0.3, 0, [100 / 255, 160 / 255, 80 / 255], "Grass");
	box(scene, 260, 0.45, 12, 0, 0.0, -70, [0.78, 0.78, 0.76], "Concrete");
	box(scene, 260, 0.2, 40, 0, -0.1, -96, [0.25, 0.26, 0.28], "SmoothPlastic");
	box(scene, 260, 0.45, 12, 0, 0.0, -122, [0.78, 0.78, 0.76], "Concrete");
	// Neighbouring town boxes, like the island's, so views have a backdrop.
	box(scene, 40, 30, 30, -110, 15, -150, [0.85, 0.5, 0.55], "SmoothPlastic");
	box(scene, 50, 40, 30, 110, 20, -150, [0.6, 0.55, 0.85], "SmoothPlastic");
	box(scene, 30, 26, 60, -120, 13, -40, [0.9, 0.82, 0.55], "SmoothPlastic");
	box(scene, 30, 34, 60, 120, 17, -40, [0.55, 0.65, 0.9], "SmoothPlastic");

	const group = new THREE.Group();
	for (const part of data.parts) {
		if (part.unseen) continue;
		if (part.board) group.add(...boardMeshes(part));
		if ((part.transparency || 0) >= 0.99) continue;
		group.add(meshFor(part));
	}
	scene.add(group);

	// The film on each screen (the NEXT SHOW card, as the game draws it
	// between films) and each projector's two crossed beams onto it.
	const screens = data.items.filter((i) => i.id === "screen" || i.id === "screen_curtain");
	for (const s of screens) {
		const canvas = document.createElement("canvas");
		canvas.width = 800; canvas.height = 240;
		const g = canvas.getContext("2d");
		g.fillStyle = "#000"; g.fillRect(0, 0, 800, 240);
		g.fillStyle = "#f5c337"; g.font = "bold 26px Arial"; g.textAlign = "center";
		g.fillText("NEXT SHOW", 400, 70);
		g.fillStyle = "#fff"; g.font = "bold 54px Arial";
		g.fillText("Popcorn Planet 3", 400, 140);
		const tex = new THREE.CanvasTexture(canvas); tex.colorSpace = THREE.SRGBColorSpace;
		const pic = new THREE.Mesh(new THREE.PlaneGeometry(40, 12), new THREE.MeshBasicMaterial({ map: tex }));
		const a = (s.rotation || 0) * Math.PI / 2;
		// front (-Z at rotation 0) turned like BuildGrid.rotate
		const fx = [0, -1, 0, 1][s.rotation || 0], fz = [-1, 0, 1, 0][s.rotation || 0];
		pic.position.set(s.x + fx * 0.32, 8, s.z + fz * 0.32);
		pic.rotation.y = a + Math.PI; // plane faces +Z; turn it to face the screen's front
		scene.add(pic);
		s.front = { x: fx, z: fz };
	}
	if (data.beams !== false) {
		for (const p of data.items.filter((i) => i.id === "projector" || i.id === "projector_retro")) {
			const fx = [0, -1, 0, 1][p.rotation || 0], fz = [-1, 0, 1, 0][p.rotation || 0];
			let best = null, bestD = 1e9;
			for (const s of screens) {
				const ox = s.x - p.x, oz = s.z - p.z, d = Math.hypot(ox, oz);
				if (d > 0 && d <= 140 && (ox * fx + oz * fz) / d >= 0.5 && ox * s.front.x + oz * s.front.z < 0 && d < bestD) { best = s; bestD = d; }
			}
			if (!best) continue;
			const lens = new THREE.Vector3(p.x + fx * 1.7, 6.7, p.z + fz * 1.7);
			const to = new THREE.Vector3(best.x + best.front.x * 0.4, 8, best.z + best.front.z * 0.4);
			const along = to.clone().sub(lens).normalize();
			const across = new THREE.Vector3(-best.front.z, 0, best.front.x); // picture's width axis
			for (const [w0, w1, axis] of [[0.9, 40, across], [0.9, 12, new THREE.Vector3(0, 1, 0)]]) {
				const geo = new THREE.BufferGeometry();
				const v = [lens.clone().addScaledVector(axis, -w0 / 2), lens.clone().addScaledVector(axis, w0 / 2), to.clone().addScaledVector(axis, w1 / 2), to.clone().addScaledVector(axis, -w1 / 2)];
				geo.setAttribute("position", new THREE.Float32BufferAttribute(v.flatMap((q) => [q.x, q.y, q.z]), 3));
				geo.setAttribute("alpha", new THREE.Float32BufferAttribute([0.45, 0.45, 0.1, 0.1], 1));
				geo.setIndex([0, 1, 2, 0, 2, 3]);
				const mat = new THREE.ShaderMaterial({
					transparent: true, depthWrite: false, side: THREE.DoubleSide,
					vertexShader: "attribute float alpha; varying float vA; void main(){ vA = alpha; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }",
					fragmentShader: "varying float vA; void main(){ gl_FragColor = vec4(1.0, 0.96, 0.84, vA); }",
				});
				scene.add(new THREE.Mesh(geo, mat));
			}
		}
	}
	// Guests: seated in every seat, and in the first spots of each line.
	if (data.guests) {
		const tints = [[0.85, 0.3, 0.6], [0.3, 0.6, 0.9], [0.95, 0.75, 0.3], [0.4, 0.8, 0.5], [0.7, 0.45, 0.9]];
		let i = 0;
		for (const s of data.spots) {
			if (s.kind === "seat") figure(scene, s.x, s.z, (s.rotation || 0) * Math.PI / 2 + Math.PI, true, tints[i++ % tints.length]);
			if (s.kind === "line" && s.n <= data.guests) figure(scene, s.x, s.z, 0, false, tints[i++ % tints.length]);
		}
	}
	// The owner at the spawn, facing +Z.
	if (view !== "plan") figure(scene, data.spawn.x, data.spawn.z, Math.PI, false, [0.1, 0.1, 0.12]);

	scene.add(new THREE.HemisphereLight(0xeaf4ff, 0x4a4a3a, 1.35));
	const sun = new THREE.DirectionalLight(0xfff4e0, 2.4);
	sun.position.set(-70, 120, -60);
	sun.target.position.set(0, 0, -30);
	sun.castShadow = true;
	sun.shadow.camera.left = -110; sun.shadow.camera.right = 110;
	sun.shadow.camera.top = 110; sun.shadow.camera.bottom = -110;
	sun.shadow.camera.near = 1; sun.shadow.camera.far = 400;
	sun.shadow.mapSize.set(2048, 2048);
	sun.shadow.bias = -0.0005;
	scene.add(sun, sun.target);

	let camera;
	if (view === "plan") {
		// Top-down over the start land, a little margin round it.
		const half = 36;
		camera = new THREE.OrthographicCamera(-half * W / H, half * W / H, half, -half, 0.1, 500);
		camera.position.set(0, 200, -32);
		camera.up.set(0, 0, 1);
		camera.lookAt(0, 0, -32);
		// Cell grid and guest spots.
		const lines = [];
		for (let i = -32; i <= 32; i += 2) { lines.push(i, 0.3, -64, i, 0.3, 0); }
		for (let j = -64; j <= 0; j += 2) { lines.push(-32, 0.3, j, 32, 0.3, j); }
		const geo = new THREE.BufferGeometry();
		geo.setAttribute("position", new THREE.Float32BufferAttribute(lines, 3));
		scene.add(new THREE.LineSegments(geo, new THREE.LineBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.18 })));
		for (const s of data.spots) {
			const dot = new THREE.Mesh(new THREE.CylinderGeometry(s.kind === "seat" ? 0.7 : 0.9, 0.7, 0.2, 12), new THREE.MeshBasicMaterial({ color: s.kind === "seat" ? 0x22ff88 : (s.n <= 12 ? 0xffee00 : 0xff8800) }));
			dot.position.set(s.x, 20, s.z);
			scene.add(dot);
		}
		const sp = new THREE.Mesh(new THREE.CylinderGeometry(1.2, 1.2, 0.2, 16), new THREE.MeshBasicMaterial({ color: 0xff2222 }));
		sp.position.set(data.spawn.x, 20, data.spawn.z);
		scene.add(sp);
	} else {
		camera = new THREE.PerspectiveCamera(70, W / H, 0.5, 2000);
		const c = data.cameras[view];
		camera.position.set(c.pos[0], c.pos[1], c.pos[2]);
		camera.lookAt(c.at[0], c.at[1], c.at[2]);
		if (c.fov) { camera.fov = c.fov; camera.updateProjectionMatrix(); }
	}
	renderer.render(scene, camera);
	const url = renderer.domElement.toDataURL("image/jpeg", 0.9);
	scene.traverse((o) => { if (o.geometry) o.geometry.dispose(); });
	return url;
};
window.ready = true;
