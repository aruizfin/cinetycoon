# Guest outfits

**D-062, [MVP].** Common guests wear real Roblox clothes: a shirt, trousers,
a face and hair from 30 free items made by Roblox. Item 2 of the MVP gap
list (2026-12-24): until now the outfit lists in `Config.GuestOutfits` were
empty, so every Common guest was a bald figure in two flat colours.
Andres picked the 30 items on his card "Yes, use these 30" (2026-12-24
02:39 UTC). No save change. One PR, one Studio test log on a test store.

The picture he chose from (catalog thumbnails, each item's figure colours,
rough shirt and trouser mixes, and the items left out) is
`/mnt/project-files/guest-outfits/outfits-sheet-v1.jpg`; the catalog details
of every item checked are in `checked-items.json` next to it.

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
  shoes, a face, and in 9 cases out of 10 hair (from a buzz-cut brown to a
  red mane, braids or a beanie).
- A guest keeps their outfit for the whole visit. The same guest number
  always gets the same outfit, so the person and the seated figure that may
  take their seat (D-055) match.
- Mixes: 9 shirts x 7 trousers x 4 faces x 11 hair choices (10, or bald) x
  5 skin tones = 13,860 looks, before height and width.
- A seated figure (9 still blocks) can't wear a printed shirt, so it wears
  the outfit's colours: the shirt's on the torso and arms (bare forearms for
  short sleeves), the trousers' on the legs (bare shins for shorts), the
  shoes', the face its person wears, and a cap of its hair (section 5).
- Staff keep their uniform colours and now get a face and hair too.

## 3. The rules

| Rule | Why |
| --- | --- |
| Only items made by Roblox (creator id 1), free (price 0). Faces are Roblox's own and off sale; an avatar built in code can still wear them | No creator can take an item down or change it under us, nothing anyone paid for is handed out, and no brand or famous character slips in (D-011) |
| Classic shirts (asset type 11), classic pants (12), faces (18), hair (41) only. No layered clothing (64 to 67), no hats yet | Classic clothes cost no triangles; layered clothing is a mesh with a cage per item and is the priciest thing an avatar can wear |
| 20 to 30 items in all, at least 4 of each kind (30: 9 shirts, 7 pants, 4 faces, 10 hair) | The Vision's section 6; `GuestOutfits.spec` checks it |
| One accessory per guest at most: the hair | The brief said at most 1, the Vision 1 to 2; each accessory is a mesh on a phone. A second (hats) is [Release] if the phone test shows room |
| 1 guest in 10 is bald (`hairShare = 0.9`) | Variety, and 10% fewer hair meshes |
| The outfit comes from the guest's id (`Audience.lookFor`) | Person and figure match without sending anything to clients |
| If the outfit can't load, the guest comes in plain colours, and so does their figure | A guest never fails to appear because Roblox couldn't load a shirt |

Left out on purpose:

| Item | Why |
| --- | --- |
| 4047884046, 4047884939, 4047886060 | 2019 copies of the Guitar Tee, the I <3 Pizza shirt and the Teal Shirt |
| 382537569 Black Jeans | A fourth pair of black jeans |
| 451220849 Lavender Updo, 376548738 Brown Charmer Hair, 3814474927 Cool Side Shave | Spare hair: each goes in if a chosen hair is too heavy on a phone (section 6) |
| Layered clothing (for example Zip Hoodie 7192553841, Basic T-Shirt 9112474888, Casual Sweats 6984763785) | Asset types 64 to 67: meshes |

## 4. The 30 items

Colours are what a seated figure paints, picked from each item's catalog
picture (its main area), and checked in Studio at the swap from person to
figure (section 8). "Long" sleeves cover the forearms; "shorts" leave the
shins bare.

