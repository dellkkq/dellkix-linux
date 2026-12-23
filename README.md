# Dellkix GNU/Linux

A minimal, educational live Linux distribution built from scratch for learning purposes.

## Overview

Dellkix integrates a curated set of upstream components into a bootable live ISO:

| Component | Version/Commit | Type | Notes |
|-----------|---------------|------|-------|
| **Linux** | 6.18.x (longterm) | Kernel | Upstream sources, user-provided build |
| **BusyBox** | 1.36.1 | Static | Core userspace applets |
| **OpenRC** | 0.64.4 | Static | Init/service supervision |
| **OpenDoas** | pinned commit | Static | Privilege escalation (setuid) |
| **htop** | pinned commit | Static | Process viewer |
| **Xorg Server** | 21.1.25 | Dynamic | GPU/KMS (modesetting driver) |
| **xf86-input-libinput** | pinned | Dynamic | Input device handling |
| **JWM** | pinned | Dynamic | Lightweight window manager |
| **Fontconfig** | 2.15.0 | Build from source | Font configuration library |
| **Liberation Fonts** | host | Data | Font files |
| **systemd-udevd** | host | Dynamic | Device management |
| **xterm** | 387 | Static | Terminal emulator (X11 app) |
| **xcalc** | 1.0.6 | Static | Calculator (X11 app) |
| **xclock** | 1.1.1 | Static | Clock (X11 app) |
| **netsurf** | 3.11 | Static | Lightweight web browser (X11 app, GTK+ 3 front-end) |
| **pcmanfm** | pinned | Dynamic | File manager (X11 app) |
| **leafpad** | pinned | Dynamic | Text editor (X11 app) |

### Netsurf web stack (built from source)

| Component | Version | Type | Notes |
|-----------|---------|------|-------|
| **netsurf-buildsystem** | 1.10 | Build from source | Netsurf build system tooling |
| **libparserutils** | 0.2.5 | Build from source | Parser utilities |
| **libwapcaplet** | 0.4.3 | Build from source | String internment |
| **libcss** | 0.9.2 | Build from source | CSS parsing/selection |
| **libdom** | 0.4.2 | Build from source | DOM implementation |
| **libhubbub** | 0.3.8 | Build from source | HTML5 parser |
| **libnsutils** | 0.1.0 | Build from source | NetSurf utilities |
| **nsgenbind** | 0.9 | Build from source | JS binding generator |
| **GTK+ 3** | host | System lib | GUI toolkit for Netsurf front-end |
| **librsvg** | host | System lib | SVG rendering |

### SquashFS + overlayFS

The v0.4 CPIO+gzip initramfs was replaced by a SquashFS read-only image with a writable overlayFS layer:

- `squashfs.img` — compressed SquashFS image of the full rootfs
- Minimal initramfs with mount tools (mount, switch_root, squashfs/overlay/tmpfs modules)
- OverlayFS combines SquashFS (read-only) + tmpfs (writable upper layer)
- `switch_root` to the overlay, then OpenRC starts as PID 1
- No persistence by default (ephemeral live session); optionally save upper layer to USB for persistence

### Network layer

- **wireless-regdb 2026.09.03** — Wi-Fi regulatory database
- **wpa_supplicant 2.12** — Wi-Fi/WPA client (OpenSSL 3.x compatible)
- **iw 6.17** — Wi-Fi configuration tool
- OpenRC Wi-Fi service configured in rootfs

---

## AI Assistance — NVIDIA Nemotron 3.5 Super VL

This project has been developed with the assistance of **NVIDIA Nemotron 3.5 Super VL** via **OpenCode**, an AI-native development environment. The model contributed to:

- Reviewing and refining the `build-dellkix` build script (~5,500 lines)
- Identifying and fixing build failures (BusyBox applet detection, `cttyhack` fallback, `/init` heredoc structure, netsurf `utils/nsoption.h` type declarations)
- Implementing the graphical application suite (xterm, xcalc, xclock)
- Implementing full i18n (Portugues/Ingles) across build output and generated system files
- Security hardening review (random passwords, locked root, DEMO mode flag)
- Release versioning and cleanup (v0.4, nickname removal)
- Documenting v0.5-dev state in ESTADO_ATUAL.md, PLANO-MELHORIAS-V05.md, ROADMAP-v0.5.md

All AI-generated code was reviewed, tested, and adapted by the project maintainer before integration.

---

## Security Notice

**This is an educational project, not hardened for production use.**

- Default build generates a **random password (up to 8 digits) for the `operator` user** and **locks the `root` account**.
- A `DEMO=1` build flag exists for testing with known credentials (`root`/`root`, `operator`/`dellkix`) and permissive `doas` policy — **never use `DEMO=1` on untrusted networks or shared environments**.
- Kernel hardening features are enabled (KASLR, STRICT_RWX, stack protector, CPU mitigations), but no LSM (SELinux/AppArmor/Landlock) is active, module signing is disabled, and Secure Boot is not supported.

See [SECURITY.md](SECURITY.md) for the threat model and hardening status.

## User Passwords

