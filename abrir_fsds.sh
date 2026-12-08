#!/usr/bin/env bash
# abrir_fsds.sh: abre o simulador FSDS v2.2.0 com o settings.json do projeto.
#
# O FSDS le primeiro o settings.json da pasta de onde e aberto. Por isso este
# script copia config/settings.json para dentro de fsds-v2.2.0-linux/ (o zip
# traz um settings.json diferente), entra nela e so entao abre o simulador.
# Argumentos extras vao direto para o FSDS.sh.
set -euo pipefail

ENGINE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FSDS_DIR="$ENGINE/fsds-v2.2.0-linux"

[ -x "$FSDS_DIR/FSDS.sh" ] || {
  echo "ERRO: $FSDS_DIR/FSDS.sh nao encontrado. Rode antes: $ENGINE/instalar.sh --so-fsds" >&2
  exit 1
}

cp "$ENGINE/config/settings.json" "$FSDS_DIR/settings.json"
cd "$FSDS_DIR"
exec ./FSDS.sh -windowed "$@"
