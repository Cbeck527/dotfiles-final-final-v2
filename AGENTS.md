# AGENTS.md

Guide for assistants working in this repository. It covers what the code can't tell you: why things are set up the way they are, state that lives outside the repo, and procedures. For what a file contains, read the file; most modules explain their non-obvious settings in comments.

## Overview
A Nix flake, run with **Lix**, not CppNix (`nix.package = pkgs.lix` in `modules/shared/nix.nix`, imported everywhere; don't assume CppNix-specific behavior). Macs use nix-darwin and nix-homebrew, the VPS and OVH dedicated server run NixOS, and the other Linux machines run standalone Home Manager, plus system-manager on `thumper`.

| Host | Outputs | Machine |
| --- | --- | --- |
| `beckbook-pro` | `darwinConfigurations`, `homeConfigurations."chris@beckbook-pro"` | personal laptop |
| `dumbo` | `darwinConfigurations`, `homeConfigurations."chris@dumbo"` | personal Mac mini |
| `sweetums` | `nixosConfigurations` (Home Manager embedded) | KVM VPS |
| `nemo` | `nixosConfigurations` (Home Manager embedded) | OVH dedicated server, two 960 GB NVMe drives |
| `bambi` | `homeConfigurations."chris@bambi"` | Linux machine |
| `figment` | `homeConfigurations."chris@figment"` | Debian 13 workstation, NVIDIA RTX 5090 |
| `thumper` | `homeConfigurations."chris@thumper"`, `systemConfigs.thumper` | bare-metal Debian 13: single-node k3s, GitHub Actions runners |

## Layout
- `flake.nix`: inputs, overlays, and every host output
- `hosts/<eval-type>/<host>/`: one entry point per host. `darwin`, `nixos`, and `linux` (standalone Home Manager) hold the host's config; `system-manager` holds system-level config for a non-NixOS host that also has a `hosts/linux/<host>`. Darwin hosts with standalone Home Manager keep it in a `home.nix` next to `default.nix`.
- `modules/{darwin,nixos,system-manager}/`: system modules for each platform
- `modules/home/`: Home Manager layers: `base` (every host), `darwin` (the Macs), `dev` (machines used for development)
- `modules/shared/`: options and Nix settings every platform imports
- `packages/`: reusable Home Manager program modules, and `callPackage` derivations exposed through overlays of the same name in `flake.nix`
- `secrets/`: agenix rules and encrypted secrets (see Secrets)
- `scripts/`: the flake input audit
- `installer/`: Cloudflare Worker that serves the bootstrap script at `dotfiles.cmb.software` (its own flake and pnpm workspace; see `installer/README.md`)
- `cache-infra/`: Railway infrastructure for the Attic binary cache at `nix.cmb.software` (its own flake; see `cache-infra/.railway/README.md`)
- `etc/doc/`: README assets

Put new config where it applies: system behavior in the matching `modules/<platform>/`, Home Manager config in the narrowest `modules/home/` layer that covers the hosts that need it, reusable program modules and package derivations in `packages/`, shared options in `modules/shared/`, and anything host-specific in the host file.

### Conventions
- **Each host file imports its layers explicitly.** There is no shared Home Manager wiring module, by design: repetition is preferred over indirection, so a host file alone shows what its user gets. Layers are plain Home Manager modules, so the same file works embedded in nix-darwin/NixOS or standalone.
- **Embedded or standalone.** Home Manager is embedded in the system config on `sweetums` and `nemo` (`flake.nix` loads `home-manager.nixosModules.home-manager`), so a system switch applies it. Every other host runs it standalone from `homeConfigurations`, so dotfile changes apply without sudo.
- **Output keys follow `nh home`'s lookup**: `"<user>@<hostname>"`, then `<user>`. A new standalone host gets a `"<user>@<hostname>"` key. `installer/src/bootstrap.sh` hardcodes some of these names.
- **Layer order is `base` → `darwin` → `dev` → extras.** `home.packages` follows import order, so reordering changes the derivation hash without changing the package set.
- **Use `config.home.homeDirectory` inside Home Manager modules**, not `config.machine.*`: the `machine` options exist at the system level, not in Home Manager's scope on embedded hosts.
- **Set per-host differences in the narrowest layer or host file**, not with `mkForce` overrides.
- **`home.stateVersion` is set in each host file**, never in a shared layer. Don't change an existing one without reading the release notes.
- **Every host gets every overlay** (`hostOverlays`) **and allows unfree packages.** Standalone Home Manager configs import nixpkgs themselves, so they can't see a system module's `nixpkgs.config`; each passes `config = nixpkgsConfig` from `flake.nix`.

## Commands
There is no task runner: use `nh` and `nix` directly. `programs.nh.flake` (`modules/home/base.nix`) sets `NH_FLAKE` to `~/src/dotfiles`; `beckbook-pro` overrides it to `~/.config/nix-config` until its checkout moves. `nh` picks the config by hostname (and username, for Home Manager).

- `nh darwin switch` / `nh darwin build`: the nix-darwin system (`nh` runs `sudo` itself for the switch).
- `nh home switch` / `nh home build`: standalone Home Manager, as the user. `-c <name>` selects an output explicitly. `HOME_MANAGER_BACKUP_EXT=hm-backup` moves colliding files aside; `-b <ext>` overrides it.
- `nh os switch`: a NixOS host, on the host itself. From another machine: `nh os switch -H sweetums --target-host chris@<address> --build-host chris@<address>`; evaluation happens locally, building and activation on the target.
- `nix run --inputs-from . system-manager -- switch --flake .#thumper --sudo`: thumper's system-level config, after `nh home switch`. `nh` doesn't drive system-manager. `build` builds without activating; `deactivate --sudo` rolls back (see system-manager).
- `nh clean user` / `nh clean all`: garbage-collect old generations (`all` covers system profiles and needs sudo).
- `nix flake check`, `nix fmt`, `nix flake lock`, `nix flake update [input...]`
- `scripts/audit-flake-inputs.sh`: audit flake inputs
- From `secrets/`: `agenix -e <name>.age` creates or edits a secret (its recipients must already be in `agenix-rules.nix`); `agenix -r` re-encrypts every secret after a recipient change.

Before `nh` is installed (a fresh machine), activate with Nix directly: `sudo ./result/sw/bin/darwin-rebuild switch --flake .#<host>` for a built Darwin system, and `nix run --inputs-from . home-manager -- switch --flake .#<user>@<host>` or `./result/activate` for Home Manager. The installer prints these.

## Gotchas

### Flake inputs
- **Cached inputs must not `follows` our nixpkgs.** An input's CI cache only holds builds made against that input's own locked nixpkgs. `my-prompt` therefore has no `inputs.nixpkgs.follows`; adding one changes its derivation and every host compiles it from source again. `system-manager` is the deliberate exception (see system-manager).

### Darwin sandbox: off until Lix supports macOS 27
The Darwin Nix sandbox is temporarily `false`: macOS 27's `sandbox-exec` rejects Lix's generated profile, so every sandboxed local build exits 1 with no build log ([lix#1304](https://git.lix.systems/lix-project/lix/issues/1304)). Once a fixed Lix is in the lock, set it back to `"relaxed"`, not `true`: `modules/darwin/emacs-macport.nix` sets `__noChroot = true` on Emacs, whose byte-compilation scans `/etc/ssl/certs`.

### Homebrew
nix-homebrew installs Homebrew, pinned to the `brew` release its flake ships with self-update patched out, so `brew` changes only with `nix flake update nix-homebrew`; don't add a `brew-src` override. Homebrew is for casks only: no taps are pinned, a third-party tap goes in `homebrew.taps`, and nothing auto-updates. A newly added cask that isn't found at activation needs a manual `brew update` first, since the API cache is never refreshed implicitly. Hosts installed before taps were unpinned have `/opt/homebrew/Library/Taps` as a symlink into the Nix store, which nix-homebrew doesn't remove: `sudo rm /opt/homebrew/Library/Taps` once, then switch.

### Secrets: agenix
Secrets committed to this public repo are age-encrypted with [agenix](https://github.com/ryantm/agenix). `secrets/agenix-rules.nix` maps each `secrets/<name>.age` to the SSH public keys that can decrypt it; only the `agenix` CLI reads it (agenix 0.15 looks for `agenix-rules.nix`, not the deprecated `secrets.nix`). Three modules consume secrets, with different keys:

| Module | Wired in | Decrypts with | Output |
| --- | --- | --- | --- |
| Home Manager (`age.secrets` in the host's Home Manager config) | `modules/home/base.nix`, so every host | `~/.ssh/id_ed25519` (or `id_rsa`) | `$XDG_RUNTIME_DIR/agenix` on Linux, `$(getconf DARWIN_USER_TEMP_DIR)/agenix` on macOS |
| NixOS (`age.secrets` at system level) | `modules/nixos/defaults.nix` (`sweetums`, `nemo`) | `/etc/ssh/ssh_host_ed25519_key` | `/run/agenix`, root-owned unless `owner` is set |
| system-manager (no agenix module: a root oneshot per consumer) | the consuming module (`k3s.nix`, `github-runner.nix`) | `/etc/ssh/ssh_host_ed25519_key` | the oneshot's `RuntimeDirectory` under `/run`, root-only |

- **Pick the module by who reads the secret.** Secrets read by root-run services are encrypted to the host key and go through NixOS or system-manager; secrets for the user's own tools go through Home Manager and the user key. `sweetums`' `attic-token` still uses the NixOS module (with `owner`) from before its user had a private key. Darwin has no system-level agenix module; uncomment `inputs.agenix.darwinModules.default` in `mkDarwin` if a launchd daemon needs one.
- **Shared secrets are opt-in per host.** A secret declared in a shared layer sets `enable = lib.mkDefault false`, and each host whose key is a recipient sets `age.secrets.<name>.enable = true`. Recipients differ per secret, so check the rules file first: a secret enabled on a host that can't decrypt it fails the agenix service on every switch. `dumbo`'s key is not yet a recipient of `attic-token` or `atuin-key`; adding it needs `agenix -r` from a host that can decrypt them.
- **Keep an editing key.** Every secret should include a user key you hold, or nobody can run `agenix -e` on it again.
- **Replacing a value needs no key.** Piped input skips decryption: `printf '%s\n' "$value" | agenix -e <name>.age` (from `secrets/`) re-encrypts to the current recipients from any machine. Interactive editing and `agenix -r` need a key that decrypts the old file.
- **Rekey after recipient changes.** Editing `agenix-rules.nix` doesn't touch existing `.age` files; `agenix -r` does.
- **New `.age` files must be `git add`ed** before a flake build can see them.
- **Give Home Manager secrets an explicit `path` when a config file points at them.** The default path contains `$(getconf DARWIN_USER_TEMP_DIR)` or `${XDG_RUNTIME_DIR}`, which only the decrypt script expands; a tool reading the path from a config file sees it literally.
- **Home Manager on Linux decrypts from a systemd user service** (`agenix.service`), with no activation-time fallback. Without a systemd user session secrets never appear; check `systemctl --user status agenix`. If it's absent, add a `home.activation` entry that runs `config.systemd.user.services.agenix.Service.ExecStart` and set an explicit `age.secretsDir`/`age.secretsMountPoint`.

### GitHub token for flake fetches
Nix authenticates GitHub API calls (`github:` inputs) with `access-tokens`: without a token it gets 60 requests an hour, and with an invalid one every fetch fails with `HTTP error 401` / `Bad credentials`. The token is `secrets/github-token.age`, a whole `nix.conf` line (`access-tokens = github.com=<PAT>`), not a bare token: a PAT with no permissions, enabled on hosts with a matching user key. `nemo`'s host key receives the runner App key only. Its user is not a recipient of `github-token`.

- **Wiring.** When it's enabled, `modules/home/base.nix` `!include`s it from the Home Manager–managed `~/.config/nix/nix.conf`. Nix reads that file after `/etc/nix/nix.conf`, so it replaces any system-level `access-tokens`.
- **`!include` is forgiving.** Lix skips a missing or unreadable include, so Nix keeps working before agenix has decrypted the secret, and Home Manager's build-time `nix.conf` check passes. Where agenix never runs (see above), fetches stay unauthenticated.
- **Rotating it.** From `secrets/`, in fish: `read -s PAT; printf 'access-tokens = github.com=%s\n' $PAT | agenix -e github-token.age`, commit, then switch each host. If the old token is already dead, that switch can't fetch inputs: run it once with `NIX_CONFIG="access-tokens = github.com="(gh auth token)` set.

### Atuin history sync
Every host points atuin at `https://shellsync.cmb.software`. Sync encryption uses one shared key, `secrets/atuin-key.age` (a copy of atuin's `key` file), whose recipients are listed in `agenix-rules.nix`. `dumbo` and `nemo` set the sync address but can't decrypt the key yet.

- **The key path isn't atuin's default `key`**, so agenix's `ln -sfT` never replaces an existing key before the local store is migrated. On Linux the `atuin-daemon` user unit is ordered after `agenix.service`.
- **A dangling key link is safe.** If the secret isn't decrypted yet, atuin refuses to write records rather than generating a key through the symlink; the command still lands in the plaintext `history.db`.
- **Existing stores need a one-time migration.** A host that already ran atuin has its record store encrypted under its own local key. After the first switch with `atuin-key` enabled, stop the daemon, run `atuin store purge` (drops the records the shared key can't decrypt) and `atuin history init-store` (re-creates them from `history.db`), and confirm with `atuin store verify`.
- **Login is still per host.** The sync session lives in atuin's local `meta.db`: run `atuin login -u <user>` once per host and leave the key prompt blank to use the key file. Typing a different key makes atuin re-encrypt the store and rewrite `key_path`, which fails on the read-only secret.

### Linux login shell: bash, with a fish handoff
On every standalone Linux host (`bambi`, `figment`, `thumper`) bash stays the `/etc/passwd` login shell, and `custom.bash.fishHandoff.enable` (`packages/bash.nix`) appends an `exec fish` to `.bashrc` for interactive sessions. Home Manager can't change the login shell, and a nix-profile fish there breaks logins if the profile ever goes missing. The guards in that block (`$-`, a `__NIXCFG_FISH_HANDOFF` sentinel, `TERM`/`INSIDE_EMACS`, and a `command -v fish` check) are each load-bearing; read its comment before trimming any. Both NixOS hosts set fish directly in `modules/nixos/user.nix`.

### beckbook-pro
Home Manager there was split out of the nix-darwin config into its own standalone output. Rolling the system back to a generation from before the split re-activates the embedded Home Manager.

### NixOS (sweetums and nemo)
- **Lockout risk.** A bad `users`, `services.openssh`, or `networking` change can lock you out. Use `nixos-rebuild dry-activate` (or `switch-to-configuration dry-activate` on a built system) to see which units restart, and keep an existing SSH session open while confirming a switch from a second one. GRUB keeps previous generations, but on the VPS reaching GRUB means the provider's console.
- **Keep public SSH open.** On `sweetums`, the WireGuard tunnel to the home Firewalla is down whenever home is. Disabling root SSH login is the planned next hardening step.
- **`sweetums` hardware.** Its `hardware-configuration.nix` came from the provider's install and should only change if the disk layout does.
- **Builds on the target don't see the flake's extra caches.** `nixConfig.extra-substituters` only applies where the flake is evaluated. A deploy with `--build-host` builds through the target's own daemon, so a cache an input needs must also be in the host's `nix.settings.substituters`/`trusted-public-keys`. The first deploy after adding one still builds without it, since the daemon reads the new `nix.conf` only once that generation is active.
- **The primary user has no password** (`modules/nixos/user.nix`), so a NixOS host must set `security.sudo.wheelNeedsPassword = false` or give the user a `hashedPassword`; otherwise `sudo` is unusable.

### nemo
- **Recovery access.** OVH supplies the public IPv4 route by DHCP on `enp6s0`. SSH as `chris` with the `beckbook-pro` key. Root SSH and password logins are disabled. Keep the OVH KVM available for boot and network changes.
- **Leaving rescue mode.** In the OVH control panel, select **Server → Boot mode → Boot from hard disk**, apply the change and reboot. Ejecting the virtual CD alone leaves OVH's network rescue image selected.
- **Storage.** Each NVMe has a 1 GiB EFI partition and a member of the `nemo` Btrfs RAID1 filesystem (data and metadata). Mount the top level with `subvolid=5` to see `@root`, `@nix`, `@home`, and `@var`. A root snapshot excludes the other three. A missing disk can require manual degraded recovery.
- **UEFI.** GRUB writes the fallback loader and generations to both `/boot` (`NEMO_EFI_A`) and `/boot2` (`NEMO_EFI_B`). Check both are mounted before rebuilding, especially after replacing a drive. The ESPs are separate from Btrfs.
- **Device names.** The NVMe numbers swapped on the first reboot. Use the filesystem labels and check drive serials before working on a specific disk.

### Disposable GitHub Actions runners (nemo, registration only)

Only nemo imports `hosts/nixos/nemo/github-runners.nix`. The controller is enabled and registered as `nemo-ci` in the Default group of [Cbeck527/esp32-ooler-proxy](https://github.com/Cbeck527/esp32-ooler-proxy). Both jobs still run on GitHub-hosted runners. No live job has been dispatched to the scale set. The guest includes the Clang and CMake toolchain for `host-tests`. The firmware job uses Docker and sudo and should stay on GitHub-hosted runners. Leave thumper and existing CI routing alone through the pilot.

`flake.nix` pins a reviewed commit of [the fork](https://github.com/Cbeck527/microvm-github-runners/tree/nemo-ci) with its own dependencies. `modules/nixos/github-runner-microvms.nix` requires Cloud Hypervisor and shares only the public cache settings from `modules/nixos/public-caches.nix`. Each job gets a fresh ext4 disk, a read-only guest closure with a private overlay and a guest-local Lix daemon. There is no host store or daemon access.

**Local verification.** From dotfiles, use the locked fork and the real pilot URL with a dummy App ID and ciphertext path. **Never activate the fixture.** The nested test needs nested KVM. The online test runs two VMs in a private network namespace and checks DNS, GitHub HTTPS, network isolation and a signed `my-prompt` download.

```bash
set -euo pipefail
nix flake check ./tests/nemo-runners --no-write-lock-file
nix build --no-link ./tests/nemo-runners#nested --no-write-lock-file
nix run ./tests/nemo-runners#online --no-write-lock-file
nh os build -H nemo --out-link ./result-nemo-fixture --no-rom --no-write-lock-file ./tests/nemo-runners
```

- **Updates.** Develop in `../microvm-github-runners` on `nemo-ci`. Run its Go and flake checks. After publication, update the revision in `flake.nix`, run `nix flake lock`, review the diff and run `scripts/audit-flake-inputs.sh`. Never commit a local path lock.
- **Access.** Confirm authorization before installing the App, changing workflows or switching nemo. Recheck all workflows and runner labels. The pilot is private with fork PR workflows disabled. Before granting a public repo access, require approval for every external contributor. Use minimal job permissions, no persisted checkout credentials, no secrets and no privileged checkout of PR code via `pull_request_target`. Keep cache publication separate.
- **Key and rotation.** The dedicated [nemo-microvm-github-runners App](https://github.com/settings/apps/nemo-microvm-github-runners) needs repository Administration read/write and Metadata read for the pilot only. No webhook is needed. Use the App ID from General settings in `githubApp.id`. The controller looks up the installation ID. From `secrets/`, run `agenix -e nemo-github-runner-app.age < /path/to/new-key.pem`, check with `agenix --check` and verify decryption to `/dev/null`. Recipients are the nemo host key and `chris-beckbook-pro`. Track only the ciphertext. The NixOS secret is root-only at `/run/agenix/nemo-github-runner-app`. Replacing the ciphertext restarts the controller on the next switch. Confirm registration before retiring the previous key.
- **Idle state.** The controller and its GitHub listener stay up. Expect `scale set ready` and `cloud-hypervisor pool ready` in the journal, zero individual runners on GitHub and no `ghr-nemo-ci-*` VM units. The private `microbr` bridge at `10.231.0.1/24` can show `NO-CARRIER` while no TAPs are attached.
- **Deployment.** Build the real flake with `nh os build -H nemo --out-link ./result-nemo-ci .`, check both ESPs, save the running generation and inspect `sudo ./result-nemo-ci/bin/switch-to-configuration dry-activate`. Keep OVH KVM and an SSH session available. After an authorized switch, verify a second SSH connection and the public DHCP route.
- **Before routing work.** Get approval for a manual, secret-free `runs-on: nemo-ci` workflow. Check JIT exchange, cancellation, timeout, restart adoption and cleanup before permitting outside PRs. Keep `maxRunners = 1` until load and disk use have been measured.
- **Operations and rollback.** Inspect `journalctl -u microvm-scaleset -u ghr-network` and `systemctl list-units 'ghr-nemo-ci-*'`. The runner cannot auto-update, so review nixpkgs and the fork at least monthly and rerun the tests. Stop routing work and drain before reconfiguring the network, scope, name or work directory. Stopping the controller leaves transient VMs alive. Verify no guest units, `ghrunner*` TAPs, job files under `/var/lib/microvm-scaleset`, per-VM GC roots or runner registrations remain. Disable the module, switch back to a reviewed generation and verify SSH, routes and firewall. The bridge and `ghr_guard` nftables tables survive service stops to protect running VMs. A reboot after disabling clears them. Never flush the host ruleset. If retiring the pilot, remove the obsolete scale set and revoke App access.

### thumper
- **Hand-managed host state.** sshd, sudo, accounts, `/etc/nftables.conf`, and `/etc/nix` are not in this repo. Daemon Nix settings (`trusted-users`, substituters, `keep-*`, store optimisation) go in `/etc/nix/nix.custom.conf`, which lists the flake's `nixConfig` caches except `nix.cmb.software`, so CI jobs (untrusted Nix users, which ignore flake `nixConfig`) use them too.
- **Garbage collection** runs as Home Manager's `nix.gc` systemd user timer: it only expires this user's profile generations, and needs `loginctl enable-linger` to fire on schedule.
- **`~/.kube/config` is a manual copy** of the root-only `/etc/rancher/k3s/k3s.yaml` (`umask 077; sudo cat /etc/rancher/k3s/k3s.yaml > ~/.kube/config`), which `KUBECONFIG` points at (see k3s).

### system-manager (thumper)
`systemConfigs.<host>` applies NixOS-style modules to a non-NixOS host with [system-manager](https://github.com/numtide/system-manager).

- **What it adds to the host.** Besides the declared units: `/etc/profile.d/system-manager-path.sh` and `/etc/environment.d/10-system-manager.conf` put `/run/system-manager/sw/bin` on PATH for login shells and systemd user sessions, ahead of Home Manager's profile and Debian's directories, with `/run/wrappers/bin` (setuid `mount`/`umount` wrappers) ahead of it in login shells; a tmpfiles rule links `/run/current-system` to `/run/system-manager`. Anything in `environment.systemPackages` lands in `sw/bin` and shadows Debian's and Home Manager's binaries: on `thumper`, k3s's `kubectl`, `crictl`, and `ctr`.
- **userborn is off** (see `modules/system-manager/defaults.nix`), so `users.users`/`users.groups` declarations do nothing: use `DynamicUser` for services and create any static account by hand. The engine still tries to restart `userborn.service` on every switch and logs `ERROR ... Unit userborn.service not found`; that is expected.
- **Units get a Nix-only PATH**, without `/usr/bin` or `/usr/sbin`. Add tools with `systemd.services.<name>.path`.
- **Overlays go through `makeSystemConfig`'s `overlays` argument**, never the `nixpkgs.overlays` option (see the comment in `flake.nix`).
- **`boot` takes one definition.** system-manager stubs `boot` as `types.raw`, never applied to the host, and `k3s.nix` already defines it. Apply kernel modules and sysctls by hand or through `environment.etc`.
- **It follows our nixpkgs**, unlike other cached inputs, so system services come from the same nixpkgs; update the two together (`nix flake update nixpkgs system-manager`). The cost: the profile bundles `system-manager-engine`, a Rust build that compiles locally once per nixpkgs bump. The CLI run with `nix run --inputs-from . system-manager` uses the input's own lock and is substituted from `cache.numtide.com`.
- **Rollback.** `nix run --inputs-from . system-manager -- deactivate --sudo` removes the `/etc` files and units. It leaves an empty `/etc/systemd/system/system-manager.target.wants/`, and `/run/current-system`, `/run/system-manager`, and `/run/wrappers` until the next reboot.

### k3s (thumper)
`modules/system-manager/k3s.nix` imports nixpkgs' NixOS k3s module; `hosts/system-manager/thumper` enables a single-node server.

- **Switches restart k3s.** A system-manager switch that changes the k3s unit restarts it; `KillMode=process` keeps pods running.
- **node-ip depends on the host key.** If it changes (a reinstall), the `k3s-config` oneshot can't decrypt `secrets/thumper-k3s-config.age` and k3s doesn't start: update `thumper` in `agenix-rules.nix` and re-encrypt.
- **The host firewall.** `/etc/nftables.conf` (hand-managed) drops by default on `input` and `forward`, and a drop in any base chain is final, so the accepts k3s adds through iptables-nft can't let pod traffic through. Three rules do: `iifname "cni0" accept` on `input` (pods reaching the host and the API server), plus `ct state established,related accept` and `iifname "cni0" accept` on `forward` (pod egress and pod-to-pod). There is deliberately no `ip daddr 10.42.0.0/16 accept`: NodePort traffic is DNAT'd to pod addresses before `forward`, so that rule would publish every NodePort on every public address. Use `systemctl reload nftables`, never `restart`: a restart flushes the whole ruleset, k3s's tables included; after an accidental restart, run `sudo systemctl restart k3s`. The `dropped_forward` counter shows what the forward chain drops.
- **kubectl reads the root-only kubeconfig unless `KUBECONFIG` is set.** k3s's own `kubectl` comes first on PATH, and with `KUBECONFIG` unset it uses `/etc/rancher/k3s/k3s.yaml` whenever that exists, never `~/.kube/config`. Keep `k3s.yaml` root-only (no `--write-kubeconfig-mode`): CI jobs on this host must not be able to read it.
- **Rollback.** Remove the k3s import, `services.k3s`, and `custom.k3s.configAgeFile` from `hosts/system-manager/thumper` (the option is declared by the import), run the system-manager switch, then `sudo "$(nix build --no-link --print-out-paths --inputs-from . nixpkgs#k3s_1_36)/bin/k3s-killall.sh"` to stop containers and remove `cni0`, `flannel.1`, and k3s's iptables rules. State is in `/etc/rancher`, `/var/lib/rancher`, `/var/lib/kubelet`, `/var/lib/cni`, `/run/k3s`, and `/run/flannel`. Finally drop the `cni0` rules from `/etc/nftables.conf` (the pre-k3s file is kept as `/etc/nftables.conf.pre-k3s`) and reload nftables.

### GitHub Actions runners (thumper)
`modules/system-manager/github-runner.nix` imports nixpkgs' NixOS runner module and sets defaults for every `services.github-runners` entry; `hosts/system-manager/thumper` declares one entry per repository.

- **One entry per runner.** Entry `thumper-<repo>` becomes unit `github-runner-thumper-<repo>` and runner `thumper-<repo>`, labelled `self-hosted`, `Linux`, `X64`, `thumper`, and `nix`. The module asserts `count = 1` and no `orgs`: both fan one entry out into several units sharing one workspace, which each runner wipes when it starts. For parallel jobs, add more entries.
- **Never run a runner as `chris`.** `chris` has passwordless sudo and is a Nix `trusted-user`, so every job would effectively be root. Runners use `DynamicUser` with `ProtectSystem=strict`, `ProtectHome`, and `PrivateUsers`; jobs can't read `/home`, `k3s.yaml`, the host key, or the token. They reach the k3s API on localhost without credentials: if CI should ever deploy, give it a namespaced ServiceAccount token as its own secret, never `k3s.yaml`.
- **A switch that restarts a runner kills its running job.**
- **The token is a fine-grained PAT, expiring 2027-12-04**, covering only the runner repositories, with Repository → Administration: read and write. `secrets/thumper-github-runner.age` is encrypted to thumper's host key and `chris-beckbook-pro`. Every job re-registers with it (the runners are ephemeral), so an expired PAT stops all runners after their next job. Rotate it with `read -s PAT; printf '%s' $PAT | agenix -e thumper-github-runner.age` (fish, from `secrets/`), then run the system-manager switch: restarting `github-runner-token` restarts the runners, and they register again. Adding a repository means adding it to the PAT's repository access too.
- **The repositories are public.** Their Actions settings require approval for every outside contributor's fork pull request (`all_external_contributors`); otherwise a fork could set `runs-on: [self-hosted, thumper]` and run code here. Set the same before adding another public repository.
- **Jobs get Lix, not a Nix installer.** The unit's PATH has bash, coreutils, git, gnutar, gzip, and Lix. Jobs connect to the daemon as untrusted users, so a flake's `nixConfig` substituters are ignored for them; they get the caches in `/etc/nix/nix.custom.conf`. Workflow steps that install Nix (such as `DeterminateSystems/nix-installer-action`) need root and don't belong in thumper jobs.
- **A failed registration isn't retried.** The unit restarts only on success, so a registration that fails (network not up at boot, expired PAT, GitHub outage) leaves it dead. If a runner is offline or missing on GitHub, check `systemctl status github-runner-thumper-<repo>`, fix the cause, and restart the unit.
- **The runner version follows nixpkgs** (`--disableupdate`). GitHub stops queueing jobs to a runner left un-updated for 30 days after a newer runner release, so update `nixpkgs` at least monthly. If jobs sit queued while the runner shows Idle, check its version first.
- **Rollback.** Remove the runner import, `services.github-runners`, and `custom.githubRunner.tokenAgeFile` from `hosts/system-manager/thumper`, run the system-manager switch, delete the idle runners under each repository's Settings → Actions → Runners, and revoke the PAT. State is in `/var/lib/private/github-runner` (which holds the PAT copies), `/var/cache/private/github-runner-work`, and `/var/log/private/github-runner`, with host-side symlinks under `/var/lib/github-runner`, `/var/cache/github-runner-work`, and `/var/log/github-runner`.

## Editing Guidelines
- Use 2-space indentation in Nix files, and run `nix fmt` after editing them.
- Keep attribute sets easy to scan, with one logical concern per block; prefer small, composable modules.
- Follow the naming pattern `modules/<platform-or-concern>/<feature>.nix` and `hosts/<eval-type>/<host>/default.nix`.
- Keep shell scripts in `bash` with `set -euo pipefail`.
- When changing a package source in `packages/`, update every hash together (e.g. all per-system assets in `packages/gitea-cli.nix`).
- When changing flake inputs, review `flake.lock` and the output of `scripts/audit-flake-inputs.sh`.

## Validation
There is no test suite.

- **`nix flake check` covers little.** It runs the formatting check, checks the overlays, and evaluates `sweetums` and `nemo`. It doesn't evaluate `darwinConfigurations`, `homeConfigurations`, or `systemConfigs`, so evaluate the ones a change touches:
  - `nix eval --raw .#darwinConfigurations.<host>.system.drvPath`
  - `nix eval --raw '.#homeConfigurations."<user>@<host>".activationPackage.drvPath'`
  - `nix eval --json .#systemConfigs --apply 'builtins.mapAttrs (_: c: c.drvPath)'`
- **Refactors that should not change behavior:** compare each affected host's top-level `drvPath` before and after. Identical paths prove a no-op; otherwise use `nix-diff` on the two `.drv` files. Moving `home.packages` between layers or reordering imports changes the hash without changing the set, so compare sorted package names.
- **Before applying:** `nh darwin build`, `nh home build`, and `nh os build` show a package diff against the running generation.
- **After adding or changing a secret**, confirm it decrypts: `nix run --inputs-from . nixpkgs#age -- -d -i ~/.ssh/id_ed25519 secrets/<name>.age`.

## Commit And PR Guidance
- Prefer concise semantic commit messages. Scopes such as `flake:`, `darwin:`, `home-manager:`, or a host name help when they add clarity.
- Pull requests should say which hosts or modules changed, which validation commands ran, and whether an `nh … switch` is still needed as a manual follow-up.
- Include screenshots only for documentation or visual asset changes under `etc/doc/`.

## Security
- Never commit plaintext secrets or machine-private values. Secrets are committed only as agenix-encrypted `secrets/*.age` files.
- Review `flake.lock` changes before applying them to a live machine.
