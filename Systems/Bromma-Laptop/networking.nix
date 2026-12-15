{ pkgs, ... }:

let
  dockEthernetProfile = pkgs.writeText "dock-ethernet.nmconnection" ''
    [connection]
    id=Dock Ethernet
    uuid=21917c9e-63aa-4a07-9a37-79fba399a097
    type=ethernet
    autoconnect=true
    permissions=

    [ethernet]
    mac-address=8C:AE:4C:BE:04:75

    [ipv4]
    method=auto
    route-metric=0

    [ipv6]
    addr-gen-mode=eui64
    method=auto
    route-metric=100

    [proxy]
  '';
in
{
  # Both uplinks can share a subnet. Keep ARP replies and announcements
  # tied to the interface that owns the IPv4 address.
  boot.kernel.sysctl = {
    "net.ipv4.conf.all.arp_ignore" = 1;
    "net.ipv4.conf.all.arp_announce" = 2;
  };

  module.services.network-mounts = {
    enable = true;
    credentialsFile = "/home/aaron/.dotfiles/smb-credentials";
    shares = [
      {
        mountPoint = "/mnt/Media";
        device = "//192.168.69.57/Media";
      }
      {
        mountPoint = "/mnt/Homes";
        device = "//192.168.69.57/Homes";
      }
      {
        mountPoint = "/mnt/Backups";
        device = "//192.168.69.57/Backups";
      }
    ];
  };

  # Temporary NFS test: remove this filesystem and tmpfiles rule when finished.
  fileSystems."/mnt/nfs-test/nfs-media" = {
    device = "truenas.local:/mnt/MainPool/Media";
    fsType = "nfs4";
    options = [
      "vers=4"
      "proto=tcp"
      "hard"
      "timeo=600"
      "retrans=2"
      "_netdev"
    ];
  };
  systemd.tmpfiles.rules = [ "d /mnt/nfs-test/nfs-media 0755 root root -" ];

  # Ensure Thunderbolt is properly configured
  services.hardware.bolt.enable = true;

  # Force Realtek USB NICs (including RTL8156) into the vendor-specific
  # configuration so the r8152 driver binds instead of the generic CDC stack.
  services.udev.extraRules = ''
    ACTION!="add", GOTO="usb_realtek_net_end"
    SUBSYSTEM!="usb", GOTO="usb_realtek_net_end"
    ENV{DEVTYPE}!="usb_device", GOTO="usb_realtek_net_end"

    ENV{REALTEK_MODE1}="1"
    ENV{REALTEK_MODE2}="3"

    # Realtek OEM adapters
    ATTR{idVendor}=="0bda", ATTR{idProduct}=="815[2,3,5,6]", ATTR{bConfigurationValue}!="$env{REALTEK_MODE1}", ATTR{bConfigurationValue}="$env{REALTEK_MODE1}"
    ATTR{idVendor}=="0bda", ATTR{idProduct}=="8053", ATTR{bcdDevice}=="e???", ATTR{bConfigurationValue}!="$env{REALTEK_MODE2}", ATTR{bConfigurationValue}="$env{REALTEK_MODE2}"

    LABEL="usb_realtek_net_end"
  '';

  # Provide a persistent NetworkManager profile so the dock NIC keeps
  # autoconnecting even if the kernel renames the interface after USB resets.
  #
  # Prefer the dock over Wi-Fi when both are up: the lowest route metric wins.
  # IPv4 uses 0 because the BrommaMain Wi-Fi profile (kept outside the repo, it
  # holds the PSK) has a hand-set ipv4.route-metric of 1. IPv6 can't use 0 (the
  # kernel turns it into 1024), and 100 already beats Wi-Fi's default of 600.
  environment.etc."NetworkManager/system-connections/dock-ethernet.nmconnection" = {
    source = dockEthernetProfile;
    mode = "0600";
  };

  # NetworkManager doesn't watch keyfiles, so reload them and reapply the
  # profile to the live connection whenever the profile changes on a switch.
  systemd.services.dock-ethernet-profile-reload = {
    description = "Apply the declarative Dock Ethernet NetworkManager profile";
    wantedBy = [ "multi-user.target" ];
    after = [ "NetworkManager.service" ];
    requires = [ "NetworkManager.service" ];
    restartTriggers = [ dockEthernetProfile ];
    path = [ pkgs.networkmanager ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      nmcli connection reload
      dev=$(nmcli -g GENERAL.DEVICES connection show --active "Dock Ethernet" || true)
      if [ -n "$dev" ]; then
        nmcli device reapply "$dev" || echo "reapply failed; replug the dock to apply the profile"
      fi
    '';
  };
}
