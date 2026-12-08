# Análise Extendida do Projeto Dellkix

**Data da análise:** 8 de dezembro de 2026  
**Diretório analisado:** `/home/dellk/Projetos/dellkix-kernel`  
**Analista:** Agente OpenCode (Nemotron 3 Ultra)

---

## 1. Visão Geral do Projeto

O **Dellkix** é um projeto de **integração e empacotamento de distribuição live** baseada no Linux 6.18.55, não um fork de kernel. O valor próprio reside no script `build-dellkix` que orquestra:

- Kernel Linux x86_64 (upstream puro 6.18.55)
- BusyBox 1.36.1 estático
- OpenRC (commit `14e11b7`) estático
- OpenDoas (commit `b96106b`) estático com setuid
- htop (commit `44a59cf`) estático
- Stack gráfica: Xorg 21.1.25, driver `xf86-input-libinput` 1.5.0, JWM 2.4.6, Fontconfig, Liberation Fonts
- systemd-udevd 262 copiado do host Arch
- Initramfs CPIO newc + gzip
- ISO bootável híbrida (BIOS + UEFI) via GRUB 2.16

**Tamanho total do projeto:** ~4,1 GiB (inclui artefatos intermediários, objetos de kernel, staging gráfico)

---

## 2. Arquitetura e Fluxos

### 2.1 Fluxo de Build (Resumo)

```
Linux 6.18.55 + .config x86_64
        │
        └── make ──> arch/x86/boot/bzImage
                        │
build-dellkix ──> BusyBox/OpenRC/OpenDoas/htop/Xorg/JWM/libinput
        │                                      │
        ├────────> rootfs/ ──> cpio newc + gzip ──> initramfs.img
        │                                      │
        └────────> GRUB ────────────────────────┴──> dellkix.iso
```

### 2.2 Fluxo de Boot Normal (GRUB entry 0)

```
GRUB
  └── kernel + initramfs (rdinit=/sbin/openrc-init)
        └── /sbin/openrc-init (PID 1)
              ├── sysinit: devtmpfs, sysfs, cgroups, systemd-udevd
              ├── boot: módulos, rede, sysctl, teclado, etc.
              └── default: getty tty1/tty2/tty3
                    └── login operator (senha: dellkix)
                          └── startx
                                └── Xorg/modesetting
                                      └── JWM + libinput
```

### 2.3 Fallback (GRUB entry 1)

Sem `rdinit=/sbin/openrc-init`. O kernel executa `/init` (rootfs/init) que:
- Monta pseudo-filesystems
- Reduz loglevel do kernel (`dmesg -n 1`)
- Apresenta banner e loop de login via `/bin/login`
- **Não inicia OpenRC, udev, rede, nem stack gráfica**

---

## 3. Componentes e Versões (Inventário Detalhado)

| Componente | Versão/Commit | Tipo | Observação Crítica |
|---|---|---|---|
| **Linux** | 6.18.55 | Kernel | Idêntico ao upstream (91.227 arquivos, 0 diffs) |
| **BusyBox** | 1.36.1 | Static | SHA-256 fixado; applets completos |
| **OpenRC** | `14e11b7` (master) | Static | **Não pinado**; clona se dir não existe |
| **OpenDoas** | `b96106b` (master) | Static + setuid | **Não pinado** |
| **libxcrypt** | `174c24d` (develop) | Static | **Não pinado**; branch `develop` instável |
| **libcap** | `8cab242` (master) | Static | **Não pinado** |
| **htop** | `44a59cf` | Static | Commit fixado ✓ |
| **ncurses** | 6.6 | Shared/Static | SHA-256 fixado ✓ |
| **Xorg** | 21.1.25 | Dynamic | Pré-build em `build/gui/stage/xorg` |
| **xf86-input-libinput** | 1.5.0 (`ac86267`) | Dynamic | Pré-build em `build/gui/build/...` |
| **JWM** | 2.4.6 | Dynamic | Pré-build em `build/gui/stage/jwm` |
| **systemd-udevd** | 262.1-1-arch | Dynamic | Copiado do host + deps ELF |
| **Fontconfig** | Host | Dynamic | Copiado do host |
| **Liberation Fonts** | Host | Data | Copiado do host |
| **GRUB** | 2.16 | Tool | `grub-mkrescue` |

