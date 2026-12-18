# Dellkix v0.5 — Roadmap de Desenvolvimento

**Versão alvo:** 0.5  
**Foco:** Sessão gráfica-first, SquashFS + overlayFS, Wi-Fi, X11 apps (netsurf, pcmanfm, leafpad), network layer, autenticação sudo/pkexec  
**Status:** Desenvolvimento ativo na branch `v0.5-dev`  
**Última atualização:** 15 dez 2026

---

## Objetivo 1: Sessão gráfica-first (início automático)

O sistema inicia diretamente na sessão gráfica JWM sem exigir que o usuário rode `startx` manualmente.

### Status: Implementado

- `getty` configurado para autologin como `operator` no `tty1`
- `.bash_profile` do `operator` executa `startx` automaticamente se `DISPLAY` não definido e `XDG_VTNR=1`
- `.xinitrc` inicia `jwm` automaticamente
- Fallback para login no console se a sessão gráfica falhar

### Fluxo de boot

```
GRUB → kernel → initramfs → SquashFS → overlayFS → OpenRC → autologin operator → startx → JWM desktop
```

---

## Objetivo 2: SquashFS com suporte a overlayFS

Substituir o initramfs CPIO+gzip por SquashFS para menor tamanho e integridade somente leitura, com overlayFS para gravação.

### Status: Implementado

| Componente | Atual (v0.4) | Alvo (v0.5) |
|------------|--------------|-------------|
| Empacotamento rootfs | CPIO newc + gzip initramfs | Imagem SquashFS (`squashfs.img`) |
| Gravabilidade rootfs | Writable tmpfs root | SquashFS somente leitura + overlay gravável |
| Initramfs | Rootfs completo comprimido | Initramfs mínimo (apenas ferramentas de montagem) |
| Fluxo de boot | `/init` → OpenRC diretamente | `/init` → montar SquashFS → overlay → OpenRC |

### Configuração de kernel necessária

- `CONFIG_SQUASHFS=y`
- `CONFIG_OVERLAY_FS=y`
- `CONFIG_TMPFS=y` (para camada superior do overlay, se não houver dispositivo persistente)

### Mudanças no build

1. ✅ Gerar `squashfs.img` a partir do rootfs completo usando `mksquashfs`
2. ✅ Construir initramfs mínimo contendo apenas dependências de montagem
3. ✅ Modificar `/init` para montar SquashFS + overlayFS e fazer `switch_root` para OpenRC

### Persistência opcional

- Salvar a camada superior do overlay em partição USB externa para persistência entre reinicializações
- Sem persistência, alterações são perdidas no reboot (sessão live efêmera)

---

## Objetivo 3: Mais aplicações X11

Adicionar aplicações gráficas leves para que o usuário tenha ferramentas úteis diretamente na sessão JWM.

### Status: Parcialmente implementado

| Categoria | Pacote | Status |
|-----------|--------|--------|
| Navegador web | netsurf | Em correção (build falha em `struct nsoption`) |
| Gerenciador de arquivos | pcmanfm | Pendente (função definida mas não chamada) |
| Editor de texto | leafpad | Pendente (função definida mas não chamada) |
| Terminal | xterm | Implementado |
| Calculadora | xcalc | Implementado |
| Relógio | xclock | Implementado |

### Arquivos `.desktop` para integração no menu JWM

- `xterm.desktop` — Terminal emulator
- `xcalc.desktop` — Calculator
- `xclock.desktop` — Clock
- `netsurf.desktop` — Web Browser
- `pcmanfm.desktop` — File Manager
- `leafpad.desktop` — Text Editor

---

## Objetivo 4: Camada de rede Wi-Fi

### Status: Implementado (parcial)

| Componente | Versão | Status |
|------------|--------|--------|
| wireless-regdb | 2026.09.03 | Baixado e disponível em `sources/` |
| wpa_supplicant | 2.12 | Baixado e disponível em `sources/` |
| iw | 6.17 | Baixado e disponível em `sources/` |
| OpenRC Wi-Fi service | — | Configurado no rootfs |

### Problema conhecido

O kernel tem `CONFIG_CFG80211=y` e `CONFIG_MAC80211=y`, mas o rootfs não tem:
- `/lib/firmware` (firmware de placas Wi-Fi)
- `regulatory.db` (banco de dados regulatório)
- `wpa_supplicant` / `iw` (ferramentas de configuração)

Boot mostra erro: `cfg80211: failed to load regulatory.db`

### Decisão pendente

- **Alternativa A:** Habilitar Wi-Fi completamente (adicionar firmware, regulatory.db, wpa_supplicant, iw ao rootfs)
- **Alternativa B:** Desabilitar Wi-Fi no kernel para perfil minimal (recomendado para v0.5)

---

## Objetivo 5: Autenticação sudo/pkexec

### Status: Implementado

- `DELLKIX_AUTH_METHOD` env var (padrão `sudo`, opção `pkexec`)
- Wrapper `run_privileged()` substitui todas as chamadas `sudo`
- `DELLKIX_GENERATE_ISO=1` env var pula confirmação interativa de ISO
- `DELLKIX_LANG` e `DEMO` env vars suportados para execução não-interativa
- `pkexec` invocation relança script como root uma vez via `DELLKIX_PRIVILEGED=1` para evitar múltiplos dialogs de autenticação

---

## Critérios de sucesso para v0.5

- [ ] Build completa sem erros (netsurf compila com sucesso)
- [ ] ISO boot direto para desktop JWM sem `startx`
- [ ] Pelo menos um navegador (netsurf) e um gerenciador de arquivos (pcmanfm) no menu JWM
- [ ] Editor de texto (leafpad) disponível no menu JWM
- [ ] Camada gravável overlayFS funciona
- [ ] Modo efêmero funciona (alterações descartadas no reboot)
- [ ] `DELLKIX_GENERATE_ISO=1` gera ISO sem intervenção do usuário

---

## Não-objetivos para v0.5

- Atualização de kernel LTS (adiado; camada de integração precisa estabilizar primeiro)
- Pipeline de CI completo (planejado para após v0.5)
- Endurecimento para produção (LSM, module signing, Secure Boot) — permanece fora de escopo
