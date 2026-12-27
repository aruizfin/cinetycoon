# 17. Launch and phones: how players find the game, and how it runs on their phones

**Status: research and recommendations, PROPOSED (2026-12-06).** Nothing here
is decided until Andres says yes: section 13 lists the questions and section 14
the decisions to log. Researched by Claude from Roblox's own documentation,
announcements and shareholder letter (read on 2026-12-05 and 2026-12-06), plus
a few outside sources, which are marked as such. Documents only: no game code
changed. Plans get no test log and no score on the scoreboard (D-026); the
scores in section 11 are expected scores, on the scoreboard's scale (1 to 3
barely noticed, 4 to 6 needed or nice, 7 to 8 a reason to stay or come back,
9 to 10 a hook people share).

## 1. Summary: the five things that matter most

1. **Until it passes Roblox's Kids and Select evaluation, a new game is shown
   only to age-checked players aged 16 and over** (since June 2026). Tycoon
   players skew young, so this gate decides whether most of our audience can
   see the game at all. Passing costs some paperwork from the group owner, a
   refundable 1,000 Robux fee (or two months of Roblox Plus), and 100 plays
   from "highly engaged" players who are 16 or older. [MVP] (section 3)
2. **Home recommendations judge the first three minutes and the next four
   weeks, per player.** Leaving within 60 seconds, or within 61 to 180 seconds,
   counts against a game; days played and minutes played (up to 60 a day) in
   days 1, 2 to 7 and 8 to 28 count for it. Our 30-second first sale (D-029) is
   the right target. What we lack is a reason to come back on day 2. (section 2)
3. **The launch package belongs in the MVP.** A game without its own thumbnail
   is never recommended on Home, 2 to 5 thumbnails get matched to each player
   (+8.5% plays on average), and gameplay videos now play by themselves on Home
   (up to +39% playtime from Home for games with one). This changes the Game
   Vision's "short-form video [Release]" row (section 12). (section 4)
4. **Nobody has played the game on a phone yet.** About 65% of a typical
   game's players are on Android, and most of those phones have 2 to 4 GB of
   memory. The test logs of 14 merged PRs list a phone check as not run. A
   real-phone test is the most valuable hour of testing left before launch.
   [MVP] (section 7)
5. **Two things would spoil a public test today:** the place lets 60 players
   into a server that has 6 cinemas (the 7th player gets no cinema, only a
   warning in the server log), and our working name, "Cinema Tycoon", is
   already the name of another Roblox game. [MVP] (sections 4 and 6)

## 2. How Roblox picks games (December 2026)

