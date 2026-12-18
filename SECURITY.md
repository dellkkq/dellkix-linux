# Security Policy & Threat Model

## Scope

This document describes the security posture of Dellkix GNU/Linux as built by the default (non-DEMO) configuration. It covers the kernel, userspace, boot process, and known gaps.

**This is an educational project. Do not use in production or on untrusted networks.**

## Threat Model

### Assumed Trust Boundaries

| Boundary | Trusted? | Notes |
|---|---|---|
| Kernel ↔ Hardware | ✅ | Kernel enforces memory protection, privilege rings |
| Kernel ↔ Userspace | ✅ | Syscall filtering, capability checks |
| Rootfs (initramfs) | ✅ | Read-only after mount; integrity verified at build |
| `operator` user | ⚠️ | Unprivileged; can escalate via `doas` (requires root password) |
| `root` account | ❌ | Locked by default (`!` in shadow) |
| Network services | ❌ | None enabled by default (no sshd, no httpd, no ftpd) |
| Graphical stack (Xorg) | ⚠️ | Runs setuid root for DRM/KMS; large attack surface |
| `systemd-udevd` | ⚠️ | Runs as root; parses kernel events, rules |
| `doas` binary | ⚠️ | Setuid root; policy restricts to `:wheel` group |

### Out of Scope

- Physical access attacks (DMA, cold boot, firmware)
- Supply chain attacks on upstream sources (pinned commits mitigate)
- Side-channel attacks (Spectre/Meltdown mitigations enabled in kernel)
- Malicious host during build (builder runs as user, uses `sudo` for rootfs ops)

## Hardening Status

### Kernel (Linux 6.18.x)

| Feature | Status | Config |
|---|---|---|
| KASLR (base) | ✅ Enabled | `CONFIG_RANDOMIZE_BASE=y` |
| KASLR (memory) | ✅ Enabled | `CONFIG_RANDOMIZE_MEMORY=y` |
| KASLR (stack offset) | ✅ Enabled | `CONFIG_RANDOMIZE_KSTACK_OFFSET=y` |
| STRICT_KERNEL_RWX | ✅ Enabled | `CONFIG_STRICT_KERNEL_RWX=y` |
| STRICT_MODULE_RWX | ✅ Enabled | `CONFIG_STRICT_MODULE_RWX=y` |
| Stack Protector Strong | ✅ Enabled | `CONFIG_STACKPROTECTOR_STRONG=y` |
| Retpoline / RETHUNK | ✅ Enabled | `CONFIG_MITIGATION_RETPOLINE=y`, `CONFIG_MITIGATION_RETHUNK=y` |
| CPU Mitigations | ✅ Enabled | `CONFIG_MITIGATION_*=y` (Spectre, Meltdown, MDS, etc.) |
| Module Signing | ❌ Disabled | `CONFIG_MODULE_SIG=n` |
| MODVERSIONS | ❌ Disabled | `CONFIG_MODVERSIONS=n` |
| LSM (SELinux/AppArmor/Landlock) | ❌ Inactive | Only `capability` LSM active at boot |
| IMA/EVM | ❌ Disabled | `CONFIG_IMA=n`, `CONFIG_EVM=n` |
| Lockdown Mode | ❌ Disabled | `CONFIG_LOCK_DOWN=n` |
| Secure Boot | ❌ Unsupported | BIOS/UEFI boot without shim |

### Userspace

| Component | Hardening |
|---|---|
| BusyBox | Statically linked, PIE disabled (static), no SSP (static) |
| OpenRC | Statically linked, no PAM, no SELinux, no audit |
| OpenDoas | Statically linked, setuid root, policy: `permit persist :wheel as root` |
| htop | Statically linked |
| Xorg | **Setuid root** (required for DRM/KMS without logind), dynamically linked |
| JWM | Dynamically linked, no special privileges |
| systemd-udevd | Dynamically linked, runs as root, parses kernel netlink events |
| Fontconfig | Dynamically linked, no privileges |

### Filesystem & Boot

| Feature | Status |
|---|---|
| Initramfs | Minimal CPIO (newc) + gzip with SquashFS + overlayFS rootfs; no persistence |
| Rootfs permissions | No world-writable files; `/tmp` sticky bit (1777); `operator` home 700 |
| setuid binaries | Only `doas` and `Xorg` (validated at build) |
| GRUB | No password; boot entries editable at console |
| Kernel command line | `rdinit=/sbin/openrc-init` (normal), no `module_sig_enforce` |

### Network

