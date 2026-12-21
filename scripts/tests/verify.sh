#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
cd "$fixture"
git init -q
git config user.name Fixture
git config user.email fixture@example.com
mkdir -p scripts FitHappens
cp "$root/scripts/verify" scripts/
echo base > base
git add .
git commit -qm base
git update-ref refs/remotes/origin/main HEAD
check() {
  actual="$("$BASH" scripts/verify "$@")"
  if [[ "$actual" != 'scripts/check-drift.sh' ]]; then
    printf 'unexpected command list: %s\n' "$actual" >&2
    exit 1
  fi
}
echo docs > notes.md
check --list
check --list HEAD
echo app > FitHappens/App.swift
check --list
CDPATH=. check --list
git update-ref -d refs/remotes/origin/main
check --full --list
if "$BASH" scripts/verify --list --unknown >/dev/null 2>&1; then
  echo 'verify accepted an unknown option' >&2
  exit 1
fi
echo 'verify fixtures passed'
