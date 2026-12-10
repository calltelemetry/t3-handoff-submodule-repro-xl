#!/usr/bin/env bash
# Replay what HandoffGit.checkOutAndVerifySubmodules does, without T3.
#
# One shared deadline (default 120 s, the literal `12e4` in the handoff), then for
# each submodule in declaration order: a full-history clone (no --depth) plus a
# checkout, each given only what is left of that budget. Stops where T3 stops.
#
#   scripts/replay-120s.sh              # 120 s budget, ./worktree as destination
#   BUDGET_MS=600000 scripts/replay-120s.sh   # raise it and watch it pass
set -uo pipefail
BUDGET_MS=${BUDGET_MS:-120000}
DEST=${DEST:-$PWD/worktree}
rm -rf "$DEST"; mkdir -p "$DEST"
export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS= SSH_ASKPASS=
start=$(python3 -c 'import time;print(int(time.time()*1000))')
now() { python3 -c 'import time;print(int(time.time()*1000))'; }
echo "budget=${BUDGET_MS}ms dest=$DEST"
printf '%-12s %10s %10s %10s\n' PATH CLONE_S CHECKOUT_S REMAINING_MS
while read -r name; do
  [ -z "$name" ] && continue
  url=$(git config -f .gitmodules "submodule.$name.url")
  left=$(( BUDGET_MS - ( $(now) - start ) ))
  if [ "$left" -le 0 ]; then
    echo; echo "FAIL: \"Checking out submodule $name took too long.\" — budget was gone before it started."
    exit 1
  fi
  t0=$(now); secs=$(python3 -c "print($left/1000)")
  mkdir -p "$DEST/.git/modules/$(dirname "$name")"
  if ! timeout "$secs" git clone --quiet --no-checkout --separate-git-dir "$DEST/.git/modules/$name" -- "$url" "$DEST/$name"; then
    echo; echo "FAIL: \"Checking out submodule $name took too long.\" — clone killed with ${left}ms remaining (this is the reported symptom)."
    exit 1
  fi
  t1=$(now)
  if ! timeout "$secs" git -C "$DEST/$name" checkout -q --detach FETCH_HEAD 2>/dev/null; then
    if ! timeout "$secs" git -C "$DEST/$name" checkout -q --detach "$(git -C "$DEST/$name" rev-parse HEAD)"; then
      echo; echo "FAIL: \"Checking out submodule $name took too long.\" — checkout killed."
      exit 1
    fi
  fi
  t2=$(now)
  printf '%-12s %10s %10s %10s\n' "$name" "$(python3 -c "print(round(($t1-$t0)/1000,1))")" "$(python3 -c "print(round(($t2-$t1)/1000,1))")" "$(( BUDGET_MS - ( t2 - start ) ))"
done < <(git config -f .gitmodules --get-regexp '^submodule\..*\.path$' | awk '{print $1}' | sed 's/^submodule\.//; s/\.path$//')
echo; echo "PASS: all submodules checked out inside ${BUDGET_MS}ms (total $(( ( $(now) - start ) / 1000 ))s)."
