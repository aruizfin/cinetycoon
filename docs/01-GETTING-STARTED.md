# 01. Getting started: how we set up like a real studio

Short answer to "do we open a new experience in Roblox Studio, and Blender?":
**yes, both**, but in this order, so the game belongs to the team, every code
change is recorded, and nobody overwrites anybody.

| Tool | Used for | Who |
| --- | --- | --- |
| **Roblox group** | Owns the game and its money, not one person's account | Owner (Andres) |
| **Roblox Studio + Team Create** | Building the world, UI, testing; both of you work in the same place live | Everyone |
| **GitHub + Git** | History of every code change, Pull Requests, automatic tests, bug tracker | Programmer(s); everyone reads Issues |
| **VS Code + Script Sync** | Writing code with autocomplete, linked to Studio | Both |
| **Blender** | Creatures and custom 3D models | Both |
| **Discord (or group chat)** | Daily talk: #general, #bugs, #ideas, #decisions | Everyone |

> **Is Rojo + VS Code + Git worth it for us?** Git and VS Code: **yes**, for
> whoever writes code. Rojo: **no, not now.** Rojo makes the files on your PC
> the "real" game, which fights Team Create, where you build live in
> Studio. Roblox's own **Script Sync** links Studio scripts to files on disk
> and works inside Team Create, so we get Git history without that fight.
> (Decision D-003.) The repo still has a `default.project.json`; it is only
> used by the automatic checks, not for syncing.

---

## Step 1. Accounts (everyone, 10 minutes)

1. Each person has their own Roblox account. Never share passwords.
2. Turn on **2-Step Verification** (Roblox Settings > Security). Some group
   permissions require it.
3. Both: create a free **GitHub** account (Andres has one already).

## Step 2. Create the Roblox group (owner, 100 Robux)

