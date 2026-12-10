# XL repro — T3 handoff submodule budget

Companion to **pingdotgg/t3code#52796**. 47 gitlinks: one 2 GB fixture plus 46 copies
of a 60k-file fixture, all landing on the single shared **120 000 ms** deadline that
`HandoffGit.checkOutAndVerifySubmodules` derives from the literal `12e4`.

## Measured results (three independent hosts)

Same script, same repos, `BUDGET_MS=120000` vs a raised budget:

| Host | gitlinks | 120 s budget | raised budget (twin) | overshoot |
|---|---|---|---|---|
| 8-vCPU Linux | 25 | FAIL at `chunk-15`, 2 336 ms left, 15/25 reached | **PASS, 144 s** | 1.2× |
| 8-vCPU Linux (other host) | 25 | FAIL at `chunk-10`, budget gone, 10/25 reached | **PASS, 192 s** | 1.6× |
| macOS laptop | 47 | FAIL at `chunk-10`, remaining −368 ms, 120.5 s | — | ≈3× (extrapolated) |

Notes that make it structural rather than "slow machine":

- On the 192 s host, the twin's own table crosses 120 s at the end of `chunk-12` —
  so even at its *faster* pacing a 120 s budget dies around half the list.
- `big` is declared first and costs 44–59 s, i.e. **37–49 % of the whole shared
  budget before any sibling is attempted**.
- Run-to-run variance is real (`big`'s clone: 37.0 s cold vs 23.9 s warm) and does
  not change the outcome — every run stopped between 40 % and 60 % of the list.
- Every host completed **all** the work inside the raised budget, without error.

## Replay it without T3

```bash
git clone https://github.com/calltelemetry/t3-handoff-submodule-repro-xl && cd $_
scripts/replay-120s.sh                       # expect FAIL, mid-list
BUDGET_MS=1200000 scripts/replay-120s.sh     # expect PASS with a larger budget
```

The script performs the same sequence T3 does — full-history `clone --no-checkout
--separate-git-dir`, then a detached checkout, in declaration order, each step given
only what is left of the budget — and prints per-submodule clone/checkout seconds.
It needs ~16 GB of disk and ~2.5 GB of transfer.

## Why 25

Measured on an 8-vCPU Linux host, pack over the network: `big` **38 s**, each
`chunk-*` **2–7 s**. With 25 gitlinks that totals **144.5 s** of work, which already
fails the 120 s budget at module 15 — but only by 20 %, so a faster machine could
scrape through. At 47 gitlinks the same shape is ≈ **240 s**, i.e. ~2× the budget,
which no plausible hardware finishes in 120 s. Transfer ≈ 505 MB + 46 × 43 MB ≈
2.5 GB; disk ≈ 16 GB. `big` comes first, so by the time the
chunks are reached the budget is long gone — which is the shape of the reported
failure in a ~40-submodule workspace.

Related, smaller: `calltelemetry/t3-handoff-submodule-repro` (1 + 9) and its two
fixture repos.
