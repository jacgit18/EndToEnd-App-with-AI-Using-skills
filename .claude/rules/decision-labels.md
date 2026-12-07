# Decision labels (applies to every project; owner, 2026-11-24)

The owner defaults to Claude's recommendation on most decisions, because there are many and choosing each one is tiring. So every decision put to the owner carries two labels that say how much attention it deserves. A decision with no labels is not ready to be asked.

## The two labels

**Load-bearing: yes, no, or partly.** Does other work get built on top of it?
- `yes`: later code, data, docs or decisions depend on it (schema, data units, auth model, public routes, URL shapes, dependency or vendor choice, money handling, file layout many files import).
- `partly`: some work depends on it, but it can be swapped behind one seam.
- `no`: nothing depends on it (wording, a default value, a label, an internal name used in one file, ordering).

**Undo cost: one of four.**
- `trivial`: change in minutes, one file, nothing else moves.
- `easy`: change in an hour or one small PR; no data or users affected.
- `costly`: needs a migration, a multi-file refactor, or touches data that already exists; say what it touches.
- `one-way`: cannot be undone, or only with real loss (data deleted, a secret exposed, a published URL or token, a deploy to production, money moved, a paid commitment).

Add one line: **what it would take to change later** (for example "new migration plus rewrite of 6 queries").

## How to present

- Put the labels first, right next to the recommendation, in the option description or the line above the question: `Load-bearing: yes. Undo: costly (new migration, 19 tables). Recommend A.`
- Attention guide, stated in the first line when it matters: **load-bearing yes or undo costly/one-way means stop and read; load-bearing no and undo trivial/easy means accept the default.** Say "safe to accept the default" outright for the second kind.
- Give each option its own undo cost when options differ. If they do not, one line covers all.
- When several decisions arrive together, order them by attention needed (load-bearing and hard-to-undo first) and group the safe-to-default ones into a single line the owner can accept at once.
- Mark a decision `Load-bearing: yes` honestly. Do not inflate; the labels only help if most decisions read `no` and `trivial`.
- Applies to: `AskUserQuestion`, questions in feature briefs and planning passes, option lists in ADRs and `DECISIONS.md` rows, and any "which do you want?" in chat.
- Briefs and `DECISIONS.md` rows record the two labels beside the owner's pick, so a later session knows which choices are foundations.

## Template

| Decision | Load-bearing | Undo cost | Change later by | Recommend |
|---|---|---|---|---|
| Money stored as numeric(18,2) | yes | costly | migration plus rewrite of money module callers | A |
| Button label wording | no | trivial | edit one string | A |

Enforcer: advisory. Candidate: a check in the `feature-brief` question bank that every question carries both labels. Add it if an unlabeled decision reaches the owner twice.
