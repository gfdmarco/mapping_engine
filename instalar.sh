#!/usr/bin/env bash
# instalar.sh: prepara o PC para rodar o mapping_cartographer com o simulador FSDS.
#
#   ./instalar.sh             instalacao completa (apt, pip, correcao do tornado, FSDS)
#   ./instalar.sh --so-fsds   so baixa e confere o simulador FSDS v2.2.0
#   ./instalar.sh --simular   faz as checagens, mostra o que faria e sai sem mudar nada
#
# Pode ser rodado de novo: cada passo confere antes de agir.
# Usa sudo apenas para o apt. O pip instala com --user.
set -euo pipefail

ENGINE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

FSDS_VER="v2.2.0"
FSDS_NOME="fsds-${FSDS_VER}-linux"
FSDS_DIR="$ENGINE/$FSDS_NOME"
ZIP_URL="https://github.com/FS-Driverless/Formula-Student-Driverless-Simulator/releases/download/${FSDS_VER}/${FSDS_NOME}.zip"
ZIP_BYTES=515518240
ZIP_SHA256="8e268afaf0dd17e7169817bc402c7ffa9b6aa497b7271d5605b6b67d3339045d"
DL_DIR="$ENGINE/.download"
ZIP="$DL_DIR/$FSDS_NOME.zip"

APT_PACOTES=(
  ros-humble-cartographer ros-humble-cartographer-ros
  ros-humble-tf2-ros ros-humble-tf2-tools
  ros-humble-ros2bag ros-humble-rosbag2-storage-default-plugins
  ros-humble-rviz2
  python3-pip python3-tk python3-colcon-common-extensions
  cmake g++ git unzip curl libvulkan1
)

# --- mensagens ---------------------------------------------------------------
info()  { printf '%s\n' "$*"; }
aviso() { printf 'AVISO: %s\n' "$*" >&2; }
erro()  { printf 'ERRO: %s\n' "$*" >&2; exit 1; }

uso() {
  sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# --- opcoes ------------------------------------------------------------------
SO_FSDS=0
SIMULAR=0
for arg in "$@"; do
  case "$arg" in
    --so-fsds) SO_FSDS=1 ;;
    --simular) SIMULAR=1 ;;
    -h|--help) uso; exit 0 ;;
    *) uso >&2; erro "opcao desconhecida: $arg" ;;
  esac
done

[ "$(id -u)" -ne 0 ] || erro "nao rode como root: o script chama sudo sozinho, so para o apt"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# python fora da pasta atual, para um arquivo .py local nao ser importado no lugar do pacote
py() { (cd / && python3 "$@"); }

livre_gb() { df -Pk "$1" | awk 'NR==2 {print int($4 / 1048576)}'; }

pacote_instalado() {
  local s
  s="$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)"
  [ "$s" = "install ok installed" ]
}

# --- conferencias do FSDS ----------------------------------------------------
zip_confere() {
  local f="$1"
  [ -f "$f" ] || return 1
  [ "$(stat -c %s "$f")" = "$ZIP_BYTES" ] || return 1
  [ "$(sha256sum "$f" | cut -d' ' -f1)" = "$ZIP_SHA256" ]
}

fsds_confere() {
  (cd "$ENGINE" && sha256sum --quiet -c SHA256SUMS) >/dev/null 2>&1
}

# =============================================================================
# Fase A: checagens (nao muda nada)
# =============================================================================
info "== mapping_engine: checagens =="

AVISOS=()

# 1. sistema
if [ "$SO_FSDS" -eq 0 ]; then
  SO_ID="$( . /etc/os-release && echo "${ID:-?} ${VERSION_ID:-?}")"
  if [ "$SO_ID" != "ubuntu 22.04" ]; then
    AVISOS+=("sistema e '$SO_ID'; o projeto foi testado no Ubuntu 22.04 (ROS 2 Humble)")
  fi
fi

