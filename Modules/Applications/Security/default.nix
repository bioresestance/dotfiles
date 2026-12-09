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
  cfg = config.module.apps.security;
in
{
  options.module.apps.security = {
    enable = mkEnableOption "security applications (1Password)";

    polkitPolicyOwners = mkOption {
      description = "List of users to grant 1Password polkit policies.";
      default = [ ];
      type = types.listOf types.str;
    };
  };

  config = mkIf cfg.enable {
    programs._1password.enable = true;
    programs._1password-gui = {
      enable = true;
      inherit (cfg) polkitPolicyOwners;
    };
  };
}
