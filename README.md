# Sldz Code — Linux (CachyOS / Arch x64)

Instalador simples, sem `sudo`, que baixa o pacote Linux publicado em
[`vhzs3378/SldzCode-Releases`](https://github.com/vhzs3378/SldzCode-Releases/releases).

## Instalar no CachyOS

```bash
curl -fsSL https://raw.githubusercontent.com/vhzs3378/sldz-code-linux/main/install.sh | bash
```

- Instala em `~/.local/share/sldz-code` (app desktop) e cria `~/.local/bin/sldz-code`, atalho no menu e ícone.
- O app desktop atualiza sozinho pelo feed público `SldzCode-Releases` (in-place, preservando a pasta).
- Enquanto o pacote desktop Linux não estiver publicado, o instalador instala a CLI pública (`sldz-code`) em `~/.local/bin`.

## Depois de instalar

```bash
sldz-code
```

Se `~/.local/bin` não estiver no `PATH`:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
```
