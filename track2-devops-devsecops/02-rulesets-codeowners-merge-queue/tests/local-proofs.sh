#!/usr/bin/env bash
# T2·02 · four things you can prove with plain Git and Node, no GitHub account needed.   bash tests/local-proofs.sh
# A local bare repo stands in for the server. Its receive.denyNonFastForwards plays the part of "Block force pushes".
set -u
LAB=$(cd "$(dirname "$0")/.." && pwd); W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export GIT_CONFIG_GLOBAL="$W/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name lab; git config --global user.email lab@example.invalid
git config --global init.defaultBranch main; git config --global advice.detachedHead false; git config --global core.autocrlf false
FAILS=0
check(){ if [ "$2" = "$3" ]; then echo "PASS  $1 ($2)"; else echo "FAIL  $1: got '$2', wanted '$3'"; FAILS=$((FAILS+1)); fi; }
tests(){ (cd "$1" && node --test >/dev/null 2>&1 && echo pass || echo fail); }
fix(){ git --git-dir="$W/server.git" show main:src/payout.js | grep -q 'SECURITY FIX' && echo present || echo gone; }
yn(){ if "$@" >/dev/null 2>&1; then echo accepted; else echo refused; fi; }

git init -q --bare "$W/server.git"; git clone -q "$W/server.git" "$W/dev" 2>/dev/null
cp -r "$LAB/repos/payments/." "$W/dev/"; cp "$LAB/repos/_before-fix/src/payout.js" "$W/dev/src/payout.js"
(cd "$W/dev" && git add -A && git commit -qm 'Daily payout limit' && git push -q origin HEAD:main)
git clone -q "$W/server.git" "$W/old-laptop"                       # this clone never sees the fix
cp "$LAB/repos/payments/src/payout.js" "$W/dev/src/payout.js"
(cd "$W/dev" && git commit -qam 'SECURITY: refuse negative payouts' && git push -q origin HEAD:main); GOOD=$(git -C "$W/dev" rev-parse HEAD)

echo "## 1 · One force-push from an old clone"
check "tests on main with the fix" "$(tests "$W/dev")" pass
(cd "$W/old-laptop" && echo 'Release notes' >> README.md && git commit -qam 'Release notes')
check "normal push from the old laptop" "$(cd "$W/old-laptop" && yn git push origin main)" refused
check "git push --force, no protection" "$(cd "$W/old-laptop" && yn git push --force origin main)" accepted
check "security fix on main" "$(fix)" gone
check "tests on what would ship" "$(tests "$W/old-laptop")" fail
git -C "$W/dev" push -q --force origin "$GOOD:main"
git --git-dir="$W/server.git" config receive.denyNonFastForwards true
check "same push, server refuses rewrites" "$(cd "$W/old-laptop" && yn git push --force origin main)" refused
check "security fix on main" "$(fix)" present

echo "## 2 · A client-side hook is a courtesy"
git --git-dir="$W/server.git" config receive.denyNonFastForwards false
cp -r "$LAB/repos/payments/.githooks" "$W/old-laptop/"; chmod +x "$W/old-laptop/.githooks/pre-push"
git -C "$W/old-laptop" config core.hooksPath .githooks; git -C "$W/old-laptop" fetch -q
check "force-push with the pre-push hook" "$(cd "$W/old-laptop" && yn git push --force origin main)" refused
check "same push with --no-verify" "$(cd "$W/old-laptop" && yn git push --force --no-verify origin main)" accepted
git -C "$W/dev" push -q --force origin "$GOOD:main"

echo "## 3 · Two green pull requests, one red main (why a merge queue exists)"
cd "$W/dev" && git switch -q -c rename "$GOOD" && sed -i 's/canPayOut/isPayoutAllowed/g' src/payout.js test/payout.test.js && git commit -qam 'Rename canPayOut'
check "PR A alone: rename the function" "$(tests .)" pass
git switch -q -c refund "$GOOD"
printf "import { canPayOut } from './payout.js';\nexport const canRefund = (a, left) => canPayOut(a, left);\n" > src/refund.js
printf "import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport { canRefund } from '../src/refund.js';\ntest('refund inside the limit', () => assert.equal(canRefund(100, 500), true));\n" > test/refund.test.js
git add -A && git commit -qm 'Add refunds'
check "PR B alone: new code that calls it" "$(tests .)" pass
git switch -q -c queue-group "$GOOD" && git merge -q --no-edit rename >/dev/null && git merge -q --no-edit refund >/dev/null
check "Git conflicts between A and B" "$(git diff --name-only --diff-filter=U | wc -l | tr -d ' ')" 0
check "A and B together, what the queue tests" "$(tests .)" fail

echo "## 4 · Deleting a secret in a new commit doesn't remove it"
git switch -q -c secret "$GOOD" && echo 'KEY=T202-FAKE-NOT-A-SECRET' > .env && git add -f .env && git commit -qm 'Add config' && git rm -q .env && git commit -qm 'Remove secret'
check "file in the working tree" "$([ -f .env ] && echo present || echo gone)" gone
check "marker still in history" "$(git log -p --all | grep -q 'T202-FAKE-NOT-A-SECRET' && echo present || echo gone)" present
echo "failures: $FAILS"; exit "$FAILS"