- **Each build generates a different password.** The `operator` user password is randomly generated during the build (up to 8 decimal digits) and is shown only once after ISO creation: **"ISO created successfully!"**. Write it down immediately — it will not be shown again.
- **In DEMO mode (`DEMO=1`)**, credentials are fixed: `root`/`root` and `operator`/`dellkix`. Use only in isolated and untrusted environments.
- **For official releases**, passwords generated during the build are noted in the release notes along with the corresponding ISO image.
- The `root` account is locked by default (no password, no direct login). Use `doas` to escalate privileges when necessary.

---

## System Requirements

### To run the live ISO

| Component | Minimum | Recommended |
|-----------|---------|-------------|
| **Architecture** | x86_64 | x86_64 |
| **CPU** | 1 core @ 1 GHz | 2+ cores @ 2 GHz+ |
| **RAM** | 256 MB | 512 MB – 1 GB |
| **Video** | Any GPU with DRM/KMS (modesetting) | Intel HD, AMD, or NVIDIA Nouveau |
| **Input** | PS2/USB keyboard + USB mouse | Keyboard + mouse + touchpad |
| **Boot** | BIOS Legacy or UEFI | BIOS Legacy or UEFI |
| **Disk** | Not required (live ISO) | Any, for saving data |

**RAM is the most critical factor.** The initramfs is loaded into memory to boot. With 256 MB the system starts but is tight. With 512 MB the graphical environment (JWM + xterm/xcalc/xclock) runs comfortably. With 1 GB+ you can run multiple applications simultaneously.

**Note:** As a live ISO, Dellkix does not write to the hard drive by default. Everything runs in memory (tmpfs). You only need disk space if you want to save files permanently.

### To build the project

| Component | Minimum |
|-----------|---------|
| **CPU** | 2 cores |
| **RAM** | 2 GB |
| **Disk** | 5 GB free |
| **Host OS** | Arch Linux (recommended) |
| **Tools** | curl, git, make, gcc, meson, ninja, lddtree, cpio, gzip, grub-mkrescue |

The build uses `run_privileged()` (sudo or pkexec via `DELLKIX_AUTH_METHOD`) for rootfs operations and may take several minutes depending on the hardware.

---

## Quick Start

### Prerequisites (Arch Linux host recommended)

```bash
# Base toolchain
sudo pacman -S base-devel git curl cpio gzip grub pkg-config meson ninja lddtree

# For graphical stack (Xorg, libinput, JWM, Fontconfig, fonts, xterm, xcalc, xclock)
sudo pacman -S xorg-server xf86-input-libinput jwm fontconfig liberation-fonts \
               libinput systemd xorg-xinit xorg-xauth xorg-xmodmap xorg-xrdb \
               xorg-mkfontscale xorg-mkfontdir libx11 libxext libxaw libxmu \
               libxpm libxt libxcb libxau libxdmcp
```

### Build

```bash
git clone https://github.com/dellkkq/dellkix-linux.git
cd dellkix-linux

# Place a compiled kernel at ./kernel/arch/x86/boot/bzImage with matching .config
# at ./kernel/.config (See "Kernel Preparation" below)

# Standard build (secure defaults)
./scripts/build-dellkix

# Demo build (known credentials, permissive doas) — ONLY for isolated testing
DEMO=1 ./scripts/build-dellkix
```

At the end, answer `y` to generate `dellkix.iso`. The `operator` password is displayed after "ISO created successfully!" — write it down, it will not be shown again.

### Language Selection

The build script prompts for language at startup:

```
[1] Português
[2] English
```

You can also pre-set it via environment variable for CI/automation:

```bash
DELLKIX_LANG=en ./build-dellkix
DELLKIX_LANG=pt ./build-dellkix
```

### Test in QEMU

```bash
# BIOS boot
qemu-system-x86_64 -m 2048 -smp 2 -cdrom dellkix.iso -boot d

# UEFI boot (requires OVMF)
qemu-system-x86_64 -m 2048 -smp 2 \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.fd \
    -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd \
    -cdrom dellkix.iso -boot d
```

Login as `operator` with the password shown at build time (or `dellkix` in `DEMO=1` mode). Run `startx` for the graphical session (JWM), then launch `xterm`, `xcalc`, or `xclock` from the root menu.

## Kernel Preparation

The builder expects a pre-compiled kernel in a separate `kernel/` subdirectory at `./kernel/arch/x86/boot/bzImage` with a matching `.config` at `./kernel/.config`. This keeps the kernel source tree isolated from the Dellkix integration layer.

```bash
# Example: Linux 6.18.66 longterm
wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.66.tar.xz
tar -xf linux-6.18.66.tar.xz
mv linux-6.18.66 kernel/

cd kernel/linux-6.18.66

# Use the project's config as base
cp /path/to/dellkix-projeto/kernel/.config .
make olddefconfig

# Verify required options are enabled (built-in input drivers, etc.)
# The builder will validate these automatically.

make -j"$(nproc)"
```

The kernel `bzImage` will be at `./kernel/arch/x86/boot/bzImage`.

Required kernel options (validated by builder):