### 3.1 Configuração de Kernel Relevante (`.config` atual - x86_64)

```text
CONFIG_64BIT=y, CONFIG_X86_64=y
CONFIG_PREEMPT_DYNAMIC=y
CONFIG_HZ=1000
CONFIG_RANDOMIZE_BASE=y, CONFIG_RANDOMIZE_MEMORY=y, CONFIG_RANDOMIZE_KSTACK_OFFSET=y
CONFIG_STRICT_KERNEL_RWX=y, CONFIG_STRICT_MODULE_RWX=y
CONFIG_STACKPROTECTOR_STRONG=y
CONFIG_MODULES=y (mas CONFIG_MODULE_SIG=n, CONFIG_MODVERSIONS=n)
CONFIG_LSM="landlock,lockdown,...,bpf" (mas boot mostra apenas "capability")
CONFIG_DEVTMPFS=y, CONFIG_DEVTMPFS_MOUNT=y
CONFIG_INPUT_EVDEV=y, CONFIG_KEYBOARD_ATKBD=y, CONFIG_MOUSE_PS2=y
CONFIG_USB_HID=y, CONFIG_HID_GENERIC=y
CONFIG_DRM=y + drivers Intel/AMD/Nouveau/Virtio
CONFIG_CFG80211=y, CONFIG_MAC80211=y (Wi-Fi habilitado)
CONFIG_NETFILTER=y (xtables, nf_tables não)
CONFIG_KEXEC=y, CONFIG_CRASH_DUMP=y, CONFIG_HIBERNATION=y
~1.988 opções habilitadas
```

### 3.2 Configuração Legada (`config.dellkix-i386`)

- **Arquitetura:** x86 32-bit (`CONFIG_64BIT` não setado, `CONFIG_X86_32=y`)
- **Kernel:** Também 6.18.55 (mesmo `CONFIG_CC_VERSION_TEXT`)
- **Propósito:** Referência histórica; **não deve ser usada** no builder atual
- **Risco:** Confusão com `.config` ativo; builder valida x86_64 e rejeita se `CONFIG_X86_32=y`

---

## 4. Análise de Segurança (Crítica)

### SEC-01: Credenciais Fixas (CRÍTICO)

**Local:** `build-dellkix:1937-1942` - gravação direta em `/etc/shadow`

```text
root:     $6$RjAxOoN/Xe7t43/n$...  → senha "root"
operator: $6$1qE0Vuew8edKPwpR$...  → senha "dellkix"
```

**Problemas associados:**
- `root` tem shell `/bin/sh` e login **não bloqueado**
- `operator` ∈ grupo `wheel` + `permit operator as root` em `/etc/doas.conf`
- `doas` é **setuid root** (4755)
- BusyBox inclui `su`, `ftpd`, `telnetd`, `httpd`, `inetd` — superfícies de ataque expostas

**Impacto:** Qualquer um com acesso à ISO tem root trivial. Inaceitável fora de laboratório isolado.

### SEC-02: Kernel Sem Endurecimento Operacional (ALTO)

| Proteção | Status | Nota |
|---|---|---|
| KASLR / KSTACK_OFFSET / STRICT_RWX | ✅ Ativas | Boas |
| Module signing (`CONFIG_MODULE_SIG`) | ❌ Desligado | Qualquer `.ko` carrega |
| `CONFIG_MODVERSIONS` | ❌ Desligado | Sem verificação de versão |
| LSM ativo além de `capability` | ❌ Não | `landlock`, `lockdown`, `bpf` listados mas inativos |
| SELinux / AppArmor / IMA / EVM / TPM | ❌ Não | Ausentes |
| Secure Boot | ❌ Não tratado | Fluxo BIOS/UEFI sem assinatura |

**Observação:** O `.config` declara `CONFIG_LSM="landlock,lockdown,...,bpf"` mas o boot log mostra apenas `LSM: initializing lsm=capability`. A mera presença na config não ativa.

