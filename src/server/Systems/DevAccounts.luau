--!strict
-- DevAccounts: the team's own Roblox accounts. In live servers only these
-- may use the dev commands (DevCommands), and the new-player funnel never
-- counts them (Funnel, D-069): a teammate testing on the live game must not
-- show up as a new player who did everything in a minute. In Studio anyone
-- may use the dev commands, and no funnel event is sent from there.
--
-- A plain module, not a system: nothing to start.

local DevAccounts = {}

-- TODO(team): add each teammate's Roblox UserId (profile URL number).
local USER_IDS: { [number]: true } = {
	-- [123456789] = true,
}

function DevAccounts.isDev(player: Player): boolean
	return USER_IDS[player.UserId] == true
end

return DevAccounts
