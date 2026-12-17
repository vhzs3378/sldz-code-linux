#!/usr/bin/env bash
# Sldz Code — instalador simples para CachyOS / Arch Linux (sem sudo).
#
#   curl -fsSL https://raw.githubusercontent.com/vhzs3378/sldz-code-linux/main/install.sh | bash
#
# Baixa o pacote Linux x64 publicado em vhzs3378/SldzCode-Releases:
#   - sldz-code-linux-x64-<ver>.tar.gz  → app desktop em ~/.local/share/sldz-code (update in-place)
#   - sldz-code-cli-linux-x64-<ver>.tar.gz → CLI em ~/.local/bin/sldz-code (enquanto não há desktop)
set -euo pipefail

RELEASES_REPO="vhzs3378/SldzCode-Releases"
FEED_URL="https://raw.githubusercontent.com/vhzs3378/${RELEASES_REPO#*/}/main/release"
MANIFEST_URL="${FEED_URL}/opencode/desktop-rune/latest.json"
INSTALL_DIR="${SLDZ_INSTALL_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/sldz-code}"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICON_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"

if [ "$(uname -s)" != "Linux" ] || [ "$(uname -m)" != "x86_64" ]; then
  echo "Este instalador cobre Linux x86_64 (CachyOS/Arch)." >&2
  exit 1
fi
command -v curl >/dev/null 2>&1 || { echo "Instale curl primeiro: sudo pacman -S curl" >&2; exit 1; }
command -v tar >/dev/null 2>&1 || { echo "Instale tar primeiro: sudo pacman -S tar" >&2; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

path_tip() {
  case ":$PATH:" in
    *":$BIN_DIR:"*) return 0 ;;
  esac
  case "$(basename "${SHELL:-bash}")" in
    fish) echo "Dica: fish_add_path $BIN_DIR" ;;
    zsh) echo "Dica: echo 'export PATH=\"$BIN_DIR:\$PATH\"' >> ~/.zshrc && source ~/.zshrc" ;;
    *) echo "Dica: echo 'export PATH=\"$BIN_DIR:\$PATH\"' >> ~/.bashrc && source ~/.bashrc" ;;
  esac
}

# ---- Sistema de troca de IP: detecta e instala o que falta (sem quebrar o app) ----
# Modos do app e dependências no Linux:
#   - WARP embutido  → resources/bin/wireproxy-linux-x64 (baixado abaixo se faltar)
#   - Cloudflare app → warp-cli (cloudflare-warp-bin, AUR; opcional, o embutido cobre)
#   - WireGuard      → wg / wg-quick (wireguard-tools)
#   - Tor            → tor
ensure_pacman_pkg() {
  local label="$1" bin="$2" pkg="$3"
  if have "$bin"; then
    echo "  [ok] $label ($bin)"
    return 0
  fi
  if [ "${SLDZ_SKIP_DEPS:-0}" = "1" ] || ! have pacman; then
    echo "  [--] $label ausente (instale: sudo pacman -S $pkg)"
    return 0
  fi
  echo "  [..] $label ausente — instalando $pkg via pacman..."
  if sudo pacman -S --needed --noconfirm "$pkg" >/dev/null 2>&1; then
    echo "  [ok] $pkg instalado"
  else
    echo "  [!!] não deu pra instalar $pkg (sudo/rede?). Instale manualmente: sudo pacman -S $pkg"
  fi
}

pkg_installed() { have pacman && pacman -Qq "$1" >/dev/null 2>&1; }

# Bibliotecas que o binário Rune carrega em runtime (o CI instala os -dev equivalentes no build).
ensure_lib() {
  local pkg="$1"
  if pkg_installed "$pkg"; then
    echo "  [ok] $pkg"
    return 0
  fi
  if [ "${SLDZ_SKIP_DEPS:-0}" = "1" ] || ! have pacman; then
    echo "  [--] $pkg ausente (instale: sudo pacman -S $pkg)"
    return 0
  fi
  echo "  [..] $pkg ausente — instalando..."
  if sudo pacman -S --needed --noconfirm "$pkg" >/dev/null 2>&1; then
    echo "  [ok] $pkg instalado"
  else
    echo "  [!!] falha ao instalar $pkg (instale manualmente: sudo pacman -S $pkg)"
  fi
}

ensure_desktop_runtime() {
  echo ""
  echo "Verificando bibliotecas do app desktop..."
  for pkg in fontconfig libxkbcommon wayland libxcb vulkan-icd-loader; do
    ensure_lib "$pkg"
  done
}

