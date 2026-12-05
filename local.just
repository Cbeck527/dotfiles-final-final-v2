# Local override commands (use local private config instead of flake input)

IMPURE := "false"

hostname := `hostname`

impure := if IMPURE == "true" { "--impure" } else { "" }

local_private := "--override-input nix-config-private \"path:$HOME/.config/nix-config-private\""

# Validate flake with local private config
[macos]
check:
    nix flake check {{ local_private }}

# Build with local private config (standalone Home Manager doesn't read it)
[macos]
build:
    #!/usr/bin/env bash
    set -euo pipefail
    nix build ".#darwinConfigurations.{{ hostname }}.system" {{ local_private }}
    if {{ just_executable() }} _has-home-config; then
      nix build ".#homeConfigurations.{{ hostname }}.activationPackage" --out-link result-home
    fi

# Apply config with local private config (dotfiles first, then the system)
[macos]
switch:
    #!/usr/bin/env bash
    set -euo pipefail
    if {{ just_executable() }} _has-home-config; then
      {{ just_executable() }} switch-home
    fi
    sudo darwin-rebuild switch {{ impure }} --verbose --flake ".#{{ hostname }}" {{ local_private }} --fallback