### SEC-03: Superfície de Ataque Ampla

- Kernel inclui: DRM (Intel/AMD/Nouveau), Wi-Fi (cfg80211/mac80211), Netfilter, NFS, 9p, FireWire, SCSI, RAID, DM, etc.
- `systemd-udevd` roda como root com superfície de parsing de regras
- Xorg roda **setuid root** (necessário para DRM/KMS sem logind)
- `doas` setuid + política permissiva

---

## 5. Reprodutibilidade do Build (FRACA)

### 5.1 Dependências Não Pinadas (Git clones sem commit fixado)

```bash
# build-dellkix trechos:
git clone --depth 1 "$OPENRC_REPO"        # master → 14e11b7 (hoje)
git clone --depth 1 "$DOAS_REPO"          # master → b96106b (hoje)
git clone --depth 1 "$LIBXCRYPT_REPO"     # develop → 174c24d (hoje)  ⚠️ branch develop!
git clone --depth 1 "$LIBCAP_REPO"        # master → 8cab242 (hoje)
```

**Consequência:** Duas execuções em dias/máquinas diferentes → código diferente → build não reproduzível.

### 5.2 Stack Gráfica Não Compilada Pelo Builder

O builder **não compila** Xorg, libinput, JWM. Ele apenas copia de staging pré-existente:

```bash
XORG_STAGE="$PROJECT_DIR/build/gui/stage/xorg"      # pré-existente
JWM_STAGE="$PROJECT_DIR/build/gui/stage/jwm"        # pré-existente
driver_build="$PROJECT_DIR/build/gui/build/xf86-input-libinput"  # pré-existente
```

Os tarballs em `sources/` (`xorg-server-21.1.25.tar.xz`, `xtrans-1.5.1.tar.xz`, `font-util-1.4.2.tar.xz`) **não são consumidos** pelo script.

### 5.3 Dependências Copiadas do Host (Estado Implícito)

| Item | Origem | Risco |
|---|---|---|
| `startx`, `xinit`, `xauth`, `xmodmap`, `mcookie` | `/usr/bin/` | Versão do host Arch |
| `ld-linux-x86-64.so.2` | `/lib64/` | glibc do host |
| Dados XKB (`/usr/share/X11/xkb`) | Host | Versão do host |
| `xkbcomp` | Host | Versão do host |
| `libinput` quirks (`/usr/share/libinput`) | Host | Versão do host |
| `systemd-udevd` + deps ELF | Host | Versão do host (262) |
| Fontconfig (`/etc/fonts`, `/usr/share/fontconfig`) | Host | Versão do host |
| Liberation Fonts (`/usr/share/fonts/liberation`) | Host | Versão do host |

**Resultado:** Build **não é autônomo**; exige host Arch Linux com versões específicas instaladas.

### 5.4 Validações de Kernel Insuficientes no Builder

O builder verifica apenas:
- `.config` declara x86_64
- Drivers de input básicos são built-in
- `.config` não é mais novo que `bzImage`

**Não verifica:**
- Se fontes do kernel são mais novas que `bzImage` (rebuild necessário)
- Se `kernelrelease` do `bzImage` coincide com módulos instalados
- Hash/build ID do kernel
- Se `.config` foi efetivamente usado para gerar o `bzImage` atual

---

## 6. Problemas Operacionais Observados

### OPS-01: Falhas Reais no Boot (OpenRC)

```
loadkeys: not found
dumpkeys: not found
ip: can't find device 'tentative'
checkpath: owner 'root:uucp' not found
cfg80211: failed to load regulatory.db
```

**Causas:**
- `loadkeys`/`dumpkeys`: BusyBox não tem esses applets habilitados, mas serviços `keymaps`/`save-keymaps` estão ativos
- `ip tentative`: OpenRC usa `ip -f inet6 addr show tentative` — BusyBox `ip` interpreta `tentative` como nome de interface
- `checkpath root:uucp`: Grupo `uucp` não existe em `/etc/group`
- `regulatory.db`: Wi-Fi habilitado no kernel, mas firmware/regdb ausentes no rootfs