"Most users come from Home"
([Roblox, Recommended strategies](https://create.roblox.com/docs/get-started/strategies)).
Where players find games, and what each place means for us:

| Where | How a game gets there | For us |
| --- | --- | --- |
| Recommended For You, on Home | An algorithm picks candidates from engagement, retention and spending (from any source), then ranks them only on how players who came from Home behave. A custom thumbnail is required. Videos play by themselves on the tile (since 2026-07-29). Sponsored tiles are mixed into the row | Our main channel: sections 2.1 and 4 |
| Continue | Games a player already played | Retention brings players back here |
| Search | Natural-language search ("food games"); title and description; search ads | Use the words players type: cinema, movie, theater, tycoon, popcorn |
| Sponsored | Ads Manager, on Home and in Search | Section 9 |
| Standout Games (was Today's Picks) | Picked by Roblox's curators from nominations; "novel" games; mostly shown as video | Nominate after launch with a trailer (section 8) |
| Charts (Top Trending, Up-and-Coming, Trending Events) | Recent growth and player counts | Follows traction; can't be aimed at |
| Moments (a clip feed: one tap on a clip joins the game) | Clips players record; the tab is live across most of the US for age-checked players 16+ (Q3 2026) | Make the Legendary moment worth clipping |
| Notifications, events, invites | Our own opt-ins, event pages and invite prompts | Section 8 |

Sources: [Discovery](https://create.roblox.com/docs/en-us/discovery.md),
[How we are improving Home this year](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571)
(March to July 2026),
[Moments and the new app home](https://about.roblox.com/newsroom/2026/07/moments-new-homepage-unlocks-gaming-for-all),
[Q3 2026 shareholder letter](https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf).

### 2.1 The signals that rank a game on Home

Every signal comes from players who found the game on Home, and is an
**average per player**, not a total
([Discovery](https://create.roblox.com/docs/en-us/discovery.md),
[Discovery FAQ](https://create.roblox.com/docs/en-us/discovery-faq),
[March 2026 additions](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571)):

| Signal | Weight | Our lever |
| --- | --- | --- |
| Play-through rate: how often players who see the tile start playing | Most important | Thumbnail, icon, title, video (section 4) |
| First-play bounce: leaving within 60 s, and within 61 to 180 s | Most important (counts against) | The guide (D-029): first sale within 30 s; something to buy every 1 to 3 minutes ([ECONOMY.md](ECONOMY.md) section 3) |
| Play days per player in day 1, days 2 to 7 and days 8 to 28 | Most important | A reason to come back tomorrow: offline earnings (D-023), notifications, weekly updates |
| Playtime per player in the same windows, counted up to 60 minutes a day | Most important | Sessions of 15 to 60 minutes; anything past 60 minutes a day counts for nothing here |
| Deep play-through rate (new in March 2026): from the first click to real play | Important | The guide's five steps |
| Qualified play sessions per player over 7 days (new in March 2026) | Important | Several real sessions a week |
| Intentional co-play days: playing with friends (joining them, invites, private servers) | Important | 6 cinemas per server, invites, private servers |
| Spend days and Robux per player | Important | Gamepasses; a repeatable purchase later (section 13) |

The rules around them:

- **Small games are not at a disadvantage**: averages per player, not totals.
  A game strong only in retention, or only in spending, still gets shown;
  strong in both, it gets shown more widely.
- **A weak start does not stick.** "There is no penalty for games that did not
  perform well at first": the signals use a moving window, and Roblox keeps
  testing a game on small groups of new players every day. Early signals start
  in the first session. So a rough first public build won't doom the game, but
  every Home impression spent on a game that bounces players is wasted: fix
  the first three minutes before chasing players.
- **Players from ads don't count** in these signals, and ads never push a game
  down. After a campaign, Home impressions can fall because those players
  count as already reached (FAQ).
- **Roblox shows less of** titles that lead with giveaways or Robux,
  thumbnails or titles that don't match the game, and games whose title or
  look copies an existing game. A banner in the Creator Dashboard says when
  this happens, and support can review it.
- **New games break through**: at the end of Q3 2026 about 40% of the weekly
  top 100 games on Home (by impressions) were less than three months old
  ([Q3 2026 letter](https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf)).
- **Since June 2026 the window is 28 days, not 7**, so games that keep players
  for weeks beat games with an exciting thumbnail and nothing after it
  ([Roblox newsroom, 2026-06-15](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)).

**What this means for us, honestly.** Our first three minutes look strong on
paper (first purchase at 0:42, 11 purchases by 14:23, a guide that ends on a
real sale) but no stranger has played them yet. Our day-2 reason to return is
weak: offline earnings are [Release] (D-023), and there are no notifications,
events or daily goals. The MVP economy runs out after about 3.5 hours of active
play (ECONOMY.md section 3), which is 4 to 7 days for someone who plays 30 to
60 minutes a day; days 8 to 28 then depend on [Release] content. After the
phone, that is the biggest risk the 28-day window exposes. This doc does not
change the MVP scope for it; it recommends that offline earnings and the
notification that goes with it be the first [Release] work (section 11).

## 3. The Kids and Select gate (since June 2026)

Source: [Roblox Kids and Select](https://create.roblox.com/docs/en-us/production/publishing/kids-and-select.md)
(read 2026-12-06),
[introducing the accounts](https://about.roblox.com/newsroom/2026/04/introducing-roblox-kids-and-select-accounts).

| Account | Who | Which games they see |
| --- | --- | --- |
| Roblox Kids | 5 to 8 | Games rated Minimal or Mild that passed evaluation |
| Roblox Select | 9 to 15, and anyone 9 or older who has not done an age check | Minimal, Mild or Moderate games that passed evaluation |
| Roblox | Age-checked 16 and older | Every rated game except Restricted (18+) |

A new game starts in a trial phase, **shown only to age-checked players 16 and
older**. In Q3 2026, 64% of daily players had done an age check; of those, 34%
were under 13, 37% were 13 to 17 and 29% were 18 or older
([Q3 2026 letter](https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf)).
My estimate from those numbers: before it passes, our game can reach about a
quarter of Roblox's daily players at most.

**What the group owner needs** (the owner of the game's group, 3472801):

| Requirement | Detail |
| --- | --- |
| Account in good standing | |
| Verified account | A government ID if 18 or older; facial age estimation if under 18 |
| 2-Step Verification | On the owner's account |
| Content Ratings Questionnaire | Must give Minimal, Mild or Moderate. We should be Minimal or Mild: cartoon films, no violence, no chat features of our own. Skipping the questionnaire gives "Content May Vary", which stays 16+ only |
| A fee or a subscription | Either a one-time **1,000 Robux** fee per game, refunded automatically 90 days after the game becomes eligible (or 90 days after paying if it never does), or an active Roblox Plus or Premium subscription for **2 months in a row** when publishing. In April 2026, 100,000 existing creators got 6 months of Plus free: worth checking the owner's account. The 1,000 Robux figure is from Roblox's May 2026 announcement, quoted on the [DevForum](https://devforum.roblox.com/t/alternate-publishing-requirements-for-roblox-kids-and-select/4630944) |
| Evaluation | **100 unique plays by highly engaged, age-checked players within 60 days** (it was 500, then 250; 100 since November 2026). Highly engaged = account age, playtime in our game, and a purchase anywhere on Roblox in the last 60 days (not in our game). Checked every hour. Progress: Creator Hub > the game > Publish Settings > Manage Audience |

Games that are social hangouts, free-form drawing or "sensitive" themes are
left out by default; we are none of those. **Text that players type must be
filtered** before anyone else sees it: the cinema name planned in D-029 shows
on the plot's sign, so it goes through `TextService:FilterStringAsync` when it
ships.

Ways to get the 100 qualifying plays:

| Way | Cost | Notes |
| --- | --- | --- |
| Team, family and friends who are 16+, age-checked and bought something on Roblox in the last 60 days | Free | Each needs real playtime in the game; Roblox doesn't publish how much |
| Ads Manager's "Qualify for Kids and Select" objective | An ad budget | It buys highly engaged players and stops by itself at the threshold ([Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager)) |
| Expedited review | 50,000 Robux, refundable | Not worth it for us |

**Recommendation [MVP]:** the owner verifies, turns on 2-Step Verification and
fills in the questionnaire now (free, about half an hour); at publish, pays the
refundable fee unless Plus is already two months old; and we plan the 100
plays: a launch-week list of 16+ friends, then, if we are short after a week, a
small "Qualify for Kids and Select" campaign. Expected score **9**: without it
most of our audience can't see the game.

## 4. The launch package: name, icon, thumbnails, video, description

Roblox's rules ([Thumbnails](https://create.roblox.com/docs/production/promotion/thumbnails),
[Descriptions](https://create.roblox.com/docs/production/publishing/descriptions),
[Discovery](https://create.roblox.com/docs/en-us/discovery.md)):

- Thumbnails are 16:9, ideally 1920 x 1080; up to 10 images or videos.
  Nothing important at the bottom (the player count covers it); little text.
- **Thumbnail personalization**: keep 2 to 5 thumbnails active and Roblox
  shows each player the one that works for players like them. Average +8.5% in
  qualified play-through rate, some games +50%. Keep several active, add a new
  one with each big update.
- **Video**: 3 uploads a month; real gameplay only; no voice-over, no music
  with lyrics, no misleading footage. Shift+P toggles a free camera in a solo
  playtest. A video plays by itself on the Home tile; Standout Games is mostly
  shown as video.
- **Description**: the first ~160 characters are the hook (title, genre, the
  unique feature). No hashtags or tags (unused by ranking), no list of
  controls, all ages.
- **Title**: don't lead with money ("Robux! Play now!"); don't copy another
  game's name or look.

Our plan:

| Piece | Recommendation | Tag |
| --- | --- | --- |
| Name | **DECIDED (D-075): Creature Cinema Tycoon** (Andres's card, 2026-12-24). "Cinema Tycoon" is already a Roblox game ([codes page, December 2026](https://robloxden.com/game-codes/cinema-tycoon)), and so are "Helios Cinema Tycoon", "Build a Cinema", "Build Your Cinema" and "Own a Cinema"; Roblox's game search found no game called Creature Cinema Tycoon on 2026-12-24. It keeps the search words "Cinema" and "Tycoon" and adds our hook. Andres sets it as the title in Creator Hub when he publishes | [MVP] |
| Icon (512 x 512) | **DECIDED (D-075):** the Pellicano's face with its big brown eyes above its clapperboard beak, a striped popcorn bucket, thick plum outline, Marquee Night colours, rendered from the model the game loads (v02, D-088; Andres's pick, PR #95) ([art/launch](../art/launch/README.md), `png/icon_1024.png` and `png/icon_512.png`). Both eyes show at 64 px | [MVP] |
| Thumbnails (3 to 5, real gameplay) | **MADE (D-075, PR #78; 1 to 3 again in PR #101)**, from Studio shots with the HUD, chat, name sign and avatar hidden, a few words about gameplay at the top, nothing that matters at the bottom ([art/launch](../art/launch/README.md), `png/thumb_*.jpg`, 1920 x 1080, 340 to 540 KB), all in the evening light of docs/35: 1) the three Legendary guests in the ticket line on your red carpet, "LEGENDARY GUESTS PAY x15!"; 2) a full, dark room seen from the screen, the stars in the front row and the crowd cheering, "PACK EVERY SEAT!"; 3) a 4-screen cinema with a front of gold arches, seen from the street, "BUILD YOUR DREAM CINEMA" (not "build your cinema": two other games are called that); 4) key art, the Pellicano render waving in front of a player's cinema, with the game's name (PR #95), the only one that is not a straight in-game picture, so it goes last. Not made yet: the Golden Pellicano's gold carpet ("x50"; one `/mythic` brought two Mythics, which play never shows). Keep 2 to 5 active on Home; up to 10 on the game page | [MVP] |
| Video (30 to 60 s) | The first-minute loop, a Legendary arriving and paying x15, a time-lapse build, a film playing, guests rushing out to their trash. Catalog music | [MVP] |
| Description hook | For example: "Build your own cinema, sell tickets and popcorn, and catch Legendary creature guests that pay x15! A cinema tycoon on a city island." | [MVP] |
| Game page | Link the group; events and passes appear there; a Discord link only through Roblox's Social Links (shown to age-checked 16+), never as a URL inside the game ([Community Standards](https://about.roblox.com/en-au/community-standards)) | [MVP] |

Expected score **8**: this is the difference between being clicked and being
scrolled past, and Roblox shows nothing on Home without it.

## 5. Launch plan for a team of two

Roblox's own advice: test in stages (invite-only, a short public test, a group
beta, an open beta); small updates every 1 to 2 weeks and big ones every 2 to 3
months; watch D1 and playtime first
([Recommended strategies](https://create.roblox.com/docs/get-started/strategies)).

**Who can play is set in a new place since 2026-10-12** (checked 2026-12-25 in
[Create and publish games and places](https://create.roblox.com/docs/production/publishing/publish-games-and-places)).
Creator Hub > the game > Publish settings > Manage Audience has two tabs,
Playtest and Public, instead of the old Private, Limited and Public. This doc
used to plan the closed beta as "an Experience Beta or a group-only beta";
Roblox's page names neither now.

| Who plays | How | What it needs |
| --- | --- | --- |
| Up to 10 people we choose | Studio: File > Invite early testers | The owner's age check. No content rating. For a group's game the testers must be members of the group, and the group owner's age decides who can be invited (18 or older: ages 16 and up; Trusted Friends of any age). The group rules come from [a guide outside Roblox](https://gamertagmythras.com/blog/roblox/roblox-early-testers-publish-flow), so check them on the screen |
| Members of our group with a tester role | Manage Audience > Playtest > **Playtesters** on, and Playtest access for that role | A group role for testers, the owner's age check and the first question of the content questionnaire. The game is not released |
| Anyone 16 or older who has the link | Release the game (Public), with **Exclude from recommendations** on (Audience > Advanced Settings) | The owner's age check and the first question of the content questionnaire |

**Careful in Studio:** the game stays private after the first File > Publish.
On a later one, **Continue, then No to the first question, then Publish releases
the game to everyone 16 or older**. Roblox's page doesn't say how to send an
update to a private game, and nobody on the team has used the new window yet:
read it slowly the first time, don't answer No and Publish unless you mean to
release, and look at Manage Audience right afterwards.

| Phase | Who plays | Ends when | Tag |
| --- | --- | --- | --- |
| 1. Friends test (now, until the MVP is done) | 5 to 10 people who have never seen the game, through Invite early testers (they join our group first), fresh saves, at least half on phones. Watch; don't explain. The funnel dashboard stays empty with so few players, so write down where they stop | 9 in 10 sell a ticket within 30 s without help; nobody gets stuck; the phone test passes (section 7) | [MVP] |
| 2. Closed beta, 1 to 2 weeks | 50 to 200 players: group members with a tester role (Playtesters on). If the group can't bring 50, release the game with Exclude from recommendations on and share the link (16 or older only). Funnel analytics on (section 8) | D1 at least 15%, median session at least 12 minutes, at least 70% finish the guide, no S1 or S2 bugs | [MVP] |
| 3. Public launch | Everyone 16+ at first, then Kids and Select | Questionnaire done, fee paid, package live, the 100 qualifying plays reached, Standout Games nomination sent | Launch |
| 4. Live | Everyone | A small update every 1 to 2 weeks with an update post, a bigger one every 2 to 3 months, events | [Release] |

**When to launch:** on a Thursday or Friday, so the weekend (Saturday is Home's
busiest day) brings the first wave while both of you can fix things for three
days. Don't push a half-tested build into the winter holidays just to catch
them.

**Targets for the beta.** Benchmarks are from GameAnalytics' 2026 Roblox report
(500+ games with over a million monthly players each, August 2025 to July 2026;
[report](https://www.gameanalytics.com/reports/2026-roblox-report)). Big games
set the median, so ours will likely start lower; the targets are ambitions,
not promises.

| Metric | Median game | Top games | Our beta target | Where to read it |
| --- | --- | --- | --- | --- |
| Day-1 retention | 10.3% | 22.2% (top 1%) | 15% or more before any "Plays" ads | Creator Analytics > Retention |
| Day-7 retention | 1.6% | 9.1% (top 1%) | 4% or more | Same |
| Day-30 retention | 0.5% | 4.7% (top 1%) | 1.5% or more | Same |
| Session length (per game) | 9.8 min | 14.7 min (top 10%) | 14 minutes or more | Creator Analytics > Engagement |
| Bounce in the first 60 s | Not published | | Better than our benchmark games | Analytics > Acquisition > Home Recommendations |
| Guide funnel: sell, serve, clean, upgrade, build | | | 90% or more do step 1, 70% or more step 5 | Analytics > Funnels: steps 2 and 6 of the onboarding funnel (section 8.1) |
| Players who buy anything | 3.8% (average) | | Track it; no target until the passes exist | Creator Analytics > Monetization |

## 6. Settings and small fixes before anyone outside the team plays [MVP]

| Fix | Why | Who | Time |
| --- | --- | --- | --- |
| **Max Players = 6** (Studio: File > Game Settings > Places, or Creator Hub > the game > Places) | The place allows 60, but there are 6 cinemas: `Plots.luau` gives a 7th player no plot until somebody leaves, and only warns "no free plot ... set max players to 6". That player bounces, which counts against us on Home. This makes D-015 (6 plots per server, PROPOSED) real; it is a place setting, not code | Andres | 1 minute |
| Content Ratings Questionnaire | Needed for Kids and Select, and for CaptureService uploads (section 8) | Group owner | 15 minutes |
| Owner verification and 2-Step Verification | Kids and Select | Group owner | 15 minutes |
| A unique name | Section 4 | Andres | |
| Onboarding funnel events | So we see where strangers quit (section 8) | Claude (a small PR) | Built: section 8.1 (D-069) |

## 7. Phones

### 7.1 Who plays on what

- Roblox: Android is about **65%** of a typical game's players; about **60%**
  of those phones have **2 to 4 GB** of memory and 35% have 4 to 8 GB. More
  than half of Roblox players use a device that scores 10,000 to 20,000 on
  Passmark (a budget phone). Roblox's example low-end test devices: Infinix
  Smart 9, Moto G05, Oppo A18, Fire HD 10 (2023)
  ([Test on hardware](https://create.roblox.com/docs/en-us/performance-optimization/test-on-hardware)).
- GameAnalytics 2026: 44% of players use both mobile and PC, 41% PC only, 12%
  mobile only, about 4% ever use a console.
- Phones usually run at a low graphics quality, picked automatically. Below
  quality level 4 there are **no shadows at all**
  ([Improve performance](https://create.roblox.com/docs/performance-optimization/improve));
  the draw distance stays at least 500 studs; and a **CanvasGroup's picture
  quality is limited by the quality level, and it draws blank when it runs out
  of memory** ([CanvasGroup](https://create.roblox.com/docs/reference/engine/classes/CanvasGroup.md)).
- Roblox advises against changing what the game shows based on the player's
  quality setting (`SavedQualityLevel`): it fights the automatic scaling
  ([Design for performance](https://create.roblox.com/docs/performance-optimization/design)).

### 7.2 What we know about our game on phones

| Area | Today | Risk on a phone |
| --- | --- | --- |
| Measured so far | Only Studio on Andres's laptop: 60 fps, a full cinema 135k triangles, six busy plots 265k, our scripts about 0.1 ms a frame ([15-PERFORMANCE.md](15-PERFORMANCE.md)) | Says nothing about a phone. The test logs of 14 merged PRs list a phone check as not run or not tried: #9, #16, #18 to #26, #28, #29 and #31 |
| Guests | Full R15 avatars of about 5,000 triangles and 186 instances each, moved and animated by the server; 20 drawn per plot, so up to 120 on a full server, all streamed to every phone (the streaming radius of 1,024 studs covers the whole island) | The biggest cost, as on the laptop |
| Menus | `Kit.panel` (the Upgrades panel, later Shop and Settings), the toasts and the Legendary banner are CanvasGroups, so each fades as one | Blurry at low quality; blank if memory runs out. The Upgrades panel is the most used screen |
| Build mode | 180 UI draw calls with the catalog open (PR #26 test) | Unknown on a phone |
| Lighting | Atmosphere, Bloom, SunRays, ColorCorrection, clouds and GlobalShadows (`IslandGreybox` lighting); the place's own DepthOfField is turned off when the game starts | Post effects cost a phone's GPU; DepthOfField did little for a tycoon camera |
| Light settings in docs/03 | "Lighting > Technology: Future" | Out of date: `Technology` is superseded by `Lighting.LightingStyle` (Soft, the stylised look, or Realistic) and `Lighting.PrioritizeLightingQuality` (shadows and shading first, or view distance first) ([Lighting](https://create.roblox.com/docs/reference/engine/classes/Lighting.md)). This is also why `Lighting.Technology` couldn't be read in Studio (docs/15) |
| Input | Build mode treats a device as a phone when it has a touch screen and no mouse, or when Roblox's own `UserInputService.PreferredInput` is Touch (`BuildController.luau`) | Some phones report a mouse they don't have (a Galaxy S20 after `/console`: [report](https://devforum.roblox.com/t/on-mobile-userinputservicemouseenabled-gets-set-true-permanently-after-viewing-developer-console/2932428)); with the old check (no mouse) they lost the LINE button. Not tried on such a phone. `PreferredInput` alone would be wrong for a phone with a controller (Gamepad), which still builds by touch ([PreferredInput](https://create.roblox.com/docs/reference/engine/enums/PreferredInput.md)) |
| Sale effects | Skipped beyond 150 studs (`ServiceFxController`); no cap on how many play per second | Restaurant Tycoon 3 had to fix lag from coin particles when many sales came in a row ([RT3 update history](https://rt3.fandom.com/wiki/Update_History)). Busy staff sell fast |
| Item parts | Anchored, CanTouch off; the selection box casts no shadow, the item's own parts do | Restaurant Tycoon 3 removed shadows from hundreds of small items and turned off collisions on small decor for speed. On phones below quality 4 shadows are off anyway |
| SLIM (Roblox's automatic far-away models) | Not usable today | SLIM skips NPCs, Humanoids and models built while the game runs; our island and cinemas are built in code ([SLIM](https://create.roblox.com/docs/en-us/workspace/streaming/slim)) |

### 7.3 The phone test [MVP]

For Andres (no code), about an hour:

1. Once Studio holds the current `main`, publish it to the DEV place (File >
   Publish), keep the game private (section 5 says which button releases it by
   accident), and join it from the Roblox app on the phone. For the fresh-save part, use a second account that can join
   the private game; never `/resetdata` the main test save.
2. Phones: yours, plus a cheap Android with 2 to 4 GB if anyone in the family
   has one. Leave Graphics Quality on automatic and note where the slider sits.
3. Fresh save: play the guide from the first second. Note anything you can't
   tap, anything under the notch, the thumbstick or the jump button, and any
   text too small to read (docs/05 section 11's checklist).
4. Busy cinema, 15 minutes: `/showcase` (or a cinema filled with `/guests`),
   with a second player on another plot if possible. Turn on Performance
   Stats in the Roblox menu's Settings (an overlay of FPS, memory and ping)
   and write down FPS and memory every 5 minutes, through at least one film
   ending. Note any crash, and how warm the phone gets (a slow
   fall in FPS over 10 to 15 minutes is the phone overheating).
5. Open every screen and take a screenshot: HUD, Upgrades panel, a toast, the
   Legendary banner (`/legendary` if available, or wait), build mode with the
   catalog, paint and land tags.
6. Optional: open the Developer Console (Roblox menu > Settings > Developer
   Console > Open, or type `/console` in the chat) and screenshot its Memory
   tab at the end of the busy part.

The Game Vision's MVP rule "Mobile-first UI, tested on a phone weekly" (section
4) has not been kept so far: this test restarts it, and after it a 10-minute
phone check each week keeps it.

**Pass bar (proposed):** 30 fps or more during a film's end on the cheap phone
(docs/03's own target), no crash in 15 minutes, no blurry or blank panel,
every button tappable. Claude then adds a phone row to docs/15's budget from
the numbers. Expected score **7**: it protects the first impression for the
majority of players, and every open phone step closes with it.

### 7.4 Levers if the phone test fails, cheapest first

This extends [15-PERFORMANCE.md](15-PERFORMANCE.md) section 5.

| # | Lever | Cost | Tag |
| --- | --- | --- | --- |
| 1 | **"Other cinemas: Hide"** in Settings (planned in docs/05 section 8): other plots' guests are not drawn | Build the Settings panel (planned anyway) | [MVP] |
| 2 | **DepthOfField off** in the place's Lighting | Done in code: `Systems/IslandGreybox` turns it off when the server starts | [MVP] |
| 3 | **Panels without a CanvasGroup while open**: keep the CanvasGroup for the 0.25 s open and 0.15 s close fades only, or fade each piece instead | A small change in `Kit.panel` and `ToastController` | [MVP] if the test shows blur |
| 4 | **A cap on sale effects**: at most a few "+$" pops per counter per second; when staff sell faster, merge them into one bigger pop | Small, client only | [Release] |
| 5 | **CastShadow off on small item parts** (seats, decor), the same rule the island already uses (`Size.Magnitude > 4` casts) | Small | [Release] |
| 6 | **Fewer guests drawn per plot** (`Config.MAX_GUEST_NPCS_PER_PLOT`) for everyone; the economy keeps counting the rest | One number | [Release] |
| 7 | **A smaller streaming radius**, so far plots leave a phone's memory (pop-in when crossing the island) | A place setting and a test | [Release] |
| 8 | **Guests drawn by each client**: the server keeps guests as data and positions; each phone builds and animates only the guests near it, with seated guests as still models. Roblox's own advice for many NPCs: animate on the client, spawn them only near players, use an AnimationController for static ones, pool the models | The biggest win and the biggest job (guests, creatures and staff) | [Release], only if 1 to 7 aren't enough |

### 7.5 Playing a tycoon on a phone

| Topic | Today | Recommendation | Tag |
| --- | --- | --- | --- |
| Which controls to show | Touch screen and no mouse, or `PreferredInput` is Touch | Done (section 7.2, Input) | [MVP] |
| Serving on a phone | "Hold E" is a press-and-hold on the prompt's button; the guide's hints name the prompt, not a key (D-029) | Check in the phone test that prompt buttons never sit under the jump button | [MVP] check |
| Walking between booth, snack bar and seats | Thumbstick only | The most tiring part on a phone (Restaurant Tycoon 2 added a "mobile sprint"). Watch for it in the friends test; only if testers complain: a sprint button, a longer prompt range, or tap a counter's bubble to walk there | [Release] if needed |
| Haptics | None | A light tap on each sale, a bigger one on a Legendary; `HapticEffect` works on most iPhone, Pixel and Galaxy phones ([HapticEffect](https://create.roblox.com/docs/en-us/reference/engine/classes/HapticEffect.md)) | [Release], tiny |
| Screen orientation | Landscape (D-020) | Keep it; portrait isn't worth a second layout | |
| Short sessions | The median player's session is about 7 minutes (GameAnalytics); our first purchase comes at 0:42 and a goal every 1 to 3 minutes | Good as is; offline earnings bring phone players back | [Release] |
| Leaving the game running | Tycoon players leave their staff working | An "away screen" that turns off 3D drawing (`RunService:Set3dRenderingEnabled(false)`) and shows the cash climbing saves battery and heat. Playtime past 60 minutes a day doesn't help on Home anyway | [Post-release] |

## 8. Roblox's tools for retention, friends and sharing

| Tool | What it does | How we'd use it | Tag |
| --- | --- | --- | --- |
| Funnel analytics ([docs](https://create.roblox.com/docs/production/analytics/funnel-events)) | `AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)` from the server, in published games; up to 10 funnels | One onboarding funnel: the guide's 5 steps, then first land tile, first hire, second screen. Shows where strangers quit | [MVP] |
| Friend invite rewards ([docs](https://create.roblox.com/docs/production/promotion/referral-system)) | `Player:GetJoinData().ReferredByPlayerId` says who invited a player; a reward banner set in the Creator Hub; the game must be live a day | A one-time cosmetic for both (a poster, a gold seat) | [Release] |
| Share links ([docs](https://create.roblox.com/docs/en-us/production/promotion/share-links)) | A link per campaign with launch data; daily numbers per link | One link per channel (TikTok, YouTube, Discord) to see which brings players who stay; a small welcome gift from the launch data | [Release] |
| CaptureService ([docs](https://create.roblox.com/docs/reference/engine/classes/CaptureService.md)) | `PromptShareCapture` shares a screenshot or a clip (up to 30 s) with an invite link and launch data through the phone's share sheet | After a Legendary sale, offer "Share" | [Release] |
| Experience notifications ([docs](https://create.roblox.com/docs/production/promotion/experience-notifications)) | For opted-in players 13+; `ExperienceNotificationService:PromptOptIn()` (Roblox's own wording, at most once in 30 days); one per player per day; the game needs 100 visits; it may not make progress depend on opting in | Ask after a good moment (the first hire), never on join. "Your cinema earned $X while you were away" goes with offline earnings (D-023) | [Release] |
| Events and update posts ([docs](https://create.roblox.com/docs/production/promotion/experience-events)) | Up to 10 events on the game page with "Notify me"; update posts of 60 characters, one every 3 days; Trending Events needs 1,000 sign-ups | A post with each weekly update; an event for each big update | [Release] |
| Standout Games ([docs](https://create.roblox.com/docs/creator-programs/standout-games)) | Curators pick novel games from nominations; "a copy or reskin of a popular Roblox game is a hard sell"; three in four games featured in 2025 were small or mid-size ([curation post](https://devforum.roblox.com/t/roblox-curation-how-do-we-consider-games-for-today%E2%80%99s-picks/4005089)) | Nominate with the trailer, leading with what's new: films drawn in code that play in every cinema, creature guests, building your own multiplex. An honest long shot: we are a Restaurant Tycoon-style game | [Release] |
| The group | `GroupService:PromptJoinAsync(groupId)` asks a player to join from inside the game | A small cosmetic for members | [Release] |
| Private servers ([docs](https://create.roblox.com/docs/production/monetization/private-servers.md)) | Free or paid; Roblox Plus subscribers get paid ones free and the creator earns up to 100 Robux a month per subscriber who uses them | Turn on (free or cheap) for friends playing together, which is a Home signal | [Release] |
| Translation ([docs](https://create.roblox.com/docs/production/localization)) | Roblox translates names, descriptions and in-game text for players who turn it on; our own translations win | Andres checks the key Spanish strings; then Portuguese | [Release] |

Don'ts: no rewards that require turning on notifications; no links or URLs
inside the game; don't reward likes (Roblox can't tell us who liked anyway).

### 8.1 The onboarding funnel, as built (D-069)

**Status: built** (D-069, PROPOSED: Andres can change the steps before the
beta starts). Code: [`Logic/Funnel`](../src/shared/Logic/Funnel.luau) (the
steps and rules, unit tested) and
[`Systems/Funnel`](../src/server/Systems/Funnel.luau) (sends the events).
Roblox's rules read on 2026-12-24:
[funnel events](https://create.roblox.com/docs/production/analytics/funnel-events),
[limits](https://create.roblox.com/docs/production/analytics/event-types),
[AnalyticsService](https://create.roblox.com/docs/reference/engine/classes/AnalyticsService).

One **onboarding funnel**: Roblox counts each player in it once, for good.
The server logs each step with
`AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name, fields)`
when the player has done it. Creator Hub > the game > Analytics > Funnels
draws it, about 24 hours after the first events.

| Step | Name on the dashboard | Done when (the server checks) | Beta target (section 5) |
| --- | --- | --- | --- |
| 1 | Joined | A save that has done nothing yet loads and its cinema is drawn | The base: 100% |
| 2 | Guide 1: sold a ticket | A ticket sold (hiring a Cashier counts, as it does in the guide) | 90% of step 1 |
| 3 | Guide 2: served a snack | A snack served (or a Snack Worker hired) | |
| 4 | Guide 3: cleaned a seat | A seat cleaned by the player's own hands this session (or a Cleaner hired) | |
| 5 | Guide 4: bought an upgrade | Any upgrade or staff level bought | |
| 6 | Guide 5: opened build mode | Build mode opened (only the client sees it, so it tells the server) or an item bought in it | 70% of step 1: "finished the guide" |
| 7 | Built an item | An item bought in build mode stands in the cinema (the starter cinema's gifts don't count, D-056) | |
| 8 | Hired staff | A Cashier, Snack Worker or Cleaner hired (the goal chain asks for the Cleaner at goal 4) | |
| 9 | Bought land | A land tile bought (goal 17 of the chain) | |
| 10 | Opened a 2nd screen | Two screens placed (goal 22) | |

(D-100 swapped steps 4 and 5 when the guide did, [37-EARLY-GAME.md](37-EARLY-GAME.md).
The rule stays: never rename or reorder steps once real players have logged
them. Until then only Studio had.)

How the steps are counted:

- **In order.** A step counts only once every step before it is done too,
  so "reached step 8" always means "did steps 1 to 8". Roblox counts a
  skipped step as done, so without this a player who buys land before hiring
  would show as having hired. A step done early waits and is logged with the
  ones before it (that player stays at step 7 until they hire, then steps 8
  and 9 are logged together).
- **Hire before land.** Section 8 named land, hire, screen; the NEXT GOAL
  chain (D-054), which came later, asks for the Cleaner (goal 4) before the
  first land tile (goal 17), so the funnel follows the chain. Step 7 is new
  since section 8: it splits "opened build mode" from "managed to build
  something", the step most likely to fail on a phone (section 7).
- **Once each.** Steps reached in an earlier session are not sent again:
  the save shows them. A clean and build mode opening leave no mark in the
  save, so a player who comes back before step 7 can send step 5 or 6 a
  second time; Roblox counts a step once per player.

What is sent, and what is never counted:

- **Nothing about the player.** Each event carries the step's number, its
  name and one custom field: the place version (`v42`), so the chart can be
  split by the build a player joined on (Roblox breaks a funnel down by the
  first step's fields). Roblox ties the event to the Player itself and adds
  its own age, platform and country breakdowns.
- **No test run counts.** No event leaves Studio (our check; Roblox drops
  Studio events anyway) or a Team Test server (it runs on Roblox's servers,
  where `RunService:IsStudio()` is false; it is told apart by its private
  server with no owner, which a reserved server also has, and the game makes
  none). There, each step prints `[Funnel] step N/10 "name"` in the Output
  and sets the player's `FunnelStep` attribute instead, for tests.
- **Not the team.** In live servers the team's own accounts are never
  counted: put each teammate's user id in `Systems/DevAccounts`, and any
  spare account used to test the live game as a new player (the same list
  lets them use the dev commands there).
- **Not saves from before the funnel.** A save that has done anything past
  joining is not sent the steps it already has. It is sent the steps it
  reaches from then on, which brings it into that day's chart with the
  earlier steps counted done. Only the team's and early testers' saves can
  do this, so read the beta from its first day (pick the date range).

Roblox's limits, all far off: 120 + 20 x players events a minute per server
(the funnel sends at most 10 per player, plus "Joined" again for someone who
comes back without having sold a ticket); 10 funnels; 100 steps a funnel;
3 custom fields; a player's place in the funnel is forgotten after 180 days
without an event. Never rename or reorder the steps once the beta has
started: the dashboard warns and splits the chart. New steps go at the end.

What it can't tell: why a player stopped (watch the friends test for that,
section 5 phase 1), whether they pressed Skip on the guide's card (they
still do the steps), and anything before their save loads (the first 60
seconds' bounce is on Roblox's Acquisition page). Worth adding after the MVP
[Release]: a second funnel for the 25 NEXT GOAL chain goals (they come in a
fixed order, so the first hour fits a funnel), and economy events for where
cash comes from and goes (`LogEconomyEvent`).

## 9. Ads: when to spend

What Roblox says ([Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager),
[Discovery FAQ](https://create.roblox.com/docs/en-us/discovery-faq)):
three goals (Plays, Earnings, Qualify for Kids and Select); Roblox sets the bid
from our budget; we see cost per play; ads appear on Home and in Search; a
group's game pays with ad credits; players from ads don't count in Home's
signals and ads never hurt them. Roblox also says to spend earned Robux on ads
where possible, because buying Robux to spend on ads costs more.

Outside sources, unverified: a Roblox studio interviewed in April 2026 says
ads cost "less than a penny per user" and are for starting the flywheel, not
for growth ([Deconstructor of Fun](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026));
a news site claims a floor of about 5,000 Robux a day for a week, and no ads
before D1 is above 30% ([RoWatcher](https://rowatcher.com/news/roblox-ads-in-2026-the-minimum-budget-that-actually-works),
no sources given).

**Our rule (proposed):**

1. No "Plays" ads until the beta shows D1 of 15% or more. Ads can't fix
   retention, and those players don't help on Home anyway.
2. The first spend, if friends can't reach the 100 qualifying plays: "Qualify
   for Kids and Select", which stops by itself.
3. Then one small "Plays" test for a week, with a budget Andres picks, to read
   the cost per play and whether ad players stay as well as Home players. Go on
   only if they do.

## 10. Short videos (TikTok, YouTube Shorts) for two people

- Roblox's advice is to make shareable moments and a game that is fun to
  stream. Restaurant Tycoon's studio posts at least two short videos a week
  (our first research report). Moments now puts clips inside the Roblox app.
- Plan: start four weeks before launch with two vertical clips a week, 15 to
  30 seconds each: the Pellicano arriving and snapping "CIAK!"; a cinema build
  time-lapse; "the film ends, can I clean every seat in time?"; guests walking
  past with "🌭?"; a "two of us are making a cinema tycoon" devlog. A share link
  per channel shows which works. The first clips double as trailer footage.
- Influencers find games that already have traction: offer early access and
  passes once the launch numbers look good, not before.
- Honest note: clips are a lottery and Home is the real channel. Clip-making
  must not eat build time before the MVP is fun. [Release] for the weekly
  rhythm; the trailer footage is [MVP] (section 4).

## 11. What to do, in order

| # | Action | Tag | Who | Effort | Expected score | Why |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Kids and Select readiness: owner verification, 2-Step Verification, questionnaire; the fee or Plus at publish; plan the 100 qualifying plays | [MVP] | Group owner | 30 min now, then launch week | **9** | Without it most of our audience never sees the game |
| 2 | Launch package: a unique name, icon, 3 to 5 thumbnails with personalization, a 30 to 60 s gameplay video, the description hook | [MVP] | Team (Claude drafts the text and shot list) | 1 to 2 days | **8** | Decides whether anyone clicks; no custom thumbnail, no Home |
| 3 | Real-phone test (section 7.3); close the open phone steps; a phone row in docs/15 | [MVP] | Andres, then Claude | 1 hour | **7** | Most players are on phones and nobody has checked |
| 4 | Max Players = 6 | [MVP] | Andres | 1 minute | **5** | A 7th player gets no cinema until somebody leaves, and quits |
| 5 | Onboarding funnel events | [MVP] | Claude | Small PR | **6** | Shows where strangers quit, so we fix the right minute |
| 6 | Cheap phone fixes: Settings with "Other cinemas: Hide", DepthOfField off (done), `PreferredInput` (done), panels without a CanvasGroup while open (if blurry), docs/03 lighting updated to `LightingStyle` | [MVP] | Claude; Andres for the place settings | Small PRs | **5** | Each is small; together they make phones safer |
| 7 | Friends test, then a closed beta with the section 5 targets | [MVP] | Team | 2 to 3 weeks | **7** | The only honest measure of whether the loop is fun |
| 8 | Offline earnings (D-023) with the "while you were away" notification | [Release], first | Claude | Medium | **7** | The day-2 reason to return that the 28-day window rewards |
| 9 | Friend invites, share links per channel, "Share" after a Legendary | [Release] | Claude | Small to medium | **7** | Co-play is a Home signal; the Legendary is our shareable moment |
| 10 | A small update every 1 to 2 weeks with an update post; events | [Release] | Team | Ongoing | **6** | Reasons to come back; Roblox's curators look for it |
| 11 | Standout Games nomination | [Release] | Andres | 1 hour | **5** | Free, but curators want novelty |
| 12 | Ads by the section 9 rule | [Release] | Andres | Budget | **5** | Speeds up what already works; fixes nothing |
| 13 | Guests drawn by each client, if the phone test fails | [Release] | Claude | Large | **6** | Lets phones show a full cinema |
| 14 | Haptics; Spanish and Portuguese check; private servers; the sale-effect cap; shadows off on small items | [Release] | Claude, Andres | Small each | **3 to 5** | Polish that adds up |
| 15 | The away screen without 3D drawing; a repeatable purchase (section 13) | [Post-release] | | | **3 to 4** | Later, if the numbers ask for them |

## 12. Changes to earlier docs and decisions

Flagged here because they touch what is already written:

- **Game Vision section 4, "Weekly update rhythm and short-form video
  [Release]":** proposed split. The launch package (name, icon, thumbnails,
  trailer video, description) becomes [MVP]; weekly updates and the clip
  rhythm stay [Release]. Reason: Home shows nothing without a custom
  thumbnail, plays videos on its tiles, and Standout Games asks for a trailer.
- **D-015 (6 plots per server, PROPOSED):** the place allows 60 players.
  Setting it to 6 makes D-015 real; if Andres wants a different number, the
  plot count in `Config.PLOT_COUNT` and the map change with it.
- **docs/03, lighting recipe:** "Technology: Future" is out of date; the
  recipe should name `LightingStyle` (Soft suits "toy cinema at night") and
  `PrioritizeLightingQuality` (try both on a phone). Art direction is still
  PROPOSED, so no decision changes.
- **docs/03, textures:** Roblox now advises 512 or less for most textures and
  256 for small ones; keep 1024 only for the Legendary creature.
- **docs/05 section 8, Settings:** "Effects: Low on phones with under 3 GB of
  memory, if detectable": Roblox advises against switching visuals by the
  player's quality setting. Keep "Low" as the player's own choice.
- **docs/15 section 3:** add a phone row after the phone test.
- **Game Vision section 4, "Mobile-first UI, tested on a phone weekly"
  [MVP]:** a rule from day one that hasn't been kept: no phone test has run
  yet (section 7.3). No change to the rule; the phone test restarts it.
- **Game Vision section 6:** the Legendary's "server-wide chat message" won't
  reach Roblox Kids accounts (chat is off by default for them); the gold banner
  and toast still carry the moment, so nothing to change.
- **D-029, naming your cinema:** the name shows on the plot's sign to other
  players, so it must pass `TextService` filtering when it ships.
- **Game Vision section 8, monetization:** "spend days" is a Home signal and
  one-time passes give few of them. No change proposed now; see question 6.

## 13. Questions for Andres

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | For under-16 players: the refundable 1,000 Robux fee, or two months of Roblox Plus? | The fee, unless the owner's account already has Plus (check for the free 6 months from April 2026) |
| 2 | Which account owns the game's group (3472801)? | That account does the verification and 2-Step Verification |
| 3 | The game's name, now that "Cinema Tycoon" is taken | Section 4's way of choosing |
| 4 | Which phones can we test on? | Yours plus any 2 to 4 GB Android in the family |
| 5 | Is there an ad budget for the Kids and Select push, if friends can't reach 100 plays? | Only if needed, after a week of trying for free |
| 6 | [Release] A repeatable purchase that isn't pay-to-win (for example a cosmetic premiere-night pack), since spend days count on Home? | Decide after the beta's numbers |

## 14. Decisions to log if Andres agrees

**DECISION (PROPOSED; the D-number is given when logged, D-037 goes to
floors):** Public launch only after a real-phone test passes, the Kids and
Select requirements are met, and a closed beta reaches D1 of 15% or more; no
"Plays" ads before that.

**DECISION (PROPOSED):** The launch package (a unique name, icon, 3 to 5
thumbnails with personalization, a 30 to 60 s gameplay video and a
160-character hook) is [MVP]; weekly updates and short social clips stay
[Release].

## Sources

Roblox (official):
[Discovery](https://create.roblox.com/docs/en-us/discovery.md),
[Discovery FAQ](https://create.roblox.com/docs/en-us/discovery-faq),
[How we are improving Home this year (2026)](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571),
[Optimizing discovery (2026-06-15)](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox),
[Q3 2026 shareholder letter](https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf),
[Roblox Kids and Select](https://create.roblox.com/docs/en-us/production/publishing/kids-and-select.md),
[Kids and Select accounts (2026-04-13)](https://about.roblox.com/newsroom/2026/04/introducing-roblox-kids-and-select-accounts),
[Roblox Plus (2026-04)](https://about.roblox.com/newsroom/2026/04/introducing-roblox-plus-subscription),
[Alternate publishing requirements](https://devforum.roblox.com/t/alternate-publishing-requirements-for-roblox-kids-and-select/4630944),
[Thumbnails](https://create.roblox.com/docs/production/promotion/thumbnails),
[Descriptions](https://create.roblox.com/docs/production/publishing/descriptions),
[Standout Games](https://create.roblox.com/docs/creator-programs/standout-games),
[Today's Picks curation (2025-10-13)](https://devforum.roblox.com/t/roblox-curation-how-do-we-consider-games-for-today%E2%80%99s-picks/4005089),
[Recommended strategies](https://create.roblox.com/docs/get-started/strategies),
[Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager),
[Advertising for creators](https://create.roblox.com/docs/en-us/production/promotion/advertise),
[Experience notifications](https://create.roblox.com/docs/production/promotion/experience-notifications),
[Friend invite rewards](https://create.roblox.com/docs/production/promotion/referral-system),
[Share links](https://create.roblox.com/docs/en-us/production/promotion/share-links),
[CaptureService](https://create.roblox.com/docs/reference/engine/classes/CaptureService.md),
[Experience events](https://create.roblox.com/docs/production/promotion/experience-events),
[Private servers](https://create.roblox.com/docs/production/monetization/private-servers.md),
[Funnel events](https://create.roblox.com/docs/production/analytics/funnel-events),
[Localization](https://create.roblox.com/docs/production/localization),
[Community Standards](https://about.roblox.com/en-au/community-standards),
[Moments and the new app home (2026-07-28)](https://about.roblox.com/newsroom/2026/07/moments-new-homepage-unlocks-gaming-for-all),
[Roblox Moments (2025)](https://about.roblox.com/newsroom/2025/09/roblox-moments-user-generated-discovery),
[Create and publish games and places](https://create.roblox.com/docs/production/publishing/publish-games-and-places) (read 2026-12-25),
[weekly recap, October 12 to 18, 2026](https://devforum.roblox.com/t/weekly-recap-october-12-18-2026/4938638),
[Test on hardware](https://create.roblox.com/docs/en-us/performance-optimization/test-on-hardware),
[Developer Console](https://create.roblox.com/docs/en-us/studio/developer-console),
[Design for performance](https://create.roblox.com/docs/performance-optimization/design),
[Improve performance](https://create.roblox.com/docs/performance-optimization/improve),
[Performance dashboard](https://create.roblox.com/docs/en-us/production/analytics/performance.md),
[Device Simulator](https://create.roblox.com/docs/en-us/studio/device-simulator),
[SLIM](https://create.roblox.com/docs/en-us/workspace/streaming/slim),
[Lighting](https://create.roblox.com/docs/reference/engine/classes/Lighting.md),
[CanvasGroup](https://create.roblox.com/docs/reference/engine/classes/CanvasGroup.md),
[PreferredInput](https://create.roblox.com/docs/reference/engine/enums/PreferredInput.md),
[HapticEffect](https://create.roblox.com/docs/en-us/reference/engine/classes/HapticEffect.md),
[Mobile input](https://create.roblox.com/docs/en-us/input/mobile),
[GroupService](https://create.roblox.com/docs/en-us/reference/engine/classes/GroupService).

Others (marked where used):
[GameAnalytics 2026 Roblox report](https://www.gameanalytics.com/reports/2026-roblox-report),
[Deconstructor of Fun (2026-04)](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026),
[RoWatcher on ad budgets](https://rowatcher.com/news/roblox-ads-in-2026-the-minimum-budget-that-actually-works),
[Restaurant Tycoon 3 update history](https://rt3.fandom.com/wiki/Update_History),
[Cinema Tycoon codes page](https://robloxden.com/game-codes/cinema-tycoon),
[RoStats, November 2026 charts](https://rostats.io/charts/2026-11).
