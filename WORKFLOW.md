# Dellkix: workflow de build e validação de input

Este documento registra o fluxo atual do sistema e o trabalho de integração do
ambiente gráfico e dos dispositivos de entrada.

## Configuração do kernel

- A configuração mantida é `.config`, para x86_64. O builder exige
  `CONFIG_64BIT=y` e `CONFIG_X86_64=y`, rejeita `CONFIG_X86_32=y` e também
  interrompe se `.config` for mais recente que `arch/x86/boot/bzImage`.
- O builder também exige como built-ins os drivers básicos de input: evdev,
  teclado AT/i8042/serio, mouse PS/2, devtmpfs, USB HID genérico e ao menos um
  controlador PCI USB (xHCI/EHCI/OHCI/UHCI). Isso evita empacotar um kernel que
  dependa de módulos não carregados a tempo no boot; o script valida a
  configuração sem modificá-la.
- Antes de executar o builder após alterações de configuração, compile o kernel
  com `make -j"$(nproc)"`. Não substitua `.config` por
  `config.dellkix-i386`.
- O builder encontra o kernel compilado, lê `kernelrelease` e instala os módulos
  em `rootfs/lib/modules/<release>` quando `CONFIG_MODULES=y`.

## Build do sistema

Execute a partir de qualquer diretório usando o caminho do script:

```sh
cd /caminho/para/dellkix-kernel
./build-dellkix
```

O script não deve ser iniciado como root. Ele usa `sudo` nas operações que
precisam preservar ownership e modos de arquivo dentro de `rootfs`. O host
precisa ter as ferramentas validadas no início do script, incluindo compilador,
`make`, `git`, `curl`, `cpio`, `gzip`, `depmod`, `udevadm`, `systemd-udevd`,
`grub-mkrescue`, além de Meson/Ninja para componentes gráficos.

As etapas automatizadas são:

1. Verifica as ferramentas, a arquitetura do `.config` e a existência de
   `bzImage` atualizado.
2. Confere o SHA-256 do BusyBox 1.36.1, aplica o ajuste de ncurses, configura e
   compila o BusyBox estático.
3. Compila ou instala as dependências do sistema: ncurses, OpenRC, OpenDoas e
   htop estático, além dos componentes auxiliares configurados no script.
4. Recria `rootfs`, instala o runtime básico, OpenRC, login/getty, doas,
   configuração de sysctl e usuário `operator`.
5. Instala Xorg, `modesetting`, o driver Xorg `libinput`, XKB, JWM, `xinit`,
   `startx`, fontes e bibliotecas compartilhadas necessárias.
6. Instala `udevadm` e `systemd-udevd`, suas dependências ELF, os quirks de
   `/usr/share/libinput`, a regra
   `60-dellkix-input.rules` e o serviço OpenRC `udev` habilitado em
   `sysinit`. O serviço inicia o daemon, espera o ping, dispara eventos `input`
   e aguarda o processamento.
7. Valida a presença do runtime gráfico e dos componentes de udev, normaliza
   ownership/permissões, instala os módulos do kernel quando aplicável e gera
   `initramfs.img` em formato `newc` comprimido com gzip.
8. Atualiza os arquivos de boot em `dellkix-iso/boot` e gera a configuração do
   GRUB. Ao final, pergunta se deve gerar `dellkix.iso`; responda `s` para
   construí-la.

Arquivos de saída principais:

- `arch/x86/boot/bzImage`: kernel compilado.
- `rootfs/`: sistema de arquivos usado como origem do initramfs.
- `initramfs.img`: initramfs produzido pelo builder.
- `dellkix-iso/boot/{bzImage,initramfs.img}`: arquivos usados pela ISO.
- `dellkix.iso`: mídia inicializável gerada por `grub-mkrescue`.

## Login e sessão gráfica

O login padrão para testes é `operator` / `dellkix`. O usuário pode elevar
privilégios na ISO com `doas`, por exemplo `doas id`; quando solicitado, a senha
é a mesma do login. Para iniciar a sessão gráfica manualmente, execute
`startx`. A sessão configurada inicia o JWM.

## Input no Xorg/JWM

O Xorg precisa de três partes funcionando em conjunto:

1. O kernel cria dispositivos evdev em `/dev/input/event*`.
2. `systemd-udevd` processa os eventos e a regra importa `input_id`, permitindo
   que o backend udev do Xorg identifique teclado e ponteiro. Os quirks do
   libinput ficam em `/usr/share/libinput`.
3. `libinput_drv.so` é carregado pelo Xorg através das classes de dispositivo
   em `/etc/X11/xorg.conf.d/40-libinput.conf`.

No log `/var/log/Xorg.0.log`, procure por `LoadModule: "libinput"`,
`Using input driver 'libinput'` e os dispositivos de teclado e mouse. Para
provar eventos na sessão, use Alt+F1 para abrir o menu do JWM e mova/click o
mouse sobre um item ou botão.

## Teste da ISO no QEMU

Uma execução manual básica é:

```sh
qemu-system-x86_64 -m 2048 -smp 2 -cdrom dellkix.iso -boot d
```

No QEMU, faça login como `operator`, rode `startx`, confirme o menu com Alt+F1
e teste movimento e clique do mouse. Os dispositivos apresentados por esse
teste são os modelos virtuais PS/2 do QEMU; o teste não substitui validação em
hardware físico.

## Histórico de validação e estado desta execução

Na validação QEMU desta rodada, a ISO em `dellkix.iso` iniciou o OpenRC,
registrou o início do `systemd-udevd` e completou `Discovering input devices
[ok]`. O login `operator` / `dellkix` funcionou, `doas id` retornou
`uid=0(root) gid=0(root) groups=0(root)` e `startx` abriu o JWM. Alt+F1 abriu
o menu do JWM; movimento do mouse ativou hover/submenu e um clique fora fechou
o menu. No VT de console, a consulta `doas grep libinput /var/log/Xorg.0.log`
confirmou `LoadModule: "libinput"`, carregamento de
`/usr/lib/xorg/modules/input/libinput_drv.so` e uso do driver para `AT
Translated Set 2 keyboard` e `ImExPS/2 Generic Explorer Mouse`.

O boot também mostrou falhas de `loadkeys` e `dumpkeys` no serviço de keymap
do OpenRC; apesar delas, o getty, login e teclado no Xorg funcionaram. O mouse
foi testado como dispositivo PS/2 emulado pelo QEMU, não em hardware físico.