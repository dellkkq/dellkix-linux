# Análise técnica do projeto Dellkix

**Data da análise:** 5 de dezembro de 2026  
**Diretório analisado:** `/home/dellk/Projetos/dellkix-kernel`  
**Escopo:** estrutura, build, kernel, espaço de usuário, artefatos, boot, segurança, reproducibibilidade e documentação.

---

## 1. Resumo executivo

O Dellkix é, na prática, um **projeto de integração e empacotamento de uma distribuição live**, não um fork customizado do Linux. O código do kernel é byte a byte igual ao Linux oficial 6.18.55. O valor próprio do projeto está no `build-dellkix`, que combina:

- kernel Linux x86_64;
- BusyBox estático;
- OpenRC estático;
- OpenDoas e `htop` estáticos;
- Xorg, driver `libinput`, JWM, XKB e Fontconfig;
- um `rootfs` montado em RAM;
- geração de `initramfs.img` e ISO bootável via GRUB.

### Diagnóstico geral

| Área | Avaliação |
|---|---|
| Funcionalidade do protótipo | Boa para uso demonstrativo e testes em QEMU |
| Arquitetura de boot | Simples e coerente; possui caminho normal e fallback |
| Integridade dos artefatos atuais | Boa; kernel/initramfs da ISO coincidem com os arquivos atuais |
| Reproducibilidade | Fraca; o build não é autonomousamente reproduzível a partir de uma árvore limpa |
| Segurança | Adequada apenas para laboratório isolado; inadequada para uso geral |
| Manutenção | Parcial; faltam versionamento do projeto, CI e automatização de testes |
| Documentação | `WORKFLOW.md` é útil, mas o `README` principal ainda é o do Linux upstream |

### Conclusão curta

O sistema funciona como **ISO live demonstrativa**, e os artefatos atuais sobem corretamente. Antes de qualquer uso além de demonstração, as prioridades são:

1. eliminar ou rotular claramente as credenciais fixas;
2. tornar o build reproduzível e pinado;
3. corrigir os erros de boot do OpenRC;
4. atualizar kernel e BusyBox;
5. adicionar testes automatizados e controle de versão do projeto.

---

## 2. O que é o projeto

O diretório contém três coisas ao mesmo tempo:

1. **Uma árvore completa do Linux 6.18.55**, incluindo fonte, `.config` e objetos compilados.
2. **Uma camada de distribuição**, concentrada em `build-dellkix`, `rootfs/`, `busybox.config` e `WORKFLOW.md`.
3. **Árvores de dependências e artefatos de build** em `build/`, `sources/` e `dellkix-iso/`.

Não há código de kernel específico do Dellkix. A comparação com o tarball oficial do kernel encontrou:

- **91.227 arquivos upstream verificados**;
- **0 arquivos ausentes**;
- **0 diferenças de conteúdo ou symlink**.

Tarball oficial usado na comparação:

```text
https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.55.tar.xz
SHA-256: f410638061a165c12f42ab871d2f3fcd525515359b5faeee80969cff84524df9
```

Consequência: qualquer patch de segurança ausente no 6.18.55 pode ser incorporado sem antes precisar desfazer customizações internas do kernel.

---

## 3. Arquitetura observada

### 3.1 Fluxo de build

```text
Fontes Linux 6.18.55 + .config x86_64
                  │
                  └── make ──> arch/x86/boot/bzImage
                                      │
build-dellkix ──> BusyBox/OpenRC/OpenDoas/htop/Xorg/JWM
       │                                      │
       ├────────> rootfs/ ──> cpio newc + gzip ──> initramfs.img
       │                                      │
       └────────> GRUB ────────────────────────┴──> dellkix.iso
```

### 3.2 Fluxo de boot normal

```text
GRUB
  └── kernel + initramfs
        └── /sbin/openrc-init (PID 1)
              ├── sysinit: devtmpfs, sysfs, cgroups, systemd-udevd
              ├── boot: módulos, rede, sysctl, teclado, etc.
              └── default: getty tty1/tty2/tty3
                    └── login do usuário operator
                          └── startx
                                └── Xorg/modesetting
                                      └── JWM + libinput
```

### 3.3 Fallback

