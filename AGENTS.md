# AGENTS.md

This file is the canonical assistant-facing guide for this repository. It replaces the old split between `AGENTS.md` and `CLAUDE.md`.

## Overview
This repository is a Nix flake built around `nix-darwin`, Home Manager, and `nix-homebrew`.

Current flake outputs define three Darwin hosts, one NixOS host, and four pure Home Manager Linux hosts:

- `beckbook-pro` (personal)
- `dumbo` (personal Mac mini; currently a copy of `beckbook-pro`)
- `mac-h99xrph3j9` (work)
- `sweetums` (NixOS VPS)
- `coder` (Linux, shared by all Coder workspaces)
- `bambi` (Linux)
- `figment` (Debian Linux workstation)
- `thumper` (bare-metal Debian Linux)

All hosts are declared in `flake.nix`. Darwin hosts build `aarch64-darwin` systems, `nixosConfigurations.sweetums` builds an `x86_64-linux` NixOS system, and `bambi`, `coder`, `figment`, and `thumper` build `x86_64-linux` Home Manager activation packages. `thumper` also has a system-manager config, `systemConfigs.thumper`, for system-level systemd units and `/etc` files.

## Repository Layout

- `flake.nix`: flake inputs, overlays, formatter, and host outputs
- `hosts/darwin/<hostname>/default.nix`: nix-darwin host-specific configuration entry points, next to `home.nix` on hosts whose Home Manager runs standalone (`beckbook-pro`)
- `hosts/nixos/<hostname>/default.nix`: NixOS host-specific configuration entry points, next to that host's `hardware-configuration.nix`
- `hosts/linux/<hostname>/default.nix`: pure Home Manager host-specific configuration entry points for non-NixOS Linux (`coder` is keyed by environment, not hostname)
- `hosts/system-manager/<hostname>/default.nix`: system-manager (system-level) entry points for non-NixOS Linux hosts, alongside the same host's `hosts/linux/<hostname>`
- `modules/shared/machine.nix`: shared options for `machine.username` and `machine.home`
- `modules/shared/identity.nix`: shared identity options consumed by Git and GPG modules
- `modules/shared/nix.nix`: Nix settings common to every host (Lix, flakes, `accept-flake-config`, `warn-dirty`); imported by nix-darwin, NixOS, system-manager, and standalone Home Manager alike
- `modules/home/base.nix`, `modules/home/dev.nix`, `modules/home/darwin.nix`: Home Manager layers (see Configuration layers)
- `modules/darwin/defaults.nix`, `modules/darwin/homebrew.nix`, `modules/darwin/services.nix`, `modules/darwin/emacs-macport.nix`: Darwin-only system modules
- `modules/darwin/user.nix`: the primary macOS user account (`home`, `description`), built from `config.machine.*`
- `modules/nixos/defaults.nix`: shared NixOS system settings (trusted users, GC, no channels, `git`, the agenix NixOS module)
- `modules/nixos/user.nix`: the primary NixOS user account, built from `config.machine.*` (wheel, fish login shell, no password)
- `modules/system-manager/defaults.nix`: settings every system-manager host shares (Lix as `nix.package`; `/etc/nix` and accounts left to the host)
- `modules/system-manager/k3s.nix`: nixpkgs' NixOS k3s module for system-manager hosts, plus `custom.k3s.configAgeFile` (see the k3s gotcha)
- `modules/system-manager/github-runner.nix`: nixpkgs' NixOS GitHub Actions runner module for system-manager hosts, plus `custom.githubRunner.tokenAgeFile` and per-runner defaults (see the GitHub Actions runners gotcha)
- `packages/git.nix`, `packages/gpg.nix`, `packages/tmux.nix`, `packages/fish.nix`, `packages/bash.nix`, `packages/my-prompt.nix`, `packages/k9s.nix`: reusable Home Manager program modules
- `packages/llms/default.nix`, `packages/llms/pi.nix`, `packages/llms/omp.nix`: shared LLM CLI package setup
- `packages/gitea-cli.nix`, `packages/datadog-pup.nix`: `callPackage`-style derivations, exposed through the overlays of the same name in `flake.nix`
- `scripts/audit-flake-inputs.sh`: flake input audit helper
- `scripts/login-shell-bash.sh`: points the `/etc/passwd` login shell at bash on Coder workspaces (see the Coder login shell gotcha)
- `secrets/agenix-rules.nix`, `secrets/*.age`: agenix recipients and age-encrypted secrets (see Secrets: agenix)
- `etc/doc/`: documentation assets
- `installer/`: Cloudflare Worker that renders the bootstrap script served at `dotfiles.cmb.software` (TypeScript, its own `flake.nix` and pnpm workspace; see `installer/README.md`)

Keep new config split by evaluation type and concern. Darwin system behavior belongs in `modules/darwin/*.nix`, NixOS system behavior belongs in `modules/nixos/*.nix`, system-level behavior for non-NixOS Linux belongs in `modules/system-manager/*.nix`, Home Manager configuration belongs in the `modules/home/*.nix` layer that matches which hosts should get it (each host file imports its layers explicitly), reusable Home Manager program modules belong in `packages/*.nix`, custom package derivations belong in `packages/<name>.nix` (wired up via an overlay in `flake.nix`), shared options belong in `modules/shared/*.nix`, and host-specific choices belong in `hosts/<eval-type>/<hostname>/default.nix`.

## Commands
There is no task runner: use `nh` and `nix` directly. `programs.nh.flake` in `modules/home/base.nix` sets `NH_FLAKE` to `~/src/dotfiles` by default (`beckbook-pro` and `mac-h99xrph3j9` override it to `~/.config/nix-config` until their checkouts move), so `nh` works from any directory and picks the config by hostname (and username, for Home Manager).

- `nh darwin switch` / `nh darwin build`: the nix-darwin system for this hostname (`darwinConfigurations.<hostname>`). `nh` runs `sudo` itself for the switch.
- `nh home switch` / `nh home build`: standalone Home Manager, as the user with no sudo. `nh` tries `homeConfigurations."<user>@<hostname>"`, then `homeConfigurations.<user>`, so output keys follow that pattern (see Standalone Home Manager outputs). `-c <name>` selects one explicitly. `HOME_MANAGER_BACKUP_EXT=hm-backup` (session variable in `base.nix`) moves colliding files aside; `-b <ext>` overrides it.
- `nh os switch`: a NixOS host, run on the host itself. To deploy from another machine: `nh os switch -H sweetums --target-host chris@<address> --build-host chris@<address>`. Evaluation happens locally (so the private input resolves with local credentials); building and activation happen on the target.
- `nix run --inputs-from . system-manager -- switch --flake .#<host> --sudo`: a non-NixOS host's system-level config (`systemConfigs.<host>`, currently `thumper`), after `nh home switch`. `nh` doesn't drive system-manager. `build` instead of `switch` builds without activating; `deactivate --sudo` rolls it back, removing the `/etc` files and units it installed (see the system-manager gotcha).
- `nh clean user` / `nh clean all`: garbage-collect old generations (`all` covers system profiles and needs sudo).
- `nix flake check`, `nix fmt`, `nix flake lock`, `nix flake update [input...]`
- `nix eval --json .#systemConfigs --apply 'builtins.mapAttrs (_: c: c.drvPath)'`: evaluate every `systemConfigs` entry without building, which `nix flake check` skips
- `scripts/audit-flake-inputs.sh`: audit flake inputs
- Secrets, from `secrets/`: `agenix -e <name>.age` creates or edits one in `$EDITOR` (its recipients must already be in `agenix-rules.nix`); `agenix -r` re-encrypts every secret after changing recipients. The `agenix` CLI comes from `modules/home/base.nix`.
- `scripts/login-shell-bash.sh` (Coder): point the `/etc/passwd` login shell at `/bin/bash`. Refuses to run until the fish handoff is linked into `~/.bashrc`.

