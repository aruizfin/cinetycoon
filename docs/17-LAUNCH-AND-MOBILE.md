# 17. Launch and phones (DRAFT: research notes, work paused)

**Status: DRAFT, research notes only.** Paused 2026-12-06 07:45 UTC because
Andres asked every thread to save and stop. Research is done for discovery,
ads, Kids and Select, packaging, social tools, benchmarks and phone
performance; the repo comparison is half done. Next session: turn these notes
into the final doc (outline in section 9), then open the docs PR. Nothing in
the game code changed. Plans get no test log or score (D-026); scores below
are expected scores, like docs/ECONOMY.md section 9.

## 1. Discovery on Roblox, December 2026 (official sources)

- Recommended For You (RFY) ranks on signals from users who arrived from RFY
  only, averaged per user (small games are not disadvantaged). Most important:
  play-through rate; first-play bounce rate (under 60 s and 61 to 180 s);
  play days per user (day 1, days 2 to 7, days 8 to 28); playtime per user
  (same windows, capped at 60 minutes per user per day). Important:
  intentional co-play days, qualified play sessions, spend days, Robux per
  user. Source: [Discovery](https://create.roblox.com/docs/en-us/discovery.md),
  [Discovery FAQ](https://create.roblox.com/docs/en-us/discovery-faq).
- June 2026: RFY moved from a 7-day to a 28-day view
  ([Roblox newsroom, 2026-06-15](https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox)).
  March 2026: new signals "deep play through rate" and "7-day qualified play
  sessions per user"; Today's Picks became **Standout Games** (novel games,
  nomination form); video previews autoplay in RFY since 2026-07-29 ("up to
  +39% playtime from RFY" for games with a video); ads spread through RFY
  ([How we are improving Home this year](https://devforum.roblox.com/t/how-we-are-improving-home-this-year/4502571)).
- No lasting penalty for a weak start: signals use a moving window and Roblox
  keeps testing a game with small cohorts ("explore and expand"). Early
  signals start in the first session (FAQ).
- A custom thumbnail is required for Home; default thumbnails are not
  eligible. Reduced exposure for: titles that lead with giveaways/Robux,
  mismatched or misleading metadata, games that look like copies (title or
  visuals). Banner in the Creator Dashboard; appeal via Support.
- Q3 2026 shareholder letter: about 40% of the weekly RFY top 100 games (by
  impressions) were created in the last three months; RFY now uses age-cohort
  data; DAU 138M; age-checked DAU mix 34% under 13, 37% 13-17, 29% 18+; 64% of
  DAU age-checked ([Q3 2026 letter](https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf)).
- Standout Games criteria: novelty (genre mash-ups, deep mechanics, visual
  style); "a copy or reskin of a popular Roblox game is a hard sell"; mobile
  optimisation, R15, events recommended; nominate with gameplay footage and a
  trailer ([Standout Games](https://create.roblox.com/docs/creator-programs/standout-games)).
  Older Today's Picks post: D1/D7 and growth matter, monthly updates,
  "three in four featured games were small or mid-size"
  ([Curation post, 2025-10-13](https://devforum.roblox.com/t/roblox-curation-how-do-we-consider-games-for-today%E2%80%99s-picks/4005089)).
- Roblox's own strategy page: minor updates every 1 to 2 weeks, major every
  2 to 3 months; stage playtests (invite-only, short public test, group beta,
  open beta); early KPIs D1 and playtime; favour repeatable purchases and a
  starter pack; make moments shareable; if you run ads, spend earned Robux
  ([Recommended strategies](https://create.roblox.com/docs/get-started/strategies)).

## 2. The new gate: Roblox Kids (5-8) and Select (9-15), since June 2026

Most important launch fact. Source: [Kids and Select docs](https://create.roblox.com/docs/en-us/production/publishing/kids-and-select.md)
(read 2026-12-06), [newsroom 2026-04-13](https://about.roblox.com/newsroom/2026/04/introducing-roblox-kids-and-select-accounts).

- Kids accounts see Minimal/Mild games; Select see up to Moderate; users who
  have not age-checked are treated as Select (self-declared 9+) or Kids.
  A new game is first shown only to **age-checked users 16+** (trial phase).
- To reach under-16s the creator (the **group owner** for a group game) needs:
  good standing; ID verification (government ID if 18+, facial age estimation
  if under 18); 2-step verification; the Content Ratings Questionnaire
  (Minimal, Mild or Moderate); and either an active Roblox Plus or Premium
  subscription for 2 consecutive months **or** a one-time refundable fee of
  1,000 Robux per game (refunded 90 days after eligibility; quoted from the
  May 2026 announcement). Expedited review: 50,000 Robux, refundable.
- Evaluation: **100 unique plays by highly engaged, age-checked users within
  60 days** (was 500, then 250; 100 since November 2026). Highly engaged =
  account tenure + playtime in the game + a purchase anywhere on Roblox in the
  last 60 days. Progress: Creator Hub > game > Publish Settings > Manage
  Audience. Social hangouts, free-form drawing and sensitive themes are
  excluded by default.
- Ads Manager has an objective **"Qualify for Kids and Select"** that buys
  highly engaged players and stops at the threshold
  ([Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager)).
- Roblox Plus ($4.99/month, launched 2026-04-30) replaced new Premium sign-ups;
  100,000 existing creators got 6 months of free Plus in April 2026 (check
  Andres's account) ([Plus](https://about.roblox.com/newsroom/2026/04/introducing-roblox-plus-subscription)).
- For us: free text players type (the planned "name your cinema", D-029) must
  be filtered with TextService before others see it.

## 3. Packaging (official)

- Thumbnails 16:9, ideally 1920 x 1080, up to 10 images or videos; keep key
  elements off the bottom (player counts cover it). Thumbnail personalization:
  2 to 5 active thumbnails, average +8.5% qualified play-through rate (some
  +50%); keep several active; test new ones with big updates. Video: 3 uploads
  a month, no voice-over, no music with lyrics, no misleading footage; shift+P
  free camera in a solo playtest
  ([Thumbnails](https://create.roblox.com/docs/production/promotion/thumbnails)).
- Description: the first ~160 characters are the hook (title, genre, unique
  feature); no hashtags or tags; don't list controls
  ([Descriptions](https://create.roblox.com/docs/production/publishing/descriptions)).
- Experience Betas (Dec 2025): test with a select audience before launch; not
  shown on Home ([weekly recap](https://devforum.roblox.com/t/weekly-recap-december-8-december-12-2025/4147197)).

## 4. Ads (official + third-party)

- Ads Manager: objectives Plays, Earnings (limited), Qualify for Kids and
  Select; auto-bid only; cost per play (CPP) reported; daily or lifetime
  budget; Home + Search placements; audiences New/Recent (needs 10k recent
  players)/Lapsed (20k); targeting by location, age, gender, genre, device;
  group games pay with ad credits; campaigns reviewed within 24 h.
- Ad users are excluded from RFY signals and ads never downrank a game (FAQ);
  RFY impressions can drop after a campaign because those players count as
  acquired.
- Third-party claims (unverified, low quality, use only as a rough warning):
  RoWatcher says about 5,000 R$/day for 7 days is a floor and to wait for D1
  above 30% ([link](https://rowatcher.com/news/roblox-ads-in-2026-the-minimum-budget-that-actually-works)).
  Deconstructor of Fun interview (Apr 2026): ads "cost less than a penny per
  user", use them to bootstrap, not as the growth engine
  ([link](https://www.deconstructoroffun.com/blog/how-to-build-a-real-business-on-roblox-in-2026)).

## 5. Social and retention tools (official)

| Tool | Facts | Source |
| --- | --- | --- |
| Experience notifications | 13+ opted-in users; `ExperienceNotificationService:PromptOptIn()` (standard text, once per 30 days); 1 per user per day; needs 100 visits; can't gate gameplay on opting in; strings 99 chars | [docs](https://create.roblox.com/docs/production/promotion/experience-notifications) |
| Friend invite rewards | `Player:GetJoinData().ReferredByPlayerId`; banner set in Creator Hub > Engagement > Referral Rewards; game live 1+ day | [docs](https://create.roblox.com/docs/production/promotion/referral-system) |
| Share links | per-campaign links with launchData; daily analytics per channel | [docs](https://create.roblox.com/docs/en-us/production/promotion/share-links) |
| CaptureService | `PromptShareCapture(content, launchData, ...)` shares a screenshot/clip with an invite link; video max 30 s | [docs](https://create.roblox.com/docs/reference/engine/classes/CaptureService.md) |
| Events + update announcements | max 10 events; updates 60 chars, once every 3 days; Trending Events needs 1,000 RSVPs | [docs](https://create.roblox.com/docs/production/promotion/experience-events) |
| Moments | clip feed, one tap to join; Moments tab live across most of the US (Q3 2026); 16+ age-checked | [newsroom 2026-07-28](https://about.roblox.com/newsroom/2026/07/moments-new-homepage-unlocks-gaming-for-all) |
| Group prompt | `GroupService:PromptJoinAsync(groupId)` (client) | [docs](https://create.roblox.com/docs/en-us/reference/engine/classes/GroupService) |
| Off-platform links | only through the Social Links feature, for age-checked 16+; no URLs in game | [Community Standards](https://about.roblox.com/en-au/community-standards) |
| Private servers | free or paid; Plus subscribers get paid ones free and the creator earns up to 100 R$ per subscriber a month | [docs](https://create.roblox.com/docs/production/monetization/private-servers.md) |
| Funnels | `AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)` from the server, published games; up to 10 funnels | [docs](https://create.roblox.com/docs/production/analytics/funnel-events) |

## 6. Benchmarks (GameAnalytics 2026 report, 500+ games, Aug 2025-Jul 2026)

D1 median 10.3% (p99 22.2%); D7 1.6% (p99 9.1%); D30 0.5%; session per game
median 9.8 min, p75 12.0, p90 14.7; daily playtime per player median 22.4 min;
payer conversion 3.8%. Devices (share of players): mobile + PC 44%, PC only
40.8%, mobile only 11.6%, any console 3.7%
([report](https://www.gameanalytics.com/reports/2026-roblox-report)).

## 7. Phones (official)

- [Test on hardware](https://create.roblox.com/docs/en-us/performance-optimization/test-on-hardware):
  Android is about 65% of a typical game's players; about 60% of them have
  2-4 GB RAM; over half of Roblox players use devices scoring 10k-20k on
  Passmark. Example low-end test phones: Infinix Smart 9, Moto G05, Oppo A18,
  Fire HD 10 (2023). Run 10-15 min of play to see thermal throttling. Tools:
  F9 Developer Console (Memory tab), Ctrl+Alt+F6 MicroProfiler dumps on the
  device, Performance Stats overlay; Device Simulator does not simulate CPU,
  GPU or memory.
- [Improve performance](https://create.roblox.com/docs/performance-optimization/improve):
  shadows are off below quality level 4; most textures 512 or less (1024 is 4x
  the memory of 512); avoid stacked partial transparency; CastShadow off on
  small/moving parts; CanCollide/CanTouch/CanQuery off where unneeded; Box
  collision for small parts; humanoids: disable unused states, static NPCs use
  an AnimationController, play NPC animations on the client, pool NPC models,
  spawn NPCs only near players; tween and make effects on the client.
- [Design for performance](https://create.roblox.com/docs/performance-optimization/design):
  draw distance at least 500 studs even at the lowest quality; don't change
  visuals from SavedQualityLevel; keep ReplicatedStorage lean.
- [Performance dashboard](https://create.roblox.com/docs/en-us/production/analytics/performance.md)
  (needs 100 DAU): client fps, crash rate, out-of-memory exits, memory as % of
  device memory, by platform and place version.
- `Lighting.Technology` is superseded by `Lighting.LightingStyle` (Soft =
  stylized, Realistic) and `PrioritizeLightingQuality`
  ([Lighting](https://create.roblox.com/docs/reference/engine/classes/Lighting.md)).
  docs/03's "Technology = Future" is out of date (and explains why
  `Lighting.Technology` reads as unreadable in Studio, see docs/15).
- SLIM (cloud LOD): `Workspace.EnableSLIMAvatars`, `Model.LevelOfDetail = SLIM`
  for static models in a published, streaming, Team Create place; not for
  NPCs, Humanoids or runtime-built models
  ([SLIM](https://create.roblox.com/docs/en-us/workspace/streaming/slim)). So it
  does not help our guests or our code-built island/cinemas.
- Input: `UserInputService.PreferredInput` (Touch, KeyboardAndMouse, Gamepad)
  is the current way to pick controls
  ([enum](https://create.roblox.com/docs/reference/engine/enums/PreferredInput.md)).
  HapticEffect works on most iPhone, Pixel and Galaxy phones
  ([HapticEffect](https://create.roblox.com/docs/en-us/reference/engine/classes/HapticEffect.md)).
- Restaurant Tycoon 3's 2025 fixes: shadows off on hundreds of small items,
  collisions off on small decor, lag from currency particles when many sales
  happen in a row, many mobile build-mode tap bugs
  ([RT3 update history](https://rt3.fandom.com/wiki/Update_History)).

## 8. What the repo comparison found so far

- **No phone has been measured.** docs/15 measured only Studio on Andres's
  laptop. The phone step is still open on PRs #18, #19, #20 (3 slices), #21,
  #24, #26 and #28 (all "needs Andres").
- **Place Max Players is 60** (memory, city-island-map.md) while the game has
  6 plots (D-015 PROPOSED, Config.PLOT_COUNT = 6). Must be 6 before any public
  test. Check what a 7th player gets (src/server/Systems/Plots.luau) next.
- **Guests** are server-simulated R15 Humanoids (GuestNpcs.luau: network owner
  server, a few states disabled, anchored when seated, hair as the only
  accessory, Highlight only on rare guests), about 5k triangles and 186
  instances each; animations switch on the server. The biggest phone lever
  if the phone test fails: client-drawn guests [Release].
- **Lighting**: docs/03 recipe uses `Technology = Future` (superseded); docs/15
  says DepthOfField + SunRays are on (two of three post effects).
- **Input**: BuildController.luau:907 detects touch as `TouchEnabled and not
  MouseEnabled`; PreferredInput is the modern way.
- **Effects**: ServiceFxController skips effects farther than 150 studs, but
  has no cap on how many "+$" pops play per second when staff sell fast (RT3's
  particle lag).
- **Streaming**: on, target radius 1,024 studs, which covers the whole island,
  so phones hold all 6 plots; "Other cinemas: Hide" (docs/05 section 8) is
  planned but Settings is not built.
- **Docs**: Game Vision section 4 has "Weekly update rhythm and short-form
  video" as [Release]; the research says a gameplay video and 2-5 thumbnails
  belong in the launch package ([MVP]): flag as a change for Andres.
- Not checked yet: CastShadow/CanTouch/CanQuery on build item parts
  (BuildItems.luau), CanvasGroup use in Kit, Plots.luau with a 7th player.

## 9. Plan for the final doc (next session)

Outline: 1 summary (top 5); 2 how discovery works and what it means for us;
3 Kids and Select gate and our plan; 4 packaging (title, icon, 5 thumbnails,
trailer, description); 5 launch phases with exit criteria (friends test,
Experience Beta, public launch + Kids/Select qualification, live updates);
6 social/retention tools tagged; 7 ads rule (no Plays ads before D1 >= 15% in
beta; first spend = Qualify for Kids and Select if friends can't reach 100);
8 phones: device mix, gaps, levers table; 9 mobile gameplay UX; 10 KPI targets
table (D1 >= 15%, D7 >= 4%, session >= 14 min, funnel steps); 11 changes to
earlier docs/decisions (flag explicitly); 12 prioritized action table with
tag, owner, effort, expected score; 13 questions for Andres; PROPOSED
decision block (D-number left to the logger: floors takes D-037).

Draft priorities (expected 1-10 score for "makes the game popular"):

| # | Action | Tag | Score |
| --- | --- | --- | --- |
| 1 | Kids and Select readiness: owner ID + 2FA, questionnaire, Plus 2 months or the 1,000 R$ refundable fee, plan 100 highly engaged plays | [MVP] | 9 |
| 2 | Launch package: unique title, icon, 3-5 thumbnails (personalization), 30-60 s gameplay video, 160-char hook | [MVP] | 8 |
| 3 | Real phone test on a 2-4 GB Android + Andres's phone, 15 min, busy plots; clear the open phone steps; add a phone row to docs/15 | [MVP] | 7 |
| 4 | Onboarding funnel analytics (guide's 5 steps, first land, first hire) | [MVP] | 6 |
| 5 | Max Players 6 (D-015) | [MVP] | 5 |
| 6 | Cheap phone levers: Other cinemas Hide, DepthOfField off, LightingStyle in docs/03, PreferredInput, sale-effect rate cap, CastShadow/collision off on small parts | [MVP]/[Release] | 5 |
| 7 | Friend invite rewards, share links per channel, share a Legendary capture | [Release] | 7 |
| 8 | Notifications with offline earnings (D-023), events and update posts, weekly small updates | [Release] | 6 |
| 9 | Standout Games nomination with the trailer | [Release] | 5 |
| 10 | Client-drawn or cheaper guests if the phone test fails | [Release] | 6 |
| 11 | Ads: Plays tests only after D1 >= 15% | [Release] | 5 |
| 12 | Haptics, localization check (Spanish, Portuguese), private servers, AFK screen without 3D rendering, a repeatable non-pay-to-win purchase (needs Andres) | [Release]/[Post-release] | 3-5 |
