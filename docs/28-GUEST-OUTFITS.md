# Guest outfits

**D-062, [MVP].** Common guests wear real Roblox clothes: a shirt, trousers
and hair from 26 free items made by Roblox. Item 2 of the MVP gap list
(2026-12-24): until now the outfit lists in `Config.GuestOutfits` were
empty, so every Common guest was a bald figure in two flat colours.
Andres picked 30 items on his card "Yes, use these 30" (2026-12-24 02:39
UTC); the Studio test took out the 4 faces (they don't show on Roblox's
current default head) and swapped 3 of the hairs for the spares on the same
sheet (section 3). No save change. One PR, one Studio test log on a test
store ([PR-064](testing/PR-064-guest-outfits.md)).

The picture he chose from (catalog thumbnails, each item's figure colours,
rough shirt and trouser mixes, and the items left out) is
`/mnt/project-files/guest-outfits/outfits-sheet-v1.jpg`; the catalog details
of every item checked are in `checked-items.json` next to it. The lineup after
the Studio test is `lineup-after-studio-test.jpg` there.

## 1. Why

- **The crowd is most of what a player sees.** A busy cinema shows 20 drawn
  guests per plot and a seated figure in every other sold seat (D-055). Bald
  people in plain red, blue and yellow read as test dummies; people in jeans,
  hoodies and ponytails read as a Roblox place with players in it.
- **The Vision promised it.** D-012 made Common guests "Roblox-avatar people
  with random outfits from a curated Marketplace list", and section 6 asks
  for 20 to 30 items. The lists were never filled.
