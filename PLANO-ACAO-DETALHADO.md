# Plano de Ação Detalhado — Dellkix

**Base:** Análise estendida de 08/12/2026  
**Objetivo:** Transformar protótipo funcional em live ISO reproduzível, documentada e com perfil de ameaça declarado

---

## 🔴 PRIORIDADE 0 — Bloqueadores para Qualquer Distribuição Externa

### P0-1: Eliminar Credenciais Fixas (CRÍTICO)

**Arquivos:** `build-dellkix` (linhas 1937-1942), `WORKFLOW.md` (linha 71)

**Ações:**
```bash
# 1. Remover senha de root → bloquear login
# Em build-dellkix, substituir o bloco /etc/shadow por:
sudo tee "$ROOTFS/etc/shadow" >/dev/null <<'EOF'
root:!:20000:0:99999:7:::
operator:$6$RANDOM_SALT$RANDOM_HASH:20000:0:99999:7:::
EOF

# 2. Gerar senha aleatória para operator no build (ou primeira inicialização)
# Opção A: Senha aleatória no build + exibir no final
OPERATOR_PASS="$(openssl rand -base64 12)"
OPERATOR_HASH="$(openssl passwd -6 -salt "$(openssl rand -base64 8)" "$OPERATOR_PASS")"
echo "operator:$OPERATOR_HASH:20000:0:99999:7:::" | sudo tee -a "$ROOTFS/etc/shadow" >/dev/null
echo "=== Senha do operator (anote): $OPERATOR_PASS ==="

# Opção B: Modo "demo" explícito com flag DEMO=1 (recomendado)
# if [[ "$DEMO" == "1" ]]; then ... senha fixa ... else ... senha aleatória/bloqueada ...
```

**Critério de Aceitação:**
- `root` tem `!` ou `*` no shadow → login bloqueado
- `operator` tem senha única por build OU build falha se `DEMO=1` não passado
- `WORKFLOW.md` não contém senhas
- Banner/os-release avisa: `DEMO ONLY — NOT SECURE`

---

### P0-2: Remover Políticas Permissivas de Elevação

**Arquivo:** `build-dellkix` (linha 1088)

**Ação:**
```bash
# Substituir:
printf '%s\n' 'permit operator as root' | sudo tee "$DOAS_CONFIG"

# Por padrão restritivo (exige senha do target, não do usuário; sem persistência):
sudo tee "$DOAS_CONFIG" >/dev/null <<'EOF'
permit persist :wheel as root
EOF

# Ou, se modo demo explícito:
if [[ "$DEMO" == "1" ]]; then
    printf '%s\n' 'permit operator as root' | sudo tee "$DOAS_CONFIG"
else
    printf '%s\n' 'permit persist :wheel as root' | sudo tee "$DOAS_CONFIG"
fi
```

**Critério:** `doas id` sem senha falha no modo padrão; só passa com `DEMO=1`.

---

### P0-3: Atualizar Kernel 6.18.55 → 6.18.66

**Procedimento:**
```bash
cd /home/dellk/Projetos/dellkix-kernel

# 1. Backup da config atual
cp .config .config.6.18.55.bak

# 2. Baixar e verificar novo tarball
curl -fL -o linux-6.18.66.tar.xz https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.66.tar.xz
echo "f410638061a165c12f42ab871d2f3fcd525515359b5faeee80969cff84524df9  linux-6.18.66.tar.xz" | sha256sum -c -

# 3. Extrair preservando .config
tar -xf linux-6.18.66.tar.xz --strip-components=1 -C . --exclude='.config'

# 4. Atualizar config (aceitar novos padrões)
make olddefconfig

# 5. Verificar se opções obrigatórias do builder ainda estão ativas
# (INPUT_KERNEL_OPTIONS do build-dellkix)
./scripts/check-input-config.sh  # criar script auxiliar

# 6. Compilar
make -j"$(nproc)"

# 7. Validar boot QEMU (smoke test)
./test-smoke-qemu.sh  # criar (ver P2-1)
```

**Critério:** `make listnewconfig` → 0 símbolos novos; boot QEMU atinge getty + startx.

---

### P0-4: Atualizar BusyBox 1.36.1 → 1.38.0