To use a local checkout of the private flake instead of the locked input, pass `--override-input nix-config-private path:$HOME/.config/nix-config-private` (after `--` for `nh`).

Before `nh` is installed (a fresh machine), activate with Nix directly: `sudo ./result/sw/bin/darwin-rebuild switch --flake .#<host>` for a built Darwin system, and `nix run --inputs-from . home-manager -- switch --flake .#<user>@<host>` or `./result/activate` for Home Manager. The installer prints these.

## Current Architecture

### Flake inputs
The main inputs currently include:

- `nixpkgs` on `nixpkgs-unstable`
- `nixpkgs-terraform-157` for the pinned Terraform overlay
- `nix-darwin`
- `home-manager`
- `nix-homebrew`
- `treefmt-nix`
- `fenix`
- `llm-agents-nix`
- `my-prompt` (prompt binary, with its own Cachix cache)
- `attic` (attic-client)
- `agenix` (age-encrypted secrets; follows our `nixpkgs`)
- `system-manager` (system-level units for non-NixOS Linux; follows our `nixpkgs`, see the system-manager gotcha)
- private `nix-config-private` (work Mac only)

### Overlays
`flake.nix` currently defines these overlays:

- `terraform-157`: exposes `terraform_1_5_7`
- `llm-agents`: exposes `claude-code`, `codex`, `omp`, and `pi`
- `gitea-cli`: calls `packages/gitea-cli.nix`, which packages the prebuilt release binaries of the official Gitea CLI (`gitea/cli`, binary `gt`), with a per-system asset/hash table
- `datadog-pup`: calls `packages/datadog-pup.nix`, which packages the DataDog `pup` binary for macOS arm64
- `fenix`
- `agenix`: exposes the `agenix` CLI

### Configuration layers
Hosts differ along two axes — platform (nix-darwin, NixOS, standalone Home Manager) and role (workstation, server, dev box) — so system config is layered by platform and Home Manager config by role. Home Manager layers are plain HM modules (no `home-manager.users` wrapper), so the same file works embedded in nix-darwin/NixOS or standalone.

Home Manager runs in one of two ways. It is embedded as a nix-darwin/NixOS module on `mac-h99xrph3j9` and `sweetums`, which import `home-manager.{darwin,nixos}Modules.home-manager` themselves (on Darwin, from the host file; `mkDarwin` does not load it). It runs standalone from `homeConfigurations` on `beckbook-pro`, `bambi`, `coder`, `figment`, and `thumper`, so dotfile changes apply without sudo.

**Standalone Home Manager outputs** are keyed the way `nh home` looks them up: `"chris@beckbook-pro"`, `"chris@bambi"`, `"chris@figment"`, `"chris@thumper"`, and `christopher-becker` for `coder`, whose workspace hostnames are throwaway, so it relies on nh's username-only fallback. A new standalone host gets a `"<user>@<hostname>"` key. The installer (`installer/src/bootstrap.sh`) hardcodes some of these names too.

There is no shared Home Manager wiring module. Every host file spells out its own Home Manager setup, by design: repetition is preferred over indirection, so a host file alone shows what its user gets. On hosts that embed it, that means one `home-manager = { useGlobalPkgs; useUserPackages; backupFileExtension = "hm-backup"; extraSpecialArgs = { inherit inputs; }; }` block, then `home-manager.users.<name>` with an `imports` list of `modules/home/*.nix` layers, `home.stateVersion`, and host-specific settings. Standalone hosts import the same layers at the top level of their Home Manager config (`hosts/darwin/beckbook-pro/home.nix`, `hosts/linux/<host>/default.nix`) and set `home.username`/`home.homeDirectory` there. Their `pkgs` in `flake.nix` can't inherit the system's `nixpkgs.config`, so each passes `config = nixpkgsConfig` (defined once in `flake.nix`). Every host allows unfree packages: the standalone configs through `nixpkgsConfig`, and nix-darwin, NixOS, and system-manager through `nixpkgs.config` in `modules/{darwin,nixos,system-manager}/defaults.nix`. Keep the layer order `base` → `darwin` → `dev` → extras: `home.packages` order follows import order, and changing it changes the derivation hash without changing the package set. Inside them, use `config.home.homeDirectory`, not `config.machine.*`: the `machine` options exist at the system level, not in the HM module scope on Darwin/NixOS.

