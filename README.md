# dotfiles-final-final-v2

![dotfiles-final-final-v2](etc/doc/final-final-v2.jpg)

Pure nix version of [my dotfiles](https://github.com/Cbeck527/dotfiles) because
I am trying to be good at computers.

## Docs

- [Dynamic bootstrap installer](installer/README.md): Cloudflare Worker scaffold
  for `dotfiles.cmb.software`, with host, Git ref, and build options.
- [Debian bootstrap](etc/doc/debian-bootstrap.md)

## Day to day

`nh` finds this repo through `NH_FLAKE`, and picks the config by hostname
(and username, for Home Manager):

- `nh darwin switch`: the macOS system (sudo)
- `nh home switch`: standalone Home Manager (`beckbook-pro`, Coder), no sudo
- `nh os switch`: a NixOS host; add `--target-host`/`--build-host` to deploy
  over SSH
- `nix flake update [input...]`, `nix flake check`, `nix fmt`

## Layout

Each host file under `hosts/` imports everything it uses explicitly, so it can be
read on its own:

- `hosts/darwin/<host>`, `hosts/nixos/<host>`, `hosts/linux/coder`: one file per
  host. Each one picks its system modules and Home Manager layers and adds its own
  settings.
- `modules/darwin/`, `modules/nixos/`: system modules (defaults, the user
  account, Homebrew, services).
- `modules/home/`: Home Manager layers. `base` goes on every host, `darwin` on the
  Macs, and `dev` on machines I write code on.
- `modules/shared/`: options and Nix settings used by every platform.
- `packages/`: Home Manager program modules (fish, git, tmux, ...) and custom
  package derivations (`gitea-cli`, `datadog-pup`).

See [AGENTS.md](AGENTS.md) for the details.