1. Open the [Creator Dashboard](https://create.roblox.com/dashboard/creations).
2. Top-left account switcher > **+** > Create Group > name, logo > **Purchase**
   (costs 100 Robux).
3. In the group: account switcher > **Roles**. Create a role "Developer" whose
   Creation permissions allow editing the group's experiences. Give it to
   your teammate (account switcher > Members).

Why a group: if the game lives on one person's account, and that person quits
or gets locked out, the team loses the game and its Robux. Group-owned
games pay out to the group.

## Step 3. Create the experience (owner)

1. Install Roblox Studio from [create.roblox.com](https://create.roblox.com).
2. Studio > **New** > **Baseplate**.
3. **File > Publish to Roblox As...** > Create new experience > **Creator: the
   group** (not yourself) > Name: "Cinema Tycoon [DEV]" > Create.
4. **Game Settings > Security > Enable Studio Access to API Services**: ON
   (needed so saves work when testing in Studio).
5. **Game Settings > Permissions**: keep the experience **Private** while we
   build. Make sure **place copying is off**.
6. **File > Collaborate** (Team Create) and confirm your teammate can open it.
7. **Game Settings > Places**, the **⋯** next to the place, **Edit**: set
   **Max Players** to **6**. Each player owns one of the 6 cinema plots, so a
   7th player would have nowhere to play (see
   [04-BUILDING-A-PLOT.md](04-BUILDING-A-PLOT.md)).

> We will make a **separate** "live" experience later for players
> ([Release]). The DEV experience is where we break things. Never test risky
> changes in the live one.

## Step 4. GitHub repository (Andres)

1. Done: the private repo [aruizfin/cinetycoon](https://github.com/aruizfin/cinetycoon)
   exists and holds the project.
2. Settings > Collaborators > invite your teammate.
3. Settings > General > Features: turn on **Issues** (bug tracker), and create a
   **Project** board with columns: Backlog, Quick wins, This week, Doing, Review, Done.
4. If we work with Pull Requests: Settings > Branches > add a rule for `main`
   that **requires a pull request** and **requires status checks (CI) to pass**,
   so nothing untested reaches `main`.

## Step 5. Get the code onto your PC (each of you, about 15 minutes)

Claude writes the code, so you only need a way to download it and switch
between versions. No command line needed.

1. Install **GitHub Desktop** (desktop.github.com) and sign in with GitHub.
2. File > Clone repository > `aruizfin/cinetycoon` > pick a folder such as
   `Documents\cinetycoon` > Clone.
3. To get Claude's latest work: **Fetch origin**, then **Pull origin**. To test
   a feature that is not on `main` yet, choose its branch in the
   **Current branch** menu, then pull.

Only if you want to write code yourself later: install VS Code (accept the
recommended extensions in `.vscode/extensions.json`) and Rokit, then run
`rokit install` in the project folder for the format, lint and test tools.

## Step 6. Connect Studio to the code with Script Sync (whoever holds the code seat)

Script Sync keeps Studio scripts and the files in the repo identical.

1. In Studio's Explorer, create these empty Folders:
   - `ServerScriptService > Server`
   - `ReplicatedStorage > Shared`
   - `ReplicatedStorage > Client`
2. Right-click `Server` > **Script Sync > Sync with Directory...** > choose
   the `src\server` folder inside your `cinetycoon` folder. Do the same:
   `Shared` -> `src\shared`, `Client` -> `src\client`.
3. The scripts appear in Studio. Press **Play**: two coloured blocks appear,
   walk up, press **E** on the red one to sell a ticket, then the yellow one
   to serve popcorn. Your cash goes up and the upgrade buttons light up.
4. Type `/cash 1000` in chat to test upgrades fast.

**Testing a new feature from Claude:** in GitHub Desktop, switch to the
branch Claude names (or stay on `main`) and pull. Script Sync copies the new
code into Studio by itself. Press Play and follow the test steps Claude sent.

**Script Sync rules (important):**

- **Don't edit scripts in Studio.** Script Sync writes your edit to disk, and
  GitHub Desktop will then show changed files. If that happens by accident,
  right-click the files in GitHub Desktop > Discard changes. Ask Claude for
  code changes instead.

- **One code seat at a time.** Only the person currently coding has Script
  Sync turned on. Two people syncing the same scripts can overwrite each other.
- **Handing over the code seat:** commit and push, stop Script Sync, say "code
  seat free" in Discord. The next person pulls (`git pull`), then turns on
  Script Sync. If you both want to code at once, one of you takes a
  building, Blender or UI task for that session instead.
- Never put **Tags or Attributes on Script objects**: Script Sync does not keep
  them and can lose data. Put tags on Parts and Models instead.
- Scripts are in Git; **the map, models and UI are not**. They live in the
  Team Create place. Studio keeps their history (File > Version History).

## Step 7. Daily code routine (only if you write code yourself)

```bash
git checkout main && git pull           # start from the latest
git checkout -b feature/cleaning        # one branch per task
# ...edit in VS Code, test in Studio with Play...
stylua src tests && selene src && lune run tests/run
git add -A && git commit -m "Add auditorium cleaning"
git push -u origin feature/cleaning     # then open a Pull Request on GitHub
```

The Pull Request shows a green tick when the automatic checks pass
(formatting, lint, strict type check, unit tests). Someone else reads it,
then merge. Add a line to `CHANGELOG.md` in the same Pull Request.

## Step 8. Blender (both)

1. Install **Blender** (current LTS version) from blender.org.
2. Follow [03-ART-PIPELINE.md](03-ART-PIPELINE.md) for scale, export and import
   settings, the creature rig, and the graphics budget.
3. Keep `.blend` source files in the team's
   [Google Drive folder](https://drive.google.com/drive/folders/1TUfICKCJCiGsHO9CDvnmysoaFq2WDmuq)
   (01 Art > Creatures, Props), not in Git. Git is for code; big binary files bloat it.

## Step 9. Team chat

Make a Discord server with channels: `#general`, `#bugs` (link to GitHub
Issues), `#ideas`, `#decisions` (copy each DECISION here and into the log),
`#builds` (what changed today).

---

## Week 1 done when

- [ ] Group exists, both of you have the Developer role, 2-Step Verification on
- [ ] "Cinema Tycoon [DEV]" is group-owned, private, Team Create on, API access on
- [ ] Repo on GitHub, private, teammate invited, CI shows green
- [ ] Both of you have had Script Sync working once and the greybox loop plays
- [ ] Both have pressed Play and sold a ticket
- [ ] Both have Blender installed, and one of you has exported a test cube into Studio
- [ ] You have read the 3 rules in [02-STUDIO-PROCESS.md](02-STUDIO-PROCESS.md) and set up the board with a "Quick wins" column
