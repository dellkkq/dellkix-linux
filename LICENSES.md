# License Inventory

This document lists all third-party components bundled or referenced by Dellkix, their versions, and their licenses.

## Dellkix Integration Layer (MIT License)

The build scripts, configuration files, and documentation in this repository are licensed under the MIT License:

```
MIT License

Copyright (c) 2026 Dellkix Project

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## Upstream Components

| Component | Version | License | Source | Notes |
|---|---|---|---|---|
| **Linux Kernel** | 6.18.x (longterm) | GPL-2.0-only | <https://kernel.org> | Core kernel; syscall interface, drivers, filesystems |
| **BusyBox** | 1.36.1 | GPL-2.0-only | <https://busybox.net> | Statically linked; core userspace (shell, init, utils) |
| **OpenRC** | 0.64.4 | BSD-2-Clause | <https://github.com/OpenRC/openrc> | Statically linked; init & service supervision |
| **OpenDoas** | b96106b (commit) | ISC | <https://github.com/Duncaen/OpenDoas> | Statically linked; privilege escalation (setuid) |
| **libxcrypt** | 174c24d (commit) | LGPL-2.1-or-later | <https://github.com/besser82/libxcrypt> | Statically linked; crypt(3) implementation |
| **libcap** | 8cab242 (commit) | BSD-3-Clause / GPL-2.0 | <https://git.kernel.org/pub/scm/libs/libcap/libcap.git> | Statically linked; POSIX capabilities |
| **ncurses** | 6.6 | MIT-style (X11) | <https://ftp.gnu.org/gnu/ncurses/> | Static + shared; terminfo, libtinfo |
| **htop** | 44a59cf (commit) | GPL-2.0-or-later | <https://github.com/htop-dev/htop> | Statically linked; process viewer |
| **Xorg Server** | 21.1.25 | MIT | <https://xorg.freedesktop.org> | Dynamic; display server (modesetting driver) |
| **xf86-input-libinput** | 1.5.0 (ac86267) | MIT | <https://gitlab.freedesktop.org/xorg/driver/xf86-input-libinput> | Dynamic; libinput Xorg driver |
| **libinput** | (from host) | MIT | <https://gitlab.freedesktop.org/libinput/libinput> | Dynamic; input device abstraction (quirks copied) |
| **JWM** | 2.4.6 | GPL-2.0-only | <https://github.com/joewing/jwm> | Dynamic; window manager |
| **Fontconfig** | (from host) | MIT | <https://gitlab.freedesktop.org/fontconfig/fontconfig> | Dynamic; font configuration |
| **Liberation Fonts** | (from host) | OFL-1.1 | <https://github.com/liberationfonts/liberation-fonts> | Font data; TTF |
| **systemd-udevd** | 262 (from host) | LGPL-2.1-or-later | <https://github.com/systemd/systemd> | Dynamic; device manager (copied with deps) |
| **xorg-xinit / xinit** | (from host) | MIT | <https://xorg.freedesktop.org> | Dynamic; startx, xinit |
| **xorg-xauth** | (from host) | MIT | <https://xorg.freedesktop.org> | Dynamic; X authority |
| **xorg-xmodmap** | (from host) | MIT | <https://xorg.freedesktop.org> | Dynamic; keymap modifier |
| **xorg-xrdb** | (from host) | MIT | <https://xorg.freedesktop.org> | Dynamic; resource database |
| **mcookie** | (from host) | GPL-2.0-or-later (util-linux) | <https://github.com/util-linux/util-linux> | Dynamic; magic cookie generator |
| **xkbcomp** | (from host) | MIT | <https://xorg.freedesktop.org> | Dynamic; XKB keymap compiler |
| **XKB Data** | (from host) | MIT | <https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config> | Data files; keymap definitions |
| **grub** | 2.16 | GPL-3.0-or-later | <https://www.gnu.org/software/grub/> | Build tool; bootloader (ISO generation) |

---

## License Texts (Reference)

### GPL-2.0-only (Linux, BusyBox, JWM, htop)

See: <https://www.gnu.org/licenses/old-licenses/gpl-2.0.txt>

Key obligations:
- Source code must be made available to recipients
- Modifications must be licensed under GPL-2.0
- No additional restrictions permitted

### LGPL-2.1-or-later (libxcrypt, systemd-udevd)

See: <https://www.gnu.org/licenses/old-licenses/lgpl-2.1.txt>

Key obligations:
- Library can be linked dynamically without infecting the application
- Modifications to the library itself must be shared
- Static linking triggers GPL-like requirements for the combined work

**Note:** Dellkix statically links libxcrypt into OpenDoas. This is permitted under LGPL provided the combined work allows relinking (object files provided) or dynamic linking is offered as an alternative. Since this is a live ISO with no user-modifiable toolchain, this is a known compliance gap for strict LGPL interpretation.

### BSD-2-Clause (OpenRC)

```
Copyright (c) 2010-2024, OpenRC Authors
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice,
   this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