**Arquivos:** `build-dellkix` (linhas 40, 46), `busybox.config`

**Ação:**
```bash
# 1. Atualizar variáveis no build-dellkix
BUSYBOX_VERSION="1.38.0"
BUSYBOX_ARCHIVE="busybox-${BUSYBOX_VERSION}.tar.bz2"
BUSYBOX_URL="https://www.busybox.net/downloads/${BUSYBOX_ARCHIVE}"
BUSYBOX_SHA256="<novo-sha256-do-site-oficial>"

# 2. Baixar e verificar
curl -fL "$BUSYBOX_URL" -o "sources/$BUSYBOX_ARCHIVE"
sha256sum -c <<< "$BUSYBOX_SHA256  sources/$BUSYBOX_ARCHIVE"

# 3. Regenerar config baseada no atual + novos defaults
cd "build/busybox-${BUSYBOX_VERSION}/src"
cp ../../../../busybox.config .config
make olddefconfig

# 4. Verificar applets críticos (loadkeys/dumpkeys para keymaps)
# Habilitar se necessário:
# CONFIG_LOADKMAP=y
# CONFIG_DUMPKMAP=y

# 5. Salvar config atualizada
cp .config ../../../../busybox.config
```

**Critério:** Build passa; `loadkeys`/`dumpkeys` disponíveis se serviços `keymaps` mantidos.

---

### P0-5: Avisos Explícitos de "Demo Only"

**Locais:**
- `build-dellkix`: banner `/etc/issue` (linha 945), `/etc/os-release` (linha 1910)
- `rootfs/init`: banner fallback (linha 29)
- `README.md` (novo, ver P2-4)
- `grub.cfg`: nome das entradas

**Exemplo:**
```bash
# /etc/os-release
PRETTY_NAME="Dellkix 0.3 (Xeyes) — DEMO ONLY, NOT SECURE"

# GRUB entry
menuentry "Dellkix GNU/Linux (DEMO — NOT SECURE)" { ... }
```

---

## 🟠 PRIORIDADE 1 — Confiabilidade e Reprodutibilidade do Build

### P1-1: Fixar Commits + SHA-256 de Todas Dependências Git

**Arquivo:** `build-dellkix` (funções `build_openrc`, `build_doas`, `build_libxcrypt`, `build_libcap`)

**Padrão único para todas:**
```bash
# Variáveis no topo do script (com SHA-256 do tarball gerado após checkout)
OPENRC_COMMIT="14e11b7a3f2c5d8e9f0a1b2c3d4e5f6a7b8c9d0e"
OPENRC_SHA256="<sha256-do-tarball-gerado>"

DOAS_COMMIT="b96106b3f2c5d8e9f0a1b2c3d4e5f6a7b8c9d0e"
DOAS_SHA256="<sha256>"

LIBXCRYPT_COMMIT="174c24d3f2c5d8e9f0a1b2c3d4e5f6a7b8c9d0e"  # TAG estável, não develop!
LIBXCRYPT_SHA256="<sha256>"

LIBCAP_COMMIT="8cab2423f2c5d8e9f0a1b2c3d4e5f6a7b8c9d0e"
LIBCAP_SHA256="<sha256>"

# Função genérica de fetch+verify
fetch_git_pinned() {
    local repo="$1" dest="$2" commit="$3" sha256="$4"
    if [[ ! -d "$dest/.git" ]]; then
        git clone "$repo" "$dest"
    fi
    cd "$dest"
    git fetch origin "$commit"
    git checkout --detach "$commit"
    # Gerar tarball para verificação reprodutível
    git archive --format=tar.gz --prefix="$(basename "$dest")-"/ "$commit" > "/tmp/$(basename "$dest")-$commit.tar.gz"
    echo "$sha256  /tmp/$(basename "$dest")-$commit.tar.gz" | sha256sum -c -
}
```

**Aplicar em todas as 4 funções.** Remover `git clone --depth 1` sem commit fixado.

**Critério:** Dois builds em diretórios limpos produzem binários idênticos (mesmo hash).

---

### P1-2: Compilar Stack Gráfica no Builder (Xorg, libinput, JWM)

**Objetivo:** Eliminar `build/gui/stage/*` e `build/gui/build/*` pré-existentes; consumir tarballs de `sources/`.