**Gravidade:** Serviços reportam `[ ok ]` apesar de falhas → **falso positivo** de status.

### OPS-02: Serviço `local` em Dois Runlevels (BUG-01)

```bash
# build-dellkix:986-994 (EXECUTADO ANTES da recriação do rootfs)
if [[ -L "$ROOTFS/etc/runlevels/default/local" ]]; then
    sudo rm "$ROOTFS/etc/runlevels/default/local"
fi
if [[ ! -e "$ROOTFS/etc/runlevels/boot/local" ]]; then
    sudo ln -s ../../init.d/local "$ROOTFS/etc/runlevels/boot/local"
fi
```

**Problema:** Este bloco roda **antes** de:
1. `sudo rm -rf "$ROOTFS"` (linha 1022)
2. `sudo cp -a "$OPENRC_STAGE"/. "$ROOTFS"/` (linha 1141) — restaura `default/local`

**Resultado final no rootfs:**
```text
/etc/runlevels/boot/local
/etc/runlevels/default/local   ← duplicado!
```

Scripts em `/etc/local.d/*.start` rodariam **duas vezes**.

### OPS-03: Rede Não Configurada Prontamente

- `/etc/conf.d/network` não configura IP nem DHCP
- `udhcpc` existe mas não é acionado automaticamente
- Serviço `network` do OpenRC termina `[ ok ]` mas não traz interface up

### OPS-04: Wi-Fi Habilitado Mas Não Funcional

- Kernel: `CONFIG_CFG80211=y`, `CONFIG_MAC80211=y`, drivers diversos
- Rootfs: **sem** `/lib/firmware`, **sem** `regulatory.db`, **sem** `wpa_supplicant`/`iw`/`iwconfig`
- Boot: `cfg80211: failed to load regulatory.db`

---

## 7. Manutenção e Dívida Técnica

### MAINT-01: Versões Defasadas (ALTO)

| Componente | Atual no Projeto | Upstream (dez/2026) | Atraso |
|---|---|---|---|
| Linux | 6.18.55 | 6.18.66 (longterm) | 11 patch releases |
| BusyBox | 1.36.1 | 1.38.0 | ~1.5 anos |

**Nota:** Como o kernel é upstream puro, atualização para 6.18.66 é baixo risco (apenas `make oldconfig` + rebuild).

### MAINT-02: Ausência de Controle de Versão do Projeto

- `.git` na raiz **existe mas vazio** (`git status` falha)
- Sem histórico, autoria, tags, remoto
- `README` é o do Linux upstream — **não explica o Dellkix**
- `WORKFLOW.md` é a documentação real, mas é log de execução, não guia
- Sem `LICENSE` próprio (apenas `COPYING` do kernel)
- Variáveis mortas no script: `JWM_SRC` aponta para dir inexistente e não é usada

### MAINT-03: Ausência de CI / Testes Automatizados

- Zero pipeline CI
- Zero smoke test automatizado
- Teste específico apenas manual documentado em `WORKFLOW.md`
- KUnit/kselftest upstream não cobrem: rootfs, setuid, OpenRC/udev, startx/JWM, fallback, ISO

---

## 8. Pontos Positivos (Fortalezas)

1. **Kernel upstream puro** — verificável byte a byte; sem patches órfãos
2. **Builder com `set -euo pipefail`** — passa validação sintática (`bash -n`)
3. **Checksums fixados** para BusyBox e ncurses
4. **Validação de linkage estático** para BusyBox, OpenDoas, OpenRC, htop
5. **Propriedade/permissões normalizadas** antes do cpio (setuid preservado corretamente)
6. **Nenhum arquivo world-writable** no rootfs; `/tmp` com sticky bit
7. **ISO consistente** — `bzImage` e `initramfs.img` idênticos aos do diretório
8. **Boot coerente** — OpenRC + udev + getty funcionam; input básico built-in no kernel
9. **Fallback funcional** — `/init` chega ao prompt de login
10. **Hardening de kernel ativo** — KASLR, STRICT_RWX, stack protector, mitigações CPU

