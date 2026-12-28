# PR #117: A handmade look for everything on the screen ("Prop Cupboard")

| | |
| --- | --- |
| PR | [#117](https://github.com/aruizfin/cinetycoon/pull/117) |
| Follows | Andres's beta playtest of 2026-12-27: "I think the HUD is really still a little bit AI made. You have to work with Blender and use your 3D power to make the game look better" |
| Tag | [Release] |
| Code tested | `claude/project-thread-osh2wn`: `Ui/Kit`, `Ui/Theme`, `Logic/Skin`, `Logic/IconAtlas`, `Shared/Fonts`, every HUD screen, the prompts in your cinema (`Ui/PromptKey`), the signs of the cinema and the town |
| Decision | D-104, PROPOSED: it replaces the look of D-035. No save change, no new remote, no price or rule |
| Tested | 2026-12-27 and 28, by Claude, **outside Studio**: the test suite in Lune, the game's own screens drawn on 10 screen sizes, and the whole game played by bots on a stand-in for Roblox. Its own Studio test waits for the five pictures (Andres's yes). Without them the code has run in Studio already, inside the staff thread's test (check 17) |
| Result | PASS, 25 of 25. **Its own Studio test: not yet** |
| Score | **8/10, provisional**: The screen now looks made for a cinema: every button, card and icon is a modelled and lit object, what it is made of says what it means, and the words are easy to read on a small phone. Held at 8 because it is judged from pictures only, build mode has the new look but still its old layout, and a nicer HUD makes players trust the game but is not what they come back for |
| Expected score | **8/10**, written down before the Studio test |

