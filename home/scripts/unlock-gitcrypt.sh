#!/usr/bin/env bash
set -euo pipefail

REPO="${1:-$HOME/nix-cfg}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/id_ed25519}"

[[ -f "$SSH_KEY" ]]                    || { echo "error: missing $SSH_KEY" >&2; exit 1; }
[[ -d "$REPO/.git" ]]                  || { echo "error: $REPO is not a git repo" >&2; exit 1; }
[[ -f "$REPO/secrets/git-crypt.age" ]] || { echo "error: no git-crypt.age in $REPO/secrets" >&2; exit 1; }

# key never touches disk — process substitution feeds it directly
unlock_cmd='git -C "$1" crypt unlock <(age -d -i "$2" "$1/secrets/git-crypt.age")'

if command -v git >/dev/null && command -v git-crypt >/dev/null && command -v age >/dev/null; then
  bash -euo pipefail -c "$unlock_cmd" _ "$REPO" "$SSH_KEY"
elif command -v nix >/dev/null; then
  nix --extra-experimental-features "nix-command flakes" shell \
    nixpkgs#git nixpkgs#git-crypt nixpkgs#age \
    -c bash -euo pipefail -c "$unlock_cmd" _ "$REPO" "$SSH_KEY"
else
  echo "error: missing git/git-crypt/age and nix is not in PATH" >&2
  exit 1
fi

echo "unlocked $REPO"