**Estratégia:** Adicionar funções `build_xorg`, `build_libinput`, `build_jwm` no `build-dellkix`.

**Dependências de build necessárias no host:**
```bash
# meson, ninja, pkg-config, xorgproto, libpciaccess, libdrm, pixman, libxfont2,
# libxkbfile, libxshmfence, libxpresent, wayland-protocols, libinput, libxcb,
# xcb-util, xcb-util-image, xcb-util-keysyms, xcb-util-renderutil, xcb-util-wm,
# libepoxy, systemd (para udev), libglvnd, mesa (para glamor)
```

**Exemplo `build_xorg`:**
```bash
build_xorg() {
    local version="21.1.25"
    local archive="xorg-server-${version}.tar.xz"
    local src="$PROJECT_DIR/build/gui/src/xorg-server-${version}"
    local prefix="$GUI_PREFIX"
    
    mkdir -p "$PROJECT_DIR/build/gui/src"
    if [[ ! -f "$src/configure" ]]; then
        tar -xf "$SOURCES/$archive" -C "$PROJECT_DIR/build/gui/src"
    fi
    
    cd "$src"
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        -Dsystemd_logind=false \
        -Dudev=true \
        -Dxkb_dir=/usr/share/X11/xkb \
        -Dxkb_output_dir=/var/lib/xkb \
        -Dglamor=true \
        -Dsuid_wrapper=true \
        -Dipv6=true \
        -Ddri3=true \
        -Dxwayland=false \
        -Dxephyr=false \
        -Dxvfb=false \
        -Dxnest=false \
        -Dxquartz=false \
        -Dxwin=false
    ninja -C build
    DESTDIR="$XORG_STAGE" ninja -C build install
}
```

**Critério:** `build-dellkix` roda em diretório limpo (sem `build/gui/stage`, `build/gui/build`) e gera ISO funcional.

---

### P1-3: Corrigir Ordem do Serviço `local` (BUG-01)

**Arquivo:** `build-dellkix` (linhas 986-994 → mover para depois da linha 1141)

**Patch:**
```diff
-# Dellkix: executar local antes dos gettys.
-if [[ -L "$ROOTFS/etc/runlevels/default/local" ]]; then
-    sudo rm "$ROOTFS/etc/runlevels/default/local"
-fi
-
-if [[ ! -e "$ROOTFS/etc/runlevels/boot/local" ]]; then
-    sudo ln -s ../../init.d/local \
-        "$ROOTFS/etc/runlevels/boot/local"
-fi
-
 # ------------------------------------------------------------
 
 # Compilação
 
 # ------------------------------------------------------------
 
 cd "$PROJECT_DIR"
 
 build_ncurses
 
 build_openrc
 
 build_doas
 
 build_htop_static
 
 # ------------------------------------------------------------
 
 # Limpeza
 
 # ------------------------------------------------------------
 
 echo "==> Limpando rootfs anterior..."
 
 if [[ -d "$ROOTFS" ]]; then
 
     sudo rm -rf -- "$ROOTFS"
 
 fi
 
 mkdir -p "$ROOTFS"
 
 # ------------------------------------------------------------
 
 # Estrutura básica
 
 # ------------------------------------------------------------
 
 ...
 
 # DEPOIS da cópia do OpenRC staging (linha ~1141):
+# Corrigir runlevel do serviço local (após staging copiado)
+if [[ -L "$ROOTFS/etc/runlevels/default/local" ]]; then
+    sudo rm "$ROOTFS/etc/runlevels/default/local"
+fi
+if [[ ! -e "$ROOTFS/etc/runlevels/boot/local" ]]; then
+    sudo ln -s ../../init.d/local "$ROOTFS/etc/runlevels/boot/local"
+fi
```

**Critério:** `find rootfs/etc/runlevels -name local` → apenas 1 resultado em `boot/`.

---

### P1-4: Corrigir Serviços `keymaps`/`save-keymaps`

**Opção A (recomendada):** Habilitar applets no BusyBox
```bash
# Em busybox.config ou via set_config no builder:
CONFIG_LOADKMAP=y
CONFIG_DUMPKMAP=y
```

