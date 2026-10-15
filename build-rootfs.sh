#!/bin/bash
set -euo pipefail

# ============================================================
# Dellkix - RootFS Builder
# ============================================================

ROOTFS="$(pwd)/rootfs"
INITRAMFS="$(pwd)/initramfs.img"

# ------------------------------------------------------------
# Variáveis do Dellkix
# ------------------------------------------------------------

PROJECT_DIR=$(pwd)

BUSYBOX_VERSION="1.36.1"
BUSYBOX_ARCHIVE="busybox-${BUSYBOX_VERSION}.tar.bz2"
BUSYBOX_URL="https://www.busybox.net/downloads/${BUSYBOX_ARCHIVE}"
BUSYBOX_SHA256="b8cc24c9574d809e7279c3be349795c5d5ceb6fdf19ca709f80cde50e47de314"

LIBXCRYPT_REPO="https://github.com/besser82/libxcrypt.git"
LIBXCRYPT_SRC="$PROJECT_DIR/build/libxcrypt/src"
LIBXCRYPT_PREFIX="$PROJECT_DIR/build/deps/libxcrypt"
LIBCRYPT_A="$LIBXCRYPT_PREFIX/lib/libcrypt.a"

DOAS_REPO="https://github.com/Duncaen/OpenDoas.git"
DOAS_SRC="$PROJECT_DIR/build/opendoas/src"
DOAS_BIN="$DOAS_SRC/doas"
DOAS_CONFIG="$ROOTFS/etc/doas.conf"

SOURCES="$PROJECT_DIR/sources"
BUILD_DIR="$PROJECT_DIR/build/busybox-${BUSYBOX_VERSION}"
BUSYBOX_SRC="$BUILD_DIR/src"
BUSYBOX_CONFIG="$PROJECT_DIR/busybox.config"
BUSYBOX="$BUSYBOX_SRC/busybox"

BUSYBOX_ARCHIVE_PATH="$SOURCES/$BUSYBOX_ARCHIVE"

mkdir -p "$SOURCES" "$BUILD_DIR"

if [[ ! -f "$BUSYBOX_ARCHIVE_PATH" ]]; then
    echo "==> Baixando BusyBox $BUSYBOX_VERSION..."

    curl -fL --retry 3 "$BUSYBOX_URL" \
        -o "$BUSYBOX_ARCHIVE_PATH"
fi

echo "==> Verificando checksum do BusyBox..."

printf '%s  %s\n' "$BUSYBOX_SHA256" "$BUSYBOX_ARCHIVE_PATH" |
    sha256sum --check -

if [[ ! -f "$BUSYBOX_SRC/Makefile" ]]; then
    echo "==> Extraindo código-fonte..."

    rm -rf "$BUSYBOX_SRC"
    mkdir -p "$BUSYBOX_SRC"

    tar -xjf "$BUSYBOX_ARCHIVE_PATH" \
        --strip-components=1 \
        -C "$BUSYBOX_SRC"
fi

# ------------------------------------------------------------
# Patch: compatibilidade do menuconfig com GCC moderno
# ------------------------------------------------------------

echo "==> Aplicando patch do teste ncurses..."

NCURSES_CHECK="$BUSYBOX_SRC/scripts/kconfig/lxdialog/check-lxdialog.sh"

if grep -Fq 'main() {}' "$NCURSES_CHECK"; then
    sed -i 's/main() {}/int main(void) { return 0; }/' \
        "$NCURSES_CHECK"
elif ! grep -Fq 'int main(void) { return 0; }' "$NCURSES_CHECK"; then
    echo "ERRO: não foi possível identificar o teste ncurses esperado."
    exit 1
fi

echo "==> Configurando BusyBox..."

cd "$BUSYBOX_SRC"

if [[ -f "$BUSYBOX_CONFIG" ]]; then
    cp "$BUSYBOX_CONFIG" .config
else
    make defconfig
fi

set_config() {
    local symbol="$1"
    local value="$2"

    if grep -q "^# ${symbol} is not set$" .config; then
        sed -i "s|^# ${symbol} is not set$|${symbol}=${value}|" .config
    elif grep -q "^${symbol}=" .config; then
        sed -i "s|^${symbol}=.*|${symbol}=${value}|" .config
    else
        printf '%s=%s\n' "$symbol" "$value" >>.config
    fi
}

