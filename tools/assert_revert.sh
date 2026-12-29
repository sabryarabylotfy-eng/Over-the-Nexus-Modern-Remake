#!/usr/bin/env bash
# Fail a revert commit that did not revert anything.
#
# A commit message is the record the next person trusts. A commit that says it
# reverted something and reverted nothing is a lie in that record, and the only
# reasons for it are a wrong path or a wrong file, both of which are silent.
# On 2026-12-29 a commit (df30b97) claimed to remove an injected line it had not
# touched, because `git checkout <path>` printed "Updated 0 paths from the index"
# and that was read as restored.
#
# Usage, immediately after the revert commit, before pushing:
#   tools/assert_revert.sh '<marker that must be gone>' <path>...
#
# Exits non-zero when the last commit changed nothing, when the parent commit
# cannot be resolved at all, or when the marker is still in a named path at HEAD.
# A guard that cannot check its own condition fails; it does not pass.
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "usage: $0 '<marker>' <path>..." >&2
  exit 2
fi

marker="$1"
shift

# A shallow clone has no HEAD~1, and `git diff HEAD~1 HEAD` would fail in a way
# that reads as "there is a diff". Refuse rather than certify what was not checked.
if ! git rev-parse --verify --quiet HEAD~1 >/dev/null; then
  echo "::error::cannot resolve HEAD~1 (shallow clone?); refusing to certify the revert" >&2
  exit 1
fi

if git diff --quiet HEAD~1 HEAD; then
  echo "::error::the last commit changed nothing, so it did not revert anything" >&2
  exit 1
fi

if git grep -n -F -- "$marker" HEAD -- "$@"; then
  echo "::error::the marker is still present at HEAD in $*: $marker" >&2
  exit 1
fi

echo "revert verified: HEAD~1..HEAD is not empty and '$marker' is gone from $*"
