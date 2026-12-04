{
  nixosModulesPath,
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.githubRunner;
  tokenFile = "/run/github-runner-token/pat";
  runners = lib.filterAttrs (_: runner: runner.enable) config.services.github-runners;

  # The module's default workspace is the unit's RuntimeDirectory, but /run is
  # noexec (and RAM-backed) on Debian, so a job couldn't run anything from its
  # checkout. A CacheDirectory puts it on disk instead.
  workDir = name: "/var/cache/github-runner-work/${name}";
in
{
  # nixpkgs' NixOS runner module (services.github-runners), unchanged
  imports = [ "${nixosModulesPath}/services/continuous-integration/github-runners.nix" ];

  options.custom.githubRunner.tokenAgeFile = lib.mkOption {
    type = lib.types.path;
    description = ''
      agenix file holding the fine-grained PAT every runner registers with,
      encrypted to the host's SSH key. Decrypted at boot into ${tokenFile}.
    '';
  };

  # Settings every runner entry gets
  options.services.github-runners = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          config = {
            tokenFile = lib.mkDefault tokenFile;
            # One job per registration: the module wipes state and re-registers
            # after every job, so nothing carries over between runs
            ephemeral = lib.mkDefault true;
            # A runner stopped while idle (a switch, a reboot) stays registered;
            # without this, registering again under the same name fails
            replace = lib.mkDefault true;
            workDir = workDir name;
          };
        }
      )
    );
  };

  config = lib.mkIf (runners != { }) {
    assertions = lib.mapAttrsToList (name: runner: {
      assertion = runner.count == 1 && runner.orgs == { };
      message = "services.github-runners.${name}: `count` and `orgs` would share one workspace; add one entry per runner instead";
    }) runners;

    systemd.services =
      lib.mapAttrs' (
        name: _:
        lib.nameValuePair "github-runner-${name}" {
          # The dependency sits on the runner's side, in its own unit file
          requires = [ "github-runner-token.service" ];
          after = [ "github-runner-token.service" ];
          serviceConfig = {
            CacheDirectory = [ "github-runner-work/${name}" ];
            # systemd mounts a DynamicUser unit's state and cache directories
            # id-mapped and noexec
            ExecPaths = [ (workDir name) ];
            # The module binds workDir onto itself, which hides the id-mapped
            # mount: the directory then shows up owned by nobody, and the
            # runner can't write to it
            BindPaths = lib.mkForce [ ];
          };
        }
      ) runners
      // {
        github-runner-token = {
          description = "Decrypt the GitHub Actions runner token with the SSH host key";
          serviceConfig = {
            Type = "oneshot";
            # Keeps the RuntimeDirectory, and the file, while the runners run
            RemainAfterExit = true;
            RuntimeDirectory = "github-runner-token";
            RuntimeDirectoryMode = "0700";
            UMask = "0077";
            # The runner reads the token with $(<file), which drops the
            # trailing newline an editor leaves
            ExecStart = lib.escapeShellArgs [
              (lib.getExe pkgs.age)
              "--decrypt"
              "--identity"
              "/etc/ssh/ssh_host_ed25519_key"
              "--output"
              tokenFile
              "${cfg.tokenAgeFile}"
            ];
          };
        };
      };
  };
}
