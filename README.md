# Sldz Code — Linux (CachyOS / Arch x64)

Instalador simples que baixa o pacote Linux publicado em
[`vhzs3378/SldzCode-Releases`](https://github.com/vhzs3378/SldzCode-Releases/releases).
O app vai para `~/.local` (sem sudo); `sudo`/`pacman` só aparece para instalar dependências do
trocador de IP e bibliotecas do desktop que estiverem faltando.

## Instalar no CachyOS

```bash
curl -fsSL https://raw.githubusercontent.com/vhzs3378/sldz-code-linux/main/install.sh | bash
```

- Instala em `~/.local/share/sldz-code` (app desktop) e cria `~/.local/bin/sldz-code`, atalho no menu e ícone.
- O app desktop atualiza sozinho pelo feed público `SldzCode-Releases` (in-place, preservando a pasta).
- **Bibliotecas do desktop**: confere `fontconfig`, `libxkbcommon`, `wayland`, `libxcb` e `vulkan-icd-loader`; instala o que faltar via `pacman`.
- **Trocador de IP**: detecta e instala o que faltar — `wireproxy` (WARP embutido, baixado pra `resources/bin` se faltar), `wireguard-tools` (`wg`/`wg-quick`), `tor` e, se houver `paru`/`yay`, `cloudflare-warp-bin` (`warp-cli`). Usa `pacman` quando precisa; sem `sudo`/rede ele avisa e segue.
- Enquanto o pacote desktop Linux não estiver publicado, o instalador instala a CLI pública (`sldz-code`) em `~/.local/bin`.

## Depois de instalar

```bash
sldz-code
```

Se `~/.local/bin` não estiver no `PATH`:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
```