A segunda entrada do GRUB não usa `rdinit=/sbin/openrc-init`. Nesse caminho, o kernel executa `rootfs/init`, que monta os pseudo-filesystems, imprime o banner e abre login em modo loop.

O fallback é útil para recuperar o sistema, mas **não inicia OpenRC, udev nem a pilha gráfica**. Deve ser tratado como um modo mínimo, não como uma sessão gráfica equivalente.

---

## 4. Componentes e versões

| Componente | Versão/commit observado | Observação |
|---|---:|---|
| Linux | 6.18.55 | Exatamente igual ao upstream oficial |
| Arquitetura | x86_64 | `CONFIG_64BIT=y`, `CONFIG_X86_64=y` |
| Scheduling | PREEMPT_DYNAMIC | `CONFIG_PREEMPT_DYNAMIC=y` |
| Tick | HZ 1000 | `CONFIG_HZ=1000` |
| BusyBox | 1.36.1 | Binário estático validado pelo builder |
| OpenRC | `14e11b7` | Compilado estaticamente; commit não pinado no script |
| OpenDoas | `b96106b` | Estático e setuid |
| libxcrypt | `174c24d` | Estática; commit não pinado no script |
| libcap | `8cab242` | Estática; commit não pinado no script |
| htop | `44a59cf1` | Commit fixado no script; binário estático |
| ncurses | 6.6 | Versão e SHA-256 fixados |
| Xorg | 21.1.25 / 1.21.1.25 | Binário dinâmico; origem construída previamente fora do builder |
| xf86-input-libinput | 1.5.0 (`ac86267`) | Driver também vem de staging pré-construído |
| JWM | 2.4.6 | Binário dinâmico; staging pré-construído |
| systemd-udevd | 262.1-1-arch | Copiado do host, com dependências ELF |
| GRUB | 2.16 | `grub-mkrescue`, boot BIOS e UEFI |

### Configuração de segurança relevante do kernel

Há várias proteções ativas:

- KASLR: `CONFIG_RANDOMIZE_BASE=y`;
- `CONFIG_RANDOMIZE_MEMORY=y`;
- `CONFIG_RANDOMIZE_KSTACK_OFFSET=y`;
- `CONFIG_STRICT_KERNEL_RWX=y`;
- `CONFIG_STRICT_MODULE_RWX=y`;
- proteção de pilha forte (`stackprotector strong`);
- retpoline, rethunk e mitigações de CPU;
- verificação de páginas W+X durante o boot.

Entretanto, não há proteção operacional equivalente:

- `CONFIG_MODULE_SIG` desligado;
- `CONFIG_MODVERSIONS` desligado;
- nenhum LSM ativo além de `capability` no boot;
- SELinux, AppArmor, Landlock, IMA/EVM e TPM não ativos;
- secure boot não tratado pelo fluxo de build.

A lista `CONFIG_LSM="landlock,lockdown,...,bpf"` no `.config` não significa que esses LSMs estejam ativos. O boot mostrou explicitamente:

```text
LSM: initializing lsm=capability
```

---

## 5. Artefatos atuais

| Artefato | Tamanho | Estado |
|---|---:|---|
| `arch/x86/boot/bzImage` | 24.794.112 bytes | Kernel x86_64 válido |
| `rootfs/` | ~190 MiB | 814 arquivos, 606 symlinks e 155 diretórios |
| `initramfs.img` | 81.012.721 bytes | CPIO `newc` comprimido com gzip |
| `dellkix.iso` | 139.593.728 bytes | ISO hybrid com El Torito BIOS e UEFI |
| `build/` | ~496 MiB | Dependências, clones, staging e compilação |
| `drivers/` | ~1,4 GiB | Grande parte dos objetos do kernel |
| Projeto completo | ~4,1 GiB | Inclui artefatos intermediários |

### Consistência

- `arch/x86/boot/bzImage` e `dellkix-iso/boot/bzImage` são idênticos.
- `initramfs.img` e `dellkix-iso/boot/initramfs.img` são idênticos.
- O `initramfs` contém os metadados esperados para `doas`, `Xorg`, `/etc/shadow`, `doas.conf`, `.xinitrc` e udev.
- `gzip -t` no initramfs: **OK**.
- Leitura CPIO do initramfs: **OK**.
- `grub-script-check` do `grub.cfg`: **OK**.
- A ISO possui entrada El Torito para BIOS e UEFI.