# Recursos obrigatórios do Dellkix.
set_config CONFIG_STATIC y
set_config CONFIG_LOGIN y
set_config CONFIG_FEATURE_SHADOWPASSWDS y
set_config CONFIG_USE_BB_PWD_GRP y
set_config CONFIG_USE_BB_SHADOW y
set_config CONFIG_USE_BB_CRYPT y
set_config CONFIG_USE_BB_CRYPT_SHA y
set_config CONFIG_ASH y

# Atualiza dependências e normaliza a configuração.
make oldconfig </dev/null

# Impede uma compilação aparentemente bem-sucedida sem SHA.
for symbol in \
    CONFIG_STATIC \
    CONFIG_LOGIN \
    CONFIG_FEATURE_SHADOWPASSWDS \
    CONFIG_USE_BB_CRYPT \
    CONFIG_USE_BB_CRYPT_SHA; do
    if ! grep -qx "${symbol}=y" .config; then
        echo "ERRO: ${symbol} não está habilitado."
        echo "Revise as opções do BusyBox $BUSYBOX_VERSION."
        exit 1
    fi
done

# Salva a configuração para as próximas compilações.
cp .config "$BUSYBOX_CONFIG"

echo "==> Compilando BusyBox..."

make -j"${JOBS:-$(nproc)}"

echo "==> Validando o binário..."

if [[ ! -x "$BUSYBOX" ]]; then
    echo "ERRO: binário inexistente ou não executável: $BUSYBOX" >&2
    exit 1
fi

if ! "$BUSYBOX" --list >"$BUILD_DIR/applets.txt"; then
    echo "ERRO: BusyBox não conseguiu listar os applets." >&2
    exit 1
fi

for applet in login ash setsid cttyhack; do
    if ! grep -qx "$applet" "$BUILD_DIR/applets.txt"; then
        echo "ERRO: applet obrigatório ausente: $applet" >&2
        exit 1
    fi
done

if readelf -l "$BUSYBOX" 2>/dev/null | grep -q 'INTERP'; then
    echo "ERRO: BusyBox dinâmico, possui interpretador ELF." >&2
    exit 1
else
    echo "==> BusyBox estático confirmado."
fi

cd "$PROJECT_DIR"

echo "==> BusyBox próprio pronto: $BUSYBOX"
echo "==> Configuração salva em: $BUSYBOX_CONFIG"
echo

build_libxcrypt() {
    echo "==> Preparando libxcrypt..."

    mkdir -p "$(dirname "$LIBXCRYPT_SRC")"
    mkdir -p "$LIBXCRYPT_PREFIX"

    if [[ ! -d "$LIBXCRYPT_SRC/.git" ]]; then
        git clone --depth 1 "$LIBXCRYPT_REPO" "$LIBXCRYPT_SRC"
    fi

    cd "$LIBXCRYPT_SRC"

    echo "==> Gerando scripts de configuração..."
    ./autogen.sh

    echo "==> Configurando libxcrypt estática..."

    ./configure \
        --prefix="$LIBXCRYPT_PREFIX" \
        --libdir="$LIBXCRYPT_PREFIX/lib" \
        --disable-shared \
        --enable-static \
        --disable-valgrind

    echo "==> Compilando libxcrypt..."
    make -j"${JOBS:-$(nproc)}"

    echo "==> Instalando libxcrypt na árvore de build..."
    make install

    if [[ ! -f "$LIBCRYPT_A" ]]; then
        echo "ERRO: libcrypt.a não foi gerada." >&2
        find "$LIBXCRYPT_SRC" "$LIBXCRYPT_PREFIX" \
            -name 'libcrypt.a' -print
        exit 1
    fi

    echo "==> Biblioteca estática disponível: $LIBCRYPT_A"
}

build_doas() {
    echo "==> Preparando OpenDoas..."

    mkdir -p "$(dirname "$DOAS_SRC")"

    if [[ ! -d "$DOAS_SRC/.git" ]]; then
        git clone --depth 1 "$DOAS_REPO" "$DOAS_SRC"
    else
        echo "==> Fonte do OpenDoas já existe."
    fi

    build_libxcrypt

    cd "$DOAS_SRC"

    echo "==> Configurando OpenDoas..."

    CPPFLAGS="-I$LIBXCRYPT_PREFIX/include" \
        LDFLAGS="-L$LIBXCRYPT_PREFIX/lib" \
        LIBS="-lcrypt" \
        ./configure \
        --prefix=/usr \
        --sysconfdir=/etc \
        --without-pam \
        --with-shadow \
        --enable-static

    echo "==> Compilando OpenDoas..."

    make -j"${JOBS:-$(nproc)}" \
        LDFLAGS="-L$LIBXCRYPT_PREFIX/lib"

    if [[ ! -x "$DOAS_BIN" ]]; then
        echo "ERRO: binário doas ausente ou não executável." >&2
        exit 1
    fi

    if readelf -l "$DOAS_BIN" 2>/dev/null | grep -q 'INTERP'; then
        echo "ERRO: doas não está estaticamente ligado." >&2
        exit 1
    fi

    echo "==> OpenDoas compilado e validado."
}