# 2. driver NVIDIA (so avisa; o driver nao e instalado aqui)
if command -v nvidia-smi >/dev/null 2>&1; then
  CUDA_DRV="$(nvidia-smi 2>/dev/null | grep -oE 'CUDA Version: [0-9]+' | grep -oE '[0-9]+$' || true)"
  if [ -z "$CUDA_DRV" ]; then
    AVISOS+=("nvidia-smi nao respondeu; confira o driver NVIDIA")
  elif [ "$CUDA_DRV" -lt 13 ]; then
    AVISOS+=("o driver NVIDIA suporta CUDA $CUDA_DRV; o torch 2.13.0 pede CUDA 13 (driver 580 ou mais novo)")
  fi
else
  AVISOS+=("nvidia-smi nao encontrado: sem driver NVIDIA o simulador e o YOLO ficam lentos ou nao abrem")
fi

# 3. ferramentas basicas do download
FALTA_FERR=()
for c in curl unzip sha256sum; do
  command -v "$c" >/dev/null 2>&1 || FALTA_FERR+=("$c")
done

# 4. FSDS
PRECISA_FSDS=0
if [ -d "$FSDS_DIR" ]; then
  fsds_confere || erro "$FSDS_DIR existe, mas os arquivos nao conferem com o SHA256SUMS. Apague essa pasta e rode de novo."
else
  PRECISA_FSDS=1
fi

APT_FALTA=()
PIP_FALTA=()
PRECISA_REPO_ROS=0
PRECISA_ROS=0
PRECISA_TORCH=0
TORNADO="nao"   # nao | sim | depois

if [ "$SO_FSDS" -eq 1 ]; then
  if [ "${#FALTA_FERR[@]}" -gt 0 ] && [ "$PRECISA_FSDS" -eq 1 ]; then
    erro "faltam: ${FALTA_FERR[*]}. Instale com: sudo apt-get install ${FALTA_FERR[*]/sha256sum/coreutils}"
  fi
  pacote_instalado libvulkan1 || AVISOS+=("libvulkan1 nao esta instalado; o FSDS precisa dele para abrir (sudo apt-get install libvulkan1)")
else
  # 5. apt
  if [ ! -f /opt/ros/humble/setup.bash ]; then
    PRECISA_ROS=1
    pacote_instalado ros-humble-ros-base || APT_FALTA+=(ros-humble-ros-base)
    if ! grep -rqs "packages.ros.org" /etc/apt/sources.list /etc/apt/sources.list.d/; then
      PRECISA_REPO_ROS=1
    fi
  fi
  for p in "${APT_PACOTES[@]}"; do
    pacote_instalado "$p" || APT_FALTA+=("$p")
  done

  # 6. pip: compara cada nome==versao do requirements.txt com o instalado
  if command -v python3 >/dev/null 2>&1; then
    mapfile -t PIP_FALTA < <(py - "$ENGINE/requirements.txt" <<'PY'
import sys
from importlib import metadata
for linha in open(sys.argv[1]):
    linha = linha.split("#", 1)[0].strip()
    if not linha:
        continue
    nome, versao = linha.split("==")
    try:
        inst = metadata.version(nome)
    except metadata.PackageNotFoundError:
        inst = None
    if inst != versao:
        print(f"{nome}=={versao}" + (f"  (instalado: {inst})" if inst else ""))
PY
    )
  else
    erro "python3 nao encontrado"
  fi
  for l in "${PIP_FALTA[@]}"; do
    case "$l" in torch==*) PRECISA_TORCH=1 ;; esac
  done

  # 7. tornado: so corrige se o cliente do FSDS nao importa
  if ! py -c "import msgpackrpc" >/dev/null 2>&1; then
    TORNADO="sim"
    for l in "${PIP_FALTA[@]}"; do
      case "$l" in msgpack-rpc-python==*|msgpack-python==*|tornado==*) TORNADO="depois" ;; esac
    done
  fi
fi

# --- resumo ------------------------------------------------------------------
info ""
for a in "${AVISOS[@]}"; do aviso "$a"; done
[ "${#AVISOS[@]}" -eq 0 ] || info ""

TEM_TAREFA=0
info "== O que sera feito =="
if [ "$PRECISA_REPO_ROS" -eq 1 ]; then
  TEM_TAREFA=1
  info "- adicionar o repositorio apt do ROS 2 (pacote ros2-apt-source, com sudo apt)"