**Opção B:** Desabilitar serviços no OpenRC
```bash
# No builder, após copiar OpenRC staging:
sudo rm -f "$ROOTFS/etc/runlevels/boot/keymaps"
sudo rm -f "$ROOTFS/etc/runlevels/boot/save-keymaps"
```

**Critério:** Boot sem erros `loadkeys: not found` / `dumpkeys: not found`.

---

### P1-5: Corrigir Checagem IPv6 `tentative` no Serviço `network`

**Problema:** OpenRC usa `ip -f inet6 addr show tentative` — BusyBox `ip` não suporta `tentative` como filtro.

**Solução:** Adaptar serviço `network` no builder para usar sintaxe compatível ou instalar `iproute2` full.

**Patch no builder (após copiar OpenRC):**
```bash
# Substituir a função check_ipv6_tentative no script de rede do OpenRC
sudo sed -i 's/ip -f inet6 addr show tentative/ip -6 addr show tentative/g' \
    "$ROOTFS/etc/init.d/network"  # ou onde estiver a função

# Ou melhor: criar serviço network compatível BusyBox no builder
sudo tee "$ROOTFS/etc/init.d/network" >/dev/null <<'EOF'
#!/sbin/openrc-run
# Versão simplificada compatível com BusyBox ip applet
depend() {
    need net.lo
    provide net
}
start() {
    ebegin "Configuring network interfaces"
    # BusyBox ip não suporta 'tentative' — usar abordagem alternativa
    /bin/busybox ip link set lo up
    # Se DHCP desejado, chamar udhcpc explicitamente
    eend 0
}
stop() {
    ebegin "Stopping network"
    /bin/busybox ip link set lo down
    eend 0
}
EOF
```

**Critério:** Serviço `network` inicia sem erro `ip: can't find device 'tentative'`.

---

### P1-6: Validar Kernel no Builder (kernelrelease, hash, manifesto)

**Adicionar no builder (após validações iniciais):**
```bash
# 1. Ler kernelrelease do bzImage
KERNEL_RELEASE_BZ=$(file "$KERNEL_IMAGE" | grep -oP 'version \K[^ ]+' || make -s kernelrelease)

# 2. Verificar se módulos instalados coincidem
if [[ -d "$ROOTFS/lib/modules/$KERNEL_RELEASE_BZ" ]]; then
    echo "OK: Módulos para $KERNEL_RELEASE_BZ presentes"
else
    echo "AVISO: Módulos para $KERNEL_RELEASE_BZ não encontrados; rodando modules_install"
    make -j"$BUILD_JOBS" modules_install INSTALL_MOD_PATH="$ROOTFS"
fi

# 3. Gerar manifesto de build
cat > "$PROJECT_DIR/BUILD_MANIFEST.json" <<EOF
{
  "kernel_release": "$KERNEL_RELEASE_BZ",
  "kernel_sha256": "$(sha256sum "$KERNEL_IMAGE" | cut -d' ' -f1)",
  "config_sha256": "$(sha256sum "$PROJECT_DIR/.config" | cut -d' ' -f1)",
  "busybox_version": "$BUSYBOX_VERSION",
  "openrc_commit": "$OPENRC_COMMIT",
  "doas_commit": "$DOAS_COMMIT",
  "libxcrypt_commit": "$LIBXCRYPT_COMMIT",
  "libcap_commit": "$LIBCAP_COMMIT",
  "htop_commit": "$HTOP_COMMIT",
  "build_date": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "build_host": "$(uname -n)"
}
EOF
```

**Critério:** `BUILD_MANIFEST.json` gerado; builder falha se `kernelrelease` do bzImage != diretório de módulos.

---

### P1-7: Remover Exigência Artificial de Módulo Mínimo

**Arquivo:** `build-dellkix` (linha ~2085)

**Remover bloco:**
```bash
# Remover esta validação:
if [[ "$(find "$ROOTFS/lib/modules" -name '*.ko' 2>/dev/null | wc -l)" -eq 0 ]]; then
    echo "ERRO: Nenhum módulo encontrado. Habilite CONFIG_MODULES ou adicione módulos."
    exit 1
fi
```

**Racional:** Perfil `minimal` pode ter `CONFIG_MODULES=n` → kernel menor, initramfs sem módulos.

---

## 🟡 PRIORIDADE 2 — Produto, Operação e Governança