---

## 9. Análise de Arquitetura do Builder (`build-dellkix`)

### Estrutura do Script (~2000 linhas)

| Seção | Linhas | Responsabilidade |
|---|---|---|
| Variáveis/Paths | 1-146 | Definição de URLs, versões, caminhos |
| Validações Iniciais | 147-267 | Ferramentas, kernel, .config, input built-ins |
| Build BusyBox | 270-465 | Download, patch ncurses, config, compile, validação static |
| Build ncurses | 468-535 | Static + shared, terminfo |
| Build libxcrypt | 537-587 | Clone git (sem pin), autogen, configure static, install |
| Build OpenDoas | 589-644 | Depende libxcrypt, configure static, validação static |
| Build libcap | 646-720 | Clone git (sem pin), make libcap.a, pkg-config fake |
| Build OpenRC | 722-844 | Clone git (sem pin), meson static, valida libcap local |
| Build htop | 846-909 | Clone git (commit fixado ✓), configure static c/ ncurses |
| Install Getty Runtime | 911-994 | Cria serviços getty tty1-3, banner, move `local` (bug) |
| Cleanup Rootfs | 1018-1026 | `rm -rf rootfs` + recriação |
| Estrutura Básica | 1034-1073 | Diretórios, fstab, permissions |
| OpenDoas Install | 1079-1121 | Binário setuid + doas.conf |
| OpenRC Install | 1128-1179 | Copia staging, fixa symlinks openrc-init/run |
| Sysctl Service | 1181-1237 | Serviço compatível BusyBox |
| htop Install | 1239-1263 | Binário + terminfo linux |
| Xorg/ELF Deps | 1273-1340 | `lddtree` para copiar deps transitivas |
| xinit/startx | 1435-1435 | Copia do host, patcha startx para Xorg, .xinitrc |
| JWM Install | 1443-1473 | Copia staging + deps ELF |
| XKB Runtime | 1481-1528 | Copia dados host + xkbcomp + deps |
| libinput Driver | 1530-1554 | Copia `.so` pré-buildado para staging |
| Xorg Runtime | 1556-1654 | Copia Xorg setuid + módulos + deps + xorg.conf + 40-libinput.conf |
| udev Runtime | 1556-1741 | Copia udevadm/udevd + deps + rules + serviço OpenRC |
| Fontconfig | 1743-1821 | Copia config/fonts do host |
| BusyBox Install | 1843-1900 | Copia binário + symlinks de todos applets |
| /etc Config | 1907-1951 | os-release, passwd, group, **shadow (credenciais)**, hostname |
| /init Fallback | 1959-2060 | PID 1 mínimo: mounts, banner, loop login |
| Módulos Kernel | 2062-2090 | `make modules_install` se `CONFIG_MODULES=y` |
| Initramfs | 2092-2120 | `cpio -H newc | gzip` |
| ISO/GRUB | 2122-2180 | Copia para dellkix-iso, grub-mkrescue (prompt interativo) |

### Padrões de Qualidade no Script

✅ **Bons:**
- `set -euo pipefail`
- Validação antecipada de ferramentas obrigatórias
- Verificação de linkage estático (`readelf -l | grep INTERP`)
- Uso de `lddtree` para dependências ELF transitivas
- Normalização de ownership/permissões com `sudo install -D -o root -g root -m ...`
- Validação de `doas` setuid + config 400
- `make oldconfig` no BusyBox para normalizar dependências

⚠️ **Problemáticos:**
- `sudo` espalhado (dificulta auditoria; falha se `NOPASSWD` não configurado)
- Ordem de operações errada (ex: `local` movido antes de recriar rootfs)
- Clones git sem `fetch` + `checkout` de commit fixado
- Staging gráfico pré-existente não versionado
- Cópias do host sem registro de versão/manifest
- Prompt interativo no final (`read -p "Gerar ISO? [s/N]"`)

---

## 10. Comparação: `.config` (x86_64) vs `config.dellkix-i386`

