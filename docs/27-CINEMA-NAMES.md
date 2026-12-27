# Name your cinema

**PROPOSED (D-058), [MVP].** The last missing piece of the Game Vision's
onboarding row ("Onboarding: name your cinema, first sale within 30 s"),
which D-029 left "for the next save change". Andres (2026-12-23): "continue
working on everything, implement everything". One PR, one Studio test log on
a test store. Save format v15.

**Amended by D-100 (2026-12-27):** the goal pays $25 instead of $50 (the
first goals pay less, so that the first minutes don't rush), and it is goal
1 of 57 now. The text below has the numbers of its day.

Early mock-up of the look: `/mnt/project-files/cinema-names/mockup-cinema-names.jpg`
(drawn in a browser with the game's colours and fonts, not a Studio capture).

## 1. Why

- **The cinema should feel like yours.** Players in building tycoons show off
  what they built. A name on the sign is the cheapest piece of that: the
  cinema stops being "<your name>'s Cinema" and becomes "Popcorn Palace", which
  everyone in the server reads.
- **It was the one [MVP] onboarding item not built.** D-029 shipped the
  5-step guide and moved naming to "the next save change", because the name
  has to be saved.
- **Roblox asks for it to be filtered.** Text a player types and others see
  must go through Roblox's text filter on the server
  ([docs/17](17-LAUNCH-AND-MOBILE.md) section 6), and a sign is the kind of
  text Roblox watches (section 4).

## 2. What the player sees

D-029 did not say when to ask. The simplest option that keeps D-029's "it
never blocks" and the first sale within 30 s: no popup at first join.

| Part | What the player sees | Tag |
| --- | --- | --- |
| 1. The first NEXT GOAL | Right after the guide, the chip (D-054) says "NEXT GOAL 1/25 · Name your cinema · +$50" with the bar "Tap to pick a name". A tap opens the card. The server pays the $50 when a name is saved. Saves from before this change get it once as their current goal ("1/25"); after it the chip goes back to where they were | [MVP] |
| 2. The naming card | A panel called NAME YOUR CINEMA. The box you type in looks like your sign (a lit letter board in a red frame with marquee bulbs) and starts with your cinema's own name, or empty ("Your cinema's name") until it has one: never the default, which a long display name pushes past 24 characters; an X at its right end clears it. Under it: "Everyone sees this name on your sign." and the count (14/24), or what is wrong, in red, as you type. "Save name" (also Enter) is green when there is a name to send, says "Checking..." while the server checks, then the card closes | [MVP] |
| 3. The sign | Both faces of the marquee sign at your lot's corner show the name at once. Before you name it, it says "<your display name>'s Cinema", as today | [MVP] |
| 4. A toast | You: "Welcome to Popcorn Palace!" when it saves | [MVP] |
| 5. Star guests | Everyone else in the server, when your Legendary or Mythic guest arrives: "LEGENDARY! Ciak Ciak Pellicano is arriving at Popcorn Palace!" (was "...at <display name>'s cinema!") | [MVP] |
| 6. Settings | A "Cinema name" row under Sounds, Music, Effects and Other cinemas: the name and a "Rename" button that opens the same card | [MVP] |

Other ways it could ask (Andres can still pick one; each is a small change):

| Option | Good | Bad |
| --- | --- | --- |
| **A. First NEXT GOAL after the guide (built)** | Never blocks; the guide's first sale stays within 30 s; old saves get it too; +$50 makes it worth a tap | A player who ignores the chip keeps the default name (Settings still has it) |
| B. A popup at first join | Every new player sees it | Blocks the first minute, the opposite of D-029; many players type nothing or junk to get past it |
| C. A NAME button on the sign itself | Fun, in the world | Needs walking to the corner; easy to miss; a second way into the same card |

## 3. The rules

The server is the only judge (`Systems/CinemaNames`); the card runs the same
pure rules (`Logic/CinemaName`) as you type, so most problems show without a
trip to the server.

| Rule | Value | What the card says |
| --- | --- | --- |
| Length | 3 to 24 characters (an ñ is one), counted after cleaning | "Too short: 3 letters at least." / the box stops at 24 |
| Characters | A to Z, a to z, accented Latin letters (À to ž, not × ÷), digits, spaces and ' & - ! ? . , : ¡ ¿ | "Use letters, numbers, spaces and ' & - ! ? . , :" |
| A letter | At least one | "Put a letter in it." |
| Digits | 4 at most: no phone numbers or codes on a sign | "4 numbers at most." |
| Cleaning | Spaces at the ends go; a run of spaces becomes one; curly quotes become '; long dashes become -; invisible characters go | (silent) |
| Size | A request over 256 bytes is refused before anything else | "Too long: 24 letters at most." |
| Roblox's filter | The name must come back from the filter unchanged; any # means no | "Roblox's filter blocked that name. Try another!" |
| Filter down | The filter failed or returned nothing: nothing is saved | "Couldn't check that name. Try again!" |
| One a minute | 60 s between renames (per session) | "You can rename it again in 42 s." |
| Not so fast | One request every 2 s, one check at a time | "One moment..." |
| The same name | Already its name: nothing to do, nothing filtered | "That's its name now. Type a new one!" |

- No # (the filter's own mark), no < > (rich text), no emoji (the sign's
  font, Fredoka One, draws none), no other alphabets for now (Cyrillic, CJK):
  they cut the ways to sneak words past the filter and keep every sign
  readable. More alphabets are [Release] if players ask.
- **Saved as typed, filtered again on every join**: the filter's rules
  change, and Roblox asks for stored text to be filtered each time it is
  shown again. Until the check passes (4 tries, 2, 4 and 8 s apart), the
  sign shows the default name. If the filter now blocks the name, the sign
  keeps the default and the save keeps the name, so the owner can pick
  another in Settings.
- **Never logged.** A filter failure writes a warning without the text: a
  name a player typed is personal data.

## 4. Moderation risk

A sign everyone reads is "experience text" to Roblox, and Roblox acts on
games whose signs turn into chat:

- Roblox's [text filtering](https://create.roblox.com/docs/ui/text-filtering)
  page: filter on the server, with `TextService:FilterStringAsync` and, for
  text every player sees, `GetNonChatStringForBroadcastAsync`; filter stored
  text again when it is shown; if filtering fails, show nothing. Studio does
  not filter (text comes back as typed), so the real filter only runs in a
  published game.
- Roblox's [temporary text limits](https://create.roblox.com/docs/ui/temporary-limits):
  a game caught letting players chat through other text (signs, pets'
  names) can be limited to one text change a minute until it is fixed.
- On the DevForum, a developer's game was
  [taken down over a sign](https://devforum.roblox.com/t/4576286) that held
  80 filtered characters; another found the broadcast filter
  [returning an empty string](https://devforum.roblox.com/t/3275605) at times.

What this build does about it:

| Risk | What we do |
| --- | --- |
| Signs used to chat | 24 characters, a small alphabet, 4 digits at most, one rename a minute |
| Half-hidden names ("Popcorn ####") | Any change by the filter means no: no sign ever shows # |
| The filter's empty answer | Treated as "couldn't check": nothing is saved |
| Rules that change | Filtered again on every join before it is shown |
| Spam requests | One every 2 s, one at a time, types checked, over 256 bytes refused first |

## 5. Save, remotes and attributes

- **Save v15**: `cinemaName` (a string, or nothing: the default). The
  migration from v14 changes nothing; the version goes up so a server still
  on v14 code refuses a save it would otherwise strip of the "name" goal
  and pay it again.
- PR 58 (D-056) holds save v14. This branch carries a no-op v13 -> v14
  step as a stand-in; when PR 58 merges first, its v13 -> v14 step replaces
  the stand-in and this stays v15.

| Name | Way | What |
| --- | --- | --- |
| `RequestCinemaName` | client -> server | `(requestId: number, name: string)`: rename. Checked as in section 3 |
| `CinemaNameResult` | server -> one client | `(requestId, ok, problem?, seconds?)`: the answer to that request; `problem` is one of the card's messages (Logic/CinemaName), `seconds` for "wait" |
| `Announce` | server -> one client | "Welcome to <name>!" (success) once saved |
| Player attribute `CinemaName` | server -> client | The name on the sign now (the default until a saved name passes the filter) |
| Player attribute `CinemaNamed` | server -> client | Whether the cinema has a name of its own saved |

## 6. Code map

| Where | What |
| --- | --- |
| `src/shared/Logic/CinemaName.luau` | The rules: clean, judge the filter's answer, the cooldown, the default name, the card's messages. Pure, unit tested (`tests/CinemaName.spec.luau`, 21 tests) |
| `src/server/Systems/CinemaNames.luau` | Requests, Roblox's text filter, the save, the sign, the join-time re-check, `/namefilter` |
| `src/server/Systems/Plots.luau` | `Plots.cinemaName(player)` (own name or default) and `Plots.setCinemaName` (writes both faces of the sign) |
| `src/server/Systems/BoxOffice.luau` | Star guest toasts for other players name the cinema |
| `src/server/Systems/Goals.luau`, `src/shared/Logic/GoalChain.luau` | The goal "Name your cinema" (+$50), first in the chain: 25 goals, $8,975 |
| `src/server/Systems/DevCommands.luau` | `/namefilter`: the filter hides every name you ask for (Studio doesn't filter), again to turn it off |
| `src/shared/Logic/ProfileSchema.luau` | Save v15: `cinemaName` |
| `src/client/Ui/NameCard.luau` | The card |
| `src/client/Ui/SettingsPanel.luau` | The CINEMA NAME row |
| `src/client/Controllers/GoalController.luau` | A tap on the name goal opens the card |

## 7. Known limits and next steps

- The economy sim names the cinema at once: +$50 at 0:01, about 1% more
  earned by 2 hours ($170.1k against $168.3k; following the chip $152.6k
  against $150.9k). Every other goal comes a few seconds earlier.
- Renaming is free and once a minute. A price (to make names stick) would
  push players to keep a junk first name, so no.
- [Release] ideas: sign styles (colours, a neon font) as decor; the name on
  a lobby screen or over the entrance; a "visit Popcorn Palace" list of the
  server's cinemas; more alphabets.

## 8. Test plan (Studio, on a test store)

Copy the files listed in the PR into Studio; point `PlayerData.STORE_NAME`
at a fresh test store (`PlayerData_names1`; never committed) and put
`PlayerData_v1` back after. Andres's own save is never used.

Run on 2026-12-23 (steps 1 to 10 pass, after one fix: the card opened on a
cut-off default name): [the test log](testing/PR-059-cinema-names.md), 5/10.

1. New save: the guide runs and the chip hides. After the guide's last
   card, the chip pops in: "NEXT GOAL 1/25", "Name your cinema", "+$50",
   "Tap to pick a name". The sign says "<display name>'s Cinema" on both
   faces.
2. Tap the chip: the card opens with an empty box ("Your cinema's name"),
   the hint, 0/24 and a grey "Save name"; with a name of its own, that name.
   Read every label's TextBounds at PC size (no 8 px text, PR 55's lesson)
   and look at a screenshot.
3. As you type: "ab" says too short and greys "Save name"; "12345" asks for
   a letter; "Cine 12345" says 4 numbers at most; "#1 Cinema" lists the
   characters; the box stops at 24; X clears it.
4. Save "Popcorn Palace": "Checking...", the card closes, "Welcome to Popcorn
   Palace!", both faces of the sign change, the chip cheers +$50 and moves
   to goal 2.
5. SETTINGS: the "Cinema name" row shows "Popcorn Palace". "Rename"
   opens the card; "Popcorn Palace" again says it's its name now; a new
   name within a minute says how many seconds are left.
6. `/namefilter`, wait the minute, try a name: "Roblox's filter blocked
   that name. Try another!" and the sign keeps its name. `/namefilter`
   again turns it off.
7. Stop, Play again on the same store: the sign shows the default, then
   "Popcorn Palace" within a second or two; the chip carries on at goal 2,
   nothing paid twice.
8. An old save (a copy of a v13 save on a test store): it loads as v15,
   the chip shows "NEXT GOAL 1/25" once, and after naming goes back to its
   own goal.
9. Phone size (resize the panel to 531 x 279 on the client): the sign, the
   line and the button readable.
10. `/resetdata` on the test store: the name is gone, the sign shows the
    default, the chip is back at goal 1.
11. Andres: a real phone's keyboard, and 2 players (the other player's star
    toast names your cinema; the sign reads from the plaza).

**Expected score: 5/10.** A name on the sign makes the cinema yours and
shows to everyone in the server, but it is a 10-second moment once; it
helps keep a player, it won't bring one.

DECISION: D-058 [MVP] Name your cinema: the first NEXT GOAL after the guide
("Name your cinema", +$50) opens a naming card, and SETTINGS > CINEMA NAME
renames it; 3 to 24 characters (letters, digits, spaces, a little
punctuation, 4 digits at most), Roblox's text filter on the server, refused
if the filter changes it, one rename a minute, filtered again on every
join; the name shows on the sign and in star guest toasts. Save v15.