- **No network services enabled by default**
- `udhcpc` available but not auto-started
- Wi-Fi stack enabled in kernel (`cfg80211`, `mac80211`) but **no firmware, no regulatory.db, no wpa_supplicant** — non-functional
- Netfilter/iptables compiled but no rules applied

## Default vs DEMO Mode

| Aspect | Default (`./build-dellkix`) | DEMO (`DEMO=1 ./build-dellkix`) |
|---|---|---|
| `root` password | Locked (`!`) | `root` |
| `operator` password | Random (shown once at build) | `dellkix` |
| `doas` policy | `permit persist :wheel as root` (needs root pw) | `permit operator as root` (no password) |
| Banner / GRUB | No warning | `⚠️ DEMO ONLY — NOT SECURE` |
| Intended use | Development, testing | Isolated demos only |

## Known Vulnerabilities & Gaps

### Critical (DEMO mode only)
- Fixed credentials allow trivial root access
- `doas` without password enables instant privilege escalation

### High
- **Xorg setuid root** — large codebase running as root; any vulnerability = full compromise
- **systemd-udevd as root** — parses untrusted kernel events; history of CVEs
- **No module signing** — attacker with root can load arbitrary kernel modules
- **No LSM** — no MAC policy to confine compromised services

### Medium
- **GRUB unlocked** — local attacker can edit boot params (single user, init=/bin/sh)
- **No Secure Boot** — bootloader/kernel/initramfs not verified
- **Wi-Fi stack present but non-functional** — misleading attack surface
- **Kernel module auto-loading** — `CONFIG_MODULES=y` with no restrictions

### Low
- **BusyBox applets** — includes `su`, `ftpd`, `telnetd`, `httpd`, `inetd` (not started but present)
- **No IMA/EVM** — no runtime file integrity measurement
- **No auditd** — no security event logging

## Mitigations in Place

1. **Minimal attack surface** — no network daemons, no SSH, no services listening
2. **Static linking** — BusyBox, OpenRC, OpenDoas, htop have no dynamic dependency chain
3. **Kernel hardening** — KASLR, STRICT_RWX, stack protector, CPU mitigations
4. **Randomized operator password** — unique per build, not stored
5. **Root account locked** — prevents direct root login
6. **doas policy** — requires root password, restricted to `wheel` group
7. **Read-only rootfs** — initramfs cannot be modified at runtime
8. **Input drivers built-in** — keyboard/mouse work without late module loading

## Recommended Improvements (Priority Order)

1. **Enable module signing** (`CONFIG_MODULE_SIG=y`) + build-time key generation
2. **Activate Landlock LSM** — minimal, no policy language, good for sandboxing
3. **Remove Xorg setuid** — migrate to `seatd` + rootless Xorg (requires logind/elogind)
4. **Replace systemd-udevd** with `eudev` or `busybox mdev` (statically linked, smaller surface)
5. **GRUB password** — `grub-mkpasswd-pbkdf2` + `set superusers` in grub.cfg
6. **Secure Boot support** — shim + MOK enrollment (complex for live ISO)
7. **IMA/EVM** — runtime integrity measurement (requires TPM or keyring)
8. **Disable Wi-Fi in kernel** for `minimal` profile (reduces surface)
9. **Remove unused BusyBox applets** (`ftpd`, `telnetd`, `httpd`, `inetd`, `su`)
10. **Audit logging** — `audit=1` kernel param + `auditd` (adds overhead)

## Reporting Security Issues

This project has no formal security team. For educational purposes only:

1. Do not file public issues for vulnerabilities
2. Contact the maintainer directly (see GitHub profile)
3. Allow reasonable time for assessment before disclosure

## Build-Time Verification

The builder validates:

- Static linking: `readelf -l <binary> | grep INTERP` → must be empty
- setuid bits: `doas` and `Xorg` = 4755, owned by root:root
- `/etc/shadow` = 600, `/etc/doas.conf` = 400
- `operator` home = 1000:1000, mode 700
- No world-writable files in rootfs
- Kernel config matches required built-in options

Run `./build-dellkix` — any validation failure aborts the build.

## Runtime Verification (QEMU)

```bash
# Boot and verify:
# 1. Login as operator (random password)
# 2. doas id → should prompt for root password, fail without it
# 3. su - → should fail (root locked)
# 4. systemctl status → not present (OpenRC)
# 5. ss -ltn → no listening ports
# 6. lsmod → only modules explicitly loaded
# 7. dmesg | grep -i "kaslr\|strict\|stack\|mitigation" → verify enabled
```

---

*Last updated: 2026-12-08 (build script version with DEMO flag, pinned deps, local runlevel fix)*