| Aspecto | `.config` (atual) | `config.dellkix-i386` (legado) |
|---|---|---|
| Arquitetura | x86_64 (`CONFIG_64BIT=y`, `CONFIG_X86_64=y`) | i386 (`CONFIG_X86_32=y`) |
| Preempção | `PREEMPT_DYNAMIC=y` | `PREEMPT_VOLUNTARY=y` |
| HZ | 1000 | 1000 |
| KASLR | `RANDOMIZE_BASE/MEMORY/KSTACK=y` | `RANDOMIZE_BASE=y`, `RANDOMIZE_MEMORY=y`, `RANDOMIZE_KSTACK_OFFSET=y` |
| Module signing | Desligado | Desligado |
| LSM list | `landlock,lockdown,...,bpf` | `landlock,lockdown,...,bpf` |
| DRM/GPU | Intel, AMD, Nouveau, Virtio, Bochs | Similar |
| Wi-Fi | Habilitado | Habilitado |
| Tamanho `.config` | ~12k linhas | ~12k linhas |

**Conclusão:** São configs para arquiteturas diferentes. O legado **não serve** para o build atual e deveria ser renomeado/removido para evitar confusão.

---

## 11. Plano de Ação Priorizado (Minha Recomendação)

### 🔴 PRIORIDADE 0 — Antes de Qualquer Distribuição Externa

| # | Ação | Esforço | Risco se Não Feito |
|---|---|---|---|
| 1 | Remover senha fixa de `root`; bloquear login (`/sbin/nologin` ou `!` no shadow) | Baixo | Root access trivial |
| 2 | Remover `permit operator as root` do `doas.conf` padrão; tornar opcional via flag de build `DEMO=1` | Baixo | Escalação de privilégio trivial |
| 3 | Gerar senha aleatória no primeiro boot OU exigir senha no build (`openssl passwd -6`) | Médio | Credenciais conhecidas publicamente |
| 4 | Adicionar aviso proeminente: "DEMO ONLY — NOT SECURE" no banner, `os-release`, README | Baixo | Uso indevido em produção |
| 5 | Atualizar kernel 6.18.55 → 6.18.66 (longterm atual) | Baixo | 11 CVEs conhecidos não aplicados |
| 6 | Atualizar BusyBox 1.36.1 → 1.38.0 | Médio | Bugs/CVEs em applets |

### 🟠 PRIORIDADE 1 — Confiabilidade do Build

| # | Ação | Esforço |
|---|---|---|
| 1 | Fixar commit + SHA-256 de OpenRC, OpenDoas, libxcrypt, libcap no script (substituir `clone --depth 1` por `fetch` + `checkout`) | Médio |
| 2 | Incorporar build de Xorg, libinput, JWM no builder (consumir tarballs de `sources/`) | Alto |
| 3 | Corrigir ordem: mover ajuste de `local` para **depois** da cópia do OpenRC staging | Baixo |
| 4 | Corrigir `keymaps`/`save-keymaps`: habilitar `loadkeys`/`dumpkeys` no BusyBox OU desabilitar serviços | Baixo |
| 5 | Corrigir checagem IPv6 `tentative` no serviço `network` do OpenRC (adaptar para BusyBox `ip` ou usar `iproute2`) | Médio |
| 6 | Builder validar `kernelrelease`, hash do `bzImage`, manifesto de build | Médio |
| 7 | Remover exigência artificial de "pelo menos um módulo" quando `CONFIG_MODULES=y` | Baixo |

### 🟡 PRIORIDADE 2 — Produto e Operação

| # | Ação | Esforço |
|---|---|---|
| 1 | CI com smoke test QEMU: boot OpenRC + fallback, login automatizado, startx, validação Xorg.log, hash ISO | Alto |
| 2 | Gerar `SHA256SUMS`, SBOM (CycloneDX/SPDx), manifesto de commits por release | Médio |
| 3 | Decidir escopo Wi-Fi: empacotar firmware + `regulatory.db` + `wpa_supplicant` OU desabilitar no kernel | Médio |
| 4 | Criar README próprio do Dellkix, CHANGELOG, política de atualização, LICENSE | Baixo |
| 5 | Restaurar repo Git da camada Dellkix (separar de fonte do kernel); `.gitignore` para artefatos | Baixo |
| 6 | Criar perfis de config: `minimal` (built-in only, sem módulos) e `desktop` (atual) | Médio |