fi
if [ "${#APT_FALTA[@]}" -gt 0 ]; then
  TEM_TAREFA=1
  info "- apt (com sudo): ${APT_FALTA[*]}"
fi
if [ "${#PIP_FALTA[@]}" -gt 0 ]; then
  TEM_TAREFA=1
  info "- pip --user:"
  printf '    %s\n' "${PIP_FALTA[@]}"
fi
case "$TORNADO" in
  sim)    TEM_TAREFA=1; info "- corrigir o httputil.py do tornado (import msgpackrpc falha), com backup antes" ;;
  depois) TEM_TAREFA=1; info "- conferir o import msgpackrpc depois do pip e, se falhar, corrigir o tornado com backup antes" ;;
esac
if [ "$PRECISA_FSDS" -eq 1 ]; then
  TEM_TAREFA=1
  info "- baixar o FSDS $FSDS_VER (515 MB) de"
  info "    $ZIP_URL"
  info "  e extrair em $FSDS_DIR"
fi

if [ "$TEM_TAREFA" -eq 0 ]; then
  info ""
  info "Nada a fazer: tudo instalado e conferido."
  exit 0
fi

# --- espaco em disco (so quando ha o que fazer) ---
if [ "$SO_FSDS" -eq 1 ]; then
  PRECISA_GB=3
elif [ "$PRECISA_TORCH" -eq 1 ] || [ "$PRECISA_ROS" -eq 1 ]; then
  PRECISA_GB=15
else
  PRECISA_GB=5
fi
LOCAIS=("$ENGINE")
[ "$SO_FSDS" -eq 1 ] || LOCAIS+=("$HOME")
for d in "${LOCAIS[@]}"; do
  g="$(livre_gb "$d")"
  [ "$g" -ge "$PRECISA_GB" ] || erro "$d tem ${g} GB livres; precisa de pelo menos ${PRECISA_GB} GB"
done
info "- espaco livre conferido: pelo menos ${PRECISA_GB} GB em: ${LOCAIS[*]}"

if [ "$SIMULAR" -eq 1 ]; then
  info ""
  info "--simular: nada foi alterado."
  exit 0
fi

info ""
resp=""
read -r -p "Continuar? [s/N] " resp || resp=""
case "$resp" in
  s|S|sim|Sim|SIM) ;;
  *) info "Cancelado. Nada foi alterado."; exit 1 ;;
esac

# =============================================================================
# Fase B: execucao
# =============================================================================

