# XL repro — T3 handoff submodule budget

Companion to **pingdotgg/t3code#52796**. 25 gitlinks: one 2 GB fixture plus 24 copies
of a 60k-file fixture, all landing on the single shared **120 000 ms** deadline that
`HandoffGit.checkOutAndVerifySubmodules` derives from the literal `12e4`.

## Replay it without T3

```bash
git clone https://github.com/calltelemetry/t3-handoff-submodule-repro-xl && cd $_
scripts/replay-120s.sh                       # expect FAIL, mid-list
BUDGET_MS=1200000 scripts/replay-120s.sh     # expect PASS with a larger budget
```

The script performs the same sequence T3 does — full-history `clone --no-checkout
--separate-git-dir`, then a detached checkout, in declaration order, each step given
only what is left of the budget — and prints per-submodule clone/checkout seconds.
It needs ~11 GB of disk and ~2 GB of transfer.

## Why 25

Measured cost per submodule on a laptop SSD with the pack already local: the 2 GB
fixture is **42 s** (9.5 s clone + 32.4 s checkout); each 60k-file fixture is **~9 s**.
So the list alone is well past 120 s, and over the network the pack download
(~505 MB + 24 × 43 MB) pushes it further. `big` comes first, so by the time the
chunks are reached the budget is long gone — which is the shape of the reported
failure in a ~40-submodule workspace.

Related, smaller: `calltelemetry/t3-handoff-submodule-repro` (1 + 9) and its two
fixture repos.