| Kind | Id | Name | Figure colour (RGB) | Shape |
| --- | --- | --- | --- | --- |
| Shirt | 398634295 | Pastel Starburst Top with Gray Jacket | 111, 112, 119 | long |
| Shirt | 382537085 | I <3 Pizza Shirt | 46, 61, 75 | long |
| Shirt | 382538059 | Green Jersey | 28, 58, 35 | short |
| Shirt | 398633584 | Denim Jacket with White Hoodie | 116, 137, 156 | long |
| Shirt | 382538295 | Guitar Tee with Black Jacket | 30, 30, 30 | long |
| Shirt | 144076436 | Grey Striped Shirt with Denim Jacket | 15, 54, 73 | long |
| Shirt | 382537702 | Teal Shirt | 14, 166, 130 | short |
| Shirt | 398635081 | Blue Plaid Shirt | 53, 60, 108 | short |
| Shirt | 144076358 | Blue and Black Motorcycle Shirt | 26, 26, 25 | short |
| Pants | 398633812 | Black Jeans with White Shoes | 20, 20, 20; shoes 210, 210, 210 | long |
| Pants | 398635338 | Ripped Skater Pants | 18, 18, 18; shoes 21, 197, 207 | long |
| Pants | 398634487 | Beautiful You Jeans | 44, 57, 72; shoes 190, 190, 190 | shorts |
| Pants | 382537950 | Jean Shorts with White Shoes | 36, 41, 51; shoes 220, 215, 225 | shorts |
| Pants | 382538503 | Black Jeans with Sneakers | 34, 34, 34; shoes 36, 66, 60 | long |
| Pants | 382537806 | Jean Shorts | 54, 78, 106; shoes 20, 20, 20 | shorts |
| Pants | 144076760 | Dark Green Jeans | 24, 32, 28; shoes 18, 18, 18 | long |
| Face | 144075659 | Smile | | |
| Face | 86487700 | Man Face | | |
| Face | 86487766 | Woman Face | | |
| Face | 7699174 | Silly Fun | | |
| Hair | 62234425 | Brown Hair | 90, 74, 51 | short |
| Hair | 63690008 | Pal Hair | 122, 71, 22 | short |
| Hair | 376524487 | Blonde Spiked Hair | 192, 154, 48 | short |
| Hair | 376526888 | Straight Blonde Hair | 200, 176, 74 | long |
| Hair | 376527350 | Black Ponytail | 38, 38, 46 | long |
| Hair | 2956239660 | Belle Of Belfast Long Red Hair | 200, 64, 31 | long |
| Hair | 1103003368 | Orange Beanie with Black Hair | 176, 83, 42; back 30, 29, 26 | long |
| Hair | 7193450455 | Curly Afro - Black | 43, 42, 43 | short |
| Hair | 3814476174 | Colorful Braids | 74, 62, 52 | long |
| Hair | 451221329 | True Blue Hair | 42, 55, 120 | short |

All 30 (and the 7 left out) were checked through Roblox's catalog on
2026-12-24: creator Roblox, price 0; shirts, pants and hair on sale, faces
off sale.

## 5. Seated figures wear the outfit (D-055)

