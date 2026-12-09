# Base settings every host gets; not behind an enable option.
{
  imports = [
    ./Printing
  ];

  config = {

    # Allow unfree packages
    nixpkgs.config.allowUnfree = true;

    # Enable experimental features
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
    nix.settings.extra-substituters = [ "https://cache.numtide.com" ];
    nix.settings.extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];

    # Keep the store from growing without bound with daily updates.
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
      persistent = true;
    };
    nix.optimise.automatic = true;

    # Set your time zone.
    time.timeZone = "America/Vancouver";

    # Select internationalisation properties.
    i18n.defaultLocale = "en_CA.UTF-8";
  };
}