ensure_wireproxy() {
  local target="$INSTALL_DIR/resources/bin/wireproxy-linux-x64"
  if [ -x "$target" ] || have wireproxy; then
    echo "  [ok] wireproxy (WARP embutido)"
    return 0
  fi
  echo "  [..] wireproxy ausente — baixando WARP embutido..."
  mkdir -p "$(dirname "$target")"
  local tmp; tmp="$(mktemp -d)"
  if curl -fsSL "https://github.com/whyvl/wireproxy/releases/download/v1.0.9/wireproxy_linux_amd64.tar.gz" | tar -xz -C "$tmp" 2>/dev/null && [ -f "$tmp/wireproxy" ]; then
    install -m755 "$tmp/wireproxy" "$target"
    echo "  [ok] wireproxy instalado em $target"
  else
    echo "  [!!] falha ao baixar wireproxy; o modo WARP embutido pode ficar indisponível"
  fi
  rm -rf "$tmp"
}

ensure_aur_warp() {
  if have warp-cli; then
    echo "  [ok] Cloudflare WARP client (warp-cli)"
    return 0
  fi
  if [ "${SLDZ_SKIP_DEPS:-0}" = "1" ] || [ "${SLDZ_INSTALL_WARP_CLIENT:-auto}" = "0" ]; then
    echo "  [--] Cloudflare WARP client ausente (o WARP embutido via wireproxy funciona sem ele)"
    return 0
  fi
  local helper=""
  for h in paru yay; do
    if have "$h"; then helper="$h"; break; fi
  done
  if [ -z "$helper" ]; then
    echo "  [--] Cloudflare WARP client ausente (sem paru/yay; WARP embutido via wireproxy cobre)"
    return 0
  fi
  echo "  [..] Cloudflare WARP client ausente — instalando cloudflare-warp-bin via $helper..."
  if "$helper" -S --needed --noconfirm cloudflare-warp-bin >/dev/null 2>&1; then
    echo "  [ok] cloudflare-warp-bin instalado"
  else
    echo "  [!!] falha ao instalar cloudflare-warp-bin (WARP embutido via wireproxy continua funcionando)"
  fi
}

ensure_ip_tools() {
  echo ""
  echo "Verificando dependências do sistema de troca de IP (WARP / WireGuard / Tor)..."
  ensure_pacman_pkg "WireGuard" "wg" "wireguard-tools"
  ensure_pacman_pkg "Tor" "tor" "tor"
  ensure_wireproxy
  ensure_aur_warp
  if have warp-cli && have systemctl && systemctl list-unit-files 2>/dev/null | grep -q '^warp-svc'; then
    systemctl is-active --quiet warp-svc 2>/dev/null || sudo systemctl enable --now warp-svc >/dev/null 2>&1 || true
  fi
  echo "Dependências do trocador de IP verificadas."
}

mode=""
url=""
sha256=""
version=""

# 1) Manifesto do feed (preferência: app desktop Linux x64).
tmp_manifest="$(mktemp)"
if curl -fsSL "$MANIFEST_URL" -o "$tmp_manifest" 2>/dev/null; then
  if command -v python3 >/dev/null 2>&1; then
    eval "$(python3 - "$tmp_manifest" <<'PY'
import json, shlex, sys
try:
    rel = (json.load(open(sys.argv[1], encoding="utf-8")).get("release") or {})
    t = (rel.get("targets") or {}).get("linux-x64-tar.gz") or {}
    if t.get("url"):
        print("mode=desktop")
        print("url=" + shlex.quote(t.get("url", "")))
        print("sha256=" + shlex.quote(t.get("sha256", "")))
        print("version=" + shlex.quote(rel.get("version", "")))
except Exception:
    pass