| Part | Colour |
| --- | --- |
| Torso, upper arms | The shirt's |
| Forearms | The shirt's if its sleeves are long, else skin |
| Thighs | The trousers' |
| Shins | The trousers', or skin for shorts |
| Feet | The shoes' |
| Head | Skin, with the face its person wears |
| Hair (new part) | A cap on the head, in the hair's colour: an upright cylinder like the head, 1.32 wide and 0.42 tall, sitting a little back. Long hair adds a panel down the back of the head, its top level with the cap's (the beanie's panel is its black hair) |

- **The face.** A figure's face decal shows the same picture as its person's:
  the server reads the face's texture off the first person built with that
  face and gives it to later figures. Until a person with that face has been
  built in the server (rare: the first guests of a server are people), a
  figure smiles Roblox's classic smile.
- **Plain colours.** If a guest came in plain colours (their outfit didn't
  load), their figure does too, with the classic smile and no hair.
- A figure doesn't show a shirt's print (a logo, stripes, a zip). From the
  tycoon camera the colours carry it.

## 6. Costs

| What | Cost | Notes |
| --- | --- | --- |
| Shirts, pants, faces | 0 triangles | Pictures on the body. Each item's picture loads once per client and is shared by everyone wearing it: 20 pictures for the 9 shirts, 7 pants and 4 faces |
| Hair | A mesh per guest: **not measured yet** | The Studio test measures each of the 10 (with and without, `Stats.SceneTriangleCount`). A hair over 2,000 triangles close up is swapped for a spare (section 3) |
| A figure's hair | 108 triangles (the cap), 120 with long hair | A figure was about 230 triangles (450 with its snacks); now about 350 with hair |
| Building a guest | One `CreateHumanoidModelFromDescriptionAsync` per guest, as before | It now loads up to 4 items; if it throws, a second build in plain colours |

The budget (docs/15): one full cinema under 200k triangles in view, the
busiest view of the map under 350k. PR 57 measured a full 4-screen cinema at
about 170k: the 20 drawn people about 102k, 76 figures about 34k, the
building the rest. Hair adds about 0.9 x 20 x the average hair to the people
and about 9k to the figures (76 caps). So **the average hair must stay under
about 1,000 triangles in view** for a full cinema to stay under 200k.
Roblox lowers a mesh's detail with distance, so the cost from the tycoon
camera is lower than close up: the test measures both.

The Vision's "test 40 guests on a phone" stays Andres's (a real phone);
Studio measures triangles and frame time.

## 7. Code map

| File | What |
| --- | --- |
| `src/shared/Config.luau` | `GuestOutfits`: the 30 items with their figure colours and shapes (`ShirtItem`, `PantsItem`, `FaceItem`, `HairItem`), `hairShare`, skin tones, and the plain colours (used when a list is empty or an outfit can't load) |
| `src/shared/Logic/Audience.luau` | `lookFor(guestId, sizes)`: a guest's look from their id (skin, shirt, pants, height, width, face, hair, bald roll); `figureParts(look, hair)`: the figure's parts with their paint (`skin`, `shirt`, `sleeves`, `pants`, `shins`, `shoes`, `hair`, `hairBack`) and the hair cap and panel |
| `src/server/Systems/GuestNpcs.luau` | `makeDescription(look, plain)`: the guest's `HumanoidDescription`; `createModel`: dressed first, plain if that throws; `faceTextures`: the face pictures read off people; `buildFigure` and `entry.plain`: a figure dressed like its person |
| `src/server/Systems/SeatedFigures.luau` | `colorOf(look, paint, plain)`, `hairStyle`; `build(look, name, root, group, face, plain)` makes the cap and panel with the head's cylinder mesh |
| `src/server/Systems/Staff.luau` | Staff keep uniform colours and get a random face and hair; plain if that fails |
| `tests/GuestOutfits.spec.luau` | The lists: 20 to 30 items, at least 4 per kind, unique ids and names, colours and shapes present, no "Roblox" in a name, `hairShare` sane |
| `tests/Audience.spec.luau` | `lookFor` (same id same look, every item used, the bald share, plain colours when lists are empty) and the figure's paint, cap and panel |

To change the list: edit `GuestOutfits` in `Config.luau` (each item needs
its id, name and figure colour; shirts `long`, pants `shoes` and `shorts`,
hair `long` and optionally `back`), keep 20 to 30 items, and run the tests.
docs/04 section 4 says how to pick items.

## 8. Known limits and next steps

- [MVP] Measure the hair in Studio and swap any heavy one (section 6).
- [MVP] Check each figure colour against its person at the swap, and tune
  the colours in Config.
- [Release] Hats or glasses as a second accessory on some guests, if the
  phone test shows room.
- [Release] More items, and seasonal outfits (scarves in winter), once the
  list proves itself in playtests.
- [Release] Layered clothing only if Roblox's own costs drop: it is the
  costliest thing an avatar can wear.

## 9. Test plan (Studio, on a test store)

On `PlayerData_outfits1` (a fresh store, never `PlayerData_v1`), with
Andres's card "Test, then show me first" (2026-12-24 02:39 UTC): no merge
until his next yes.

| # | Step | Pass when |
| --- | --- | --- |
| 1 | Copy the 5 scripts (Config, Audience, SeatedFigures, GuestNpcs, Staff); point `PlayerData` at the test store | Every script equal by length and checksum |
| 2 | Lineup: `/showcase`, let guests come in; screenshots of a line and a full room | Every item loads (no "could not dress" warning), clothes sit right, shorts show bare shins |
| 3 | Hair cost: each of the 10 hairs, close up and from the tycoon camera, with and without | Under 2,000 triangles close up each, average under about 1,000 in view; else swap for a spare |
| 4 | Full cinema: `/showcase`, `/staff 10`, every seat sold | Under 200k triangles in view, frame time as in PR 57 |
| 5 | The swap from person to figure: screenshots just before and after | Same colours (torso, arms, legs, feet, hair), same face, no blink |
| 6 | Figures close up, each hair shape | The cap sits on the head, the long-hair panel behind it, nothing floats or sinks |
| 7 | Plain fallback: a bad shirt id in Studio only | The guest and their figure come in plain colours with one warning; put the id back |
| 8 | Hire staff | Uniform colours, a face and hair |
| 9 | Output | No game errors |
| 10 | Put Studio back | Byte-exact as found, the store it had, Edit mode |
| 11 | Phone, 2 players | Andres's |

DECISION: D-062: Common guests wear 30 free Roblox-made items (9 classic shirts,
7 classic pants, 4 faces, 10 hair), at most one accessory (the hair), 1 in 10
bald; a guest's outfit comes from their id, and their seated figure wears its
colours, face and a cap of hair.