echo "==> Dellkix RootFS Builder"
echo

# ------------------------------------------------------------
# Verificações
# ------------------------------------------------------------

if [[ $EUID -eq 0 ]]; then
    echo "Não rode este script como root."
    echo "Ele só precisa de sudo quando necessário."
    exit 1
fi

echo "==> BusyBox: $BUSYBOX"

# ------------------------------------------------------------
# Compilação do OpenDoas
# ------------------------------------------------------------

build_doas
cd "$PROJECT_DIR"

# ------------------------------------------------------------
# Limpeza
# ------------------------------------------------------------

echo "==> Limpando rootfs anterior..."

rm -rf "$ROOTFS"
mkdir -p "$ROOTFS"

# ------------------------------------------------------------
# Estrutura básica
# ------------------------------------------------------------

echo "==> Criando estrutura..."

mkdir -p \
    "$ROOTFS"/bin \
    "$ROOTFS"/sbin \
    "$ROOTFS"/usr/bin \
    "$ROOTFS"/usr/sbin \
    "$ROOTFS"/dev \
    "$ROOTFS"/proc \
    "$ROOTFS"/sys \
    "$ROOTFS"/run \
    "$ROOTFS"/tmp \
    "$ROOTFS"/etc \
    "$ROOTFS"/root \
    "$ROOTFS"/mnt \
    "$ROOTFS"/var \
    "$ROOTFS"/lib \
    "$ROOTFS"/lib64 \
    "$ROOTFS"/home/operator

chmod 1777 "$ROOTFS/tmp"
chown 1000:1000 "$ROOTFS"/home/operator
chmod 700 "$ROOTFS"/home/operator

# ------------------------------------------------------------
# OpenDoas
# ------------------------------------------------------------

echo "==> Instalando OpenDoas no rootfs..."

sudo install -D -o root -g root -m 4755 \
    "$DOAS_BIN" \
    "$ROOTFS/usr/bin/doas"

echo "==> Configurando permissões de escalonamento..."

printf '%s\n' 'permit operator as root' |
    sudo tee "$DOAS_CONFIG" >/dev/null

sudo chown root:root "$DOAS_CONFIG"
sudo chmod 0400 "$DOAS_CONFIG"

echo "==> Validando integração do OpenDoas..."

if [[ "$(stat -c '%u:%g' "$ROOTFS/usr/bin/doas")" != "0:0" ]]; then
    echo "ERRO: doas não pertence a root:root." >&2
    exit 1
fi

if [[ "$(stat -c '%a' "$ROOTFS/usr/bin/doas")" != "4755" ]]; then
    echo "ERRO: doas não está com permissões setuid 4755." >&2
    exit 1
fi

if [[ ! -f "$DOAS_CONFIG" || "$(stat -c '%a' "$DOAS_CONFIG")" != "400" ]]; then
    echo "ERRO: /etc/doas.conf ausente ou com permissões incorretas." >&2
    exit 1
fi

echo "==> OpenDoas integrado ao rootfs."

# ------------------------------------------------------------
# BusyBox
# ------------------------------------------------------------

echo "==> Instalando BusyBox..."

cp -L "$BUSYBOX" "$ROOTFS/bin/busybox"
chmod +x "$ROOTFS/bin/busybox"

# ------------------------------------------------------------
# Applets
# ------------------------------------------------------------

echo "==> Instalando todos os applets disponíveis..."

BUSYBOX_BIN="$ROOTFS/bin/busybox"

if [[ ! -x "$BUSYBOX_BIN" ]]; then
    echo "ERRO: BusyBox não encontrado em $BUSYBOX_BIN"
    exit 1
fi

# Cria um link para cada applet compilado no BusyBox.
while IFS= read -r applet; do
    [[ -n "$applet" ]] || continue

    # Não substituir o próprio binário.
    [[ "$applet" == "busybox" ]] && continue

    ln -sf busybox "$ROOTFS/bin/$applet"
done < <("$BUSYBOX_BIN" --list)

# O shell é essencial para inicializar o sistema.
# CONFIG_SH_IS_ASH faz /bin/sh usar o applet ash; "sh" pode não
# aparecer como entrada independente em `busybox --list`.
if ! grep -qx 'ash' "$BUILD_DIR/applets.txt"; then
    echo "ERRO: este BusyBox não possui o applet ash." >&2
    exit 1