PY
)"
  fi
  if [ -z "$url" ]; then
    url="$(grep -oE '"url"[[:space:]]*:[[:space:]]*"[^"]*sldz-code-linux-x64[^"]*\.tar\.gz"' "$tmp_manifest" 2>/dev/null | head -n1 | sed -E 's/^"url"[[:space:]]*:[[:space:]]*"([^"]*)"$/\1/' || true)"
    if [ -n "$url" ]; then mode="desktop"; fi
  fi
fi
rm -f "$tmp_manifest"

# 2) Fallback: API pública de releases (desktop ou, se ainda não publicado, CLI).
if [ -z "$url" ]; then
  api="$(curl -fsSL "https://api.github.com/repos/${RELEASES_REPO}/releases/latest" 2>/dev/null || true)"
  url="$(printf '%s' "$api" | grep -oE "https://github.com/[^\"]+/releases/download/[^\"]+/sldz-code-linux-x64[^\"]*\\.tar\\.gz" | head -n1 || true)"
  if [ -n "$url" ]; then mode="desktop"; fi
  if [ -z "$url" ]; then
    url="$(printf '%s' "$api" | grep -oE "https://github.com/[^\"]+/releases/download/[^\"]+/sldz-code-cli-linux-x64[^\"]*\\.tar\\.gz" | head -n1 || true)"
    if [ -n "$url" ]; then mode="cli"; fi
  fi
fi

if [ -z "$url" ]; then
  echo "Nenhum pacote Linux encontrado em https://github.com/${RELEASES_REPO}/releases" >&2
  exit 1
fi
if [ -z "$version" ]; then
  version="${url##*/}"
  version="${version#sldz-code-}"
  version="${version#cli-}"
  version="${version#linux-x64-}"
  version="${version%.tar.gz}"
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Baixando ${url##*/}..."
curl -fL "$url" -o "$tmp/pkg.tar.gz"
if [ -n "$sha256" ] && command -v sha256sum >/dev/null 2>&1; then
  got="$(sha256sum "$tmp/pkg.tar.gz" | awk '{print $1}')"
  if [ "${got,,}" != "${sha256,,}" ]; then
    echo "SHA-256 não confere (esperado $sha256, obtido $got)." >&2
    exit 1
  fi
fi
mkdir -p "$tmp/unpack"
tar --no-same-owner -xf "$tmp/pkg.tar.gz" -C "$tmp/unpack"

if [ "$mode" = "desktop" ] && [ -f "$tmp/unpack/opencode-desktop" ]; then
  chmod 755 "$tmp/unpack/opencode-desktop"
  printf '%s\n' "${version:-unknown}" > "$tmp/unpack/.sldz-code-install"
  printf '%s\n' "$FEED_URL" > "$tmp/unpack/sldz-update-feed.txt"
  mkdir -p "$(dirname "$INSTALL_DIR")"
  old="${INSTALL_DIR}.old-$$"
  if [ -e "$INSTALL_DIR" ]; then
    rm -rf "$old"
    mv "$INSTALL_DIR" "$old"
    if ! mv "$tmp/unpack" "$INSTALL_DIR"; then
      mv "$old" "$INSTALL_DIR" || true
      exit 1
    fi
    rm -rf "$old"
  else
    mv "$tmp/unpack" "$INSTALL_DIR"
  fi

  mkdir -p "$BIN_DIR" "$APP_DIR" "$ICON_DIR/512x512/apps" "$ICON_DIR/128x128/apps"
  # Write the launcher aside and rename it into place: opening the installed path for write
  # fails with ETXTBSY ("text file busy") while an older sldz-code process is still running,
  # and rename(2) replaces it cleanly regardless.
  cat > "$tmp/launcher" <<EOF
#!/usr/bin/env bash
exec "${INSTALL_DIR}/opencode-desktop" "\$@"
EOF
  chmod 755 "$tmp/launcher"
  mv -f "$tmp/launcher" "$BIN_DIR/sldz-code" 2>/dev/null || {
    rm -f "$BIN_DIR/sldz-code"
    cp "$tmp/launcher" "$BIN_DIR/sldz-code" && chmod 755 "$BIN_DIR/sldz-code"
  }

  icon="utilities-terminal"
  for candidate in "$INSTALL_DIR/icon.png" "$INSTALL_DIR/icon-512.png" "$INSTALL_DIR/resources/icon.png"; do
    if [ -f "$candidate" ]; then
      install -Dm644 "$candidate" "$ICON_DIR/512x512/apps/sldz-code.png"
      icon="sldz-code"
      break
    fi
  done
  if [ -f "$INSTALL_DIR/128x128.png" ]; then
    install -Dm644 "$INSTALL_DIR/128x128.png" "$ICON_DIR/128x128/apps/sldz-code.png"
  fi

  cat > "$APP_DIR/sldz-code.desktop" <<EOF
[Desktop Entry]
Name=Sldz Code
GenericName=AI Coding & Chat Studio
Comment=Sldz Code — AI coding, Chat e Cloudflare WARP WireGuard
Exec=${INSTALL_DIR}/opencode-desktop %U
Icon=${icon}
Terminal=false
Type=Application
Categories=Development;IDE;Utility;
Keywords=AI;Code;Chat;Sldz;WARP;
StartupWMClass=Sldz Code
MimeType=x-scheme-handler/opencode-rune;
EOF
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true

  ensure_desktop_runtime
  ensure_ip_tools

  echo ""
  echo "Sldz Code instalado em $INSTALL_DIR"
  echo "Atualizações automáticas: $FEED_URL"
  echo "Abra pelo menu de apps ou rode: sldz-code"
  path_tip
else
  # CLI (por enquanto só ela está publicada nos Releases).
  cli="$(find "$tmp/unpack" -type f \( -name opencode -o -name opencode-cli -o -name sldz-code \) | head -n1 || true)"
  if [ -z "$cli" ]; then
    echo "O pacote baixado não contém executável reconhecido." >&2
    ls -la "$tmp/unpack" >&2
    exit 1
  fi
  mkdir -p "$BIN_DIR"
  install -m755 "$cli" "$tmp/sldz-cli"
  mv -f "$tmp/sldz-cli" "$BIN_DIR/sldz-code" 2>/dev/null || {
    rm -f "$BIN_DIR/sldz-code"
    cp "$tmp/sldz-cli" "$BIN_DIR/sldz-code" && chmod 755 "$BIN_DIR/sldz-code"
  }
  echo ""
  echo "Sldz Code CLI instalado em $BIN_DIR/sldz-code (versão ${version:-desconhecida})."
  echo "O app desktop Linux ainda não está publicado nos Releases; quando estiver, rode este instalador de novo."
  path_tip
fi
