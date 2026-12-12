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
| **Fontconfig** | host | Dynamic | Font configuration |
| **Liberation Fonts** | host | Data | Font files |
| **systemd-udevd** | host | Dynamic | Device management |
| **xterm** | 387 | Static | Terminal emulator (X11 app) |
| **xcalc** | 1.0.6 | Static | Calculator (X11 app) |
| **xclock** | 1.1.1 | Static | Clock (X11 app) |

### Graphical Applications Suite

The live session includes a minimal set of X11-native applications:

- **xterm** — terminal emulator for command-line access inside the graphical session
- **xcalc** — desktop calculator
- **xclock** — analog/digital clock

These apps are statically compiled against X11 libraries and installed with their `.desktop` files in `/usr/share/applications/` for integration with the JWM root menu and system trays.

The build system (`build-dellkix`) compiles static components, assembles a rootfs, generates an initramfs, and produces a hybrid ISO (BIOS + UEFI) via GRUB.

---

## 🤖 AI Assistance — NVIDIA Nemotron 3.5 Super VL

This project has been developed with the assistance of **NVIDIA Nemotron 3.5 Super VL** via **OpenCode**, an AI-native development environment. The model contributed to:

- Reviewing and refining the `build-dellkix` build script (~2,600 lines)
- Identifying and fixing build failures (BusyBox applet detection, `cttyhack` fallback, `/init` heredoc structure)
- Implementing the graphical application suite (xterm, xcalc, xclock)
- Implementing full i18n (português/inglês) across build output and generated system files
- Security hardening review (random passwords, locked root, DEMO mode flag)
- Release versioning and cleanup (v0.4, nickname removal)

All AI-generated code was reviewed, tested, and adapted by the project maintainer before integration.

---

## ⚠️ Security Notice

**This is an educational project, not hardened for production use.**

- Default build generates a **random password (up to 8 digits) for the `operator` user** and **locks the `root` account**.
- A `DEMO=1` build flag exists for testing with known credentials (`root`/`root`, `operator`/`dellkix`) and permissive `doas` policy — **never use `DEMO=1` on untrusted networks or shared environments**.
- Kernel hardening features are enabled (KASLR, STRICT_RWX, stack protector, CPU mitigations), but no LSM (SELinux/AppArmor/Landlock) is active, module signing is disabled, and Secure Boot is not supported.

See [SECURITY.md](SECURITY.md) for the threat model and hardening status.

## 🔐 User Passwords — Senhas do Usuário

- **Cada build gera uma senha diferente.** A senha do usuário `operator` é gerada aleatoriamente durante o build (até 8 dígitos decimais) e exibida apenas uma vez após a criação da ISO: **"ISO criada com sucesso!" / "ISO created successfully!"**. Anote-a imediatamente, pois não será mostrada novamente.
- **No modo DEMO (`DEMO=1`)**, as credenciais são fixas: `root`/`root` e `operator`/`dellkix`. Use apenas em ambientes isolados e não confiáveis.
- **Para releases oficiais**, as senhas geradas durante o build são anotadas nas notas de atualização (release notes) junto com a imagem ISO correspondente.
- A conta `root` está bloqueada por padrão (sem senha, sem login direto). Use `doas` para escalar privilégios quando necessário.

---

## 💻 System Requirements — Requisitos do Sistema

### Para executar o sistema live ISO — To run the live ISO

| Componente | Mínimo | Recomendado |
|------------|--------|-------------|
| **Architetura / Architecture** | x86_64 | x86_64 |
| **CPU** | 1 núcleo @ 1 GHz | 2+ núcleos @ 2 GHz+ |
| **RAM** | 256 MB | 512 MB – 1 GB |
| **Video / Video** | Qualquer GPU com DRM/KMS (modesetting) | Intel HD, AMD, ou NVIDIA Nouveau |
| **Input / Entrada** | Teclado PS2/USB + mouse USB | Teclado + mouse + touchpad |
| **Boot** | BIOS Legacy ou UEFI | BIOS Legacy ou UEFI |
| **Disco / Disk** | Não necessário (live ISO) | Qualquer, para salvar dados |

**RAM é o fator mais crítico.** O initramfs é carregado na memória para boot. Com 256 MB o sistema inicia, mas fica apertado. Com 512 MB roda confortavelmente o ambiente gráfico (JWM + xterm/xcalc/xclock). Com 1 GB+ você pode usar vários aplicativos simultaneamente.

**Nota:** Como uma live ISO, o Dellkix não grava no disco rígido por padrão. Tudo roda em memória (tmpfs). Você só precisa de disco se quiser salvar arquivos permanentemente.

### Para fazer a build — To build the project

| Componente | Mínimo |
|------------|--------|
| **CPU / CPU** | 2 núcleos |
| **RAM / RAM** | 2 GB |
| **Disco / Disk** | 5 GB livre |
| **SO host / Host OS** | Arch Linux (recomendado) |
| **Ferramentas / Tools** | curl, git, make, gcc, meson, ninja, lddtree, cpio, gzip, grub-mkrescue |

O build usa `sudo` para operações de rootfs e pode demorar vários minutos dependendo do hardware.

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

At the end, answer `y` to generate `dellkix.iso`. The `operator` password is displayed after "ISO criada com sucesso!" / "ISO created successfully!" — write it down, it will not be shown again.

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
KERNEL_SRC_DIR=/caminho/para/linux-6.18.x ./scripts/build-dellkix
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