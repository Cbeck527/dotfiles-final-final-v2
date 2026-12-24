{
  pkgs,
  lib,
  ...
}:

{
  imports = [ ../shared/nix.nix ];

  # package config
  nixpkgs = {
    config = {
      allowUnfree = true;
      allowUnfreePredicate = (_: true);
    };
  };

  nix = {
    settings = {
      # Sandbox disabled until https://git.lix.systems/lix-project/lix/issues/1304
      # is fixed: macOS 27 rejects Lix's sandbox profile (`(with errno ENOTSUP)`
      # is no longer an allowed errno), so every sandboxed build exits 1 with
      # no log. Restore "relaxed" afterwards, not "true": "relaxed" allows
      # per-derivation opt-out via __noChroot, which emacs-macport needs
      # because byte-compiling url.el triggers GnuTLS cert scanning of
      # /etc/ssl/certs, which strict sandboxing blocks.
      sandbox = false;

      trusted-users = [ "@admin" ];

      # GC keeps the build inputs and .drv files of live outputs, so dev shells
      # (direnv) don't have to rebuild or re-download after a collection
      keep-outputs = true;
      keep-derivations = true;

      extra-platforms = lib.mkIf (pkgs.stdenv.hostPlatform.system == "aarch64-darwin") [
        "x86_64-darwin"
      ];
    };

    optimise.automatic = true;

    gc = {
      automatic = true;
      interval = {
        Weekday = 0;
        Hour = 2;
        Minute = 0;
      };
      options = "--delete-older-than 30d";
    };
  };

  programs.nix-index.enable = true;

  # Add shells installed by nix to /etc/shells file
  environment.shells = with pkgs; [
    bashInteractive
    fish
    zsh
  ];

  # Enable zsh for compatibility, but use fish as default shell
  programs.zsh.enable = true;
  environment.variables.SHELL = "${pkgs.fish}/bin/fish";

  environment = {
    systemPackages = with pkgs; [
      coreutils
      findutils
      diffutils
      gnused
      gnutls
    ];
  };

  fonts.packages = with pkgs; [
    nerd-fonts.symbols-only
    ibm-plex
  ];

  programs = {
    fish.enable = true;
  };

  system.defaults = {
    dock = {
      autohide = true;
      autohide-delay = 0.0;
      autohide-time-modifier = 0.0;
      mru-spaces = false;
      dashboard-in-overlay = true;
    };

    finder = {
      AppleShowAllExtensions = true;
      FXEnableExtensionChangeWarning = false;
      _FXShowPosixPathInTitle = true;
      FXPreferredViewStyle = "Nlsv";
      ShowExternalHardDrivesOnDesktop = true;
      ShowRemovableMediaOnDesktop = true;
    };

    SoftwareUpdate.AutomaticallyInstallMacOSUpdates = false;

    NSGlobalDomain = {
      ApplePressAndHoldEnabled = false;
      InitialKeyRepeat = 15;
      KeyRepeat = 2;
      NSDocumentSaveNewDocumentsToCloud = false;
      NSNavPanelExpandedStateForSaveMode = true;
      NSNavPanelExpandedStateForSaveMode2 = true;
      PMPrintingExpandedStateForPrint = true;
      PMPrintingExpandedStateForPrint2 = true;
    };

    universalaccess = {
      closeViewScrollWheelToggle = true;
      closeViewZoomFollowsFocus = true;
    };

    CustomUserPreferences = {
      "com.apple.finder" = {
        FXInfoPanesExpanded = {
          Comments = 1;
          General = 1;
          MetaData = 1;
          Name = 1;
          OpenWith = 1;
          Privileges = 1;
        };
      };
      "com.apple.NetworkBrowser" = {
        BrowseAllInterfaces = 1;
      };
      "com.apple.print.PrintingPrefs" = {
        "Quit When Finished" = true;
      };
    };
  };

  system.keyboard = {
    enableKeyMapping = true;
    remapCapsLockToControl = true;
  };

  # Use touch ID for sudo auth
  security.pam.services.sudo_local.touchIdAuth = true;

  # TODO: configure sleep policy via nix-darwin (replaces the old launchd
  # `caffeinate -i -u -s -d` daemon that lived in modules/darwin/services.nix).
  # Values are idle minutes (>0) or "never"; consider setting per-host (e.g.
  # "never" on dumbo vs. laptop-friendly timeouts on beckbook-pro).
  # power.sleep = {
  #   computer = "never";
  #   display = "never";
  #   harddisk = "never";
  #   allowSleepByPowerButton = false;
  # };

  # Used for backwards compatibility, please read the changelog before changing.
  # $ darwin-rebuild changelog
  system.stateVersion = 6;
}