| Layer | Contents | Imported by |
| --- | --- | --- |
| `modules/shared/nix.nix` | Lix, flakes, `accept-flake-config`, `warn-dirty` | `modules/darwin/defaults.nix`, `modules/nixos/defaults.nix`, `modules/system-manager/defaults.nix`, `bambi`, `coder`, `figment`, `thumper` |
| `modules/home/base.nix` | identity, fish (abbrs, functions, key binds, solarized colors), git, gpg, tmux, my-prompt, `xdg.enable` and the shared session variables/PATH, direnv, ripgrep, bat, eza (fish functions; HM's eza aliases off), fzf (atuin owns Ctrl-R), attic-client, atuin, nh, uv, the agenix Home Manager module and CLI, the opt-in `github-token` include in the user's `nix.conf`, and the core CLI package set (including `zmx`) | every host |
| `modules/home/darwin.nix` | copyApps, Ghostty and `toggle-solarized`, macOS session variables, abbrs, and Emacs.app PATH entries, and the macOS workstation package set | both Darwin hosts |
| `modules/home/dev.nix` | k9s (`packages/k9s.nix`), zoxide (`j`), XDG-relocated language toolchain variables, and dev tooling: Go, Node, Python, the fenix Rust toolchain, language servers, Docker/Kubernetes/AWS CLIs | `beckbook-pro`, `mac-h99xrph3j9`, `bambi`, `coder`, `figment`, `thumper` |

`home.stateVersion` is set in each host file, never in a shared layer: `25.05` on both Darwin hosts, `bambi`, `coder`, and `figment`; `26.05` on `sweetums`; `26.11` on `thumper`. Settings that differ per host (e.g. `custom.git.extras.enable`, off on `coder`) are set in the narrower layer or host file rather than overridden with `mkForce`.

`flake.nix` applies one overlay list, `hostOverlays`, to every host's `pkgs`, so a shared layer can use any overlaid package. Darwin hosts are built with `mkDarwin <hostname>`. Only `mac-h99xrph3j9` uses the private flake, importing `nix-config-private.darwinModules.mac-h99xrph3j9` from its host file.

### Shared configuration patterns

- `modules/darwin/defaults.nix` owns Darwin-specific Nix settings (sandbox, trusted users, `keep-*`, GC), shell setup, `system.defaults`, and the Darwin state version.
- `modules/darwin/user.nix` declares the existing macOS user account (`home`, `description`) for nix-darwin and Home Manager; it does not create the user.
- `modules/darwin/homebrew.nix` defines the base cask set and the `custom.homebrew.excludeCasks` option used for host-specific filtering.
- `modules/darwin/services.nix` currently defines the `services.caffeinate` launchd daemon option.
- GUI apps are surfaced via `targets.darwin.copyApps.directory = "Applications/HomeManager"`.
- Host files commonly extend `home-manager.users.<name>` and `homebrew.*` for per-machine customization.
- `modules/shared/identity.nix` defines `options.identity` (name, email, gpgKey, githubUser) consumed by `packages/git.nix` and `packages/gpg.nix` via `config.identity.*`.

### Host-specific patterns
- `beckbook-pro`: sets `machine.username` and `machine.home` directly. Home Manager is standalone (`homeConfigurations."chris@beckbook-pro"`, from `hosts/darwin/beckbook-pro/home.nix`): its packages install to `~/.nix-profile` rather than `/etc/profiles/per-user/chris`, and its apps are copied to `~/Applications/HomeManager`. Rolling the system back to a generation from before the split re-activates the embedded Home Manager. `home.nix` imports `packages/llms` on top of the `base`/`darwin`/`dev` layers, points atuin at a self-hosted sync server, adds a few personal packages (ffmpeg, cowsay, fortune), and many additional casks. `modules/darwin/emacs-macport.nix` is commented out in favor of a manual Emacs build; re-enabling it here needs its `home-manager.users.*` package moved into `home.nix`.
- `dumbo`: a copy of `beckbook-pro` (system in `default.nix`, standalone Home Manager `homeConfigurations."chris@dumbo"` in `home.nix`), still to be tailored. Its user key is an agenix recipient of `github-token` only, so `attic-token` and `atuin-key` stay disabled until they are re-encrypted from a host that can decrypt them (`agenix -r`). It holds no GPG secret key, so Git and Jujutsu commit signing are off (`custom.git.signing.enable = false`). `home.nix` imports Rex's Home Manager module for `programs.rex` only: its `services.rex` is Linux-only (a systemd user unit), and on macOS the Rex app runs the server. `programs.ssh.enable` is on so the module can add its ssh guard to the Home Manager–managed `~/.ssh/config`. `xcodes` (CLI) and `aria2` come from nixpkgs in `home.nix`, not Homebrew; the `xcodes-app` cask is the separate GUI.
- `mac-h99xrph3j9`: the only host that uses `nix-config-private`, imported in its host file. Bridges `machine.username` and `machine.home` from the private module's `_module.args`. Uses `nix.settings.trusted-users = lib.mkAfter [ username ]` to add the work user. Excludes the `contexts` cask via `custom.homebrew.excludeCasks`. Uses the `datadog-pup` overlay and custom k9s views for Kubernetes work.
- `sweetums` (NixOS): a KVM VPS booting via BIOS with GRUB on `/dev/vda`. `hardware-configuration.nix` was copied from the provider's install and should only change if the disk layout does. The host file holds the SSH public keys, shared by `root` and `chris`. `chris` has no password and gets passwordless sudo through `security.sudo.wheelNeedsPassword = false`. Home Manager runs as a NixOS module, so `nh os switch` applies system and user config together. The host imports only the `base` layer, plus a few packages and the headless git settings, all under `home-manager.users.<name>`. `wireguard.nix` makes it a WireGuard client of the home Firewalla Gold (`wg0`, `10.189.239.164`) that routes only the Firewalla VPN and home LAN ranges; never `0.0.0.0/0`, which would route public SSH replies into the tunnel. The Firewalla's dynamic DNS hostname resolves to the home IP, so it is an agenix secret, and a `wireguard-wg0-endpoint` service sets the peer endpoint from it and re-resolves it every 5 minutes. Keep public SSH open: the tunnel is down whenever home is. SSH hardening (disabling root login) is the planned next step. The same VPS ran Debian with a standalone `homeConfigurations.sweetums` until it was reinstalled with NixOS.
- `coder`: pure Home Manager Linux host under `hosts/linux/coder`, shared by every Coder workspace. Imports `modules/shared/nix.nix`, `modules/home/base.nix`, `modules/home/dev.nix`, and `packages/bash.nix` directly. The host file adds `machine.username`/`machine.home` (`christopher-becker`), Coder-only packages (`delta`, `herdr`) in `home.packages`, headless git settings, and `custom.bash.fishHandoff.enable` (see the Coder login shell gotcha). Keyed `homeConfigurations.christopher-becker`, so `nh home switch` finds it on any workspace hostname.
- `bambi`: pure Home Manager host under `hosts/linux/bambi`, selected by hostname. Imports `modules/shared/machine.nix`, `modules/shared/nix.nix`, `modules/home/base.nix`, `modules/home/dev.nix`, and `packages/bash.nix` directly, sets `machine.username`/`machine.home` (`chris`), and adds no packages of its own. Enables `custom.git.githubCredentialHelper` and keeps bash as the `/etc/passwd` login shell with `custom.bash.fishHandoff.enable`, for the same reason as `figment`. Its user key in `agenix-rules.nix` is RSA, so Home Manager agenix decrypts with `~/.ssh/id_rsa`.
- `figment`: pure Home Manager host under `hosts/linux/figment` for a Debian 13 workstation with an NVIDIA RTX 5090, selected by hostname. Imports `modules/shared/machine.nix`, `modules/shared/nix.nix`, `modules/home/base.nix`, `modules/home/dev.nix`, and `packages/bash.nix` directly. Sets `machine.username`/`machine.home` (`chris`), adds `aria2`, `gitea-cli`, and `huggingface-hub`, points atuin at the self-hosted sync server, enables `custom.git.githubCredentialHelper`, and turns off Git and Jujutsu commit signing with `custom.git.signing.enable = false`. btop is wrapped to put a single host library, `/usr/lib/x86_64-linux-gnu/libnvidia-ml.so.1`, on `LD_LIBRARY_PATH`: Nix-built btop only searches the store, so it can't find the host driver's NVML otherwise, and exposing all of `/usr/lib` would mix the host's glibc-linked libraries into Nix binaries. The wrapper is `lib.hiPrio` because `base.nix` also installs plain btop. Keeps bash as the `/etc/passwd` login shell with `custom.bash.fishHandoff.enable`, since Home Manager can't change it and a nix-profile fish there breaks logins if the profile ever goes missing.
- `thumper`: pure Home Manager host under `hosts/linux/thumper` for a bare-metal Debian 13 machine with Lix from the Lix installer, selected by hostname. It combines `bambi` and `sweetums`. Like `bambi`, it imports `modules/shared/machine.nix`, `modules/shared/nix.nix`, `modules/home/base.nix`, `modules/home/dev.nix`, and `packages/bash.nix` directly, sets `machine.username`/`machine.home` (`chris`), enables `custom.git.githubCredentialHelper`, and keeps bash as the `/etc/passwd` login shell with `custom.bash.fishHandoff.enable`. Like `figment`, it turns off Git and Jujutsu commit signing with `custom.git.signing.enable = false`. From `sweetums` it takes `gitea-cli` and the weekly GC (`Sun 02:00`, `--delete-older-than 30d`), which runs as Home Manager's `nix.gc` systemd user timer: it only expires this user's profile generations, and needs `loginctl enable-linger` to fire on schedule. System-level config is `systemConfigs.thumper` (`hosts/system-manager/thumper`), applied with `nix run --inputs-from . system-manager -- switch --flake .#thumper --sudo` after `nh home switch`; it runs a single-node k3s server (see the k3s gotcha) and ephemeral GitHub Actions runners for `Cbeck527/my-prompt` and `Cbeck527/skifree-wasm` (see the GitHub Actions runners gotcha). The Home Manager config sets `KUBECONFIG` to `~/.kube/config`, a copy of the root-only `/etc/rancher/k3s/k3s.yaml` made by hand (`umask 077; sudo cat /etc/rancher/k3s/k3s.yaml > ~/.kube/config`). sshd, sudo, accounts, `/etc/nftables.conf` (which holds k3s's `cni0` rules), and `/etc/nix` stay hand-managed: `sweetums`'s Nix settings (`trusted-users`, substituters, `keep-*`, store optimisation) belong in `/etc/nix/nix.custom.conf`, which already lists the flake's `nixConfig` caches (except `nix.cmb.software`) so that CI jobs, untrusted Nix users, use them too. A bare `nix flake update` fails on thumper, because its user has no SSH key to fetch `nix-config-private`; `nix flake update` naming every other input works, since Lix reuses the private input's lock entry without fetching it. `home.stateVersion` is `26.11`, the Home Manager release at its first activation.

## Gotchas & Non-Obvious Patterns

### Nix implementation: Lix
This config uses **Lix** instead of standard Nix: `nix.package = pkgs.lix` in `modules/shared/nix.nix`, which every host imports. Don't assume CppNix-specific behavior.

### Formatter: treefmt-nix
`nix fmt` uses a `treefmt-nix` wrapper with `nixfmt` enabled. `flake.nix` declares the wrapper and its formatting check for `aarch64-darwin`, `aarch64-linux`, and `x86_64-linux`; `nix fmt` runs the wrapper once for the repository.

### Darwin sandbox: off until Lix supports macOS 27
The Darwin Nix sandbox is temporarily `false`. macOS 27's `sandbox-exec` rejects Lix's generated profile (`invalid errno value #45`: `(with errno ENOTSUP)` is no longer allowed), so every sandboxed local build exits 1 with no build log. Tracked in [lix#1304](https://git.lix.systems/lix-project/lix/issues/1304); once a fixed Lix is in the lock, set it back to `"relaxed"`.

### Relaxed sandbox for Emacs
The normal Darwin setting is `"relaxed"` (not the default `"true"`) because `modules/darwin/emacs-macport.nix` sets `__noChroot = true` on the Emacs derivation. Byte-compiling `url.el` triggers GnuTLS cert scanning of `/etc/ssl/certs`, which strict sandboxing blocks. If you change the Emacs derivation, this relationship must be maintained.

### Homebrew: installed by Nix, casks only, never auto-updated
Two modules split the work in `modules/darwin/homebrew.nix`: `nix-homebrew` installs Homebrew itself, and nix-darwin's `homebrew` module only runs `brew bundle` against it.

- **The Homebrew CLI version comes from nix-homebrew.** Its flake pins a `Homebrew/brew` release and patches out self-update, so `brew` changes only when the `nix-homebrew` input is updated (`nix flake update nix-homebrew`), to the release that nix-homebrew version was tested with. Don't add a `brew-src` override.
- **No pinned taps.** `mutableTaps = true` with no `nix-homebrew.taps`, so casks resolve through Homebrew's JSON API. A third-party tap goes in `homebrew.taps` only; `brew bundle` taps it.
- **No auto-update.** `HOMEBREW_NO_AUTO_UPDATE=1` is baked into the nix-homebrew `brew` wrapper (`extraEnv`) and the shell environment, and activation neither updates nor upgrades (`onActivation.autoUpdate`/`upgrade = false`): GUI apps update themselves. `cleanup = "uninstall"` still removes undeclared casks.
- **The API cache goes stale.** It is only refreshed by an explicit `brew update`, so a newly added cask that isn't found at activation needs one first.
- **Hosts installed before the unpinning** have `/opt/homebrew/Library/Taps` as a symlink into the Nix store (the old pinned taps). nix-homebrew doesn't remove it when taps become mutable: `sudo rm /opt/homebrew/Library/Taps` once, then switch.

### Secrets: agenix
Secrets committed to this public repo are age-encrypted with [agenix](https://github.com/ryantm/agenix). `secrets/agenix-rules.nix` maps each `secrets/<name>.age` to the SSH public keys that can decrypt it. Only the `agenix` CLI reads it; the flake never imports it. Values that are *private* but not *secret* (work hostnames, the work username) still belong in `nix-config-private`. `thumper` is the exception: it can't fetch `nix-config-private` (its user has no SSH key), so its private values, such as k3s's `node-ip`, are agenix files encrypted to its host key.

Three modules consume secrets, and they decrypt with different keys:

| Module | Wired in | Decrypts with | Output |
| --- | --- | --- | --- |
| Home Manager (`age.secrets` under `home-manager.users.<name>`, or top level on `bambi`/`coder`/`figment`/`thumper`) | `modules/home/base.nix`, so every host | `~/.ssh/id_ed25519` (or `id_rsa`) | `$XDG_RUNTIME_DIR/agenix` on Linux, `$(getconf DARWIN_USER_TEMP_DIR)/agenix` on macOS |
| NixOS (`age.secrets` at system level) | `modules/nixos/defaults.nix` (`sweetums`) | `/etc/ssh/ssh_host_ed25519_key` | `/run/agenix`, owned by root unless `owner` is set |
| system-manager (no agenix module: a root oneshot per consumer, `k3s-config` and `github-runner-token`) | the consuming module, `modules/system-manager/k3s.nix` or `modules/system-manager/github-runner.nix` (`thumper`) | `/etc/ssh/ssh_host_ed25519_key` | the unit's `RuntimeDirectory`, `/run/k3s-config` or `/run/github-runner-token`, root-only |

- **Pick the module by who reads the secret.** A secret is only decrypted on hosts that hold a private key matching one of its recipients. Secrets read by root-run system services (`sweetums`' WireGuard and Beszel agent, `thumper`'s k3s config) go through the NixOS or system-manager path and are encrypted to the host key; secrets for the user's own tools go through Home Manager and the user key. `sweetums`' `attic-token` still uses the NixOS module (`owner = config.machine.username`) from before its user had a private key.
- **Recipient gaps.** `agenix-rules.nix` lists user keys for every host (`beckbook-pro`, `dumbo`, the work Mac, `bambi`, `coder`, `figment`, `thumper`, `sweetums`) plus the `sweetums` and `thumper` host keys, but most secrets name only some of them: `figment`, `thumper`, and `sweetums` user keys are recipients of `atuin-key` only, and `dumbo`'s of `github-token` only (which every user key can decrypt), so a Home Manager secret enabled there decrypts nothing until its rules entry adds them and `agenix -r` is run. `thumper`'s system-level secrets decrypt with its host key. Darwin has no system-level agenix module; uncomment `inputs.agenix.darwinModules.default` in `mkDarwin` if a launchd daemon needs one.
- **Keep an editing key.** Every secret should include a user key you hold, or nobody can run `agenix -e` on it again.
- **Replacing a value needs no key.** Piped input skips decryption: `printf '%s\n' "$value" | agenix -e <name>.age` (from `secrets/`) re-encrypts to the current recipients from any machine, including one that holds none of them (`thumper`). Interactive editing and `agenix -r` still need a key that decrypts the old file.
- **Rekey after recipient changes.** Changing a key in `agenix-rules.nix` doesn't touch existing `.age` files. `agenix -r` (from `secrets/`) re-encrypts them, and needs a key that can decrypt each one.
- **New `.age` files must be `git add`ed** before a flake build can see them.
- **Give HM secrets an explicit `path` when a config file points at them.** The HM module's default path contains `$(getconf DARWIN_USER_TEMP_DIR)` or `${XDG_RUNTIME_DIR}`, which only its decrypt script expands; a tool reading the path from a config file sees it literally. Set `path` to a fixed location (the secret is symlinked there), as `attic-token` does.
- **Shared secrets are opt-in per host.** A secret declared in a shared layer for every host (e.g. `attic-token` in `modules/home/base.nix`) sets `enable = lib.mkDefault false`, and each host whose key is a recipient sets `age.secrets.<name>.enable = true`. A secret enabled on a host that can't decrypt it makes the agenix service fail on every switch. `beckbook-pro` enables `attic-token`; `beckbook-pro`, `bambi`, `figment`, `thumper`, and `sweetums` enable `atuin-key` (see Atuin history sync); every host enables `github-token` (see GitHub token for flake fetches).
- **Home Manager on Linux decrypts from a systemd user service.** The HM module installs `systemd.user.services.agenix` and has no activation-time fallback. On a host without a systemd user session (possibly Coder workspace containers) secrets never appear and `XDG_RUNTIME_DIR` may be unset. Verify with `systemctl --user status agenix` before relying on HM secrets there. If it's absent, add a `home.activation` entry that runs `config.systemd.user.services.agenix.Service.ExecStart` and set an explicit `age.secretsDir`/`age.secretsMountPoint`.
- **`agenix-rules.nix`, not `secrets.nix`.** agenix 0.15 deprecates auto-discovery of `secrets.nix`. It finds `agenix-rules.nix` in the current or a parent directory and resolves secret paths relative to it.

Usage:

```nix
# Home Manager (any host)
age.secrets.atuin-key.file = ../../../secrets/atuin-key.age;
# -> config.age.secrets.atuin-key.path

# NixOS (sweetums)
age.secrets.restic = {
  file = ../../../secrets/sweetums-restic.age;
  owner = config.machine.username;
};

# system-manager (thumper): the consuming module decrypts it
custom.k3s.configAgeFile = ../../../secrets/thumper-k3s-config.age;
custom.githubRunner.tokenAgeFile = ../../../secrets/thumper-github-runner.age;
```

### GitHub token for flake fetches
Nix authenticates GitHub API calls (`github:` inputs) with `access-tokens`; without a token it gets 60 requests an hour, and with an invalid one every fetch fails with `HTTP error 401` / `Bad credentials`. The token is `secrets/github-token.age`, a whole `nix.conf` line (`access-tokens = github.com=<PAT>`), not a bare token. It is a PAT with no permissions, encrypted to every user key (the work Mac's included) and enabled on every host.

- **Wiring.** `modules/home/base.nix` declares `age.secrets.github-token` (off by default) at `~/.config/nix/access-tokens.conf`, and when it's enabled adds `!include` of that path to the Home Manager–managed `~/.config/nix/nix.conf` (setting `nix.package` to Lix, which Home Manager needs to validate the file). Nix reads the user's `nix.conf` after `/etc/nix/nix.conf`, so this replaces any system-level `access-tokens`, including the stale one the private flake's `common.nix` still sets for the work Mac.
- **`!include` is forgiving.** Lix skips a missing or unreadable include, so Nix keeps working before agenix has decrypted the secret, and Home Manager's build-time `nix.conf` check passes. On a Coder workspace without a systemd user session the secret is never decrypted, so fetches there stay unauthenticated (see Secrets: agenix).
- **Rotating it.** From `secrets/`, in fish: `read -s PAT; printf 'access-tokens = github.com=%s\n' $PAT | agenix -e github-token.age` (piped input needs no decryption key), then `nh home switch`. If the old token is already dead, that switch can't fetch inputs; run it once with `NIX_CONFIG="access-tokens = github.com="(gh auth token)` set.

### Atuin history sync
Every host except the work Mac and `coder` syncs shell history to `https://shellsync.cmb.software`, set per host with `programs.atuin.settings.sync_address`. Sync encryption uses one shared key, `secrets/atuin-key.age` (a copy of atuin's `key` file), recipients listed explicitly in `agenix-rules.nix` rather than through `users`, so work machines never get it.

- **Wiring.** `modules/home/base.nix` declares `age.secrets.atuin-key` (off by default) and sets `key_path` only when it's enabled. The path is `~/.local/share/atuin/agenix-key`, not atuin's default `key`, so agenix's `ln -sfT` never replaces an existing key before the local store is moved over. On Linux the `atuin-daemon` user unit is ordered after `agenix.service`. Every syncing host, `sweetums` included, decrypts it with its user key; no host key is a recipient.
- **A dangling key link is safe.** If the secret isn't decrypted yet, atuin refuses to write records rather than generating a key through the symlink; the command still lands in the plaintext `history.db`.
- **Existing stores need a one-time migration.** A host that already ran atuin has its record store encrypted under its own local key. After the first switch with `atuin-key` enabled, stop the daemon, then run `atuin store purge` (drops the records the shared key can't decrypt) and `atuin history init-store` (re-creates them from `history.db`), and confirm with `atuin store verify`.
- **Login is still per host.** The sync session lives in atuin's local `meta.db`, so run `atuin login -u <user>` once per host and leave the key prompt blank to use the key file. Typing a different key there makes atuin re-encrypt the store and rewrite `key_path`, which fails on the read-only secret.

### Private config
Work-only values live in a separate private flake, `nix-config-private`, which only `mac-h99xrph3j9` imports (`darwinModules.mac-h99xrph3j9`, from `hosts/darwin/mac-h99xrph3j9/default.nix`). Flake inputs are fetched lazily, so every other host evaluates without access to it; personal values go in agenix secrets instead. Pass `--override-input nix-config-private path:$HOME/.config/nix-config-private` when you need the local private path instead of the locked remote input. The private flake is being retired in favor of agenix secrets. Never commit secrets or machine-private values.

### Nix config: accept-flake-config
`modules/shared/nix.nix` sets `nix.settings.accept-flake-config = true` on every host, which auto-accepts `nixConfig` from flakes (e.g. `extra-substituters`). This is what allows `flake.nix`'s `nixConfig.extra-substituters` to take effect without manual confirmation.

### Coder workspace detection
Coder workspaces get a throwaway per-workspace hostname (e.g. `sloppy-joe`), so a `<user>@<hostname>` output can't match there. The coder config is keyed by username alone, `homeConfigurations.christopher-becker`, which `nh home` tries after `<user>@<hostname>`. That user name must stay unique among `homeConfigurations` keys; other hosts use `<user>@<hostname>`. Fresh workspaces are bootstrapped with the installer at `dotfiles.cmb.software` (`installer/`), which detects Coder from `$CODER=true`, installs Lix with `NIX_INSTALLER_ENABLE_FLAKES=true` and `--extra-conf` for `trusted-users`, `accept-flake-config`, and `warn-dirty`, then clones this repo to `~/.config/nix-config` and builds the activation package. Do not pass the Lix installer's `--enable-flakes` flag: flakes default to on and the flag is a toggle that turns them off (verified with `nix-installer plan linux --enable-flakes`, which emits `extra-experimental-features = nix-command` without `flakes`).

### Coder login shell: bash, with a fish handoff
The Coder agent reads the login shell out of `/etc/passwd` and runs its own plumbing through it, so **fish must not be the login shell on a Coder workspace**. Two things break, and both were observed in `/tmp/coder-agent.log`:

- Template scripts **without a shebang** are piped to the login shell on stdin. Coder's default startup script is `set -e` plus a comment; fish reads that as `set --erase` with no argument, exits 2, and the agent reports lifecycle `start_error` — the workspace shows "startup script failed" in the UI even though nothing of substance failed. Scripts *with* a shebang are unaffected, which is why every other template script ran fine.
- Internal helpers are wrapped as `$SHELL -c 'cmd "$@"' -- args`. fish has no `$@`, so these exit 127. This kills devcontainer detection: `docker ps` fails, the container updater loop errors twice and stops for the life of the agent.

`packages/bash.nix` therefore keeps bash as the login shell and defines `custom.bash.fishHandoff.enable`, which appends an `exec fish` to the end of `.bashrc` for interactive sessions only. The `bambi`, `coder`, `figment`, and `thumper` hosts enable it. Guards in that block (`$-`, a `__NIXCFG_FISH_HANDOFF` sentinel, `TERM`/`INSIDE_EMACS`, and a `command -v fish` existence check) are documented inline and are each load-bearing — read the comment before trimming any of them.

**Nix cannot own the `/etc/passwd` entry.** `chsh` is outside the Home Manager activation, so `scripts/login-shell-bash.sh` exists to set it and must be re-run after a workspace rebuild resets the passwd entry. Until it runs, the handoff is inert and fish is still the login shell.

Unrelated but adjacent: Coder modules that append to shell profiles fail on this host, because `~/.profile`, `~/.bashrc`, and `~/.config/fish/config.fish` are all read-only nix store symlinks. The `claude-code` module's `add_path_to_shell_profiles()` hits this and exits 1. It is harmless — `~/.local/bin` is already on `PATH` via `home.sessionPath` in `modules/home/base.nix` — but it is a second, permanent red script in the Coder UI that is *not* a fish problem and should not be chased as one.

### NixOS hosts
- **Lockout risk.** A bad `users`, `services.openssh`, or `networking` change can lock you out of a remote host. Use `nixos-rebuild dry-activate` (or `switch-to-configuration dry-activate` on a built system) to see which units will restart, and keep an existing SSH session open while confirming a switch from a second one. GRUB keeps previous generations for rollback, but on a VPS reaching GRUB means the provider's console.
- **No channels.** `nix.channel.enable = false` in `modules/nixos/defaults.nix`; `NIX_PATH` resolves `nixpkgs` through the flake registry (`nixpkgs=flake:nixpkgs`), which `nixosSystem` pins to this flake's `nixpkgs` input.
- **`nixpkgs-unstable`.** NixOS hosts build from the same `nixpkgs-unstable` input as everything else, not from a stable `nixos-YY.MM` branch.
- **Builds on the target don't see the flake's extra caches.** `nixConfig.extra-substituters` only applies when Nix evaluates the flake locally. A deploy with `--build-host` builds on the target through its own daemon, so a cache an input needs must also be in the host's `nix.settings.substituters`/`trusted-public-keys` (`sweetums` adds `my-prompt.cachix.org`). The first deploy after adding a cache still builds without it, since the daemon only reads the new `nix.conf` once that generation is active.
- **Cached inputs must not `follows` our nixpkgs.** An input's CI cache only holds builds made against that input's own locked nixpkgs. `my-prompt` therefore has no `inputs.nixpkgs.follows` in `flake.nix`; adding one changes its derivation and every host compiles it from source again. `system-manager` is the deliberate exception (see the system-manager gotcha).
- **Fish is the login shell.** Unlike the `coder` host, nothing on a NixOS host runs plumbing through the login shell from `/etc/passwd`, so `modules/nixos/user.nix` sets fish directly and `custom.bash.fishHandoff` is not used.
- **No password on the primary user.** `modules/nixos/user.nix` sets none, so each host must either set `security.sudo.wheelNeedsPassword = false` or give the user a `hashedPassword`; otherwise `sudo` is unusable.
- **`stateVersion`.** `sweetums` was raised from the installer's `23.11` to `26.05` before it ran any stateful service (the two built byte-identical systems). Don't change it again without reading the release notes.

### system-manager (thumper)
`systemConfigs.<host>` applies NixOS-style modules (`systemd.services`, `environment.etc`, nixpkgs' NixOS service modules) to a non-NixOS host with [system-manager](https://github.com/numtide/system-manager).

- **What it adds to the host.** Besides the units a config declares: `/etc/profile.d/system-manager-path.sh` and `/etc/environment.d/10-system-manager.conf` put `/run/system-manager/sw/bin` on PATH for login shells and systemd user sessions, ahead of Home Manager's profile and Debian's directories, with `/run/wrappers/bin` ahead of it in login shells; a tmpfiles rule links `/run/current-system` to `/run/system-manager`; and `/run/wrappers/bin` holds setuid `mount`/`umount` wrappers. Anything in `environment.systemPackages` lands in `sw/bin`, ahead of Debian's and Home Manager's binaries: on `thumper`, k3s's `kubectl`, `crictl`, and `ctr`.
- **userborn is off.** system-manager enables it by default, and it rewrites `/etc/passwd`, `/etc/group`, and `/etc/shadow` on every switch and boot: NixOS's root and nobody (root's shell becomes `/run/system-manager/sw/bin/bash`), a new `wheel` group, re-sorted files. `modules/system-manager/defaults.nix` turns it off, so `users.users`/`users.groups` declarations do nothing: use `DynamicUser` for services, and create any static account by hand. root's and nobody's shells are set to Debian's paths anyway, because system-manager would otherwise install bash, sh, and nologin into `sw/bin`. The engine still tries to restart `userborn.service` on every switch and logs `ERROR ... Unit userborn.service not found`; that is expected.
- **Overlays go through `makeSystemConfig`'s `overlays` argument.** The `nixpkgs.overlays` module option is typed `listOf anything`, whose merge forces each overlay's attribute values, so any `prev.callPackage` overlay recurses infinitely.
- **`allowUnsupportedNixpkgs = true`.** system-manager `main` declares nixpkgs 26.11 while `nixpkgs-unstable` is 27.05. Remove it once system-manager catches up: without it, eval fails with "meant to be used with nixpkgs ..." only while it is still needed.
- **`nix.enable = false`.** Keeps system-manager away from `/etc/nix` (the Lix installer's `nix.conf` and `nix.custom.conf`). `nix.package` (Lix, from `modules/shared/nix.nix`) still decides which Nix units get on their PATH.
- **Units get a Nix-only PATH**, without `/usr/bin` or `/usr/sbin`. Add tools with `systemd.services.<name>.path`.
- **It follows our nixpkgs**, unlike other cached inputs, so system services come from the same nixpkgs; update the two together (`nix flake update nixpkgs system-manager`). The cost: the profile bundles `system-manager-engine`, a Rust build that compiles locally once per nixpkgs bump. The CLI run with `nix run --inputs-from . system-manager` uses the input's own lock and is substituted from `cache.numtide.com`.
- **Rollback.** `nix run --inputs-from . system-manager -- deactivate --sudo` removes the `/etc` files and units. It leaves an empty `/etc/systemd/system/system-manager.target.wants/`, and `/run/current-system`, `/run/system-manager`, and `/run/wrappers` until the next reboot.
- **`nix flake check` skips `systemConfigs`**, so evaluate their `drvPath`s separately, without building them: `nix eval --json .#systemConfigs --apply 'builtins.mapAttrs (_: c: c.drvPath)'`.
- **The `boot` stub takes one definition.** system-manager declares `boot` as `types.raw`, which is never applied to the host, and `modules/system-manager/k3s.nix` sets `boot.zfs.enabled = false` for nixpkgs' k3s module. A second module writing `boot` (kernel modules, sysctls) fails eval: apply those by hand or through `environment.etc`.

### k3s (thumper)
`modules/system-manager/k3s.nix` imports nixpkgs' NixOS k3s module unchanged; `hosts/system-manager/thumper` enables a single-node server.

- **Version pinning.** `services.k3s.package` is `pkgs.k3s_1_36`. Kubernetes can't skip minor versions, so bump it by hand, one minor at a time; nixpkgs dropping an EOL minor fails eval and forces the bump. A system-manager switch that changes the k3s unit restarts k3s; `KillMode=process` keeps pods running across the restart.
- **Traefik and ServiceLB are off.** ServiceLB would bind LoadBalancer ports on all five public addresses.
- **node-ip comes from an agenix file.** eno1 carries five addresses, and k3s refuses to start without node-ip ("multiple global unicast addresses defined for eno1"). The address stays out of this repo: `custom.k3s.configAgeFile` points at `secrets/thumper-k3s-config.age` (`node-ip: ...`), and the `k3s-config` oneshot decrypts it with the host key into `/run/k3s-config/config.yaml`, which k3s reads with `--config` and `Requires=`. If the host key changes (a reinstall), `k3s-config` fails and k3s doesn't start: update `thumper` in `agenix-rules.nix` and re-encrypt.
- **AppArmor.** Debian enables it, and containerd loads its `cri-containerd.apparmor.d` profile with `apparmor_parser`, which the unit gets from `pkgs.apparmor-parser` (units have a Nix-only PATH).
- **The host firewall.** `/etc/nftables.conf` (hand-managed) drops by default on `input` and `forward`, and a drop in any base chain is final, so the accepts k3s adds through iptables-nft can't let pod traffic through. Three rules do: `iifname "cni0" accept` on `input` (pods reaching the host and the API server), plus `ct state established,related accept` and `iifname "cni0" accept` on `forward` (pod egress and pod-to-pod). There is deliberately no `ip daddr 10.42.0.0/16 accept`: NodePort traffic is DNAT'd to pod addresses before `forward`, so that rule would publish every NodePort on every public address. Use `systemctl reload nftables`, never `restart`: a restart flushes the whole ruleset, k3s's tables included. After an accidental restart, run `sudo systemctl restart k3s`. `dropped_forward` counts what the forward chain drops.
- **kubectl reads the root-only kubeconfig unless `KUBECONFIG` is set.** k3s's own `kubectl` comes first on PATH in login shells and through the fish handoff. With `KUBECONFIG` unset it uses `/etc/rancher/k3s/k3s.yaml` whenever that file exists, and never `~/.kube/config`. thumper's Home Manager config sets `KUBECONFIG`. Keep `k3s.yaml` root-only (no `--write-kubeconfig-mode`): CI jobs on this host must not be able to read it.
- **Rollback.** Remove the k3s import, `services.k3s`, and `custom.k3s.configAgeFile` from `hosts/system-manager/thumper` (the option is declared by the import, so leaving it fails eval), run the system-manager switch, then `sudo "$(nix build --no-link --print-out-paths --inputs-from . nixpkgs#k3s_1_36)/bin/k3s-killall.sh"` to stop containers and remove `cni0`, `flannel.1`, and k3s's iptables rules. State is in `/etc/rancher`, `/var/lib/rancher`, `/var/lib/kubelet`, `/var/lib/cni`, `/run/k3s`, and `/run/flannel`. Finally drop the `cni0` rules from `/etc/nftables.conf` (the pre-k3s file is kept as `/etc/nftables.conf.pre-k3s`) and reload nftables.

### GitHub Actions runners (thumper)
`modules/system-manager/github-runner.nix` imports nixpkgs' NixOS runner module unchanged and sets defaults for every `services.github-runners` entry; `hosts/system-manager/thumper` declares one entry per repository.

- **One entry per repository.** Personal accounts have no account-level runners, only repository, organization, and enterprise ones. Entry `thumper-<repo>` becomes unit `github-runner-thumper-<repo>` and runner `thumper-<repo>`, with labels `self-hosted`, `Linux`, `X64`, `thumper`, and `nix`. The module asserts `count = 1` and no `orgs`: both fan one entry out into several units that would share one workspace, which each runner wipes when it starts. For parallel jobs, add more entries.
- **Never run a runner as `chris`.** `chris` has passwordless sudo and is a Nix `trusted-user`, so every job would effectively be root. Runners use the module's `DynamicUser` with `ProtectSystem=strict`, `ProtectHome`, and `PrivateUsers`. Jobs can't read `/home`, `k3s.yaml`, the host key, or the token. They reach the k3s API on localhost without credentials; give CI a namespaced ServiceAccount token as its own secret if it should ever deploy, never `k3s.yaml`.
- **The workspace is on disk, with exec allowed.** The module's default `workDir` is the unit's `RuntimeDirectory`, but Debian mounts `/run` `noexec` (and it is a RAM-backed tmpfs), so a job couldn't run anything from its checkout. The module points `workDir` at a `CacheDirectory` (`/var/cache/github-runner-work/<entry>`). systemd 257 mounts a `DynamicUser` unit's state and cache directories id-mapped and `noexec`, so the module adds `ExecPaths=` for it. It also forces off the upstream `BindPaths=` of `workDir`, because that bind hides the id-mapped mount and the directory then appears owned by `nobody`.
- **Ephemeral, with `replace`.** Each registration runs one job; the unit then exits and restarts, wiping state and re-registering. A runner stopped while idle (a switch, a reboot) stays registered on GitHub, so `replace = true` lets it register again under the same name. A system-manager switch that restarts a runner unit kills any job it is running.
- **The token is a fine-grained PAT, expiring 2027-12-04.** It covers only the runner repositories, with Repository → Administration: read and write. `secrets/thumper-github-runner.age` is encrypted to thumper's host key and `chris-beckbook-pro`; the `github-runner-token` oneshot decrypts it into `/run/github-runner-token/pat`, which the runners `Require`. The runner module also keeps a root-only copy in each state directory (`.current-token`, listed in `InaccessiblePaths`) to notice token changes. With `ephemeral`, every job uses the PAT again to register, so an expired PAT stops all runners after their next job. Rotate it with `read -s PAT; printf '%s' $PAT | agenix -e thumper-github-runner.age` (fish, from `secrets/`), then run the system-manager switch; restarting `github-runner-token` restarts both runners through `Requires=`, and they register again. Adding a repository means adding it to the PAT's repository access too.
- **The repositories are public.** Their Actions settings require approval for every outside contributor's fork pull request (`all_external_contributors`); otherwise a fork could set `runs-on: [self-hosted, thumper]` and run code here. Set the same before adding another public repository.
- **Jobs get Lix, not a Nix installer.** The unit's PATH has bash, coreutils, git, gnutar, gzip, and `nix.package` (Lix). Jobs connect to the daemon as untrusted users, so `nixConfig` substituters in a flake are ignored for them; they get the caches in `/etc/nix/nix.custom.conf`. Workflow steps that install Nix (for example `DeterminateSystems/nix-installer-action`) need root and don't belong in thumper jobs.
- **A failed registration isn't retried.** The unit restarts only on success (`Restart=on-success`), so a registration that fails (network not up at boot, expired PAT, GitHub outage) leaves it dead. If a runner shows offline or is missing on GitHub, check `systemctl status github-runner-thumper-<repo>`, fix the cause, and restart the unit.
- **The runner version follows nixpkgs.** The module passes `--disableupdate`. GitHub stops queueing jobs to a runner left un-updated for 30 days after a newer runner release, so update `nixpkgs` at least monthly. If jobs sit queued while the runner shows Idle, check its version first.
- **Rollback.** Remove the runner import, `services.github-runners`, and `custom.githubRunner.tokenAgeFile` from `hosts/system-manager/thumper`, run the system-manager switch, delete the idle runners under each repository's Settings → Actions → Runners, and revoke the PAT. State is in `/var/lib/private/github-runner` (which holds the PAT copies), `/var/cache/private/github-runner-work`, and `/var/log/private/github-runner`, each with host-side symlinks under `/var/lib/github-runner`, `/var/cache/github-runner-work`, and `/var/log/github-runner`.

### Machine options: username/home
`modules/shared/machine.nix` defines darwin/Home Manager options for `machine.username` and `machine.home`. `beckbook-pro`, `sweetums`, `bambi`, `coder`, `figment`, and `thumper` set them directly; `mac-h99xrph3j9` bridges them from the private module's `_module.args`. All modules that need the username or home directory read `config.machine.username` or `config.machine.home`.

### Ghostty theme override
`modules/home/darwin.nix` configures Ghostty with `config-file = "?theme-override.ghostty"` — the `?` makes the config file optional. The `toggle-solarized` fish function creates/deletes `~/.config/ghostty/theme-override.ghostty` to switch between Solarized Dark and Light. Don't remove this without understanding the toggle mechanism.

### keep-outputs and keep-derivations
Both `nix.settings.keep-outputs` and `nix.settings.keep-derivations` are set to `true` in `modules/darwin/defaults.nix` and `modules/nixos/defaults.nix`. This increases disk usage but prevents GC from breaking running processes.

## Editing Guidelines

- Use 2-space indentation in Nix files.
- Keep attribute sets easy to scan. Prefer one logical concern per block.
- Prefer small, composable modules over large monolithic files.
- Follow the existing naming pattern: `modules/<eval-type-or-concern>/<feature>.nix` and `hosts/<eval-type>/<hostname>/default.nix`.
- Keep shell scripts in `bash` with `set -euo pipefail`.
- When changing overlays in `flake.nix` or package sources in `packages/`, update every hash together (e.g. all per-system assets in `packages/gitea-cli.nix` when bumping its version).
- When changing flake inputs, review both `flake.lock` and the output of `scripts/audit-flake-inputs.sh`.

## Validation
There is no separate test suite in this repository.

- Minimum validation for config changes: `nix flake check`, plus the `systemConfigs` eval from Commands (the check skips them). It does **not** evaluate `darwinConfigurations` (`nix flake check` skips that output), so a broken Darwin host passes; also run `nix eval --raw .#darwinConfigurations.<host>.system.drvPath`, and for standalone Home Manager `nix eval --raw '.#homeConfigurations."chris@beckbook-pro".activationPackage.drvPath'` (Darwin standalone Home Manager is also skipped by the check, which only builds this flake's `checks`). `mac-h99xrph3j9` only evaluates on a machine with access to the private repos its private module fetches; elsewhere, eval individual options (`config.home-manager.users`, `config.homebrew.casks`) and leave the full build to the work machine.
- Refactors that should not change behavior: compare each host's top-level `drvPath` before and after. Identical paths prove a no-op; otherwise use `nix-diff` on the two `.drv` files. Moving `home.packages` between layers, or reordering a host's Home Manager `imports`, reorders `buildEnv` paths and changes the hash without changing the set — compare sorted package names to confirm.
- Safer pre-apply validation: `nh darwin build`, `nh home build`, `nh os build` (each shows a package diff against the running generation)
- Run `nix fmt` after editing Nix files
- Run `scripts/audit-flake-inputs.sh` whenever `flake.lock` changes
- After adding or changing secrets, confirm one decrypts: `nix run --inputs-from . nixpkgs#age -- -d -i ~/.ssh/id_ed25519 secrets/<name>.age`

## Commit And PR Guidance

- Prefer concise semantic commit messages. Scopes such as `flake:`, `darwin:`, `home-manager:`, or a host name are useful when they add clarity.
- Pull requests should say which hosts or modules changed, which validation commands were run, and whether an `nh … switch` is still expected as a manual follow-up.
- Include screenshots only for documentation or visual asset changes under `etc/doc/`.

## Security

- Do not commit plaintext secrets or machine-private values. Secrets may be committed only as agenix-encrypted `secrets/*.age` files.
- Sensitive settings belong in agenix secrets, the private `nix-config-private` flake input, or other untracked local configuration.
- Review `flake.lock` changes carefully before applying them to a live machine.
