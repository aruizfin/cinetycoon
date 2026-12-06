--!strict
-- Render-only poses for the concept creatures' gags, which have no code in
-- Logic/CreaturePose yet. Each entry starts from a looping pose ("Walk" at
-- speed 0 is the idle pose, or "Sit") and moves some joints. When a concept
-- becomes a game creature, its gag becomes a real action in CreaturePose
-- (like "Snap" for the Pellicano) with these numbers as the peak.
--
-- Angles are radians around each joint's pivot (see CreaturePose):
--   pitch: + lifts the front up, + swings a limb forward
--   yaw:   + turns to the left
--   roll:  + swings a RIGHT limb outward, - swings a LEFT one outward
-- x, y, z move the joint in studs (-z is forward).

type JointPose = { pitch: number, yaw: number, roll: number, x: number, y: number, z: number }
type Pose = { [string]: JointPose }
type Entry = {
	name: string,
	state: "Walk" | "Sit",
	time: number,
	seated: boolean,
	edit: (Pose) -> (),
}

local poses: { [string]: { Entry } } = {}

poses.OcchioOcchioTarsio = {
	{
		name = 'Served: "OCCHIO!" (the 3D eyes pop out)',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Mouth.z = -0.9 -- the glasses (Mouth bone) jump toward you
			p.Head.pitch += 0.12
			p.RightArm.roll += 0.9
			p.LeftArm.roll -= 0.9
			p.RightArm.pitch += 0.5
			p.LeftArm.pitch += 0.5
		end,
	},
	{
		name = "Seated: ducks what flies out of the screen",
		state = "Sit",
		time = 3,
		seated = true,
		edit = function(p)
			p.Spine.roll -= 0.25
			p.Head.roll -= 0.3
			p.Head.yaw += 0.35
			p.RightArm.pitch += 2.1
			p.LeftArm.pitch += 1.8
			p.LeftArm.roll += 0.3
			p.Mouth.z = -0.35
		end,
	},
}

poses.TadaTadaFalena = {
	{
		name = "Arrival: a stage bow",
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Spine.pitch -= 0.45
			p.Head.pitch -= 0.25
			p.RightArm.roll += 0.45
			p.LeftArm.roll -= 0.45
		end,
	},
	{
		name = 'Served: "TADÀ!" (the curtains open)',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.RightArm.roll += 1.95
			p.LeftArm.roll -= 1.95
			p.Head.pitch += 0.15
			p.Spine.pitch += 0.06
		end,
	},
}

poses.MuahMuahStellina = {
	{
		name = "Arrival: the red carpet pose",
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Hips.roll += 0.1
			p.Spine.roll -= 0.12
			p.Head.roll -= 0.18
			p.RightArm.roll += 0.55
			p.LeftArm.roll += 0.85 -- hand on the hip
		end,
	},
	{
		name = 'Served: "MUAH!" (an air kiss)',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.RightArm.roll -= 1.05
			p.RightArm.pitch += 0.75
			p.Head.pitch += 0.1
			p.Head.roll += 0.12
			p.LeftArm.roll -= 0.35
		end,
	},
}

poses.RonfRonfBradipo = {
	{
		name = 'Served: a huge yawn ("RONF")',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Mouth.pitch = -0.55 -- the jaw drops
			p.Head.pitch += 0.35
			p.RightArm.roll += 1.6
			p.LeftArm.roll -= 1.6
			p.Spine.pitch += 0.1
		end,
	},
	{
		name = "Seated: asleep before the film starts",
		state = "Sit",
		time = 3,
		seated = true,
		edit = function(p)
			p.Head.roll += 0.45
			p.Head.pitch -= 0.25
			p.Spine.roll += 0.12
			p.RightArm.roll -= 0.2
			p.LeftArm.roll += 0.2
		end,
	},
}

poses.ClicClicLucciola = {
	{
		name = 'Served: "CLIC!" (a flash photo)',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.RightArm.pitch += 1.45
			p.LeftArm.pitch += 1.45
			p.RightArm.roll -= 0.35
			p.LeftArm.roll += 0.35
			p.Tail.pitch -= 0.25 -- the flash leans forward over its head
			p.Head.pitch -= 0.08
		end,
	},
	{
		name = "Arrival of a Legendary: every Lucciola snaps it",
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Spine.yaw += 0.5
			p.Head.yaw += 0.3
			p.RightArm.pitch += 1.5
			p.LeftArm.pitch += 1.5
			p.RightArm.roll -= 0.35
			p.LeftArm.roll += 0.35
			p.Tail.pitch -= 0.2
			p.Tail.yaw += 0.3
		end,
	},
}

poses.BeBePecorcorn = {
	{
		name = 'Served: "BÈÈ!" (shakes out some popcorn)',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Hips.roll += 0.18
			p.Spine.roll -= 0.25
			p.Head.pitch += 0.3
			p.Mouth.pitch = -0.4
			p.RightArm.roll += 0.7
			p.LeftArm.roll -= 0.7
		end,
	},
	{
		name = "Seated: snacks on its own wool",
		state = "Sit",
		time = 3,
		seated = true,
		edit = function(p)
			p.Head.yaw -= 0.7
			p.Head.pitch -= 0.35
			p.Neck.yaw -= 0.3
			p.LeftArm.pitch += 1.7
			p.LeftArm.roll += 0.5
		end,
	},
}

poses.HopHopScoiattolo = {
	{
		name = "Arrival: glides in (its wingsuit open)",
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Hips.y += 1.2
			p.Spine.pitch -= 0.25
			p.RightArm.roll += 1.35
			p.LeftArm.roll -= 1.35
			p.RightLeg.roll += 0.5
			p.LeftLeg.roll -= 0.5
			p.Tail.pitch += 0.4
		end,
	},
	{
		name = 'Served: "HOP!" (a backflip)',
		state = "Walk",
		time = 1.2,
		seated = false,
		edit = function(p)
			p.Hips.y += 2.2
			p.Hips.pitch += 2.4 -- halfway round
			p.RightLeg.pitch += 1.2
			p.LeftLeg.pitch += 1.2
			p.RightArm.roll += 0.9
			p.LeftArm.roll -= 0.9
		end,
	},
}

return poses
