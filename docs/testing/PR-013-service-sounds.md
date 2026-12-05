# PR #13: Every sale has a sound, and the Pellicano honks and claps

| | |
| --- | --- |
| PR | [#13](https://github.com/aruizfin/cinetycoon/pull/13) |
| Code tested | `feature/service-sounds` @ `249c8fb` (includes #12's beak, bucket and foot fixes); all 36 scripts byte-for-byte match |
| Tested | 2026-12-05, Claude solo in Studio; 2 players not run |
| Result | **Pass**, no red errors and no "Failed to load sound" in Output; 3 findings below |
| Score | **6/10**: every sale now sounds like money and the Pellicano honks and claps, but the rare sounds start about 0.3 s late (the clap lands after the slam) and nobody has listened to them yet |

Claude can't hear Studio's audio, so each sound was checked by what the engine
reports: the Sound is made in the right place, loads, plays (its
PlaybackLoudness goes above 0) and is cleaned up afterwards. Whether each one
*sounds* right needs Andres's ears.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Play, no errors | Pass | Output only shows "server started". The 5 IDs are public Creator Store audio with the names the PR gives: Cash Register 1, Suction Pop 6, Bike Horn Squeeze 2 and Wood Impacts 13 by ProSoundEffects, Glamour Fanfare 4 by APMOfficial |
| 2. Sell a ticket | Pass | A cash register plays on the ticket booth's counter (1.11 s), then the Sound is removed |
| 3. Serve popcorn | Pass | A cork pop plays on the snack counter (0.32 s) as the bucket flies |
| 4. `/legendary` | Pass | A toy-horn honk plays on the Pellicano (1.26 s) with the spotlight. From the counters it is 45 to 61 studs away, so it's quiet (finding 3). With the camera 417 studs away the effects were skipped, as designed (limit 150) |
| 5. Its ticket, then its popcorn | Pass | Ticket: cash register and fanfare (3.66 s) at the booth, +$75. Popcorn: pop and fanfare at the snack bar, and the wooden clap on the Pellicano **0.36 s later**, with "CIAK!" |
| 6. Sell about 20 tickets fast | Pass, needs a listen | One sound per sale (a burst of 12 sales made 12 cash registers; 8 serves made 8 pops). At the fastest rate (a sale every 0.45 s) at most 3 cash registers overlap |
| 7. Walk away, sales get quieter | Pass by settings | Sale sounds use Roblox's default fade: full volume within 10 studs, half at 20, a quarter at 40. The Pellicano's sounds fade out by 140 studs. Nothing plays beyond 150 studs from the camera. Solo, you can only sell at the counter, so hearing someone else's sales from afar needs 2 players |
| #12 fix: beak gap | Pass | At the front of the ticket line the beak tip stops 1.97 studs short of the booth (it poked about 3 studs in before). Fifth in line, the beak tip is 3.6 studs behind the guest ahead. The line gives it 4.6 extra studs in front and 2.6 behind |
| #12 fix: buckets | Pass | Flying and held buckets are white with two red bands (welded). They stand out on the red seats |
| Foot-dip fix: sit and stand | Mostly | Walking, waiting and seated, the feet never go below the floor. A 0.1-stud dip is left when it sits down and stands up (finding 2) |
| 8. 2 players (optional) | Not run | Needs a person in the extra windows |

## Findings

1. **The rare sounds start about 0.3 s late, so the clap lands after the
   slam.** Roblox drops a sound's audio once the last Sound with that ID is
   destroyed. Each sale makes a new Sound and destroys it after it plays, so a
   sound that hasn't played in the last moment has to load again: 0.23 to
   0.30 s every time for the honk, the clap and the fanfare, and for the first
   sale after a pause. The "CIAK!" slam shows at 0.36 s, but its clap is heard
   at about 0.66 s. Tested fix: keep one preloaded Sound per ID alive (for
   example in SoundService, with `ContentProvider:PreloadAsync` at start).
   With one alive, a new Sound or a clone with that ID was ready in 0.000 s.
   **Follow-up:** fixed in `7384152`: the new client module `SoundBank` keeps
   one Sound per ID alive in SoundService, preloads them at start and plays
   clones; both controllers play through it. Re-check: the clap starts with
   the slam.
2. **The feet dip 0.1 studs into the floor when the Pellicano stands up.**
   The fix works while walking, while seated and during the blend itself. The
   rest comes from the seat: seated, its root is at 3.30 (cushion top 1.70 +
   SitHeight 1.6), but standing it is at 3.40, and `liftFeet` assumes the
   standing height. After the server unanchors it, the root stays at 3.30 for
   0.25 s with both soles 0.10 below the floor, then rises. Sitting down, the
   dip is 0.09 for 5 frames. Fix: add the root's shortfall (standing height
   minus its real height above the floor) to the lift, or raise it to
   standing height before unanchoring.
   **Follow-up:** fixed in `6e4ab10` (PR #9's branch): the creature remembers
   its root height while walking and `liftFeet` adds how far below that the
   root is, also after the blend ends. Re-check: no dip on standing up or
   sitting down.
3. **The arrival honk is quiet where the player stands.** The Pellicano
   appears at the guest entrance, 45 to 61 studs from the counters. With the
   honk's fade (full within 10 studs, silent at 140), that's about a fifth of
   full volume. A larger `RollOffMinDistance` for the honk (about 40) would
   make the arrival heard across the plot.
   **Follow-up:** fixed in `7384152`: the honk is at full volume within 40
   studs.
4. The fanfare is by far the loudest: peak PlaybackLoudness 334, against 90
   for the cash register at the same Volume 0.5, and it lasts 3.7 s. Fine for
   a rare moment, but worth a listen.
   **Follow-up:** `7384152` plays it at Volume 0.25, about twice as loud as
   the cash register at its peak. Andres to judge by ear.
5. Small: in a folded line, the Pellicano's wings brush the guests in the lane
   beside it (0.07 to 0.5 studs). It also keeps facing the way it last walked,
   so at the snack bar it stood sideways (nothing overlapped).
   **Follow-up:** facing fixed in `e861526` (PR #12's branch): every guest
   turns to face the guest ahead once they reach their line spot. The wing
   brush is left as it is: it is cosmetic (guests pass through each other),
   and the stand-in's wings are wider than the Blender model's will be.
6. The real lengths are a bit shorter than the PR says: cash register 1.11 s
   (1.5), pop 0.32 s (0.5), fanfare 3.66 s (4), honk 1.26 s (1.5), clap 0.54 s
   (0.9). It doesn't matter in play.
   **Follow-up:** the comments next to the IDs now give these lengths
   (`7384152`).

## Re-check after the fixes

Tested 2026-12-05 by Claude in Studio on `95deaee`, loaded as part of PR #14's
head `319a685` (all 38 scripts byte-for-byte match). Steps 8 to 12 of the PR:

| Step | Result | Evidence |
| --- | --- | --- |
| 8. The clap lands with the slam; quieter fanfare | Pass | The clap started 0.37 s after the Pellicano's popcorn sale (the slam is at 0.36 s), already loaded. The fanfare starts with the gold coins at Volume 0.25 (was 0.5) |
| 9. Honk heard from the counters | Pass | Full volume out to 40 studs now. Heard from the counter at 45.6 studs: about 88% of full volume (was about 20%) |
| 10. First cash register after a pause | Pass | SoundBank keeps all 5 sounds loaded in SoundService from the start. All 24 sounds in the run, including the first sale of the session, were loaded when they started |
| 11. No foot dip when it sits and stands | Pass | 0 frames with a foot below the floor while sitting down, seated, standing up or walking (was 0.09 to 0.10 studs for up to 18 frames) |
| 12. Guests face the guest ahead | Pass | All 13 guests standing in the two lines faced the guest ahead (0 to 6 degrees off, one still turning at 11), including where the snack line folds; the front guests face their counters. The Pellicano wasn't in the snack line during this check; it uses the same facing code |

Still open: finding 5 (the stand-in's wings brush the next lane of a folded
line) is left as cosmetic until the Blender model, and nobody has listened to
the sounds yet.

## Score: 6/10

Sound is a big part of how a game feels. A cash register on every ticket and
a pop on every popcorn make the "Busy hands" loop feel like earning money, and
the Pellicano finally honks and claps (pillar "Creature chaos"). As it is now,
though, the clap comes after the slam, which blunts the main gag, the honk is
quiet from the counters, and nobody has listened to the sounds yet. Preloading
the sounds, a louder arrival and a five-minute listen by Andres should make it
a 7, and the whole Pellicano moment about 7 or 8.

After the re-check, the first two are done: every sound now starts on time and
the arrival is heard across the plot. It stays 6 until someone has listened;
once Andres keeps or swaps each sound, it's a 7.
