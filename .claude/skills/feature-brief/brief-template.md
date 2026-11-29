# <Feature name>: brief

> One feature, one branch, one PR (`feature-delivery.md`). Mark guesses `(default)`. Delete a line that does not apply, never leave it blank.

## Job
One sentence: who can do what afterward.

## Scope
- In:
- Out (goes to the Inbox, not this PR):
- Next version (leave room, no code):

## Audience and tier
Everyone / admin / paid. Flag: yes or no. Limit and upgrade trigger if capped.

## Done when
3 to 7 observable lines. Each ends with its evidence (test name, screenshot, measurement, "owner tries on device").
1.
2.
3.

## Decisions made
| Question | Decision | Source (owner / default / DECISIONS.md) |
|---|---|---|

## States and edge cases
Empty, first run, loading, error, offline, over the limit, old data, undo, two devices.

## Data
Tables, columns, migration (expand/contract), export, delete, backup round-trip. "None" if none.

## UI
Screen, component, copy, phone and desktop, light and dark, accessible names. Hands-off areas respected.

## Browser capabilities
APIs used (camera, notifications, clipboard, share, install, offline); header, CSP, manifest or service worker changes; the test that pins them; the real-device check. "None" if none.

## Files touched
Contract this feature needs first (type, route, table; "none" if none): if two tasks share it, it is its own small PR and the rest wait for it (`parallel-agent-structure.md`).

| File | Create / modify | Why | Shared file? (registry line named) | Open PR overlap | Wave |
|---|---|---|---|---|---|

Wave 1 tasks share no file; a later wave waits only for the task whose file it needs. A file outside this table means stop and update the row, not edit quietly.

## Cost and risk
Running cost (and at 10x), new dependency or vendor (each package: owner approval and `dep-vet` result, `dependency-security.md`), debt rating, how it is switched off, kill criteria.

## Tests and docs
- Tests: unit, e2e spec file, real device.
- Docs: feature map, `ux/`, `data/`, DECISIONS, CHANGELOG.

## PR plan
One PR. (If split: the reason from `feature-delivery.md` and the pieces.)

## Open questions
None at the Ready gate.