adicionar_repo_ros() {
  if ! grep -rqsE '^deb .*\buniverse\b|^Components:.*\buniverse\b' /etc/apt/sources.list /etc/apt/sources.list.d/; then
    erro "o repositorio 'universe' do Ubuntu nao esta ativo. Ative com:
    sudo add-apt-repository universe
e rode este script de novo."
  fi
  local tag codinome deb
  tag="$(curl -fsSL https://api.github.com/repos/ros-infrastructure/ros-apt-source/releases/latest \
        | grep -m1 '"tag_name"' | sed -E 's/.*"tag_name": *"([^"]+)".*/\1/')"
  [ -n "$tag" ] || erro "nao consegui descobrir a versao do ros2-apt-source no GitHub"
  codinome="$( . /etc/os-release && echo "${UBUNTU_CODENAME:-${VERSION_CODENAME}}")"
  deb="$TMP/ros2-apt-source_${tag}.${codinome}_all.deb"
  curl -fL --retry 3 -o "$deb" \
    "https://github.com/ros-infrastructure/ros-apt-source/releases/download/${tag}/ros2-apt-source_${tag}.${codinome}_all.deb"
  chmod a+rx "$TMP"
  chmod a+r "$deb"
  sudo apt-get install -y "$deb"
}

corrigir_tornado() {
  local dir arq bak
  dir="$(py -c "import importlib.util as u, os; print(os.path.dirname(u.find_spec('tornado').origin))")" \
    || erro "o tornado nao esta instalado"
  arq="$dir/httputil.py"
  bak="$arq.orig-mapping_engine"
  [ -f "$arq" ] || erro "nao encontrei $arq"
  [ -w "$arq" ] || erro "sem permissao para escrever em $arq. Instale o tornado com 'pip install --user' ou corrija o arquivo a mao."
  if [ ! -e "$bak" ]; then
    cp -p "$arq" "$bak"
    info "backup: $bak"
  else
    info "backup ja existe, mantido: $bak"
  fi
  # msgpack-rpc-python puxa o tornado 4.5.3, que usa collections.MutableMapping
  # (removido no Python 3.10): troca por collections.abc
  sed -i 's/collections\.MutableMapping/collections.abc.MutableMapping/g; s/^import collections$/import collections\nimport collections.abc/' "$arq"
  if ! py -c "import msgpackrpc" >/dev/null 2>&1; then
    cp -p "$bak" "$arq"
    erro "import msgpackrpc continua falhando depois da correcao; $arq foi restaurado do backup"
  fi
  info "tornado corrigido: import msgpackrpc ok"
}

baixar_fsds() {
  mkdir -p "$DL_DIR"
  if zip_confere "$ZIP"; then
    info "zip ja baixado e conferido: $ZIP"
  else
    rm -f "$ZIP" "$ZIP.part"
    info "baixando $ZIP_URL"
    curl -fL --retry 3 --progress-bar -o "$ZIP.part" "$ZIP_URL"
    if ! zip_confere "$ZIP.part"; then
      rm -f "$ZIP.part"
      erro "o zip baixado nao confere (esperado: $ZIP_BYTES bytes, sha256 $ZIP_SHA256)"
    fi
    mv "$ZIP.part" "$ZIP"
  fi

  # o zip nao tem pasta raiz: extrai numa pasta temporaria e so move no fim
  rm -rf "$FSDS_DIR.tmp"
  mkdir "$FSDS_DIR.tmp"
  unzip -q "$ZIP" -d "$FSDS_DIR.tmp"
  [ -f "$FSDS_DIR.tmp/FSDS.sh" ] || erro "o zip nao tem FSDS.sh na raiz; extracao mantida em $FSDS_DIR.tmp"
  chmod +x "$FSDS_DIR.tmp/FSDS.sh" "$FSDS_DIR.tmp/FSOnline/Binaries/Linux/Blocks"

  sed "s#  $FSDS_NOME/#  $FSDS_NOME.tmp/#" "$ENGINE/SHA256SUMS" > "$TMP/sums"
  (cd "$ENGINE" && sha256sum -c "$TMP/sums") \
    || erro "os arquivos extraidos nao conferem com o SHA256SUMS; extracao mantida em $FSDS_DIR.tmp"

  mv "$FSDS_DIR.tmp" "$FSDS_DIR"
  rm -f "$ZIP"
  rmdir "$DL_DIR" 2>/dev/null || true
  info "FSDS extraido em $FSDS_DIR"
}

if [ "$PRECISA_REPO_ROS" -eq 1 ]; then
  info "== repositorio ROS 2 =="
  adicionar_repo_ros
fi

if [ "${#APT_FALTA[@]}" -gt 0 ]; then
  info "== apt =="
  sudo apt-get update
  sudo apt-get install -y "${APT_FALTA[@]}"
fi

if [ "${#PIP_FALTA[@]}" -gt 0 ]; then
  info "== pip =="
  py -m pip install --user -r "$ENGINE/requirements.txt"
fi

if [ "$TORNADO" != "nao" ]; then
  if py -c "import msgpackrpc" >/dev/null 2>&1; then
    info "import msgpackrpc ok: tornado sem correcao"
  else
    info "== correcao do tornado =="
    corrigir_tornado
  fi
fi

if [ "$PRECISA_FSDS" -eq 1 ]; then
  info "== FSDS $FSDS_VER =="
  baixar_fsds
fi

if [ -d "$FSDS_DIR" ]; then
  (cd "$ENGINE" && sha256sum -c SHA256SUMS)
fi

info ""
info "Pronto. Para abrir o simulador: $ENGINE/abrir_fsds.sh"