fi

ln -sf busybox "$ROOTFS/bin/sh"

echo "==> Applets instalados: $(find "$ROOTFS/bin" -type l | wc -l)"

# ------------------------------------------------------------
# /etc
# ------------------------------------------------------------

echo "==> Criando configuração básica..."

cat >"$ROOTFS/etc/os-release" <<'EOF'
NAME="Dellkix GNU/Linux"
VERSION="0.1 prototype"
ID=dellkix
VERSION_ID=0.1
PRETTY_NAME="Dellkix 0.1 (prototype)"
EOF

cat >"$ROOTFS/etc/hostname" <<'EOF'
dellkix
EOF

cat >"$ROOTFS/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/sh
operator:x:1000:1000:System Operator:/home/operator:/bin/sh
EOF

cat >"$ROOTFS/etc/group" <<'EOF'
root:x:0:
operator:x:1000:
wheel:x:10:operator
EOF

cat >"$ROOTFS/etc/shadow" <<'EOF'
root:$6$RjAxOoN/Xe7t43/n$60DG.uAUVjslT0LaMGNtu03fVhiSJz5wfeztUJudcFtAYvFeIfPEfBQwAHCKGtKa0WxASw/mWYZw4oEJTQW5W0:20000:0:99999:7:::
operator:$6$1qE0Vuew8edKPwpR$pOqQOOMVi6peku/EhV89/NPTgovjMaYkI5DFU.1iRjlWIP1mJfhb0kQAu1qCj29zTxx92gEF08lFMRo7UzOiq1:20000:0:99999:7:::
EOF

sudo chown 0:0 "$ROOTFS"/etc/shadow
sudo chmod 600 "$ROOTFS"/etc/shadow

# ------------------------------------------------------------
# /init
# ------------------------------------------------------------

echo "==> Criando /init..."

cat >"$ROOTFS/init" <<'EOF'
#!/bin/sh

# ============================================================
# Dellkix - PID 1
# ============================================================

echo Dellkix > /proc/sys/kernel/hostname
export PATH=/bin:/sbin:/usr/bin:/usr/sbin

mount -t devtmpfs devtmpfs /dev 2>/dev/null
mount -t proc proc /proc 2>/dev/null
mount -t sysfs sysfs /sys 2>/dev/null
mount -t tmpfs tmpfs /run 2>/dev/null

dmesg -n 1

clear 2>/dev/null

echo
echo "======================================"
echo "            Dellkix 0.1"
echo "======================================"
echo
echo "Kernel : $(uname -r)"
echo "Machine: $(uname -m)"
echo

# ------------------------------------------------------------
# Power saving
# ------------------------------------------------------------

for cpu in /sys/devices/system/cpu/cpu[0-9]*; do
    governor="$cpu/cpufreq/scaling_governor"

    if [ -w "$governor" ]; then
        echo powersave > "$governor" 2>/dev/null || true
    fi
done

# ------------------------------------------------------------
# Login
# ------------------------------------------------------------

echo "Type 'help' for available commands."
echo

while true; do
    /bin/setsid /bin/cttyhack /bin/login

    echo
    echo "Sessão encerrada. Voltando para o login..."
    sleep 1
done
EOF

chmod +x "$ROOTFS/init"

# ------------------------------------------------------------
# BusyBox shell fallback
# ------------------------------------------------------------

ln -sf busybox "$ROOTFS/bin/init"

# ------------------------------------------------------------
# Gerando initramfs
# ------------------------------------------------------------

echo "==> Gerando initramfs..."

rm -f "$INITRAMFS"

(
    cd "$ROOTFS"

    sudo find . -print0 |
        sudo cpio --null -ov --format=newc |
        gzip -9
) >"$INITRAMFS"

# ------------------------------------------------------------
# Informações
# ------------------------------------------------------------

SIZE="$(du -h "$INITRAMFS" | cut -f1)"

echo
echo "======================================"
echo " RootFS criado com sucesso"
echo "======================================"
echo
echo "RootFS:     $ROOTFS"
echo "Initramfs:  $INITRAMFS"
echo "Tamanho:    $SIZE"
echo
echo "Teste:"
echo
echo "qemu-system-x86_64 \\"
echo "    -kernel arch/x86/boot/bzImage \\"
echo "    -initrd $INITRAMFS \\"
echo '    -append "console=ttyS0" \\'
echo "    -nographic"
echo
