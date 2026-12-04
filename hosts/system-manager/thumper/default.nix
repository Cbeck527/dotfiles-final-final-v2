{ pkgs, ... }:
{
  imports = [
    ../../../modules/system-manager/defaults.nix
    ../../../modules/system-manager/k3s.nix
    ../../../modules/system-manager/github-runner.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  services.k3s = {
    enable = true;
    # Pinned minor: Kubernetes can't skip minor versions, so bump this by hand,
    # one minor at a time. nixpkgs drops EOL minors, which fails eval and forces
    # the bump.
    package = pkgs.k3s_1_36;
    role = "server";
    # No public ingress yet: ServiceLB would bind LoadBalancer ports on all five
    # public addresses. Traefik is off with it.
    disable = [
      "traefik"
      "servicelb"
    ];
    # eno1 carries all five public addresses; keep flannel on it
    extraFlags = [ "--flannel-iface=eno1" ];
  };

  # node-ip: with five addresses on eno1, k3s refuses to pick one. Encrypted
  # so the address stays out of this repo.
  custom.k3s.configAgeFile = ../../../secrets/thumper-k3s-config.age;

  # GitHub Actions: one runner per repository, since personal accounts have no
  # account-level runners. github-runner.nix makes each one ephemeral and gives
  # it the token and an on-disk workspace. Both repositories are public, so
  # their Actions settings require approval before any outside contributor's
  # workflow runs: otherwise a fork's pull request could run code here.
  custom.githubRunner.tokenAgeFile = ../../../secrets/thumper-github-runner.age;

  services.github-runners = {
    thumper-my-prompt = {
      enable = true;
      url = "https://github.com/Cbeck527/my-prompt";
      extraLabels = [
        "thumper"
        "nix"
      ];
    };
    thumper-skifree-wasm = {
      enable = true;
      url = "https://github.com/Cbeck527/skifree-wasm";
      extraLabels = [
        "thumper"
        "nix"
      ];
    };
  };
}