ARE DISCLAIMED.
```

### ISC (OpenDoas)

```
Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
```

### BSD-3-Clause (libcap)

```
Copyright (c) 1997-2024, Andrew G. Morgan <morgan@kernel.org>
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice,
   this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.
3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
ARE DISCLAIMED.
```

### MIT / X11 (ncurses, Xorg, libinput, JWM, Fontconfig, xinit, xauth, xmodmap, xrdb, xkbcomp, XKB data, grub)

See: <https://opensource.org/licenses/MIT>

Standard permissive license — retain copyright and license notice.

### OFL-1.1 (Liberation Fonts)

See: <https://scripts.sil.org/OFL>

Font-specific license — permits embedding, bundling, modification (with renamed font), redistribution. No sale of fonts alone.

### GPL-3.0-or-later (GRUB)

See: <https://www.gnu.org/licenses/gpl-3.0.txt>

Only used as a build tool (grub-mkrescue). The generated ISO contains GRUB bootloader code, which is GPL-3.0.

---

## Compliance Notes

| Issue | Component | Status |
|---|---|---|
| **LGPL static linking** | libxcrypt → OpenDoas | Known gap — consider dynamic linking or provide object files |
| **Systemd-udevd copied from host** | systemd-udevd | LGPL-2.1; binary copied with deps — source available from Arch packages |
| **Xorg setuid binary** | Xorg | MIT license permits; security consideration, not licensing |
| **Kernel module signing** | Linux | GPL-2.0; disabled — no licensing impact |
| **Firmware blobs** | (none included) | Wi-Fi disabled; no non-free firmware shipped |

---

## Generating This Inventory

To regenerate or verify:

```bash
# For Git-tracked components (build script)
git log --format="%H %s" -1 build-dellkix

# For pinned dependencies (see build-dellkix variables)
grep -E '_(VERSION|COMMIT|SHA256)=' build-dellkix

# For host-copied components
pacman -Qi systemd libinput fontconfig liberation-fonts xorg-xinit util-linux
```

---

## SPDX Identifiers (Summary)

```
Linux:              GPL-2.0-only
BusyBox:            GPL-2.0-only
OpenRC:             BSD-2-Clause
OpenDoas:           ISC
libxcrypt:          LGPL-2.1-or-later
libcap:             BSD-3-Clause
ncurses:            MIT
htop:               GPL-2.0-or-later
Xorg Server:        MIT
xf86-input-libinput: MIT
libinput:           MIT
JWM:                GPL-2.0-only
Fontconfig:         MIT
Liberation Fonts:   OFL-1.1
systemd-udevd:      LGPL-2.1-or-later
xorg-xinit:         MIT
xorg-xauth:         MIT
xorg-xmodmap:       MIT
xorg-xrdb:          MIT
mcookie (util-linux): GPL-2.0-or-later
xkbcomp:            MIT
XKB Data:           MIT
GRUB:               GPL-3.0-or-later
Dellkix (integration): MIT
```