- **Creatures stand out more against a normal crowd** (D-012's reason): the
  Pellicano is funnier walking in among people than among dummies.
- **It is cheap.** Classic shirts and pants are pictures wrapped on the body:
  no triangles. Only the hair is a mesh (section 6).

## 2. What the player sees

- Every Common guest walks in dressed: a shirt (a jacket over a tee, a
  jersey, a plaid shirt, a hoodie), jeans, skater pants or shorts with
  shoes, and in 9 cases out of 10 hair (from a side shave to a red mane, an
  afro or a lavender updo). Their face is the default head's own.
- A guest keeps their outfit for the whole visit. The same guest number
  always gets the same outfit, so the person and the seated figure that may
  take their seat (D-055) match.
- Mixes: 9 shirts x 7 trousers x 11 hair choices (10, or bald) x 5 skin
  tones = 3,465 looks, before height and width.
- A seated figure (9 still blocks) can't wear a printed shirt, so it wears
  the outfit's colours: the shirt's on the torso and arms (bare forearms for
  short sleeves), the trousers' on the legs (bare shins for shorts), the
  shoes', Roblox's classic smile, and a shell of its hair (section 5).
- Staff keep their uniform colours and now wear hair too.

## 3. The rules

| Rule | Why |
| --- | --- |
| Only items made by Roblox (creator id 1), free (price 0), on sale | No creator can take an item down or change it under us, nothing anyone paid for is handed out, and no brand or famous character slips in (D-011) |
| Classic shirts (asset type 11), classic pants (12) and hair (41) only. No layered clothing (64 to 67), no hats yet | Classic clothes cost no triangles; layered clothing is a mesh with a cage per item and is the priciest thing an avatar can wear |
| No classic faces (18) | Roblox's default R15 head is now a dynamic head: its face is part of its own texture, so a classic face doesn't show on it (PR 64 Studio test). A face decal stuck on top came out misplaced |
| 20 to 30 items in all, at least 4 of each kind (26: 9 shirts, 7 pants, 10 hair) | The Vision's section 6; `GuestOutfits.spec` checks it |
| No hair over 2,000 triangles close up, and the average about 1,000 | A full cinema has to stay inside the phone budget (section 6) |
| One accessory per guest at most: the hair | The brief said at most 1, the Vision 1 to 2; each accessory is a mesh on a phone. A second (hats) is [Release] if the phone test shows room |
| 1 guest in 10 is bald (`hairShare = 0.9`) | Variety, and 10% fewer hair meshes |
| The outfit comes from the guest's id (`Audience.lookFor`) | Person and figure match without sending anything to clients |
| If the outfit can't load, the guest comes in plain colours, and so does their figure | A guest never fails to appear because Roblox couldn't load a shirt. Roblox dresses a guest even when an id is wrong (the item just doesn't show), so this only happens when the whole build fails, for example when Roblox's avatar service is down |

Left out on purpose:

| Item | Why |
| --- | --- |
| Faces 144075659 Smile, 86487700 Man Face, 86487766 Woman Face, 7699174 Silly Fun | On Andres's card, taken out in the Studio test: they don't show on the default head (above) |
| 62234425 Brown Hair | On the card, swapped out in the Studio test: its texture is gone from Roblox, so it showed black and logged an error per guest wearing it |
| 3814476174 Colorful Braids, 1103003368 Orange Beanie with Black Hair | On the card, swapped out in the Studio test: 2,462 and 2,222 triangles close up |
| 4047884046, 4047884939, 4047886060 | 2019 copies of the Guitar Tee, the I <3 Pizza shirt and the Teal Shirt |
| 382537569 Black Jeans | A fourth pair of black jeans |
| Layered clothing (for example Zip Hoodie 7192553841, Basic T-Shirt 9112474888, Casual Sweats 6984763785) | Asset types 64 to 67: meshes |

The three spares on the sheet (Cool Side Shave, Lavender Updo, Brown Charmer
Hair) took the swapped hairs' places; all three are made by Roblox, free and
on sale.

## 4. The 26 items

Colours are what a seated figure paints: each item's main colours as they
look in the game, matched in the Studio test against guests wearing them,
front and back (the catalog pictures' colours came out about a third too
dark on a figure). "Long" sleeves cover the forearms; "shorts" leave the
shins bare. Hair triangles are close up, from the Studio test.

| Kind | Id | Name | Figure colour (RGB) | Shape |
| --- | --- | --- | --- | --- |
| Shirt | 398634295 | Pastel Starburst Top with Gray Jacket | 174, 167, 159 | long |
| Shirt | 382537085 | I <3 Pizza Shirt | 70, 90, 105 | long |
| Shirt | 382538059 | Green Jersey | 44, 85, 46 | short |
| Shirt | 398633584 | Denim Jacket with White Hoodie | 170, 190, 192 | long |
| Shirt | 382538295 | Guitar Tee with Black Jacket | 52, 46, 42 | long |
| Shirt | 144076436 | Grey Striped Shirt with Denim Jacket | 16, 80, 103 | long |
| Shirt | 382537702 | Teal Shirt | 16, 210, 166 | short |
| Shirt | 398635081 | Blue Plaid Shirt | 48, 62, 140 | short |
| Shirt | 144076358 | Blue and Black Motorcycle Shirt | 38, 32, 30 | short |
| Pants | 398633812 | Black Jeans with White Shoes | 20, 20, 20; shoes 210, 210, 210 | long |
| Pants | 398635338 | Ripped Skater Pants | 18, 18, 18; shoes 21, 197, 207 | long |
| Pants | 398634487 | Beautiful You Jeans | 22, 52, 82; shoes 190, 190, 190 | long (the denim reaches below the knee) |
| Pants | 382537950 | Jean Shorts with White Shoes | 26, 44, 66; shoes 170, 165, 195 | shorts |
| Pants | 382538503 | Black Jeans with Sneakers | 34, 34, 34; shoes 36, 66, 60 | long |
| Pants | 382537806 | Jean Shorts | 100, 124, 152; shoes 20, 20, 20 | shorts |
| Pants | 144076760 | Dark Green Jeans | 24, 32, 28; shoes 200, 200, 205 | long |
| Hair | 3814474927 | Cool Side Shave | 28, 28, 34 | short, 600 |
| Hair | 63690008 | Pal Hair | 148, 98, 28 | short, 1,570 |
| Hair | 376524487 | Blonde Spiked Hair | 208, 170, 40 | short, 590 |
| Hair | 376526888 | Straight Blonde Hair | 214, 190, 84 | long, 1,050 |
| Hair | 376527350 | Black Ponytail | 24, 26, 41 | long, 930 |
| Hair | 2956239660 | Belle Of Belfast Long Red Hair | 173, 43, 26 | long, 1,330 |
| Hair | 376548738 | Brown Charmer Hair | 92, 42, 30 | short, 1,980 |
| Hair | 7193450455 | Curly Afro - Black | 32, 30, 32 | short, 1,000 |
| Hair | 451220849 | Lavender Updo | 190, 150, 215 | short, 1,070 |
| Hair | 451221329 | True Blue Hair | 30, 50, 150 | short, 800 |

All were checked through Roblox's catalog on 2026-12-24: creator Roblox,
price 0, on sale.

## 5. Seated figures wear the outfit (D-055)

| Part | Colour |
| --- | --- |
| Torso, upper arms | The shirt's |
| Forearms | The shirt's if its sleeves are long, else skin |
| Thighs | The trousers' |
| Shins | The trousers', or skin for shorts |
| Feet | The shoes' |
| Head | Skin, with Roblox's classic smile |
| Hair (new part) | A shell over the top, back and sides of the head, in the hair's colour: the head's own round shape (a cylinder lying ear to ear), 1.28 wide and 1.3 across against the head's 1.2, set 0.12 up and 0.12 back, so the face shows from the eyebrows down. Long hair adds a panel down the back of the head to the shoulders (1.1 wide, 1.25 long, 0.25 thick) |

- **The hair's shape.** The plan was a flat cap on top of the head; in Studio
  it read as a hat (or a hot dog) from every side. The shell reads as hair
  from the front, the side and the back.
- **Reactions (D-064).** Figure parts named "Hair..." move with the head when
  a room reacts to a film; the Studio test measured no drift between a head
  and its hair while heads moved up to 0.88 studs.
- **Plain colours.** If a guest came in plain colours (their outfit didn't
  load), their figure does too, with no hair.
- A figure doesn't show a shirt's print (a logo, stripes, a zip). From the
  tycoon camera the colours carry it.

## 6. Costs

Measured in the Studio test with `Stats.SceneTriangleCount` (45 frames per
state, a part hidden with `LocalTransparencyModifier`, the camera under the
head looking up at the sky so hiding it uncovers nothing behind it).

| What | Cost | Notes |
| --- | --- | --- |
| Shirts, pants | 0 triangles | Pictures on the body. Each item's picture loads once per client and is shared by everyone wearing it: 16 pictures |
| Hair | 590 to 1,980 triangles each, 1,092 on average (about 980 a guest, with 1 in 10 bald) | The same at 45 studs as at 6: Roblox doesn't lower these meshes' detail at tycoon distance. A body is about 5,200 |
| A figure's hair | About 110 triangles (the shell), 12 more with long hair | A figure was about 230 triangles (450 with its snacks) |
| Building a guest | One `CreateHumanoidModelFromDescriptionAsync` per guest, as before | It now loads up to 3 items; if it throws, a second build in plain colours |

In a full cinema: the 4-screen showcase in a wide view drew 324k triangles
with the final hair (20 people, 14 figures), of which guests' hair 14.7k and
figures' hair 1.3k: about 5%. The budget (docs/15) is 200k for one full
cinema and 350k for the busiest view; the showcase is about 185k with nobody
in it, so it is over budget whatever the guests wear. That is a building and
scenery question for docs/15, not this decision's. Turning off the hair's
shadows saved about 13% of the hair's triangles, so they stay on.

The Vision's "test 40 guests on a phone" stays Andres's (a real phone);
Studio measures triangles and frame time.

## 7. Code map

| File | What |
| --- | --- |
| `src/shared/Config.luau` | `GuestOutfits`: the 26 items with their figure colours and shapes (`ShirtItem`, `PantsItem`, `HairItem`), `hairShare`, skin tones, and the plain colours (used when a list is empty or an outfit can't load) |
| `src/shared/Logic/Audience.luau` | `lookFor(guestId, sizes)`: a guest's look from their id (skin, shirt, pants, height, width, hair, bald roll); `figureParts(look, hair)`: the figure's parts with their paint (`skin`, `shirt`, `sleeves`, `pants`, `shins`, `shoes`, `hair`, `hairBack`), the hair shell and the long-hair panel |
| `src/server/Systems/GuestNpcs.luau` | `makeDescription(look, plain)`: the guest's `HumanoidDescription`; `createModel`: dressed first, plain if that throws; `buildFigure` and `entry.plain`: a figure dressed like its person |
| `src/server/Systems/SeatedFigures.luau` | `colorOf(look, paint, plain)`, `hairStyle`; `build(look, name, root, group, plain)` makes the shell and panel with the head's cylinder mesh |
| `src/server/Systems/Staff.luau` | Staff keep uniform colours and get a random hair; plain if that fails |
| `tests/GuestOutfits.spec.luau` | The lists: 20 to 30 items, at least 4 per kind, unique ids and names, colours and shapes present, no "Roblox" in a name, no classic faces, none of the swapped hairs, `hairShare` sane |
| `tests/Audience.spec.luau` | `lookFor` (same id same look, every item used, the bald share, plain colours when lists are empty) and the figure's paint, hair shell and panel |

To change the list: edit `GuestOutfits` in `Config.luau` (each item needs
its id, name and figure colour; shirts `long`, pants `shoes` and `shorts`,
hair `long` and optionally `back`), keep 20 to 30 items, and run the tests.
docs/04 section 4 says how to pick items. Match a new item's figure colour
in Studio against a guest wearing it, not from its catalog picture.

## 8. Known limits and next steps

- [Release] Faces: every person wears the default head's neutral face and
  every figure the classic smile, so the face changes at the swap (a few
  pixels from the tycoon camera). Heads with their own expressions could
  give people and figures matching faces, if the phone test leaves room.
- [Release] Hats or glasses as a second accessory on some guests, if the
  phone test shows room.
- [Release] More items, and seasonal outfits (scarves in winter), once the
  list proves itself in playtests.
- [Release] Layered clothing only if Roblox's own costs drop: it is the
  costliest thing an avatar can wear.
- Known edge (PR 44 stand-ins): a seen guest who walks off as an unseen one
  keeps their own look, and so does their figure at the swap; a figure
  rebuilt later from the guest's id would wear that guest's own outfit.
  Rare; left as is.

## 9. Studio test (done)

On `PlayerData_outfits1`, 2026-12-24 04:31 to 05:25 UTC, on top of main plus
PR 62 (reactions), with Andres's card "Test, then show me first": no merge
until his next yes. Result: pass after fixes, **7/10**. Steps, numbers and
pictures: [docs/testing/PR-064-guest-outfits.md](testing/PR-064-guest-outfits.md).

DECISION: D-062: Common guests wear 26 free Roblox-made items (9 classic
shirts, 7 classic pants, 10 hair; no classic faces, which don't show on the
default dynamic head), at most one accessory (the hair), 1 in 10 bald; a
guest's outfit comes from their id, and their seated figure wears its
colours (matched in the game's light) and a shell of their hair.