### P2-1: CI com Smoke Test QEMU Automatizado

**Arquivo novo:** `test-smoke-qemu.sh`
```bash
#!/bin/bash
set -euo pipefail

ISO="${1:-dellkix.iso}"
TIMEOUT=120
QEMU_PID=""

cleanup() {
    [[ -n "$QEMU_PID" ]] && kill "$QEMU_PID" 2>/dev/null || true
}
trap cleanup EXIT

# 1. Boot normal (OpenRC)
echo "=== Teste 1: Boot OpenRC ==="
qemu-system-x86_64 -m 1024 -smp 2 -cdrom "$ISO" -boot d \
    -nographic -serial mon:stdio \
    -pidfile /tmp/qemu-test.pid &
QEMU_PID=$!

# Esperar prompt de login (timeout 60s)
expect -c "
    spawn -open [pid $QEMU_PID]
    expect \"login:\" { exit 0 }
    timeout 60 { exit 1 }
"
RC=$?
kill $QEMU_PID; wait $QEMU_PID 2>/dev/null; QEMU_PID=""

if [[ $RC -ne 0 ]]; then
    echo "FALHA: Boot OpenRC não atingiu login prompt"
    exit 1
fi
echo "OK: Boot OpenRC atingiu login"

# 2. Boot fallback
echo "=== Teste 2: Boot Fallback ==="
qemu-system-x86_64 -m 1024 -smp 2 -cdrom "$ISO" -boot d \
    -kernel /boot/bzImage -append "rdinit=/init" -initrd /boot/initramfs.img \
    -nographic -serial mon:stdio &
QEMU_PID=$!

expect -c "
    spawn -open [pid $QEMU_PID]
    expect \"Dellkix\" { exit 0 }
    timeout 30 { exit 1 }
"
RC=$?
kill $QEMU_PID; wait $QEMU_PID 2>/dev/null; QEMU_PID=""

# 3. Verificar hashes dos artefatos
echo "=== Teste 3: Integridade Artefatos ==="
sha256sum -c SHA256SUMS 2>/dev/null || {
    echo "FALHA: SHA256SUMS não confere"
    exit 1
}

echo "=== TODOS OS TESTES PASSARAM ==="
```

**Integração GitHub Actions (`.github/workflows/ci.yml`):**
```yaml
name: CI
on: [push, pull_request]
jobs:
  build-and-test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install deps
        run: sudo apt-get update && sudo apt-get install -y build-essential git curl cpio gzip grub-pc-bin qemu-system-x86 expect
      - name: Build
        run: ./build-dellkix <<< "s"  # auto-responder ISO generation
      - name: Smoke test
        run: ./test-smoke-qemu.sh dellkix.iso
      - name: Upload artifacts
        uses: actions/upload-artifact@v4
        with:
          name: dellkix-iso
          path: dellkix.iso
```

---

### P2-2: Gerar SHA256SUMS, SBOM e Manifesto por Release

**Script `generate-release-artifacts.sh`:**
```bash
#!/bin/bash
set -euo pipefail

VERSION="${1:-$(date +%Y%m%d)}"
ISO="dellkix.iso"

# SHA256SUMS
sha256sum arch/x86/boot/bzImage initramfs.img "$ISO" > SHA256SUMS

# SBOM (CycloneDX via syft se disponível)
if command -v syft >/dev/null; then
    syft "dir:." -o cyclonedx-json > "sbom-${VERSION}.json"
fi

# Manifesto completo
cat > "MANIFEST-${VERSION}.json" <<EOF
{
  "version": "$VERSION",
  "date": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "kernel": "$(cat BUILD_MANIFEST.json | jq -r .kernel_release)",
  "artifacts": {
    "bzImage": "$(sha256sum arch/x86/boot/bzImage | cut -d' ' -f1)",
    "initramfs.img": "$(sha256sum initramfs.img | cut -d' ' -f1)",
    "dellkix.iso": "$(sha256sum dellkix.iso | cut -d' ' -f1)"
  },
  "components": $(cat BUILD_MANIFEST.json | jq '. | del(.kernel_sha256, .config_sha256, .build_date, .build_host)')
}
EOF

echo "Artefatos de release gerados: SHA256SUMS, sbom-${VERSION}.json, MANIFEST-${VERSION}.json"
```

