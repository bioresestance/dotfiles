# Module Organization Guide

This document describes reusable NixOS modules. Host-specific settings are in
`Systems/Bromma-Laptop/`; Home Manager modules are in `Users/aaron/modules/`.

## Directory Structure

```
Modules/
├── default.nix                # Imports every module below except Users/
├── Common/                    # Base configuration (timezone, locale, flakes, GC)
│   └── Printing/             # CUPS printing support
├── System/                   # System-level configuration
│   ├── Utilities/            # Core system utilities and tools
│   └── AutoUpdate/           # Scheduled flake updates & rebuilds
├── Hardware/                 # Hardware-specific modules
│   ├── Audio/                # PipeWire audio configuration
│   ├── Networking/           # NetworkManager and Bluetooth
│   └── GPU/
│       └── Hybrid/           # NVIDIA + AMD hybrid GPU setup
├── Desktop/                  # Desktop environments
│   └── Plasma/               # KDE Plasma 6 with SDDM
├── Services/                 # System services
│   ├── Virtualization/       # Docker and containerization
│   └── NetworkMounts/        # CIFS/SMB network shares
├── Applications/             # Application modules
│   ├── Development/          # IDEs and development tools
│   ├── Gaming/               # Steam and gaming support
│   ├── Security/             # 1Password
│   ├── ThreeDPrinting/      # 3D printing software
│   └── Tailscale/           # VPN service
└── Users/                    # User account definitions (imported per host)
    └── aaron/                # Account + home-manager.users.aaron
```

## Module Pattern

Every feature module is off by default and follows this pattern:

```nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.module.<category>.<name>;
in
{
  options.module.<category>.<name>.enable = mkEnableOption "<what it does>";

  config = mkIf cfg.enable {
    # Module configuration here
  };
}
```

Add a new module to the import list in `Modules/default.nix`. Options that
only make sense per machine (PCI bus IDs, credential paths, user names) have
no default, so a host that forgets them fails at evaluation.

Use PascalCase for reusable module directories and lower camel case for new
option names. For example, `Modules/Applications/ThreeDPrinting` declares
`module.apps.threeDPrinting`. Existing options such as
`module.services.network-mounts` keep their current names until callers are
deliberately migrated.

## Module Categories

### `module.hardware.*`
Hardware-related configuration (audio, networking, GPUs, etc.)

### `module.desktop.*`
Desktop environment configuration

### `module.services.*`
System services (virtualization, etc.)

### `module.apps.*`
Application bundles and software

### `module.system.*`
Core system utilities and configuration

#### `module.system.autoUpdate`
Automates daily flake updates, rebuilds, and git pushes. Key options:

- `repoPath` (required): absolute path to the flake checkout.
- `repoUser`: user account that owns the repo; `nix flake update` + git steps run as this user to satisfy Nix's ownership checks.
- `nixosTargets`: list of nixosConfiguration attributes to rebuild (defaults to the current `networking.hostName`). Home Manager is rebuilt with the system.
- `command.enable` / `command.name`: install the interactive command (default `nix-rebuild`) that runs the same script as the timer. It takes an optional action (`switch`, `boot`, `test` or `build`), uses sudo for the rebuild, prints instead of notifying, and allows a dirty tree.
- `notification.*`: `user` (whose DBus session receives the notification, defaults to the repo user), command, icon, timeout, and enable switch (defaults to `notify-send`, works well with KDE/Plasma but can be customized for other DEs).
- `git.*`: commit message prefix, remote, branch, and push toggle. Only `flake.lock` is committed, and only after the rebuild succeeds; the push happens only when a new lock commit was made. SSH remotes work because the script bundles `openssh`. A failed push is reported as a critical notification.
- `git.safeDirectories`: extra repositories to mark as Git safe when the service runs as root (defaults to the configured repo path).
- `git.allowDirty`: let the timer run when the checkout has uncommitted changes (defaults to false: the run stops early with a notification). Only `flake.lock` is committed either way.
- `timer.*`: systemd timer cadence (`onCalendar`, `onBootSec`, optional `randomizedDelaySec`, `persistent`).

Example:

