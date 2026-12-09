{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  cfg = config.module.hardware.gpu.hybrid;
in
{
  # Bus IDs have no default: they are per-machine and must come from the host.
  options.module.hardware.gpu.hybrid = {
    enable = mkEnableOption "hybrid GPU support (NVIDIA + AMD, PRIME offload)";

    nvidiaBusId = mkOption {
      description = "PCI bus ID of the NVIDIA GPU, e.g. \"PCI:100:0:0\" (see lspci).";
      example = "PCI:100:0:0";
      type = types.str;
    };

    amdgpuBusId = mkOption {
      description = "PCI bus ID of the AMD GPU, e.g. \"PCI:101:0:0\" (see lspci).";
      example = "PCI:101:0:0";
      type = types.str;
    };
  };

  config = mkIf cfg.enable {
    # Enable OpenGL
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    # AMD GPU support
    hardware.amdgpu.initrd.enable = true;

    # Load nvidia driver for Xorg and Wayland
    services.xserver = {
      enable = true;
      videoDrivers = [
        "nvidia"
        "amdgpu"
      ];
    };

    hardware.nvidia = {
      # Modesetting is required
      modesetting.enable = true;

      # Nvidia power management
      powerManagement.enable = true;

      # Fine-grained power management (turns off GPU when not in use)
      # Works on Turing or newer GPUs
      powerManagement.finegrained = true;

      # Use proprietary kernel module (better kernel compatibility than open)
      open = false;

      # Disable Nvidia settings menu
      nvidiaSettings = false;

      # Use latest driver version
      package = config.boot.kernelPackages.nvidiaPackages.latest;

      # Configure NVIDIA Prime for hybrid graphics
      prime = {
        offload = {
          enable = true;
          enableOffloadCmd = true;
        };
        inherit (cfg) nvidiaBusId amdgpuBusId;
      };
    };
  };
}
