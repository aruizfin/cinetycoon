## What changed
<!-- One or two sentences. Link the task or bug: Closes #12 -->

## Tag
- [ ] [MVP]
- [ ] [Release]
- [ ] [Post-release]

## How I tested it
- [ ] Played it in Studio (Play Solo)
- [ ] Tested with 2 players (Test tab > Clients and Servers)
- [ ] Tested on a phone or the mobile emulator, if it touches UI
- [ ] Added or updated unit tests, if it touches money, saves or rules

## Test log and score
<!-- After the Studio test (D-024). Plans with documents only: write "Plan, not scored". -->
- Test log: `docs/testing/PR-NNN-short-name.md`
- Score: X/10: one-line reason (how much this helps make the game good and popular)

## Checklist
- [ ] Every new script starts with `--!strict`
- [ ] Client sends requests only; the server checks and decides
- [ ] Save format changed? Bumped `ProfileSchema` version and added a migration + test
- [ ] Added a line to CHANGELOG.md under "Unreleased"
- [ ] New design decision? Added it to DECISION_LOG.md
- [ ] Tested feature? Added its row to docs/FEATURE_SCORES.md