```nix
module.system.autoUpdate = {
  enable = true;
  repoPath = "/home/aaron/.dotfiles";
  repoUser = "aaron";
  nixosTargets = [ "Bromma-Laptop" ];
  notification = {
    user = "aaron";
    command = "${pkgs.libnotify}/bin/notify-send";
  };
  git.branch = "main";
  timer = {
    onCalendar = "daily";
    onBootSec = "5min";
    randomizedDelaySec = "30min";
  };
};
```

This creates `nix-flake-auto-update.service` + `.timer` and the `nix-rebuild` command. The timer runs once per day (or on the first boot that day), posts start/success/failure notifications, restores `flake.lock` if the rebuild fails, and otherwise commits and pushes the new lockfile. The service sets `restartIfChanged = false` so the switch it runs cannot restart it.

## Usage in System Configuration

Import all modules once and enable features in your system's
`configuration.nix`:

```nix
{
  imports = [
    ./hardware-configuration.nix
    ../../Modules              # all feature modules, off by default
    ../../Modules/Users/aaron  # user account + Home Manager
  ];

  # Enable modules with options
  module.hardware.audio.enable = true;
  
  module.hardware.networking = {
    enable = true;
    hostName = "my-hostname";
    bluetooth.enable = true;
  };

  module.desktop.plasma = {
    enable = true;
    autoLogin = {
      enable = true;
      user = "username";
    };
  };
  
  # ... other module configurations
}
```

## System vs Home-Manager Packages

### System Packages (`environment.systemPackages`)
- Core system tools and utilities
- Hardware drivers and firmware
- System-level services and daemons
- Development toolchains and compilers
- System administration tools

### Home-Manager Packages (`home.packages`)
- Desktop applications (browsers, office, media players)
- User-specific GUI applications
- Personal productivity tools
- Theme and appearance packages

## Adding a New System

To add a new system configuration:

1. Create a new directory under `Systems/` (e.g., `Systems/Desktop-PC/`)
2. Copy `hardware-configuration.nix` from the new system
3. Create a `configuration.nix` that imports `../../Modules` and a user module
4. Enable the features that system needs (everything is off by default)
5. Add the system to `flake.nix` under `nixosConfigurations` with `specialArgs = { inherit inputs; }`

Example:

```nix
# Systems/Desktop-PC/configuration.nix
{
  imports = [
    ./hardware-configuration.nix
    ../../Modules
    ../../Modules/Users/aaron
  ];

  module.hardware.networking = {
    enable = true;
    hostName = "Desktop-PC";
  };
  module.desktop.plasma.enable = true;
  # ...
}
```

## Module Guidelines

1. **Keep modules focused**: Each module should handle a specific aspect or feature set
2. **Off by default**: Use `mkEnableOption`; hosts turn features on explicitly. Leave per-machine values without a default
3. **Make it configurable**: Expose key settings as options when appropriate
4. **Document options**: Use clear descriptions for all options
5. **Group related settings**: Don't create a 1-to-1 module per package unless it makes sense
6. **Test on rebuild**: Always test with `sudo nixos-rebuild switch --flake` after changes
7. **Keep host tuning local**: Put machine-specific boot, network, and device settings in `Systems/<host>/`; move a setting to `Modules/` when another host needs it

## Network Mounts (CIFS/SMB)

The NetworkMounts module provides a declarative way to configure CIFS/SMB network shares:

```nix
module.services.network-mounts = {
  enable = true;
  credentialsFile = "/home/aaron/.dotfiles/smb-credentials";  # Required, no default
  shares = [
    {
      mountPoint = "/mnt/Media";
      device = "//server.local/Media";
      # Optional: custom mount options (defaults provided)
    }
    {
      mountPoint = "/mnt/Backup";
      device = "//nas/Backup";
      options = [
        "x-systemd.automount"
        "x-systemd.idle-timeout=60"
        "rw"
      ];
    }
  ];
};
```

**Features:**
- Automatic mount point creation
- Systemd automounting (mounts on access, unmounts after idle timeout)
- Proper permissions (uid=1000, gid=100, with configurable file/dir modes)
- Credentials file support for security
- Short timeouts to prevent boot hangs if server is unreachable

**Credentials file format** (`smb-credentials`):
```
username=myuser
password=mypassword
```

## Rebuilding

```bash
# System + Home Manager
sudo nixos-rebuild switch --flake /home/aaron/.dotfiles

# Update inputs, rebuild, then commit + push flake.lock (only on success)
nix-rebuild            # or: nix-rebuild boot|test|build
```
