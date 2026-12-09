# Every reusable NixOS module. Hosts import this once and turn features on
# with `module.*.enable`; all feature modules default to off. Common is the
# unconditional base. User accounts are imported per host from Modules/Users.
{
  imports = [
    ./Common
    ./System/Utilities
    ./System/AutoUpdate
    ./Hardware/Audio
    ./Hardware/Networking
    ./Hardware/GPU/Hybrid
    ./Desktop/Plasma
    ./Services/Virtualization
    ./Services/NetworkMounts
    ./Applications/Development
    ./Applications/Gaming
    ./Applications/Security
    ./Applications/ThreeDPrinting
    ./Applications/Tailscale
  ];
}
