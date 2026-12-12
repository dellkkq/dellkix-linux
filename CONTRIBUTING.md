# Contributing to Dellkix

Dellkix is a minimal, educational live Linux distribution built from scratch.
Contributions are welcome, but this is a personal learning project — please keep
changes focused, well-documented, and consistent with the project goals.

---

## Table of Contents

1. [Getting Started](#getting-started)
2. [Project Structure](#project-structure)
3. [Build Environment](#build-environment)
4. [Making Changes](#making-changes)
5. [Commit Messages](#commit-messages)
6. [Testing](#testing)
7. [Security](#security)
8. [Style Guide](#style-guide)
9. [Reporting Issues](#reporting-issues)

---

## Getting Started

1. Clone the repository:

   ```bash
   git clone https://github.com/dellkkq/dellkix-linux.git
   cd dellkix-linux
   ```

2. Place a compiled kernel at `./kernel/arch/x86/boot/bzImage` with a matching
   `.config` at `./kernel/.config` (see "Kernel Preparation" in README.md).

3. Run the build:

   ```bash
   ./scripts/build-dellkix
   ```

4. At the prompt, answer `y` to generate `dellkix.iso`.

5. Test in QEMU:

   ```bash
   # BIOS boot
   qemu-system-x86_64 -m 2048 -smp 2 -cdrom dellkix.iso -boot d

   # UEFI boot (requires OVMF)
   qemu-system-x86_64 -m 2048 -smp 2 \
       -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.fd \
       -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd \
       -cdrom dellkix.iso -boot d
   ```

---

## Project Structure

```
dellkix-projeto/
├── scripts/
│   └── build-dellkix          # Main build script
├── kernel/                    # Kernel source tree (KERNEL_SRC_DIR)
│   ├── .config                # Kernel config (x86_64)
│   └── ...                    # Upstream Linux source
├── build/                     # Build output (BUILD_OUTPUT_DIR)
├── sources/                   # Upstream tarballs (SOURCES_DIR)
├── dellkix-iso/               # ISO staging area
├── LICENSE                    # MIT License (Dellkix integration layer)
├── LICENSES.md                # License inventory for bundled components
├── SECURITY.md                # Threat model & hardening status
├── WORKFLOW.md                # Build flow, boot architecture, QEMU testing
├── README.md                  # This file
├── busybox.config             # BusyBox configuration
└── .gitignore                 # Ignores build artifacts, not directory structure
```

---

## Build Environment

### Recommended host

- Arch Linux (recommended)
- 2+ CPU cores
- 2 GB RAM
- 5 GB free disk space

### Required tools

```
curl, git, make, gcc, meson, ninja, lddtree, cpio, gzip, grub-mkrescue
```

### Optional but recommended

- QEMU for testing (`qemu-system-x86_64`)
- OVMF for UEFI testing
- `sha256sum` for verifying checksums

---

## Making Changes

### 1. Work on a branch

Create a dedicated branch for your changes:

```bash
git checkout -b feature/your-feature-name
```

### 2. Make your changes

Edit files as needed. Keep changes focused on a single concern.

### 3. Test your changes

Before committing, run a full build and test the resulting ISO in QEMU:

```bash
./scripts/build-dellkix
qemu-system-x86_64 -m 2048 -smp 2 -cdrom dellkix.iso -boot d
```

Verify:
- Boot reaches login prompt
- Graphical session starts with `startx` (or automatically, if implemented)
- Keyboard and mouse work
- No error messages during boot

### 4. Validate syntax

If you modified `scripts/build-dellkix`, check syntax:

```bash
bash -n scripts/build-dellkix
```

---

## Commit Messages

### Language

**All commit messages must be in English.** This keeps the project accessible to
contributors worldwide.

### Format

Use a conventional commit style:

```
type: short description

Optional detailed explanation.
```

### Types

| Type | Description |
|------|-------------|
| `feat` | New feature |
| `fix` | Bug fix |
| `docs` | Documentation changes |
| `chore` | Maintenance tasks (build config, deps, etc.) |
| `refactor` | Code refactoring without behavior change |
| `test` | Adding or modifying tests |
| `security` | Security-related fixes |

### Examples

Good:

```
feat: add xterm, xcalc, xclock graphical applications

- Statically compile X11-native applications
- Install .desktop files for JWM menu integration
- Add lddtree dependency resolution for ELF binaries
```

```
fix: resolve cttyhack missing at boot

- Add fallback to /bin/login when /bin/cttyhack is absent
- Prevent boot failure in /init fallback path
```

```
docs: add system requirements to README

- Document minimum and recommended hardware for running live ISO
- Document host requirements for building the project
```

Bad (do not use):

```
fix: correção do bug do cttyhack
feat: adicionar aplicações gráficas
docs: atualização do README
```

---

## Testing

### Manual testing

Always test the ISO in QEMU before committing:

1. BIOS boot test
2. UEFI boot test (if OVMF available)
3. Login as `operator` with the generated password
4. Run `startx` and verify JWM desktop loads
5. Test keyboard and mouse input
6. Test shutdown/reboot

### Build validation

Run `bash -n` on the build script after any changes:

```bash
bash -n scripts/build-dellkix
```

---

## Security

Dellkix is an educational project, not hardened for production. When contributing:

- **Never** commit credentials, passwords, or secret keys
- **Never** hardcode fixed passwords (use `DEMO=1` mode for isolated testing only)
- Keep `root` account locked by default (`!` in shadow)
- Keep `operator` password randomly generated per build (max 8 digits)
- `doas` uses `permit persist :wheel as root` (requires root password)
- Report security concerns privately, not in public issues

---

## Style Guide

### Shell scripts (`build-dellkix`)

- Use `set -euo pipefail` at the top
- Use `msg_info`, `msg_warn`, `msg_error`, `msg` for all user-facing messages (supports i18n via `DELLKIX_LANG`)
- Use `msg_error ... >&2` for errors that should go to stderr
- Use `[[ ]]` for conditional tests (not `[ ]`)
- Quote all variable expansions: `"$VARIABLE"`
- Use lowercase variable names for local variables, UPPER_CASE for exported/config variables
- Comments in English only

### Configuration files

- Kernel `.config`: enable only what is needed
- BusyBox `.config`: enable only required applets
- OpenRC service scripts: use `#!/sbin/openrc-run` shebang
- `.desktop` files: follow freedesktop.org specification

### Documentation

- Write in English only
- Use Markdown
- Keep sentences short and clear
- Include code blocks for commands
- Update `README.md` when adding or changing user-facing features

---

## Reporting Issues

Before opening an issue:

1. Check if the issue already exists
2. Test with the latest commit on `main`
3. Provide:
   - Dellkix version (check `VERSION_ID` in `/etc/os-release`)
   - Host OS and architecture
   - Kernel version
   - Build command used
   - QEMU command used (if testing in VM)
   - Full error output
   - Steps to reproduce

### Security issues

Do not open public issues for security concerns. Contact the maintainer directly.

---

## License

By contributing to Dellkix, you agree that your contributions will be licensed
under the MIT License (see `LICENSE`). Bundled upstream components retain their
original licenses (see `LICENSES.md`).

---

Thank you for contributing to Dellkix!
