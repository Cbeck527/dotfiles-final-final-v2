#!/usr/bin/env bash
# Point the /etc/passwd login shell at bash; fish still runs interactively via
# the handoff in ~/.bashrc (custom.bash.fishHandoff, packages/bash.nix).
#
# For Coder workspaces, whose agent runs its plumbing through the login shell
# (see "Coder login shell" in AGENTS.md). chsh is outside Nix's reach, so re-run
# this after a workspace rebuild resets the passwd entry.
set -euo pipefail

[[ "$(uname -s)" == Linux ]] || { echo "login-shell-bash: Linux only" >&2; exit 1; }

target=/bin/bash
user="$(id -un)"
current="$(getent passwd "$user" | cut -d: -f7)"

if [[ "$current" == "$target" ]]; then
  echo "login shell is already $target"
  exit 0
fi

# Guard against stranding every interactive session in a bare bash: the
# handoff has to be linked into ~/.bashrc before the passwd entry moves.
if ! grep -q __NIXCFG_FISH_HANDOFF "$HOME/.bashrc" 2> /dev/null; then
  echo "refusing: fish handoff missing from ~/.bashrc; activate Home Manager first (nh home switch)" >&2
  exit 1
fi

echo "login shell: $current -> $target"
sudo chsh -s "$target" "$user"
