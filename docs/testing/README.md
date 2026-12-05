# Test logs

Every pull request that changes the game gets tested in the DEV place before
or right after it merges, and gets a log here (rule from Andres, 2026-12-05,
D-024). Each log records what was checked, what happened, what is still rough,
and an honest **score from 1 to 10 for how much the feature makes the game good
and popular**.

All scores, and what each score means, are on one scoreboard:
[docs/FEATURE_SCORES.md](../FEATURE_SCORES.md). Each log is linked from there.

## How a test is run

1. The PR's code is loaded into the DEV place ("cineMAtycoon") through
   Studio's MCP connection, and every script is checked byte for byte against
   the GitHub files (length and checksum).
2. Claude plays it solo in Studio: walks to counters and signs, presses and
   holds E, types the dev commands, and reads the results from the server and
   client (cash, save data, effects, animations, Output).
3. Andres runs the 2-player check (Studio's local server with 2 players),
   because the extra test windows cannot be driven remotely.
4. The place is saved after each test. Publishing is always a human decision.

## Adding a log

1. Copy the template below into `docs/testing/PR-NNN-short-name.md`, where NNN
   is the PR number with three digits (PR #12 is `PR-012-...`).
2. Add one row to the scoreboard in [docs/FEATURE_SCORES.md](../FEATURE_SCORES.md).
3. Paste the score line into the PR description.

Plans (PRs with documents only) have nothing to play, so they get no log and
no score.

## Template for a new log

```markdown
# PR #N: title

| | |
| --- | --- |
| PR | link |
| Code tested | branch @ commit |
| Tested | date, by whom, solo / 2 players |
| Result | Pass / Fail |
| Score | X/10: one-line reason |

## Checks
| Check | Result | Evidence |

## Problems and rough edges

## Score
```