## Checks outside Studio

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Whole suite and checks | PASS | 2,827 passed, 0 failed (144 new, for the pieces, the icons, the top row, how big words can be, where a line ends, where a notice lies, how the cash counts, the prompts, which keys are green and the lists that scroll); StyLua, Selene, luau-lsp strict clean |
| 2 | The code knows where each piece and icon is on its picture | PASS | `tests/Skin.spec.luau`, `tests/IconAtlas.spec.luau`, against the art's own lists |
| 3 | A piece always fits what it dresses, from 8 x 8 px to 2000 x 1200 | PASS | `tests/Skin.spec.luau` |
| 4 | No word too small, no button under 44 px, nothing covered or cut off, in 34 screens | PASS | Drawn from the real client code on 10 screen sizes, from the smallest iPhone (568 x 320) to a 1920 x 1080 PC. It found 13 things, all fixed: the "New film" tag lay on the reward's picture, the Shop's cards sat 12 px too far left, speech bubbles had the colour of the paper cards. Looked at all of them once more at the end, 300 pictures, with a new check for what is cut off: 4 more, fixed. The "2x" tag touched the line over the money on the Welcome back card, the clapper board on the "New film!" card had its top cut off, "Name your cinema" touched its icon on the smallest iPhone, and a sliver of the goal's reward showed over the star banner |
| 5 | Without the pictures (not uploaded, or they don't load) every screen still works | PASS | The same shapes in plain colours with the old flat icons; a bot pressed 1,200 things at random on it with 0 errors. Build mode's Copy, Move and Line showed the name of their icon instead of a picture ("copy Copy"): they have a stand-in now, and a test looks for one on every icon |
| 6 | The whole game, first ticket to the last goal, on a phone and with a mouse | PASS | All 57 goals on both (51 before #116), with the pieces on, leaving and coming back 12 times: 0 errors, 0 warnings. Played again on the newest code |
| 7 | Anything pressed at random, a new cinema and a full one, leaving and coming back | PASS | 31 runs, phone and mouse, 14,100 presses and taps. The first runs found a real fault: a button its own tap removes (build mode's Move, Sell, Cancel) was drawn again a moment later, which would have kept it in memory for good. Fixed; 0 errors since |
| 8 | Nothing piles up in memory while somebody plays | PASS | A full cinema for 9 minutes with somebody pressing everything: what grows is the same short list as on main (guest prompts, trash), and nothing of the new pieces is in it. They keep about 500 more event connections open from the start (1,488 against 964), and that number stays |
| 9 | Fewer things to draw than before | PASS | iPhone 14, objects and outlines: HUD 134 and 24, now 108 and 15; Upgrades 402 and 86, now 372 and 62; Shop 253 and 56, now 156 and 21; Settings 326 and 73, now 237 and 34 |
| 10 | Every button still does what it did | PASS | The bots play by pressing the game's own buttons; no handler changed |
| 11 | The town's signs and the guests' names fit their places in the new letters | PASS | The town drawn from the map's own code (`tools/island-render`): CINE stands whole under the tower's crown, which hid half of the C ([picture](../img/town-tower-cine.jpg)). Every guest's name comes out as tall as before, worked out from the fonts |
| 12 | A second look at every screen with fresh eyes, for what still gives a machine away | PASS | Three things, all fixed. The cash was 104 px right of the middle on a PC, because Roblox's own buttons push our top strip aside. Words with the same job had different sizes: "Buy $40" half again as big as "Add $25,000" next to it (a menu used up to 16 sizes at once, now 9 to 13). Long prices filled their key from end to end |
| 13 | How it moves: 31 seconds of play filmed from the real client code, on a PC and on an iPhone 14, looked at frame by frame (Welcome back, a sale, three buys, a goal, Settings, a new star, a new film) | PASS | Still pictures had hidden 12 things, all fixed. The cash jumped up before its coins had left. A Buy key flashed grey after each press, and a new level changed without a sign (these two are in the Upgrades and Staff cards, which go in after #114). Menus and banners faded like a web page. Things held by a corner slid sideways as they popped. A key hardly moved under the mouse. A goal's check and a new star were just there, and the star banner covered the star at once. The green light of a goal done hardly showed on its dark plate. The goal came back on top of a menu still closing |
| 14 | Build mode, drawn in 20 of its states on the 10 sizes: 200 pictures | PASS | [Before and after](../img/build-mode-prop-cupboard.jpg). It had 10 weak spots, all fixed. The hint and the price over what you hold were thin letters on whatever stood behind them: now on a dark plate, with a line break where a sentence ends. The keys were words alone (now Place, Cancel, Rotate, Copy, Move, Line, Sell and Back have their picture), half of them in capitals. The names on the item cards were 11 px on a phone, now 15, and no longer of three sizes in one row. The cards touched the drawer's gold edge. "Fits a screen" on the land signs was plain green text. A price you can't pay was dark red on a dark plate. The red trash can could hardly be seen on the red Sell key: it is zinc now |
| 15 | The "New film!" and award cards make room for a menu | PASS | 17 of 17 moments right in the whole game on the stand-in: a menu opened while the card is up sends it away at once, and it comes back when that closes only if there was no time to read it. The code before had 6 wrong: the card lay over the menu for 4 and 9 seconds |
| 16 | A notice over an open menu, long and short, over 7 menus and cards on the 10 sizes: 180 pictures | PASS | None cuts the letters on the menu's sign any more: 55 lie right over them, 125 clear of them. The code before cut them in 52 of the same 180: a notice of two lines on every phone, any notice over Upgrades on a wide, low PC window (1530 x 607), and in Studio a short one over Staff on an iPhone 7 |
| 17 | The code in the real Studio, without the five pictures (plain colours and the old icons), inside the staff thread's test of two people per job, on a PC and a simulated iPhone 7 | PASS | No errors in the Output, 59 frames a second in a full cinema. In 10 pictures of theirs the letters, their sizes, the frames, the signs, the keys and the names over heads are as they were drawn here. Three of them (the HUD and the Staff menu on the PC, the Staff menu on the phone) measured against the same screens drawn here: 60 of their 63 words, at most 1.6 px away and as wide as drawn on the PC, at most 2.4 px away and 3% wider on the phone (its picture is only 563 px wide, and three tiny words in it are too blurred to measure). It found three old faults of the menus, all fixed: a click between two cards closed the menu (tried again there with this code: it stays open), and checks 15 and 16 |
| 18 | Every word in every screen, as wide as Roblox really draws it | PASS | The pictures of check 17 show that Roblox rounds a text's size up to a whole pixel of the screen: 20 px on a laptop at 125% comes out as 20.8, so its words are 4% wider. The drawings do the same now. 52 screens on 11 sizes (the ten and the laptop's own window) drawn again, 18,797 words, with the staff cards of the next step on top: none breaks into another line, none is cut, none is wider than its room, nothing new is covered. 118 of them come out 1 px smaller |
| 19 | The prompts you press in your cinema ("Sell ticket", "Serve hot dog + soda", "Clean", "Buy land $750") as our own keys instead of Roblox's black plates | PASS | [The first minute](../img/first-ticket-key.jpg), on a Studio photo of that moment. 34 tests run the real code: a hold to the end, a hold let go too soon, a guest who comes or leaves, a prompt that goes while a finger is on it, and nothing left listening afterwards. The bots now play with these keys: all 51 goals on a phone and with a mouse, 470 presses on them, 0 errors, and 1,450 random presses with 0 errors. Drawn in ten states on the 11 sizes and filmed: nothing small, cut off or crooked. Roblox decides when a prompt shows and when it goes off, as before; the server is the same. How it feels under a thumb is for Studio (step 13) |
| 20 | Joined with what was merged on the evening of the 27th: the slower start (#116), the names over the stars (#112), their new order (#118) and the star photos (#119) | PASS | Every test of all of them, all 57 goals by the bots. A new player's first minutes, the camera's 11 screens and what the Pellicano says, drawn on the 11 sizes: about 200 pictures, 4 weak spots, all fixed. "Snap!" hung over its button's edge on phones: it is one of our keys now, the camera over the word. The photos still to take were see-through boxes like on a web page: they are blank instant photos. Two lines came out at 10 and 12 px on the smallest iPhone, and are shorter and 14 and 15 px now ("It's signed! One more for fun?", "260 more for 3 stars and the Pellicano!") |
| 21 | No word stands alone on a line | PASS | 81 screens on 11 sizes. 170 of the 321 texts that took two lines or more ended with a word alone or began a sentence at a line's end ("Hire a Cashier in the Staff / menu."), in 8 places: notices, the guide, the banner, the Shop, the staff cards, the photo card, the Cinema stars card, a hint. None of 354 now. 18 that had only just fitted on one line take two: Roblox rounds sizes up (check 18), and a word would have dropped off there. It turned up a real fault, too: words in a box with no width would have kept the code that breaks lines busy for ever, and the game would have frozen. It never came to that in the bots' games. Fixed, with a test |
| 22 | The key on a counter makes way for a worker's name (asked for by the staff thread, which saw it in Studio) | PASS | `Ui/PromptKey` stands where the prompt's `UIOffset` says, as Roblox's own key does, and slides there. With #114 on top the key covers a name in 0 of 270 looks at the counters on 6 screen sizes (the staff thread's count) |
| 23 | The notices that stay ("Guests can't reach 4 seats. Tap to show them.") are as big as a finger, too | PASS | Check 4 had missed them: none of its screens showed one. The legendaries thread found it. What a finger hits was as thin as the strip, 34 to 36 px on a phone. It is 44 px now on all 11 sizes, and the strip you see is as thin as before. On 3 sizes such a notice cut the letters on the Upgrades menu's sign: it moves up to the cash's edge there, and none of 110 notices cuts a letter now. Seven tests (`tests/Notices.spec.luau`), which fail on the old code |
| 24 | A third look, for what breaks the look's own rules, at 87 screens of the trial build for the next playtest (this look on the new build mode, staff and starter cinema) | PASS | Two things, both fixed. Six keys that cost nothing were green, though green is only for money: Move, Apply and Floor in build mode, "Save name", "Hang it" and "Place it". They are gold now, like Done. And a menu's list was cut off hard under its sign and at its lower edge, like a web page in a window: while there is more of it that way it slides into a shadow now, as dark as much is hidden, and the next row still shows a little. Twelve tests (`tests/MenuLook.spec.luau`) run the real code for both |
| 25 | The drawings beside the pictures the playtest took of the trial build in Studio (old look, 1530 x 596): the Paint tab, the Upgrades menu, the Staff menu | PASS | Every card, key and line of words sits where it was drawn. The drawings had left out one thing: Roblox's scroll bars, flat grey strips you see half through, one of them across the feet of the paint chips. The drawings have them now, and the look has its own: a slim brass rod in a menu. Build mode's rows have none, they slide into a shadow at their ends like a menu's list. Every list in the game that scrolls gets this from `Kit.scroller`, and a test looks for one that doesn't (5 more tests). The pictures showed a sign too many as well: build mode's warning had a "⚠" from another font beside its bell. The picture says it alone now |

## Studio steps (after the upload)

1. **Output**: play solo on a new save. No warning about a picture that didn't
   load, no error.
2. **The pieces**: the cash ticket, the stars, the goal, the rail. The ends of
   each keep their shape, no seam in the middle, no light rim. The cash
   stands right over the goal, on a PC and on a phone.
3. **Press and hold** a button with the mouse, then by touch on a simulated
   phone: it goes down while held and comes back up. Tab to it with a gamepad:
   it goes down for a moment.
4. **Every menu**: Upgrades, Staff, Shop, Settings, Cinema Stars, the name
   card. The sign is lit, the X closes it, nothing is cut off at the edges.
   The words on a menu's keys are all one size. A click between two cards, on
   a card's name or on the sign leaves the menu open, a click beside it
   closes it.
   A long list slides into a shadow under the sign and at its lower edge
   while there is more of it: swipe it from there, and tap a key half in the
   shadow. Both work. The brass rod beside it goes along; drag it with the
   mouse, too (Roblox's own bar lies there unseen).
5. **The goal**: finish one ("Goal done!", the coins fly to the cash). A goal
   with a film wears the red "New film" tag. During a film it folds to its
   icon.
6. **Notices, the guide, the banner, Welcome back, New film, the award**:
   `/tutorial`, `/legendary`, `/away 60`, `/films next`, `/goals`. Open a
   menu while the "New film!" card is up: it goes at once, and comes back
   when the menu is closed. On a phone a notice over an open menu lies right
   on its sign, or clear of its letters.
   `/photo tricheco`, then open the Staff menu while the star poses: the
   notice is clear of the sign's letters, and a tap right under it opens the
   camera too. Wall a seat in while you build: the same tap flashes it red.
7. **Over the world**: the bubble over a counter and a guest's order while the
   camera moves close and far: the bubble keeps its shape and its tail.
8. **Build mode** on a PC and on a phone: the tabs, the cards (every name one
   size, the star beside "+15" whole), Place, Move, Sell and Cancel with their
   pictures, the "R" and "C" tags inside their key's corner on a PC, the paint
   keys show their colour. The plate under the hint fits its words, with one
   line and with two, and so does the one under the price over a new chair
   and under a wall's total. The land signs: a gold chip with a screen on
   "Fits a screen", a price you can't pay in light red, from near and far.
9. **Signs**: the screen's titles, SOLD OUT, the booths, the posters, the star
   board and the land boards in the new letters. In town: CINE from the plaza
   (all of it under the lit crown), a shop, a street sign, a billboard. The
   name over a Rare and over a star.
10. **Phone sizes**: `iphone_7`, `samsung_galaxy_a06`, `iphone_14`, an iPad
    (docs/testing/README.md, "Phone sizes"). The shoe on the RUN button:
    whole, in the middle, still there after build mode, the button gold while
    running.
11. **Smoothness**: frames per second with every menu opened in turn in a full
    cinema, and the same on main. Andres felt his mouse lag in the beta.
12. **How it moves.** `/away 60`, then Collect: the coins turn over, the cash
    counts up when they land and not before, green, with a pop. Finish a
    goal: the check is stamped, a green light behind the plate. A menu: it
    drops in and its sign goes dark, on, one dip, on; as it closes, the goal
    comes back after it. Earn a star with decorations: the star is stamped
    first, the banner comes down after it and goes back up. With the new
    cards in (#114): buy a level, its bulb pops and the key never turns grey.
13. **The prompts**, with the E, with the mouse and by touch on a simulated
    phone. "Sell ticket" is grey, turns green as a guest arrives, goes grey
    after the last one; SOLD OUT too. Hold "Serve": gold runs to the end, the
    key pops, the snack is served. Let go too soon: "Hold it" for a second,
    nothing served. A finger beside the key, inside 12 px, still presses it.
    "Buy land" on a sign you can't pay is green as far as your cash goes.
    "Clean" on a dirty seat: gone as soon as the seat is clean. Walk away,
    open build mode, switch to the other counter: no key stays behind. "Train"
    on a worker's name still looks as it did. No black plate anywhere.
14. **Reduced Motion** and Effects on Low: the bulbs stay lit, nothing bounces,
    no coins, and the cash still ends on the right number.
15. **Line ends**: a notice of two lines ("Your ticket line is full..."), the
    guide's steps, the star banner on an iPad, the Shop, a staff card. A line
    ends where it does in the drawings, no word is alone, also after turning
    the simulated phone or changing the window's size.
16. **A star on the carpet** (`/legendary tricheco`): Take photo, the camera's
    screen (three blank photos, "3 photos left" on its plate, "Snap!" on its
    key), the card, the Star Wall. With 2 cinema stars, the Cinema stars card
    says what the third one brings.
17. **With a Cashier hired** (once #114 is in), stand at the booth on the
    laptop's window and on an iPhone 7: the name, "Train" and the key are all
    free.

## Problems and rough edges

- **Not seen in Roblox with its pictures yet.** The letters and the layout
  are right there (check 17). How Roblox stretches the pieces (the 9-slice)
  and how it all moves are what it could still show differently.
- **No real phone yet.**
- **Build mode keeps its layout.** It has the whole new look, but its keys
  and its catalog stand where they stood. The building rebuild (D-099) makes
  a new layout, and gets this look as an add-on.
- **Three faults from main are fixed here**, all seen in Studio in the staff
  thread's test: a click on an empty place inside a menu closed it, the "New
  film!" and award cards lay over a menu, and on a phone a notice cut the
  name of the menu in half.
- On the two smallest phones (320 and 360 px high) build mode's hint isn't
  there while the catalog is open with its two rows of tabs: there is no room
  for it. It lay half under the buttons before.
- **The Upgrades and Staff cards are not in here.** They are ready in the new
  look, and go in once the staff pull request (#114) is merged, because it
  changes the same files.
- On a small phone a menu shows about two rows of cards at a time.
- The thumbnails of the game's page show signs in the old letters (SNACKS,
  NOW SHOWING). They are small there, and the new booths (#115) will need new
  pictures anyway.

## Score

**8/10, provisional.** The screen now looks made for a cinema: every button, card and icon is a modelled and lit object, what it is made of says what it means, and the words are easy to read on a small phone. Held at 8 because it is judged from pictures only, build mode has the new look but still its old layout, and a nicer HUD makes players trust the game but is not what they come back for

**What would raise it:** Seen running in Studio and on a real phone with no lag: keeps the 8. The new build mode (D-099) in the same style: about 9.
