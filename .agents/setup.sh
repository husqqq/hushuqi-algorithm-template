#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Ensure non-interactive bash shells (using BASH_ENV=~/.bashrc) read exports without early return.
if [ -f "$HOME/.bashrc" ]; then
  sed -i '/case \$- in/,/esac/d' "$HOME/.bashrc" 2>/dev/null || true
fi

# Install Pandoc, XeLaTeX, required TeX Live packages, and Latin Modern fonts if missing.
APT_PKGS=(
  pandoc
  texlive-xetex
  texlive-lang-chinese
  texlive-latex-recommended
  texlive-latex-extra
  texlive-fonts-recommended
  texlive-pictures
  texlive-science
  texlive-plain-generic
  lmodern
  fonts-lmodern
)

MISSING_PKGS=()
for pkg in "${APT_PKGS[@]}"; do
  if ! dpkg -s "$pkg" >/dev/null 2>&1; then
    MISSING_PKGS+=("$pkg")
  fi
done

if [ "${#MISSING_PKGS[@]}" -gt 0 ]; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get update
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${MISSING_PKGS[@]}"
fi

# Install missing Python dependencies (pypdf for PDF checks/splitting, mpmath for binomial tests).
python3 -c 'import pypdf, mpmath' >/dev/null 2>&1 || \
  python3 -m pip install --no-input --quiet pypdf mpmath

# Install exact fonts required by hushuqi算法竞赛模板/book/head.tex.
FONT_DIR="$HOME/.local/share/fonts/hushuqi-template"
TEXMF_TTF="$HOME/texmf/fonts/truetype/hushuqi-template"
TEXMF_OTF="$HOME/texmf/fonts/opentype/hushuqi-template"
mkdir -p "$FONT_DIR" "$TEXMF_TTF" "$TEXMF_OTF"

FONTS_UPDATED=0
if [ ! -f "$FONT_DIR/NotoSerifSC-VF.ttf" ]; then
  curl -fsSL -o "$FONT_DIR/NotoSerifSC-VF.ttf.tmp" \
    "https://raw.githubusercontent.com/notofonts/noto-cjk/main/Serif/Variable/TTF/Subset/NotoSerifSC-VF.ttf"
  mv -f "$FONT_DIR/NotoSerifSC-VF.ttf.tmp" "$FONT_DIR/NotoSerifSC-VF.ttf"
  FONTS_UPDATED=1
fi

if [ ! -f "$FONT_DIR/NotoSansSC-VF.ttf" ]; then
  curl -fsSL -o "$FONT_DIR/NotoSansSC-VF.ttf.tmp" \
    "https://raw.githubusercontent.com/notofonts/noto-cjk/main/Sans/Variable/TTF/Subset/NotoSansSC-VF.ttf"
  mv -f "$FONT_DIR/NotoSansSC-VF.ttf.tmp" "$FONT_DIR/NotoSansSC-VF.ttf"
  FONTS_UPDATED=1
fi

if [ ! -f "$FONT_DIR/CascadiaCode-SemiLight.otf" ] || [ ! -f "$FONT_DIR/CascadiaCode-SemiLightItalic.otf" ]; then
  python3 - "$FONT_DIR" <<'PY'
import io
import pathlib
import sys
import urllib.request
import zipfile

font_dir = pathlib.Path(sys.argv[1])
url = "https://github.com/microsoft/cascadia-code/releases/download/v2407.24/CascadiaCode-2407.24.zip"
data = urllib.request.urlopen(url, timeout=60).read()
with zipfile.ZipFile(io.BytesIO(data)) as archive:
    for name in archive.namelist():
        if name.startswith("otf/static/CascadiaCode-") and name.endswith(".otf"):
            target = font_dir / pathlib.PurePosixPath(name).name
            tmp = target.with_suffix(".otf.tmp")
            tmp.write_bytes(archive.read(name))
            tmp.replace(target)
PY
  FONTS_UPDATED=1
fi

for f in "$FONT_DIR"/*.ttf; do
  [ -e "$f" ] && ln -sfn "$f" "$TEXMF_TTF/$(basename "$f")"
done
for f in "$FONT_DIR"/*.otf; do
  [ -e "$f" ] && ln -sfn "$f" "$TEXMF_OTF/$(basename "$f")"
done

FC_LIST_OUT="$(fc-list)"
if [ "$FONTS_UPDATED" -eq 1 ] || \
   ! grep -q "NotoSerifSC-VF.ttf" <<<"$FC_LIST_OUT" || \
   ! grep -q "CascadiaCode-SemiLight.otf" <<<"$FC_LIST_OUT"; then
  fc-cache -f "$HOME/.local/share/fonts"
fi

# Set up pinned official library-checker-problems repository for verify_local.py.
MANIFEST="$REPO_ROOT/library-checker-template-solutions/manifest.json"
if [ -f "$MANIFEST" ]; then
  LC_DIR="$REPO_ROOT/library-checker-template-solutions/.local/library-checker-problems"
  LC_COMMIT="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["official_repository"]["commit"])' "$MANIFEST")"
  if [ ! -d "$LC_DIR/.git" ]; then
    mkdir -p "$(dirname "$LC_DIR")"
    git init "$LC_DIR"
    git -C "$LC_DIR" remote add origin https://github.com/yosupo06/library-checker-problems.git
  fi
  CUR_HEAD="$(git -C "$LC_DIR" rev-parse HEAD 2>/dev/null || true)"
  if [ "$CUR_HEAD" != "$LC_COMMIT" ]; then
    git -C "$LC_DIR" fetch --depth 1 origin "$LC_COMMIT"
    git -C "$LC_DIR" sparse-checkout set \
      big_integer common convolution data_structure enumerative_combinatorics \
      geo graph linear_algebra number_theory other polynomial sample \
      set_power_series string tree
    git -C "$LC_DIR" checkout --detach "$LC_COMMIT"
  fi
fi
