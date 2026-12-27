// catalog-render/models: hands a page the Blender meshes, the pictures and the
// sign font of the booths and the Grand Entrance (D-102), for the parts that
// name them (models.luau). Used by render.mjs here and in layout-render.
//
// They come from the folder MODELS_DIR names: the pictures
// tools/booth-models/build.py writes (Cinema_v02_*.png), the meshes.json that
// tools/booth-models/meshes.py writes from its FBX, and
// LuckiestGuy-Regular.ttf, the font of their signs. The films' own lettering
// (their posters) is drawn too when its font lies there under Roblox's name
// for it, such as Bangers.ttf.

import { existsSync } from "node:fs";
import { join } from "node:path";

// The three plain items share two pictures; a style has its own.
const PICTURES = { ticket_booth: "A", marquee_front: "A", snack_bar: "B" };

// Loads what `parts` need into the page (its window.loadModels).
export async function loadModels(page, parts) {
	if (!parts.some((part) => part.mesh || part.board)) return;
	const folder = process.env.MODELS_DIR;
	if (!folder) {
		console.error("set MODELS_DIR to the folder with meshes.json and the booths' pictures");
		process.exit(1);
	}
	await page.route("http://render.local/models/**", (route) => {
		const name = new URL(route.request().url()).pathname.slice("/models/".length);
		const id = name.match(/^(\w+)\.png$/)?.[1];
		const file = join(folder, id ? `Cinema_v02_${PICTURES[id] ?? id}.png` : name);
		return existsSync(file) ? route.fulfill({ path: file }) : route.fulfill({ status: 404, body: "" });
	});
	const wearing = [...new Set(parts.map((part) => part.picture).filter(Boolean))];
	const lettering = new Set(parts.flatMap((part) => part.board ?? []).map((entry) => entry.font));
	lettering.delete(undefined);
	lettering.delete("LuckiestGuy"); // the signs' own
	await page.evaluate(([ids, fonts]) => window.loadModels(ids, fonts), [wearing, [...lettering]]);
}
