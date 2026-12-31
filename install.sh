#!/bin/bash
#
# install.sh — Instalador automático do driver AIC8800D80 (WiFi 6)
#
# Placas compatíveis:
#   - Fenvi AX900 (PCIe, a69c:8d80)
#   - UGREEN AX900 (PCIe, a69c:8d80)
#   - Qualquer placa com chipset AIC8800D80 em slot PCIe
#
# Testado em: Fedora 45 (kernel 7.2.11)
# Funciona em: Fedora 40+, RHEL 9+, Arch, openSUSE (kernel ≥ 6.4)
#
# Uso:
#   sudo bash install.sh
#
# Desinstalar:
#   sudo bash install.sh --uninstall
#
# Autor: Souza
# Licença: MIT
#

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${CYAN}[INFO]${NC} $1"; }
ok()    { echo -e "${GREEN}[OK]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
fail()  { echo -e "${RED}[ERRO]${NC} $1" >&2; exit 1; }

banner() {
    echo ""
    echo -e "${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BOLD}║${NC}   AIC8800D80 PCIe WiFi 6 — Instalador Automático (DKMS)       ${BOLD}║${NC}"
    echo -e "${BOLD}║${NC}   Fenvi AX900 / UGREEN AX900 / similares                      ${BOLD}║${NC}"
    echo -e "${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

uninstall() {
    banner
    info "Removendo driver AIC8800D80..."

    local VER
    VER=$(dkms status 2>/dev/null | grep 'aic8800' | awk '{print $2}' | head -1 || true)
    if [ -n "$VER" ]; then
        dkms remove "aic8800/$VER" --all 2>/dev/null || true
        ok "Módulo DKMS aic8800/$VER removido."
    fi

    rmmod aic_btusb 2>/dev/null || true
    rmmod aic8800D80_fdrv 2>/dev/null || true

    rm -rf /lib/firmware/aic8800D80
    rm -rf /lib/firmware/aic8800D80X2
    ok "Firmware removido."

    rm -f /etc/udev/rules.d/99-aic8800-pcie-bt.rules 2>/dev/null
    rm -f /usr/local/libexec/aic8800-pcie-bt-bind.sh 2>/dev/null
    udevadm control --reload-rules 2>/dev/null || true

    rm -rf ~/fenvi-aic8800d80-linux-driver 2>/dev/null

    ok "Desinstalação concluída. Reinicie para efeito total."
    exit 0
}

[ "${1:-}" = "--uninstall" ] && uninstall

banner

if [ "$EUID" -ne 0 ]; then
    fail "Execute com sudo: sudo bash $0"
fi

info "Verificando hardware..."

PCI_ID=$(lspci 2>/dev/null | grep -i "a69c:8d80" || true)
if [ -z "$PCI_ID" ]; then
    warn "PCIe a69c:8d80 NÃO detectado."
    echo ""
    echo "  Dispositivos de rede PCIe encontrados:"
    lspci | grep -i "network" || echo "  (nenhum)"
    echo ""
    read -rp "  Deseja continuar mesmo assim? [s/N] " CONFIRM
    [ "$CONFIRM" = "s" ] || exit 0
else
    ok "Placa detectada: $PCI_ID"
fi

KERNEL=$(uname -r)
info "Kernel: $KERNEL"

info "Instalando dependências..."

if command -v dnf &>/dev/null; then
    dnf install -y dkms gcc make git "kernel-devel-$KERNEL"
elif command -v apt &>/dev/null; then
    apt update -qq
    apt install -y dkms build-essential linux-headers-"$KERNEL" git
elif command -v pacman &>/dev/null; then
    pacman -S --noconfirm dkms base-devel git linux-headers
elif command -v zypper &>/dev/null; then
    zypper install -y dkms gcc make git kernel-devel
else
    fail "Gerenciador de pacotes não reconhecido."
fi

ok "Dependências instaladas."

DRIVER_DIR="$HOME/fenvi-aic8800d80-linux-driver"
REPO_URL="https://github.com/dvd-castro/fenvi-aic8800d80-linux-driver.git"

if [ -d "$DRIVER_DIR/.git" ]; then
    info "Repositório já existe, atualizando..."
    cd "$DRIVER_DIR"
    git pull --ff-only
else
    info "Clonando repositório..."
    git clone --depth 1 "$REPO_URL" "$DRIVER_DIR"
    cd "$DRIVER_DIR"
fi

if [ -d "fw/aic8800D80" ]; then
    info "Instalando firmware em /lib/firmware/aic8800D80..."
    mkdir -p /lib/firmware/aic8800D80 /lib/firmware/aic8800D80X2
    cp -r fw/aic8800D80/* /lib/firmware/aic8800D80/ 2>/dev/null || true
    cp -r fw/aic8800D80X2/* /lib/firmware/aic8800D80X2/ 2>/dev/null || true
    ok "Firmware instalado."
elif [ -d /lib/firmware/aic8800D80 ]; then
    ok "Firmware já presente em /lib/firmware/aic8800D80."
else
    warn "Firmware não encontrado. O driver pode não funcionar sem ele."
fi

info "Compilando e instalando via DKMS (pode levar 1-2 min)..."

if [ -f "scripts/install.sh" ]; then
    chmod +x scripts/install.sh
    ./scripts/install.sh
else
    fail "scripts/install.sh não encontrado no repositório."
fi

info "Carregando módulos..."
modprobe cfg80211 2>/dev/null || true
modprobe aic8800D80_fdrv
modprobe aic_btusb 2>/dev/null || true
sleep 3

echo ""
echo -e "${BOLD}══════════════════════════════════════════${NC}"
echo -e "${BOLD}  RESULTADO${NC}"
echo -e "${BOLD}══════════════════════════════════════════${NC}"
echo ""

echo -e "  ${CYAN}Módulos:${NC}"
lsmod | grep -E 'aic8800D80_fdrv|aic_btusb' | sed 's/^/    /' || warn "    Módulos NÃO carregados!"
echo ""

echo -e "  ${CYAN}Interface WiFi:${NC}"
ip link show | grep -E '^[0-9]+:.*wlp' | sed 's/^/    /' || warn "    Interface NÃO encontrada!"
echo ""

echo -e "  ${CYAN}Redes detectadas:${NC}"
nmcli device wifi list 2>/dev/null | head -10 | sed 's/^/    /' || warn "    Nenhuma rede detectada."
echo ""

echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║                    INSTALAÇÃO CONCLUÍDA!                       ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "  Para conectar:"
echo '    nmcli device wifi connect "NOME_DA_REDE" password "SENHA"'
echo ""
echo "  Para verificar internet:"
echo "    ping -c 3 8.8.8.8"
echo ""
echo "  O driver está em DKMS — recompila automaticamente"
echo "  a cada update de kernel. Não precisa fazer nada."
echo ""
echo "  Para desinstalar:"
echo "    sudo bash $0 --uninstall"
echo ""   
