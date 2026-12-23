# Bromma-Laptop module selection and host-wide choices.
# Device networking and boot tuning are in sibling files.

{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./stability.nix
    ./networking.nix

    # All reusable feature modules (each is off until enabled below)
    ../../Modules

    # Users
    ../../Modules/Users/aaron
  ];

  # Base features
  module.common.printing.enable = true;

  # Enable hardware modules
  module.hardware.audio.enable = true;
  module.hardware.networking = {
    enable = true;
    hostName = "Bromma-Laptop";
    bluetooth.enable = true;
    useIwd = true; # Use iwd instead of wpa_supplicant - more stable with mt76 drivers
  };
  module.hardware.gpu.hybrid = {
    enable = true;
    nvidiaBusId = "PCI:100:0:0";
    amdgpuBusId = "PCI:101:0:0";
  };

  # NVIDIA 620.85.02 shares an RM stack across concurrent ACPI notifications in
  # the proprietary kernel module. On this laptop that oopses during suspend.
  # Keep the fix local until it is included in the packaged driver.
  hardware.nvidia.package = lib.mkForce (
    config.boot.kernelPackages.nvidiaPackages.latest.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./patches/nvidia-acpi-notify-stack.patch ];
    })
  );

  # Enable desktop environment
  module.desktop.plasma = {
    enable = true;
    autoLogin = {
      enable = true;
      user = "aaron";
    };
  };

  # Enable services
  module.services.virtualization.enable = true;
  services.syncthing = {
    enable = true;
    user = "aaron";
    group = "users";
    dataDir = "/home/aaron";
    openDefaultPorts = true;
  };

  # Enable applications
  module.apps.development.enable = true;
  module.apps.gaming.enable = true;
  module.apps.security = {
    enable = true;
    polkitPolicyOwners = [ "aaron" ];
  };
  module.apps.threeDPrinting.enable = true;
  module.apps.tailscale.enable = true;

  module.system.utilities.enable = true;

  module.system.autoUpdate = {
    enable = true;
    repoPath = "/home/aaron/.dotfiles";
    repoUser = "aaron";
    nixosTargets = [ "Bromma-Laptop" ];
    notification = {
      command = "${pkgs.libnotify}/bin/notify-send";
      appName = "Nix Auto Update";
      icon = "preferences-system-updates";
      timeoutMs = 10000;
      extraArgs = [ "--hint=int:transient:1" ];
    };
    git = {
      commitMessagePrefix = "Auto-update";
      enablePush = true;
      remote = "origin";
      branch = "main";
    };
    timer = {
      onCalendar = "daily";
      onBootSec = "5min";
      randomizedDelaySec = "30min";
      persistent = true;
    };
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?
}
