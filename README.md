# Dellkix GNU/Linux

A minimal, educational live Linux distribution built from scratch for learning purposes.

## Overview

Dellkix integrates a curated set of upstream components into a bootable live ISO:

- **Linux 6.18.x** (longterm kernel, upstream sources)
- **BusyBox** (statically linked, provides core userspace)
- **OpenRC** (statically linked, init/service supervision)
- **OpenDoas** (statically linked, privilege escalation)
- **htop** (statically linked, process viewer)
- **Xorg Server** + **modesetting** driver (GPU/KMS)
- **xf86-input-libinput** (input device handling)
- **JWM** (lightweight window manager)
- **Fontconfig** + **Liberation Fonts**
- **systemd-udevd** (device management, copied from host)

The build system (`build-dellkix`) compiles static components, assembles a rootfs, generates an initramfs, and produces a hybrid ISO (BIOS + UEFI) via GRUB.

## ⚠️ Security Notice

**This is an educational project, not hardened for production use.**

- Default build generates a **random password for the `operator` user** and **locks the `root` account**.
- A `DEMO=1` build flag exists for testing with known credentials (`root`/`root`, `operator`/`dellkix`) and permissive `doas` policy — **never use `DEMO=1` on untrusted networks or shared environments**.
- Kernel hardening features are enabled (KASLR, STRICT_RWX, stack protector, CPU mitigations), but no LSM (SELinux/AppArmor/Landlock) is active, module signing is disabled, and Secure Boot is not supported.

See [SECURITY.md](SECURITY.md) for the threat model and hardening status.

## Quick Start

### Prerequisites (Arch Linux host recommended)

```bash
# Base toolchain
sudo pacman -S base-devel git curl cpio gzip grub pkg-config meson ninja lddtree

# For graphical stack (Xorg, libinput, JWM, Fontconfig, fonts)
sudo pacman -S xorg-server xf86-input-libinput jwm fontconfig liberation-fonts \
               libinput systemd xorg-xinit xorg-xauth xorg-xmodmap xorg-xrdb \
               xorg-mkfontscale xorg-mkfontdir
```

### Build

```bash
git clone https://github.com/dellkkq/dellkix-linux.git
cd dellkix-linux

# Place a compiled kernel at ./arch/x86/boot/bzImage with matching .config
# (See "Kernel Preparation" below)

# Standard build (secure defaults)
./build-dellkix

# Demo build (known credentials, permissive doas) — ONLY for isolated testing
DEMO=1 ./build-dellkix
```

At the end, answer `y` to generate `dellkix.iso`.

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

Login as `operator` with the password shown at build time (or `dellkix` in `DEMO=1` mode). Run `startx` for the graphical session (JWM).

## Kernel Preparation

The builder expects a pre-compiled kernel at `./arch/x86/boot/bzImage` with a matching `.config` in the project root.

```bash
# Example: Linux 6.18.66 longterm
wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.66.tar.xz
tar -xf linux-6.18.66.tar.xz
cd linux-6.18.66

# Use the project's config as base
cp /path/to/dellkix-linux/.config .
make olddefconfig

# Verify required options are enabled (built-in input drivers, etc.)
# The builder will validate these automatically.

make -j"$(nproc)"
cp arch/x86/boot/bzImage /path/to/dellkix-linux/
cp .config /path/to/dellkix-linux/
```

Required kernel options (validated by builder):

- `CONFIG_64BIT=y`, `CONFIG_X86_64=y`
- Input: `CONFIG_INPUT_EVDEV`, `CONFIG_KEYBOARD_ATKBD`, `CONFIG_MOUSE_PS2`, `CONFIG_SERIO_I8042`, `CONFIG_USB_HID`, `CONFIG_HID_GENERIC`
- At least one PCI USB controller (`CONFIG_USB_XHCI_PCI`, `CONFIG_USB_EHCI_PCI`, `CONFIG_USB_OHCI_HCD_PCI`, or `CONFIG_USB_UHCI_HCD`)
- `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y`

The builder refuses to proceed if `.config` is newer than `bzImage`.

## Build Modes

| Mode | Command | Credentials | doas Policy | Use Case |
|---|---|---|---|---|
| **Secure (default)** | `./build-dellkix` | `root` locked, `operator` random | `permit persist :wheel as root` (requires root password) | Development, testing |
| **Demo** | `DEMO=1 ./build-dellkix` | `root`/`root`, `operator`/`dellkix` | `permit operator as root` (no password) | Isolated demos only |

## Project Structure

```
dellkix-linux/
├── build-dellkix          # Main build script
├── .config                # Kernel config (x86_64)
├── config                 # Kernel config (copy for reference)
├── busybox.config         # BusyBox configuration
├── WORKFLOW.md            # Build/test workflow documentation
├── sources/               # Upstream tarballs (ncurses, Xorg, fonts, etc.)
├── ANALISE-*.md           # Technical analysis reports (Portuguese)
├── PLANO-ACAO-*.md        # Action plans (Portuguese)
├── SECURITY.md            # Threat model & hardening status
├── LICENSES.md            # License inventory for all components
├── .gitignore
├── rootfs/                # Generated rootfs (build artifact)
├── initramfs.img          # Generated initramfs (build artifact)
├── dellkix.iso            # Generated ISO (build artifact)
├── dellkix-iso/           # ISO staging area
└── build/                 # Build cache, git clones, staging
```

## Reproducibility

The builder pins all Git dependencies to specific commits/tags with SHA-256 verification:

| Component | Version/Commit | Pinned |
|---|---|---|
| Linux | 6.18.x (user-provided) | N/A |
| BusyBox | 1.36.1 | ✅ SHA-256 |
| ncurses | 6.6 | ✅ SHA-256 |
| OpenRC | 0.64.4 (tag) | ✅ Git tag |
| OpenDoas | (commit) | ✅ Git commit |
| libxcrypt | (commit) | ✅ Git commit |
| libcap | (commit) | ✅ Git commit |
| htop | 44a59cf (commit) | ✅ Git commit |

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
- [ANALISE-ESTENDIDA-DELLKIX.md](ANALISE-ESTENDIDA-DELLKIX.md) — Deep technical analysis (Portuguese)
- [PLANO-ACAO-DETALHADO.md](PLANO-ACAO-DETALHADO.md) — Prioritized remediation plan (Portuguese)

## Contributing

This is a personal learning project. Issues and PRs are welcome for:

- Build reproducibility improvements
- Security hardening (LSM, module signing, Secure Boot)
- CI/CD pipeline (GitHub Actions + QEMU smoke tests)
- Documentation corrections
- Upstream version bumps (kernel, BusyBox, etc.)

## License

The Dellkix integration layer (build scripts, configs, documentation) is licensed under **MIT License** — see [LICENSE](LICENSE).

All bundled upstream components retain their original licenses — see [LICENSES.md](LICENSES.md) for the complete inventory.

## Acknowledgments

Built on the shoulders of giants: Linux, BusyBox, OpenRC, OpenDoas, ncurses, Xorg, libinput, JWM, Fontconfig, systemd-udevd, and countless other FOSS projects.