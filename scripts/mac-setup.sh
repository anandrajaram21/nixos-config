#!/bin/bash
# Scope: fresh-Mac bootstrap (Homebrew, Nix, age key, first nix-darwin switch) | Used by: every Mac
# Usage: ./scripts/mac-setup.sh [host]   (from a clone of this repo; host can be left out if the flake has one Mac)
set -euo pipefail

HOST="${1:-}"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
KEY_SRC="$HOME/Downloads/keys.txt"
KEY_DIR="$HOME/Library/Application Support/sops/age"
KEY_DST="$KEY_DIR/keys.txt"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

[ "$(uname -s)" = Darwin ] || { echo "This script is for macOS." >&2; exit 1; }

step "Homebrew"
if [ -x /opt/homebrew/bin/brew ]; then
  echo "Already installed."
else
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"

step "Nix"
if [ -d /nix/store ] && [ -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
  echo "Already installed."
else
  sh <(curl -fsSL https://nixos.org/nix/install)
fi
# shellcheck disable=SC1091
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh

step "sops age key"
if [ -s "$KEY_DST" ]; then
  echo "Already at $KEY_DST."
else
  until [ -s "$KEY_SRC" ]; do
    echo "Copy your personal age key (keys.txt, see docs/secrets.md) from wherever"
    echo "you keep it, such as a password manager, and save it as $KEY_SRC."
    read -r -p "Press Enter once it's there... " _
  done
  mkdir -p "$KEY_DIR"
  mv "$KEY_SRC" "$KEY_DST"
  chmod 700 "$KEY_DIR"
  chmod 600 "$KEY_DST"
  echo "Moved to $KEY_DST."
fi

cd "$REPO_DIR"
nixe() { nix --extra-experimental-features "nix-command flakes" "$@"; }

step "Host"
HOSTS="$(nixe eval --raw .#darwinConfigurations --apply 'c: toString (builtins.attrNames c)')"
if [ -z "$HOST" ]; then
  # shellcheck disable=SC2086
  set -- $HOSTS
  if [ "$#" -ne 1 ]; then
    echo "Pass the host to set up as the first argument. Macs in this flake: $HOSTS" >&2
    exit 1
  fi
  HOST="$1"
fi
case " $HOSTS " in
  *" $HOST "*) echo "$HOST" ;;
  *) echo "No Mac named $HOST in this flake. Macs: $HOSTS" >&2; exit 1 ;;
esac

step "Casks with .pkg installers"
# Their installers need sudo, which brew bundle can't prompt for during the switch.
CASKS="$(nixe eval --raw ".#darwinConfigurations.$HOST.config.homebrew.casks" --apply 'cs: toString (map (c: c.name) cs)')"
for cask in tailscale-app zoom; do
  case " $CASKS " in *" $cask "*) ;; *) continue ;; esac
  if brew list --cask "$cask" >/dev/null 2>&1; then
    echo "$cask already installed."
  else
    brew install --cask "$cask"
  fi
done

step "nix-darwin switch (.#$HOST)"
# Build first so darwin-rebuild comes from the nix-darwin pinned in flake.lock.
SYSTEM="$(nixe build --no-link --print-out-paths ".#darwinConfigurations.$HOST.system")"
sudo "$SYSTEM/sw/bin/darwin-rebuild" switch --flake ".#$HOST"

step "Login shell"
FISH=/run/current-system/sw/bin/fish
if dscl . -read "/Users/$USER" UserShell | grep -q "$FISH"; then
  echo "Already fish."
else
  chsh -s "$FISH"
fi

step "Repo remote -> SSH"
ORIGIN="$(git remote get-url origin 2>/dev/null || true)"
case "$ORIGIN" in
  https://github.com/*)
    SSH_URL="git@github.com:${ORIGIN#https://github.com/}"
    git remote set-url origin "$SSH_URL"
    echo "origin is now $SSH_URL."
    ;;
  "") echo "No origin remote." ;;
  *) echo "Left origin as $ORIGIN." ;;
esac

step "Done"
echo "Open a new terminal."