- `CONFIG_64BIT=y`, `CONFIG_X86_64=y`
- Input: `CONFIG_INPUT_EVDEV`, `CONFIG_KEYBOARD_ATKBD`, `CONFIG_MOUSE_PS2`, `CONFIG_SERIO_I8042`, `CONFIG_USB_HID`, `CONFIG_HID_GENERIC`
- At least one PCI USB controller (`CONFIG_USB_XHCI_PCI`, `CONFIG_USB_EHCI_PCI`, `CONFIG_USB_OHCI_HCD_PCI`, or `CONFIG_USB_UHCI_HCD`)
- `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y`

The builder refuses to proceed if `.config` is newer than `bzImage`.

### Custom kernel location

By default, the builder looks for the kernel in `./kernel/`. To use a different location, set the `KERNEL_SRC_DIR` environment variable:

```bash
KERNEL_SRC_DIR=/path/to/linux-6.18.x ./scripts/build-dellkix
```

If `KERNEL_SRC_DIR` does not exist, the builder falls back to the project root (legacy layout).

## Build Modes

| Mode | Command | Credentials | doas Policy | Use Case |
|------|---------|-------------|-------------|----------|
| **Secure (default)** | `./scripts/build-dellkix` | `root` locked, `operator` random (≤8 digits) | `permit persist :wheel as root` (requires root password) | Development, testing |
| **Demo** | `DEMO=1 ./scripts/build-dellkix` | `root`/`root`, `operator`/`dellkix` | `permit operator as root` (no password) | Isolated demos only |

## Project Structure

```
dellkix-projeto/
├── scripts/
│   ├── .gitkeep          # Directory marker
│   └── build-dellkix     # Main build script
├── kernel/               # Kernel source tree (KERNEL_SRC_DIR)
│   ├── .config           # Kernel config (x86_64)
│   ├── config.dellkix-i386
│   └── ...               # Upstream Linux source (arch/, drivers/, fs/, etc.)
├── build/                # Build output (BUILD_OUTPUT_DIR)
│   └── .gitkeep          # Directory marker (rootfs/, initramfs.img generated here)
├── sources/              # Upstream tarballs (SOURCES_DIR)
│   └── .gitkeep          # Directory marker (busybox-, ncurses-, xorg- tarballs)
├── dellkix-iso/          # ISO staging area
│   └── .gitkeep          # Directory marker (dellkix.iso generated here)
├── LICENSE               # MIT License (Dellkix integration layer)
├── LICENSES.md           # License inventory for bundled components
├── SECURITY.md           # Threat model & hardening status
├── WORKFLOW.md           # Build flow, boot architecture, QEMU testing
├── README.md             # This file
├── busybox.config        # BusyBox configuration
└── .gitignore            # Ignores build artifacts, not directory structure
```

## Reproducibility

The builder pins all Git dependencies to specific commits/tags with SHA-256 verification:

| Component | Version/Commit | Pinned |
|-----------|---------------|--------|
| Linux | 6.18.x (user-provided) | N/A |
| BusyBox | 1.36.1 | ✅ SHA-256 |
| ncurses | 6.6 | ✅ SHA-256 |
| OpenRC | 0.64.4 (tag) | ✅ Git tag |
| OpenDoas | pinned commit | ✅ Git commit |
| libxcrypt | pinned commit | ✅ Git commit |
| libcap | pinned commit | ✅ Git commit |
| htop | pinned commit | ✅ Git commit |
| xterm | 387 | ✅ Versioned tarball |
| xcalc | 1.0.6 | ✅ Versioned tarball |
| xclock | 1.1.1 | ✅ Versioned tarball |

Run `./build-dellkix` in a clean directory twice — the resulting `dellkix.iso` should have identical SHA-256.

## Artifacts

Each build produces:

- `SHA256SUMS` — checksums for `bzImage`, `initramfs.img`, `dellkix.iso`
- `BUILD_MANIFEST.json` — kernel release, component commits, build metadata
- `sbom-<version>.json` — CycloneDX SBOM (if `syft` installed)

## Documentation

- [WORKFLOW.md](WORKFLOW.md) — Build flow, boot architecture, QEMU testing
- [SECURITY.md](SECURITY.md) — Threat model, hardening checklist, known gaps
- [LICENSES.md](LICENSES.md) — Complete license inventory

## Contributing

This is a personal learning project. Issues and PRs are welcome for:

- Build reproducibility improvements
- Security hardening (LSM, module signing, Secure Boot)
- CI/CD pipeline (GitHub Actions + QEMU smoke tests)
- Documentation corrections
- Upstream version bumps (kernel, BusyBox, etc.)
- Additional graphical applications

## License

The Dellkix integration layer (build scripts, configs, documentation) is licensed under **MIT License** — see [LICENSE](LICENSE).

All bundled upstream components retain their original licenses — see [LICENSES.md](LICENSES.md) for the complete inventory.

## Acknowledgments

Built on the shoulders of giants: Linux, BusyBox, OpenRC, OpenDoas, ncurses, Xorg, libinput, JWM, Fontconfig, systemd-udevd, xterm, xcalc, xclock, and countless other FOSS projects.

Development assisted by **NVIDIA Nemotron 3.5 Super VL** via **OpenCode**.