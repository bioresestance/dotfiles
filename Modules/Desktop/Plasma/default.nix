{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  cfg = config.module.desktop.plasma;
in
{
  options.module.desktop.plasma = {
    enable = mkEnableOption "KDE Plasma 6 with SDDM";

    autoLogin = {
      enable = mkEnableOption "automatic login";

      user = mkOption {
        description = "User to automatically log in. Required when autoLogin is enabled.";
        default = null;
        type = types.nullOr types.str;
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.autoLogin.enable -> cfg.autoLogin.user != null;
        message = "module.desktop.plasma.autoLogin.user must be set when autoLogin is enabled.";
      }
    ];

    # Enable the KDE Plasma Desktop Environment
    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
    };
    services.desktopManager.plasma6.enable = true;

    # Enable automatic login if configured
    services.displayManager.autoLogin = mkIf cfg.autoLogin.enable {
      enable = true;
      inherit (cfg.autoLogin) user;
    };
    services.displayManager.defaultSession = mkIf cfg.autoLogin.enable "plasma";

    # Configure keymap in X11
    services.xserver.xkb = {
      layout = "us";
      variant = "";
    };
    environment.systemPackages = with pkgs; [
      kdePackages.kwallet-pam # Allows automatic unlocking of KWallet when wallet password matches user password.
    ];
  };
}