### SHA-256 dos artefatos verificados

```text
32809d5de7ec2671732feaa6e483d7d9a1e2d0df349209593859417cd11c263a  arch/x86/boot/bzImage
0abfae33f4521817a43b7ea24c9751b836e4fde95b3d792a545e5b96801e9b51  initramfs.img
bbb02b839044b90e73314f6fff223bd9768adbf6c1e5fcd84729df9df408f00d  dellkix.iso
```

Esses valores também servem como linha de base para detectar alterações futuras não intencionais nos artefatos atuais.

---

## 6. Validações executadas

| Validação | Resultado |
|---|---|
| `bash -n build-dellkix` | OK |
| `make listnewconfig` | 0 símbolos novos; `.config` está atual |
| Comparação com Linux 6.18.55 oficial | 91.227 arquivos, 0 diferenças |
| Integridade gzip/CPIO do initramfs | OK |
| Validação do `grub.cfg` | OK |
| Boot QEMU com OpenRC | Atinge OpenRC, udev e getty |
| Boot QEMU com `/init` fallback | Atinge o prompt de login |
| Boot da ISO em hardware físico | Não executado |
| Revalidação manual completa da sessão JWM | Não executada nesta análise; há registro anterior em `WORKFLOW.md` |

No boot normal com OpenRC, o sistema chegou aos serviços de login. Foram observados os seguintes problemas:

```text
loadkeys: not found
dumpkeys: not found
ip: can't find device 'tentative'
checkpath: owner 'root:uucp' not found
cfg80211: failed to load regulatory.db
```

O primeiro e o segundo já estavam documentados em `WORKFLOW.md:117-119`. Os demais são problemas adicionais.

---

## 7. Achados

### SEC-01 — Credenciais fixas dão acesso administrativo completo

**Severidade:** crítica se a ISO for usada fora de um laboratório isolado.

Em `build-dellkix:1937-1942`, o script grava hashes SHA-512 diretamente no `/etc/shadow` do rootfs. A validação local dos hashes mostrou:

- `root` / `root`;
- `operator` / `dellkix`.

Além disso:

- `root` possui shell `/bin/sh`;
- o login de root não está bloqueado;
- `operator` pode executar `doas` como root;
- `doas` é setuid root;
- o BusyBox inclui ainda `su`, `ftp`, `telnet`, `httpd` e outros applets que podem ser iniciados manualmente.

O documento `WORKFLOW.md` divulga a senha de `operator`, mas não a de root.

**Recomendação:**

- desabilitar login root e usar `nologin` para essa conta;
- remover `permit operator as root` do perfil padrão;
- gerar senha aleatória no primeiro boot, ou usar um modo `demo` explicitamente sinalizado;
- nunca publicar uma ISO com essas credenciais em rede não confiável.

---

### SEC-02 — O kernel não possui endurecimento suficiente para exposição de rede

**Severidade:** alta.

O sistema não possui LSM ativo além de `capability`, assinatura de módulos, `MODVERSIONS`, IMA/EVM ou TPM. Ao mesmo tempo, inclui rede, Wi-Fi e uma superfície bastante ampla de drivers.

Isso não é necessariamente errado para uma imagem live de demonstração, mas o projeto precisa classificar explicitamente o perfil de ameaça. Uma ISO com senha fixa e superfície de rede amplo não deve ser apresentada como sistema seguro.

**Recomendação:**

- documentar “demo não seguro” de forma prominentemente visível;
- para uso real, habilitar um LSM compatível, assinatura de módulos e política de atualização;
- desabilitar recursos de rede sem caso de uso;
- avaliar a remoção de privilégios setuid de `Xorg`/`doas` em favor de mecanismos mais restritos.

---

### REP-01 — O build não é reproduzível a partir de uma árvore limpa

**Severidade:** alta.

O builder não compila a pilha gráfica. Ele consome artefatos preexistentes em:

- `build/gui/stage/xorg`;
- `build/gui/stage/jwm`;
- `build/gui/build/xf86-input-libinput`.

O script só instala esses artefatos. As chamadas a Meson/Ninja encontradas no builder são do OpenRC, não do Xorg/JWM/libinput. Os tarballs de Xorg, Xtrans e Fontutil presentes em `sources/` também não são consumidos pelo script.