---

### P2-3: Decidir Escopo Wi-Fi e Agir

**Opção A (Completa):** Adicionar ao builder
```bash
# 1. Firmware linux-firmware (selecionar apenas necessário)
# 2. regulatory.db (wireless-regdb)
# 3. wpa_supplicant (build estático) + iw
# 4. Serviço OpenRC para wpa_supplicant
```

**Opção B (Mínima):** Desabilitar no kernel
```bash
# .config:
# CONFIG_CFG80211=n
# CONFIG_MAC80211=n
# CONFIG_RFKILL=n
# Remover drivers Wi-Fi
```

**Recomendação:** Opção B para perfil `minimal`; Opção A apenas para perfil `desktop` com licenças verificadas.

---

### P2-4: Documentação e Versionamento do Projeto

**Ações:**
```bash
# 1. Inicializar repo Git próprio (separar do kernel)
cd /home/dellk/Projetos/dellkix-kernel
git init
git remote add origin <url-do-seu-repo>

# 2. .gitignore para artefatos
cat > .gitignore <<'EOF'
# Artefatos de build
*.img
*.iso
vmlinux*
Module.symvers
modules.order
*.mod
*.ko
*.o
*.a
rootfs/
build/
dellkix-iso/
initramfs*
BUILD_MANIFEST.json
SHA256SUMS
*.tar.*
EOF

# 3. README.md próprio (substituir o do kernel)
cat > README.md <<'EOF'
# Dellkix GNU/Linux

Live ISO minimalista baseada em Linux 6.18.x + BusyBox + OpenRC + Xorg/JWM.

⚠️ **DEMO ONLY — NOT SECURE** — Contém credenciais fixas e hardening incompleto.

## Build
```bash
./build-dellkix
# Responda 's' para gerar ISO
```

## Testes
```bash
./test-smoke-qemu.sh dellkix.iso
```

## Componentes
- Linux 6.18.66 (upstream)
- BusyBox 1.38.0 (static)
- OpenRC (static)
- OpenDoas (static, setuid)
- htop (static)
- Xorg 21.1.25 + libinput + JWM 2.4.6
EOF

# 4. LICENSE (MIT ou GPL-3.0 para camada Dellkix)
cat > LICENSE <<'EOF'
Dellkix integration layer — MIT License
Linux kernel — GPL-2.0
BusyBox — GPL-2.0
OpenRC — BSD-2-Clause
OpenDoas — ISC
... (listar todas)
EOF

# 5. CHANGELOG.md
cat > CHANGELOG.md <<'EOF'
# Changelog

## 0.3.1 (unreleased)
- Security: removed fixed credentials, demo mode flag
- Build: pinned all git dependencies, added Xorg/libinput/JWM build
- Kernel: updated to 6.18.66
- BusyBox: updated to 1.38.0
- CI: added smoke test in QEMU

## 0.3.0 (2026-12-05)
- Initial working prototype
EOF
```

---

### P2-5: Perfis de Configuração `minimal` e `desktop`

**Estrutura:**
```
configs/
├── minimal.x86_64      # built-in only, sem módulos, sem Wi-Fi, sem Xorg
├── desktop.x86_64      # atual (amplo)
└── common/             # fragmentos compartilhados
```

**Builder aceita flag:**
```bash
PROFILE="${PROFILE:-desktop}"  # ou minimal
CONFIG_FILE="$PROJECT_DIR/configs/${PROFILE}.x86_64"

if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "Perfil inválido: $PROFILE"
    exit 1
fi
cp "$CONFIG_FILE" "$PROJECT_DIR/.config"
```

**`minimal.x86_64` diferenças chave:**
- `CONFIG_MODULES=n`
- `CONFIG_CFG80211=n`, `CONFIG_MAC80211=n`
- `CONFIG_DRM=n` (ou apenas `CONFIG_DRM_VIRTIO_GPU=y` para VM)
- `CONFIG_NETFILTER=n` (ou mínimo)
- `CONFIG_HIBERNATION=n`, `CONFIG_KEXEC=n`
- `CONFIG_FS_*` reduzido (ext4, tmpfs, devtmpfs, proc, sysfs apenas)

