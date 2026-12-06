# PR #31: Easier building slice 2 (the real item as the ghost, a Room tool, COPY)

| | |
| --- | --- |
| PR | [#31](https://github.com/aruizfin/cinetycoon/pull/31) |
| Code tested | `claude/project-thread-eqk21w` @ `99ae7ce` (main `cefe794` plus the PR's 4 commits), then with the fix from `b0ecc52`. Every script was checked byte for byte against the branch (length and checksum): 79 of 79 matched, apart from `StaffAnimationController`, which Studio held one comment behind main (`8779a30`, a doc path in a comment) and which no step touches |
| Decision | D-031 (DECIDED 2026-12-06 by Andres's card "Drag, undo, doors first"); slice 2 is its second half. Plan in [docs/10-EASIER-BUILDING.md](../10-EASIER-BUILDING.md), UI in [docs/05-UI.md](../05-UI.md) section 5.9 |
| Tested | 2026-12-06, about 06:45 to 07:36 UTC. Claude played solo in Studio (a 1278 x 607 window) on Andres's save ($28,746, his walled-in cinema with 3 seat rows and one Doorway, 19 placed items, plot turned 210 degrees), then on the `/showcase` cinema (159 items on all 16 tiles) for COPY, the 200-item cap and the performance step. The phone and 2-player steps are Andres's |
| Result | **Pass** after one fix. Steps 1 to 4 found that the tint was missing: the ghosts showed as the real item but never turned green, red or gold, because Roblox draws no Highlight on a part that is even slightly see-through. Fixed in `b0ecc52` (the previews stay solid under a stronger tint) and re-checked in Studio. Step 6 found that the hint above the tabs forgot the cap after a swap; fixed in the same commit, not re-checked in Studio (see the re-checks) |
| Score | **7/10**: you now see the real item, in its paint, before you pay, wall a whole room in one drag and copy a painted, turned item with one key, so building feels like Bloxburg's; held back because the previews are solid (Roblox can't tint see-through parts), so a green one can pass for built at a glance, and nobody has tried it on a phone or with 2 players yet |

How it was checked:

- I backed up Andres's save first (a JSON copy of his DataStore entry,
  kept in the project files as
  `easier-building/slice2/andres-save-before-pr31.json`).
- I listed every script in Studio and brought each one to the branch with
  patches that check the file before and after (length and checksum).
  Studio still held an older main, so that took main's newer files in too.
  I added the new modules (`Shared.BuildItems`, `Controllers.BuildPreview`),
  deleted the old `Server.Systems.BuildItems`, and checked all scripts
  against `99ae7ce`.
- I pressed Play and opened build mode, with a fixed camera from above for
  the drags, so each cell has a known spot on the screen. I dragged with
  Studio's mouse input (press, move, release) and typed the dev commands in
  the chat box.
- I read the ghost's tint and label, the drag's models, the cash and the
  layout from the client and the server. The ghost's label and the drag's
  label are drawn on top (`AlwaysOnTop`), which Studio's screen capture
  leaves out (as in PR #24), so I read their text from the client.
- Studio draws its game view at 15 fps while its window is in the
  background (the game itself steps at 60 Hz), so frames per second can't
  be read here. I measured the work instead: how long drawing the previews
  takes, and the time per drawn frame with and without a drag.

Afterwards I ran `/showcase off` (his own cinema back) and `/setcash
28746`, and stopped Play so the session saved. His DataStore entry then
held the same 19 items at the same cells and turns as the backup, the same
land and upgrades, still v5. Two things moved: `nextPlacedId` went from 144
to 156 (the ids used by the Room built and undone in step 4; ids are only a
counter) and the tickets and snacks sold went up from the guests served
during the test. The re-check session after the fix ended at $28,763: the
guests paid $17 in the second between `/setcash` and Stop. Then I put
main's code back: all 78 scripts matched `cefe794`, byte for byte.

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| Load: Play opens with the PR's code | Pass | The client loaded (HUD, build mode, guests at the counters) with the new shared `BuildItems` and `BuildPreview` |
| 1. The ghost is the real item | Pass after the fix | The ghosts showed as the item itself, in the paint last used on that kind, and the code switched them to green on free floor and red on a taken cell, with PLACE following. But on screen there was no tint at all (finding 1). After `b0ecc52`: a Row of 4 Seats on free floor showed green with a green outline and PLACE lit; against his room's wall it showed red and PLACE dimmed |
| 2. Swap | Pass | A Doorway aimed at one of his Walls snapped onto it, the gold tint on, "Swap in Doorway: $15", PLACE lit. After the fix the gold edge shows on screen |
| 3. A line and an area show every item | Pass after the fix | A wall line and a carpet area showed every item as itself, and the plant lines in step 6 landed where they showed. After the fix, a wall line drawn on his free floor showed each wall tinted green; it was cancelled with a right click and nothing was built |
| 4. Room | Pass | On his turned plot, a Room dragged as a rectangle walled all four sides, as the label said; UNDO took it all back |
| 5. COPY | Pass | On the showcase: a painted, turned item selected, then COPY (and the C key): the ghost came turned the same way, in the same paint. With the showcase's 96 seats (4 screens x 24), COPY on a seat said "Each screen seats 24. Add a screen for more seats." and placed nothing |
| 6. At 200 things | Pass after the fix | `/showcase`, then a plant line to exactly 200. Walls tab: Wall, Half Wall, Doorway, Window Wall and Glass Wall said SWAP; Room, Short Wall, Pillar, Wide Doorway, Curtain Door and Velvet Rope said FULL (only pieces of one size swap, by design). Doorway over the floor: red, "Your cinema holds at most 200 things. Aim at a wall to swap this in.", PLACE dimmed. On a Wall: gold, "Swap in Doorway: $15", PLACE lit. The click swapped it in, in the wall's purple plaster, and the count stayed 200; UNDO put the wall back, still 200. Then the hint above the tabs went back to "Point where it goes and click" though the cinema was still full (finding 2) |
| 7. Performance | Pass | Drawing the previews (each model moved to its new spot): 64 carpets 0.27 ms a frame, 30 walls 0.15 ms, 24 Rows of 4 Seats (216 parts) 0.52 ms (worst 1.4 ms), 40 plants 0.25 ms; building the models when a drag first grows costs 1.5 to 5.7 ms once. A live line of 63 plants (126 parts), switched between 22 and 63 plants every 150 ms for 5 s: 14.1 ms per drawn frame against 15.0 ms with no drag (both include Studio's own drawing), so no measurable cost. At most 2 Highlights on during a drag (one per tint in use) plus the ghost's 1; paint flashes stop at 24, under Roblox's 31 |
| 8. Phone emulator and 2 players | Not run | Andres's steps |

## Findings

1. **The tint never showed.** The ghost and every item a drag lays were the
   real item made 50% see-through, with a Highlight per tint for the green,
   red or gold. Roblox draws no Highlight on a part that is even slightly
   see-through: a probe showed a Highlight on a solid part and nothing on
   parts at 5% and 50%. So players saw the real item but no colour saying
   whether it fits; only the label and PLACE said so.

   **Follow-up:** fixed in `b0ecc52`. The previews stay solid under a
   stronger tint (fill 55% see-through, a solid outline), so the item's own
   look still shows under the colour. Re-checked in Studio on his cinema:
   a Row of 4 Seats green on free floor and red against a wall, a Doorway
   gold on a Wall, and a drawn wall line green. Nothing was built.
2. **At the cap, the hint forgot the cap after a swap.** Picking a SWAP card
   says "Your cinema holds at most 200 things. Aim at a wall to swap this
   in." above the tabs, but after the swap the line went back to "Point
   where it goes and click. R turns it." though nothing new could go in.

   **Follow-up:** fixed in `b0ecc52`: while placing, the hint says the cap
   whenever the cinema is full (and how a wall piece can still swap in).
   Not re-checked in Studio: Studio went to the UI thread's test; it is the
   same sentence the SWAP card already showed, now from the hint itself.

Notes, not bugs:

1. A right click over Roblox's chat window (top left on PC) doesn't cancel
   a drag: the chat takes the click, so build mode never sees it, and
   letting go builds the line. Anywhere else the right click cancels it.
   It is the same chat window that covers the Build button (PR #18).
   Hiding the chat while building is an option [Release].
2. Solid previews can read as built at a glance, mostly for red items (a
   red Row of Seats under a red tint looks like itself). The outline, the
   label and PLACE say which it is. A see-through look would need the tint
   painted into the parts instead of a Highlight [Post-release].
3. The undo window is 2 minutes by design: the plant line could not be
   taken back after that, as expected.
4. While a ghost is out, the catalog's cards hide; clicking where a card was
   clicks the world instead (nothing was built). Press CANCEL or a tab first.

## Re-checks

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Play with `b0ecc52`'s BuildPreview; pick a Row of 4 Seats and aim at free floor, then at a taken spot | Green tint and outline on free floor, red on the taken spot | Pass |
| R2 | Pick a Doorway and aim at a Wall | Gold tint, "Swap in Doorway: $15" | Pass |
| R3 | Draw a wall line on free floor, right click | Each wall tinted green; the right click cancels, nothing built | Pass |
| R4 | At 200 things, swap a Doorway into a Wall | The hint still says the cinema is full | Not run (Studio handed over; see finding 2) |
| R5 | Phone emulator: the ghost, a line, a Room, COPY | Same as with a mouse | Not run (Andres) |
| R6 | 2 players: each one builds, copies and undoes | Each only touches its own cinema | Not run (Andres) |

## Score

**7/10.** You now see the real item, in its paint, before you pay, wall a
whole room in one drag and copy a painted, turned item with one key, so
building feels like Bloxburg's; held back because the previews are solid
(Roblox can't tint see-through parts), so a green one can pass for built at
a glance, and nobody has tried it on a phone or with 2 players yet.

Expected before the test: 7/10. It held. Slice 2 makes the builder nicer to
use, but it builds the same things, and the score was always going to rest
on the phone check that is still to run.

What would raise it: the phone and 2-player checks, and floors (a basement
and 3 upper floors, Andres's pick), which give the builder something new to build:
about 8.