Além disso, estas dependências são clonadas sem commit fixado:

| Dependência | Ramo/commit atual | Comportamento do script |
|---|---|---|
| OpenRC | `master` / `14e11b7` | Só clona se o diretório ainda não existe |
| OpenDoas | `master` / `b96106b` | Só clona se o diretório ainda não existe |
| libxcrypt | `develop` / `174c24d` | Só clona se o diretório ainda não existe |
| libcap | `master` / `8cab242` | Só clona se o diretório ainda não existe |

Como não há `fetch`/checkout de um commit fixado, duas execuções em máquinas ou dias diferentes podem usar código diferente.

O builder também copia diretamente do host:

- `startx`, `xinit`, `xauth`, `xmodmap` e `mcookie`;
- carregador glibc;
- dados XKB e `xkbcomp`;
- quirks e bibliotecas de libinput;
- `systemd-udevd`;
- Fontconfig e fontes Liberation.

**Recomendação:**

- criar um manifesto de versões com commit e SHA-256 de cada fonte;
- compilar Xorg, libinput e JWM dentro do builder;
- usar tarballs/checksums ou clones com `fetch` + `checkout` de commit fixado;
- registrar as versões exatas das bibliotecas dinâmicas do host;
- adicionar um teste de build em diretório vazio.

---

### MAINT-01 — Kernel e BusyBox estão atrás das versões upstream

**Severidade:** alta para manutenção de segurança; média para a demonstração.

Na data da análise:

- o projeto usa Linux **6.18.55**;
- o longterm oficial vigente era **6.18.66**;
- o projeto usa BusyBox **1.36.1**;
- a versão oficial mais recente era **1.38.0**.

O projeto está 11 correções de kernel atrás dentro da mesma série. Como a árvore local é idêntica ao upstream, a atualização é relativamente de baixo risco.

**Recomendação:** criar uma linha de base em 6.18.66, repetir os testes QEMU e só então avaliar uma mudança de série maior.

---

### OPS-01 — O boot reporta falhas reais, e o serviço de rede pode reportar sucesso indevidamente

**Severidade:** média.

#### Teclado de console

Os serviços `keymaps` e `save-keymaps` são habilitados, mas o BusyBox configurado não contém `loadkeys` nem `dumpkeys`. O boot mostra:

```text
loadkeys: not found
dumpkeys: not found
ERROR: keymaps failed to start
ERROR: save-keymaps failed to start
```

Em um sistema live, salvar keymaps não é útil. Há duas correções simples:

- habilitar os applets necessários no BusyBox; ou
- remover/desabilitar `keymaps` e `save-keymaps`.

#### Rede

O OpenRC atual usa uma forma de `ip` incompatível com o applet BusyBox:

```sh
ip -f inet6 addr show tentative
```

O BusyBox interpreta `tentative` como nome de interface:

```text
ip: can't find device 'tentative'
```

A função de rede ainda termina com `[ ok ]`, portanto há um falso positivo no status do serviço.

Além disso, `rootfs/etc/conf.d/network` não configura endereço nem DHCP. O sistema possui `udhcpc`, mas ele não é acionado automaticamente. Na prática, **a rede não está configurada prontamente para uso**.

**Recomendação:** adaptar a função `tentative` ao BusyBox, usar `iproute2` ou desabilitar o serviço enquanto a rede não for requisito. O status do serviço deve propagar falhas reais.

---

### BUG-01 — `local` pode ser executado em dois runlevels

**Severidade:** média; atualmente sem impacto, pois não há scripts em `local.d`.

O script tenta mover `local` do runlevel `default` para `boot` em `build-dellkix:986-994`. Porém, esse bloco é executado **antes** de:

1. apagar e recriar `rootfs` (`build-dellkix:1018-1026`);
2. copiar o staging do OpenRC (`build-dellkix:1141`).

O staging do OpenRC restaura `default/local`, e o `install_getty_runtime` não remove esse link novamente. O rootfs final contém:

```text
/etc/runlevels/boot/local
/etc/runlevels/default/local
```

Portanto, um futuro script em `/etc/local.d/*.start` pode rodar duas vezes.

**Recomendação:** mover a alteração dos runlevels para depois da cópia do OpenRC e da criação do rootfs final, validando que existe apenas um link de `local`.

---

