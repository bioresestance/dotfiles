{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    attrNames
    concatStringsSep
    mkBefore
    mkDefault
    mkEnableOption
    mkIf
    mkOption
    optional
    optionalAttrs
    toShellVars
    types
    ;
  cfg = config.module.system.autoUpdate;

  safeDirectories =
    if cfg.git.safeDirectories != [ ] then
      cfg.git.safeDirectories
    else
      optional (cfg.repoPath != null) cfg.repoPath;

  notifyUser = if cfg.notification.user != null then cfg.notification.user else cfg.repoUser;

  orEmpty = value: if value == null then "" else value;
  boolFlag = value: if value then "1" else "0";

  autoUpdateScript = pkgs.writeShellApplication {
    name = "nix-flake-auto-update";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.openssh
      config.nix.package
    ];
    text = builtins.readFile ./nix-flake-auto-update.sh;
  };

  # Shared by the timer service and the interactive command.
  updateEnv = {
    AUTOUPDATE_REPO = cfg.repoPath;
    AUTOUPDATE_REPO_USER = orEmpty cfg.repoUser;
    AUTOUPDATE_NIX_TARGETS = concatStringsSep " " cfg.nixosTargets;
    AUTOUPDATE_NIXOS_REBUILD = "${config.system.build.nixos-rebuild}/bin/nixos-rebuild";
    AUTOUPDATE_NOTIFY = boolFlag cfg.notification.enable;
    AUTOUPDATE_NOTIFY_USER = orEmpty notifyUser;
    AUTOUPDATE_NOTIFY_COMMAND = cfg.notification.command;
    AUTOUPDATE_NOTIFY_APP = cfg.notification.appName;
    AUTOUPDATE_NOTIFY_ICON = orEmpty cfg.notification.icon;
    AUTOUPDATE_NOTIFY_TIMEOUT = toString cfg.notification.timeoutMs;
    AUTOUPDATE_NOTIFY_EXTRA = concatStringsSep " " cfg.notification.extraArgs;
    AUTOUPDATE_GIT_MESSAGE = cfg.git.commitMessagePrefix;
    AUTOUPDATE_GIT_PUSH = boolFlag cfg.git.enablePush;
    AUTOUPDATE_GIT_REMOTE = cfg.git.remote;
    AUTOUPDATE_GIT_BRANCH = orEmpty cfg.git.branch;
    AUTOUPDATE_GIT_ALLOW_DIRTY = boolFlag cfg.git.allowDirty;
  };

  # Interactive runs print to the terminal instead of notifying, and allow
  # uncommitted work (only flake.lock is ever committed).
  interactiveEnv = updateEnv // {
    AUTOUPDATE_NOTIFY = "0";
    AUTOUPDATE_GIT_ALLOW_DIRTY = "1";
  };

  interactiveCommand = pkgs.writeShellScriptBin cfg.command.name ''
    ${toShellVars interactiveEnv}
    export ${concatStringsSep " " (attrNames interactiveEnv)}
    exec ${autoUpdateScript}/bin/nix-flake-auto-update "$@"
  '';
in
{
  options.module.system.autoUpdate = {
    enable = mkEnableOption "automatic flake update";

    repoPath = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "/home/aaron/.dotfiles";
      description = "Absolute path to the flake repository to update.";
    };

    repoUser = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "aaron";
      description = "User account that owns the repo; nix flake update and git operations run as this user.";
    };

    nixosTargets = mkOption {
      type = types.listOf types.str;
      default = [ config.networking.hostName ];
      description = "List of nixosConfigurations attributes to rebuild.";
    };

    command = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Install an interactive command that runs the same update as the
          timer: update inputs, rebuild (via sudo), then commit and push
          flake.lock. Takes an optional nixos-rebuild action
          (switch, boot, test or build; default switch).
        '';
      };

      name = mkOption {
        type = types.str;
        default = "nix-rebuild";
        description = "Name of the interactive update command.";
      };
    };

    notification = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable desktop notifications via notify-send (or custom command).";
      };

      user = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "User account whose desktop session should receive notifications (falls back to repoUser when unset).";
      };

      command = mkOption {
        type = types.str;
        default = "${pkgs.libnotify}/bin/notify-send";
        description = "Command used to send notifications.";
      };

      appName = mkOption {
        type = types.str;
        default = "Nix Auto Update";
        description = "Application name shown in notifications.";
      };

      icon = mkOption {
        type = types.nullOr types.str;
        default = "preferences-system-updates";
        description = "Notification icon name or path.";
      };

      timeoutMs = mkOption {
        type = types.int;
        default = 8000;
        description = "Notification timeout in milliseconds.";
      };

      extraArgs = mkOption {
        type = types.listOf types.str;
        default = [ "--hint=int:transient:1" ];
        description = "Extra flags appended to the notification command.";
      };
    };

    git = {
      commitMessagePrefix = mkOption {
        type = types.str;
        default = "Auto-update";
        description = "Prefix for the auto-generated git commit message.";
      };

      enablePush = mkOption {
        type = types.bool;
        default = true;
        description = "Push the lockfile commit after a successful rebuild.";
      };

      remote = mkOption {
        type = types.str;
        default = "origin";
        description = "Git remote to push to.";
      };

      branch = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Branch to push to (falls back to current branch when null).";
      };

      safeDirectories = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "List of repository paths to mark as Git safe.directory for root-run commands.";
      };

      allowDirty = mkOption {
        type = types.bool;
        default = false;
        description = "Let the timer run even if the Git working tree has uncommitted changes (only flake.lock is committed either way).";
      };
    };

    timer = {
      onCalendar = mkOption {
        type = types.str;
        default = "daily";
        description = "systemd OnCalendar expression for the update timer.";
      };

      onBootSec = mkOption {
        type = types.str;
        default = "15min";
        description = "Delay after boot before the timer first triggers.";
      };

      randomizedDelaySec = mkOption {
        type = types.nullOr types.str;
        default = "1h";
        description = "Randomized delay added to the timer (set null to disable).";
      };

      persistent = mkOption {
        type = types.bool;
        default = true;
        description = "Persist missed timer events so updates run once per day even if offline.";
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.repoPath != null;
        message = "module.system.autoUpdate.repoPath must be set when enabling auto updates.";
      }
    ];

    programs.git = mkIf (safeDirectories != [ ]) {
      enable = mkDefault true;
      config.safe.directory = mkBefore safeDirectories;
    };

    environment.systemPackages = mkIf cfg.command.enable [ interactiveCommand ];

    systemd.services.nix-flake-auto-update = {
      description = "Automatic flake update and rebuild";
      # This unit runs nixos-rebuild switch itself; restarting it mid-switch
      # would kill the update. Matches upstream system.autoUpgrade.
      restartIfChanged = false;
      unitConfig.X-StopOnRemoval = false;
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        WorkingDirectory = cfg.repoPath;
        ExecStart = "${autoUpdateScript}/bin/nix-flake-auto-update switch";
      };
      environment = updateEnv;
    };

    systemd.timers.nix-flake-auto-update = {
      description = "Schedule automatic flake updates";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.timer.onCalendar;
        OnBootSec = cfg.timer.onBootSec;
        Persistent = cfg.timer.persistent;
        Unit = "nix-flake-auto-update.service";
      }
      // optionalAttrs (cfg.timer.randomizedDelaySec != null) {
        RandomizedDelaySec = cfg.timer.randomizedDelaySec;
      };
    };
  };
}
