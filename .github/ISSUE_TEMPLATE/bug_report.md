---
name: Bug report
about: Create a report to help improve Dellkix
title: ''
labels: bug, duplicate, help wanted, invalid, question, wontfix
assignees: dellkkq
type: Bug

---

## Bug Description

A clear and concise description of what the bug is.

## To Reproduce

Steps to reproduce the behavior:

1. Run `./scripts/build-dellkix` with ...
2. Boot the ISO in QEMU with ...
3. See error ...

## Expected Behavior

A clear and concise description of what you expected to happen.

## Actual Behavior

A clear and concise description of what actually happens.

## Environment

- **Dellkix version:** (check `VERSION_ID` in `/etc/os-release`, e.g. `0.4`)
- **Build command:** `./scripts/build-dellkix` or `DEMO=1 ./scripts/build-dellkix`
- **Host OS:** (e.g. Arch Linux, kernel version)
- **Host architecture:** x86_64
- **RAM:** (e.g. 2 GB)
- **Test method:** QEMU / physical hardware / other

## Kernel

- **Kernel version:** (e.g. 6.18.55)
- **Kernel config:** (custom or default?)
- **`CONFIG_MODULES`:** y / n

## Additional Components

- **BusyBox version:** 1.36.1
- **OpenRC version:** 0.64.4
- **Graphical stack:** Xorg + JWM + libinput

## Logs

Paste relevant boot logs, build output, or error messages here:

```
```

## Additional Context

Add any other context about the problem here.

---

**Checklist:**

- [ ] I tested with the latest commit on `main`
- [ ] I read the [README.md](../README.md) and [WORKFLOW.md](../WORKFLOW.md)
- [ ] I searched existing issues to avoid duplicates
- [ ] I am not reporting a security vulnerability (see SECURITY.md)