### BUILD-01 — O builder não garante que o kernel empacotado corresponde à fonte/configuração atual

**Severidade:** média.

O builder exige apenas que:

- `.config` declare x86_64;
- os drivers básicos de input sejam built-in;
- `.config` não seja mais novo que `bzImage`.

Ele não verifica:

- se algum arquivo fonte é mais novo que o kernel;
- se o `kernelrelease` do `bzImage` coincide com os módulos instalados;
- se o `.config` realmente foi usado para gerar o `bzImage`;
- hash ou build ID do kernel.

Como `modules_install` é executado durante o builder, uma fonte modificada pode produzir módulos novos junto de um `bzImage` antigo.

**Recomendação:** idealmente, o builder deve executar o build do kernel. Caso isso não seja desejado, deve validar `kernelrelease`, data/hash da configuração e um manifesto de build.

---

### HW-01 — Suporte a Wi-Fi está habilitado, mas não está funcional no rootfs

**Severidade:** média.

O kernel habilita `cfg80211` e vários drivers Wi-Fi, mas:

- `rootfs/lib/firmware` não existe;
- não há `regulatory.db`;
- não há `wpa_supplicant`, `iw` ou `iwconfig`;
- o boot registra falha ao carregar `regulatory.db`.

O resultado é uma falsa sensação de suporte: os drivers existem, mas a maior parte dos adaptadores reais não conseguirá operar.

**Recomendação:** incluir firmware e `regulatory.db` com licenças/proveniência adequadas e adicionar um gerenciador de rede, ou desabilitar Wi-Fi até que o suporte seja completo.

---

### TEST-01 — Não há CI nem teste automatizado específico do Dellkix

**Severidade:** média.

Não há pipeline de CI, script de teste de fumaça ou verificações automatizadas dos artefatos do projeto. O único teste específico é manual e está em `WORKFLOW.md`.

A árvore upstream contém KUnit, kselftest e outros recursos, mas eles não cobrem:

- a montagem do rootfs;
- permissões setuid;
- a integração OpenRC/udev;
- `startx`/Xorg/JWM;
- o fallback;
- a consistência da ISO.

**Recomendação:** adicionar um teste de fumaça em QEMU que:

1. verifique boot em OpenRC e fallback;
2. confirme ausência/presença das falhas conhecidas esperadas;
3. faça login automatizado;
4. inicie a sessão gráfica;
5. valide `/var/log/Xorg.0.log`;
6. verifique hash e conteúdo do initramfs/ISO.

---

### DOC-01 — Documentação e proveniência do projeto estão incompletas

**Severidade:** média para manutenção, baixa para uso.

- `README` é o README genérico do Linux e não explica o Dellkix.
- `WORKFLOW.md` é a documentação específica real, mas está mais próximo de um relatório de execução do que de um guia completo.
- O `.git` da raiz está vazio; `git status` falha na raiz. Não há histórico, autoria, tags ou remoto do projeto.
- Não há `LICENSE` próprio do projeto; `COPYING` é a licença do kernel.
- `config.dellkix-i386` é uma configuração x86 de 32 bits legada e pode ser confundida com a configuração atual.
- O script contém variáveis mortas, como `JWM_SRC`, que aponta para um diretório inexistente e não é usado.

**Recomendação:** criar um README próprio do Dellkix, registrar origem/licenças/proveniência das dependências, remover ou renomear a configuração legada e restaurar o controle de versão do projeto.

---

### CFG-01 — O kernel é amplo para uma distribuição live mínima

**Severidade:** baixa a média, conforme o objetivo.

O `.config` habilita aproximadamente 1.988 opções, incluindo:

- IA32 emulation;
- Btrfs, XFS, F2FS, NFS, 9p e outros filesystems;
- DRM Intel, AMD, Radeon, Nouveau, Virtio e Bochs;
- múltiplos drivers de rede e Wi-Fi;
- Netfilter;
- crash dump, hibernation e uma série de subsistemas de conveniência.

O kernel compactado tem ~24 MiB e há apenas dez módulos únicos no initramfs. O builder ainda exige pelo menos um `.ko` quando `CONFIG_MODULES=y`, uma restrição desnecessária para uma configuração totalmente built-in.

**Recomendação:** separar um perfil `desktop` amplo de um perfil `live-minimal`, ou declarar explicitamente que a amplitude é uma escolha de produto.

