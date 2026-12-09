# NixOS Dotfiles Configuration

A modular, flake-based NixOS configuration with home-manager integration.

## 🚀 Quick Start

### Prerequisites
- NixOS installed with flakes enabled
- Git configured

### Initial Setup

1. **Clone the repository:**
   ```bash
   git clone https://github.com/bioresestance/dotfiles.git ~/.dotfiles
   cd ~/.dotfiles
   ```

2. **Review and customize:**
   - Edit `Systems/Bromma-Laptop/configuration.nix` (or create your own system)
   - Update modules under `Users/aaron/modules/` with your preferences
   - Create an ignored `smb-credentials` file if using network mounts

3. **Apply the configuration** (system and Home Manager together):
   ```bash
   sudo nixos-rebuild switch --flake ~/.dotfiles
   ```

## 📁 Repository Structure

```
.
├── flake.nix                 # Flake entry point
├── flake.lock               # Locked dependency versions
├── MODULES.md               # Module system documentation
├── IMPROVEMENTS.md          # Planned improvements
│
├── Systems/                 # System configurations
│   └── Bromma-Laptop/
│       ├── configuration.nix
│       ├── hardware-configuration.nix
│       ├── networking.nix      # Host-specific networking and mounts
│       └── stability.nix       # Host-specific boot/kernel tuning
│
├── Users/                   # Home-manager configurations
│   └── aaron/
│       ├── home.nix            # Imports the user's modules (loaded by Modules/Users/aaron)
│       └── modules/            # Home Manager configuration and source files
│
├── Modules/                 # Reusable modules
│   ├── default.nix         # Imports every feature module (all off by default)
│   ├── Common/             # Base configuration
│   ├── System/             # System utilities
│   ├── Hardware/           # Hardware modules (Audio, GPU, Networking)
│   ├── Desktop/            # Desktop environments (Plasma)
│   ├── Services/           # Services (Virtualization, NetworkMounts)
│   ├── Applications/       # App bundles (Development, Gaming, etc.)
│   └── Users/              # User accounts + their Home Manager config
│
└── Themes/                 # Wallpapers and visual assets
```

## 🔧 Common Commands

### System Management

```bash
# Rebuild system + Home Manager
sudo nixos-rebuild switch --flake ~/.dotfiles

# Update inputs, rebuild, then commit and push flake.lock (only on success)
nix-rebuild            # or: nix-rebuild boot|test|build

# Rebuild without applying changes (test mode)
sudo nixos-rebuild test --flake ~/.dotfiles

# Build and activate on next boot
sudo nixos-rebuild boot --flake ~/.dotfiles

# Check what would change
nixos-rebuild dry-build --flake ~/.dotfiles
```

### Home Manager

Home Manager runs as a NixOS module (`home-manager.users.aaron` in
`Modules/Users/aaron`), so `nixos-rebuild` applies it. There is no separate
`home-manager switch`. Activation logs are in
`journalctl -u home-manager-aaron.service`.

### Updates

```bash
# Update all flake inputs (nixpkgs, home-manager, etc.)
nix flake update

# Update specific input
nix flake lock --update-input nixpkgs

# Check flake for errors
nix flake check
```

### Cleanup

`nix.gc` deletes generations older than 14 days weekly and `nix.optimise`
deduplicates the store (both in `Modules/Common`). To clean up by hand:

```bash
# Remove old generations and free space
sudo nix-collect-garbage -d

# Remove old generations older than 7 days
sudo nix-collect-garbage --delete-older-than 7d

# Optimize nix store
nix-store --optimize
```

### Formatting

```bash
# Format all Nix files in the repository
nix run .#format

# Check formatting without modifying files
nix run .#check-format

# Format specific files
nixfmt path/to/file.nix

# Run the same formatter directly (also accepts --check)
./scripts/format.sh
```

## 🔄 Automated Flake Updates

- `module.system.autoUpdate` runs `nix flake update` and `nixos-rebuild switch` once per day (`nix-flake-auto-update.timer`, `Persistent=true`). Home Manager is rebuilt with the system.
- The same script backs the interactive `nix-rebuild [switch|boot|test|build]` command. Order: update inputs, rebuild, then commit **only** `flake.lock` and push. A failed rebuild restores the previous `flake.lock`; nothing is committed.
- The timer refuses to run on a dirty working tree and sends a notification; `nix-rebuild` allows one and leaves your other changes uncommitted.
- Desktop notifications go through `notify-send` by default. A failed push is reported as a critical notification.
- Key knobs: `repoPath`, `repoUser`, `nixosTargets`, `command.enable/name`, `notification.*`, `git.*` and `timer.*`. See `MODULES.md` for a complete example.
- Check status/logs with:

```bash
systemctl status nix-flake-auto-update.service
journalctl -u nix-flake-auto-update.service -n 200
```

## 🏗️ Adding a New System

1. **Create system directory:**
   ```bash
   mkdir -p Systems/NewSystem
   ```

2. **Copy hardware configuration:**
   ```bash
   cp /etc/nixos/hardware-configuration.nix Systems/NewSystem/
   ```

3. **Create configuration.nix:**
   ```nix
   {
     imports = [
       ./hardware-configuration.nix
       ../../Modules              # every feature module, all off by default
       ../../Modules/Users/aaron  # user account + Home Manager
     ];

     module.hardware.networking = {
       enable = true;
       hostName = "NewSystem";
     };
     # Enable other features with module.*.enable = true;
   }
   ```

4. **Add to flake.nix:**
   ```nix
   nixosConfigurations.NewSystem = lib.nixosSystem {
     inherit system;
     modules = [ ./Systems/NewSystem/configuration.nix ];
     specialArgs = { inherit inputs; };
   };
   ```

5. **Build and activate:**
   ```bash
   sudo nixos-rebuild switch --flake ~/.dotfiles#NewSystem
   ```

## 📦 Available Modules

See [MODULES.md](MODULES.md) for detailed documentation.

Quick reference:
- **Hardware:** audio, networking, gpu.hybrid
- **Desktop:** plasma
- **Services:** virtualization, network-mounts
- **Applications:** development (VS Code, Clang, Python 3.13 bundle w/ proxmoxer & pytest, Hugo, Ansible), gaming, security, threeDPrinting, tailscale
- **System:** utilities, autoUpdate (automated flake updater)

## 🔒 Secrets Management

⚠️ **Important:** The `smb-credentials` file is git-ignored but contains plaintext passwords. It is not tracked by Git.

**Recommendations:**
- Use `sops-nix` or `agenix` for encrypted secrets management
- See [IMPROVEMENTS.md](IMPROVEMENTS.md) for the remaining secrets work

## 🐛 Troubleshooting

### Configuration doesn't apply
```bash
nix flake check  # Check for syntax errors
sudo nixos-rebuild switch --flake ~/.dotfiles --show-trace  # Verbose
```

### Boot fails after update
- Select previous generation from bootloader menu
- Investigate with `journalctl -xb`

### Network mounts not working
```bash
systemctl status mnt-Media.mount  # Check status
journalctl -u mnt-Media.mount     # View logs
```

## 📚 Resources

- [NixOS Manual](https://nixos.org/manual/nixos/stable/)
- [Home Manager Manual](https://nix-community.github.io/home-manager/)
- [Module Documentation](./MODULES.md)
- [Maintenance Notes](./IMPROVEMENTS.md)

## 📄 License

Personal configuration - use at your own discretion.