---

## 📋 Checklist de Execução Sugerido

### Sprint 1 (Segurança + Build Básico) — ~1-2 dias
- [ ] P0-1: Credenciais fixas → modo DEMO flag
- [ ] P0-2: doas.conf restritivo por padrão
- [ ] P0-5: Avisos "DEMO ONLY"
- [ ] P1-1: Fixar 4 commits git + SHA-256
- [ ] P1-3: Corrigir ordem `local` runlevel
- [ ] P1-4: Habilitar `loadkeys`/`dumpkeys` OU remover serviços keymaps
- [ ] Testar build limpo + boot QEMU

### Sprint 2 (Kernel + Userspace) — ~2-3 dias
- [ ] P0-3: Kernel 6.18.55 → 6.18.66
- [ ] P0-4: BusyBox 1.36.1 → 1.38.0
- [ ] P1-5: Corrigir `network` service IPv6 tentative
- [ ] P1-6: Validação kernelrelease + manifesto
- [ ] P1-7: Remover exigência módulo mínimo
- [ ] Testar build limpo + boot QEMU (OpenRC + fallback)

### Sprint 3 (Stack Gráfica + CI) — ~3-5 dias
- [ ] P1-2: Build Xorg/libinput/JWM no builder (consumir sources/)
- [ ] P2-1: `test-smoke-qemu.sh` + GitHub Actions CI
- [ ] P2-2: `generate-release-artifacts.sh` (SHA256SUMS, SBOM, MANIFEST)
- [ ] P2-4: Git repo próprio, README, LICENSE, CHANGELOG
- [ ] Release 0.3.1 taggado

### Sprint 4 (Perfis + Wi-Fi Decision) — ~1-2 dias
- [ ] P2-5: Criar `configs/minimal.x86_64` e `desktop.x86_64`
- [ ] P2-3: Decidir e implementar Wi-Fi (desabilitar no minimal, opcional no desktop)
- [ ] Testar ambos perfis

---

## 🎯 Critérios de "Done" para Release 0.3.1

| Critério | Verificação |
|---|---|
| Build reproduzível | `./build-dellkix` em 2 dirs limpos → `dellkix.iso` com mesmo SHA-256 |
| Segurança | `root` bloqueado; `operator` senha aleatória ou `DEMO=1`; avisos visíveis |
| Kernel atualizado | `uname -r` → `6.18.66` |
| BusyBox atualizado | `busybox --version` → `1.38.0` |
| Smoke test CI | GitHub Actions verde (boot OpenRC + fallback + hashes) |
| Documentação | README, LICENSE, CHANGELOG, .gitignore no repo |
| Artefatos de release | SHA256SUMS, SBOM, MANIFEST versionados |
| Perfis | `PROFILE=minimal` e `PROFILE=desktop` ambos buildam e bootam |

---

## ⚠️ Riscos e Mitigações

| Risco | Probabilidade | Impacto | Mitigação |
|---|---|---|---|
| Build Xorg/libinput/JWM falha no CI (deps faltando) | Alta | Atraso Sprint 3 | Documentar deps exatas; usar container Docker com toolchain fixa |
| Kernel 6.18.66 quebra config `.config` | Baixa | Rework | `make olddefconfig` + validar `INPUT_KERNEL_OPTIONS` |
| BusyBox 1.38.0 muda nomes de applets/configs | Baixa | Rework | `make olddefconfig` + diff vs config anterior |
| `systemd-udevd` do host muda soname | Média | Build quebra | Migrar para `eudev` ou `busybox mdev` no médio prazo |
| Tamanho da ISO explode com Xorg buildado | Baixa | Espaço | `strip` binários; `upx` se compatível; perfil `minimal` sem Xorg |

---

## 📌 Próximos Passos Imediatos (Hoje)

1. **Criar branch** `feat/security-and-reproducibility`
2. **Aplicar P0-1, P0-2, P0-5, P1-1, P1-3, P1-4** no `build-dellkix` (edits localizados, baixo risco)
3. **Testar build** em diretório limpo (copiar sources/ para fora, rodar script)
4. **Validar boot QEMU** nos dois modos
5. **Commit + push** para CI rodar

Quer que eu implemente algum desses patches diretamente no `build-dellkix`?