---

## 12. Observações Técnicas Adicionais

### 12.1 Initramfs e `/init` Fallback

O `/init` no rootfs faz `dmesg -n 1` (silencia kernel log). Útil para UX limpa, **prejudicial para debug**. Recomendo:
- Manter nível baixo no boot normal
- Adicionar entrada GRUB de diagnóstico com `loglevel=7 ignore_loglevel`

### 12.2 Xorg setuid

Xorg roda setuid root para acessar DRM/KMS sem `logind`. Em distros modernas usa-se `seatd` + `logind` + Xorg rootless. Para live minimal, setuid é pragmático mas **superfície de ataque**. Alternativas futuras: `seatd` (leve) ou `elogind`.

### 12.3 systemd-udevd sem systemd

Cópia do binário + deps ELF funciona, mas é **frágil**:
- Mudança de soname no host quebra o rootfs
- `udevd` espera `systemd` infra (journal, tmpfiles) — roda em modo degradado
- Alternativa: `eudev` ou `busybox mdev` (mais leve, estático)

### 12.4 Tamanho do Kernel vs Módulos no Initramfs

- `bzImage`: ~24.8 MiB
- Módulos no initramfs: **apenas 10 `.ko` únicos** (netfilter, ipv6, etc.)
- Builder exige `CONFIG_MODULES=y` + pelo menos 1 módulo — restrição artificial
- Perfil `minimal` poderia ser `CONFIG_MODULES=n` → kernel menor, sem `modules_install`, initramfs mais enxuto

### 12.5 BusyBox Config — Aplets Notáveis

Habilitados (relevantes para superfície):
- `CONFIG_FTPD=y`, `CONFIG_TELNETD=y`, `CONFIG_HTTPD=y`, `CONFIG_INETD=y`
- `CONFIG_SU=y`, `CONFIG_SULOGIN=y`
- `CONFIG_UDHCPC=y`, `CONFIG_UDHCPC6=y`
- `CONFIG_IP=y`, `CONFIG_IPROUTE=y` (applet `ip` limitado vs `iproute2` full)

Desabilitados (causam falhas observadas):
- `CONFIG_LOADKMAP=n`, `CONFIG_DUMPKMAP=n` → falha keymaps

---

## 13. Conclusão

O Dellkix é um **protótipo funcional de live ISO** com integração coerente de kernel + BusyBox + OpenRC + stack gráfica mínima. O boot no QEMU atinge login gráfico (JWM) com input funcional (libinput).

**O maior risco não está no kernel** (upstream puro, hardening ativo), mas na **governança da camada de integração**:

1. **Credenciais fixas** — inaceitável fora de lab isolado
2. **Build não reproduzível** — deps não pinadas, staging gráfico opaco, cópias do host
3. **Ausência de testes automatizados** — regressões silenciosas
4. **Versões defasadas** — kernel -11 patches, BusyBox -1.5 anos
5. **Documentação e versionamento do projeto ausentes** — README do Linux, `.git` vazio

Com as correções de **Prioridade 0 e 1**, o projeto tem base sólida para evoluir de "demo que funciona na minha máquina" para **live ISO reproduzível, documentada e com perfil de ameaça declarado**.

---

## 14. Limitações Desta Análise

- Não executei rebuild completo do `build-dellkix` (destrutivo, usa `sudo`, rede, staging gráfico pré-existente)
- Não testei em hardware físico (apenas QEMU documentado em `WORKFLOW.md`)
- Sessão gráfica completa não revalidada automaticamente nesta rodada
- Comparação com upstream confirma kernel puro, mas **não substitui auditoria de dependências externas** (Xorg, libinput, JWM, systemd-udevd, Fontconfig, fontes)
- Análise baseada em leitura de código/configuração; não inclui fuzzing, análise estática profunda, ou pentest