---

### DIAG-01 — O próprio `/init` reduz o nível de log do kernel

**Severidade:** baixa.

`rootfs/init` executa `dmesg -n 1`, reduzindo a verbosidade do console. Isso deixa o boot mais limpo, mas também esconde mensagens úteis justamente quando se está depurando.

**Recomendação:** manter o nível baixo apenas no modo normal e oferecer uma entrada de diagnóstico com `loglevel=7`/`ignore_loglevel`.

---

## 8. Pontos positivos

- O código do kernel é upstream puro e verificável.
- O builder usa `set -euo pipefail` e passa na validação sintática.
- BusyBox e ncurses têm checksum fixado.
- BusyBox, OpenDoas, OpenRC e htop têm validação de linkage estático.
- Propriedade e modos setuid são normalizados e verificados antes do cpio.
- O initramfs preserva corretamente `doas` e `Xorg` como setuid root.
- Não há arquivos graváveis por todos no rootfs; diretórios temporários têm sticky bit.
- A ISO contém os mesmos kernel/initramfs atualmente presentes no diretório.
- O caminho principal usa OpenRC de forma coerente e inclui udev para classificação de dispositivos de entrada.
- O input básico foi incorporado ao kernel, evitando depender de módulos carregados tardiamente.
- O boot no QEMU alcançou os getty e o udev concluiu a descoberta dos dispositivos de entrada.
- O fallback também alcançou o prompt de login.
- `STRICT_KERNEL_RWX`, proteção de pilha, KASLR e mitigações de CPU estão habilitados.

---

## 9. Plano de ação recomendado

### Prioridade 0 — antes de qualquer distribuição externa

1. Remover senha fixa de root e bloquear login root.
2. Tornar `operator` sem privilégio por padrão; habilitar `doas` apenas por opção explícita de demo.
3. Colocar um aviso de risco no banner, no `os-release` e no README.
4. Atualizar o kernel de 6.18.55 para uma linha de base 6.18.66.
5. Atualizar BusyBox de 1.36.1 para 1.38.0 e repetir os testes.

### Prioridade 1 — confiabilidade do build

1. Fixar commit/checksum de OpenRC, OpenDoas, libxcrypt e libcap.
2. Incorporar ao builder a construção de Xorg, libinput e JWM.
3. Corrigir a ordem de movimentação do serviço `local`.
4. Corrigir `keymaps`/`save-keymaps` e a checagem de endereços IPv6 temporários.
5. Fazer o builder validar `kernelrelease`, hashes e proveniência do kernel.
6. Remover a exigência artificial de pelo menos um módulo.

### Prioridade 2 — produto e operação

1. Criar CI com teste de fumaça em QEMU e teste gráfico automatizado.
2. Gerar `SHA256SUMS`, SBOM e manifesto de commits para cada versão.
3. Decidir o escopo de rede/Wi-Fi e empacotar firmware/`regulatory.db` ou desabilitar esses recursos.
4. Criar README próprio, registro de alterações e política de atualização.
5. Restaurar o repositório Git da camada Dellkix e separar artefatos gerados do código-fonte.
6. Criar perfis de configuração `minimal` e `desktop`.

---

## 10. Limitações desta análise

- Não foi executada uma reconstrução completa de `build-dellkix`: ele é destrutivo para `rootfs/`, usa `sudo`, rede e depende de staging gráfico preexistente.
- Não houve teste em hardware físico.
- A sessão gráfica completa não foi revalidada automaticamente nesta rodada; `WORKFLOW.md:105-119` registra uma validação manual anterior bem-sucedida.
- A comparação com o upstream confirma que não há patches no kernel, mas não substitui uma auditoria completa das dependências externas.

---

## 11. Conclusão

O Dellkix já tem a espinha dorsal de uma distribuição live funcional e uma integração de boot relativamente bem resolvida para kernel + BusyBox + OpenRC + Xorg/JWM. O maior risco não está no código do kernel, mas na **governança da camada de integração**: credenciais fixas, build dependente do estado local do host, componentes externos parcialmente pinados e ausência de testes automatizados.

Com as correções de segurança e reprodutibilidade indicadas, o projeto tem base para evoluir de protótipo demonstrativo para uma versão live reproduzível e documentada.
