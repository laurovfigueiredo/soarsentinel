#!/bin/bash
# ============================================================
# SOAR Platform — Instalação Automática
# Ubuntu 24.04 LTS | Sem necessidade de credenciais
# ============================================================
set -e

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; RED='\033[0;31m'; NC='\033[0m'
log()   { echo -e "${GREEN}[✓]${NC} $1"; }
info()  { echo -e "${CYAN}[→]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; exit 1; }

INSTALL_DIR="/opt/soar"
FRONTEND_PORT=5173
BACKEND_PORT=55050
LOCAL_IP=$(hostname -I | awk '{print $1}')

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║      SOAR Platform — Instalação Automática  ║"
echo "║      Wazuh Integration · Sem credenciais    ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
info "IP detectado: $LOCAL_IP"
info "Frontend: http://$LOCAL_IP:$FRONTEND_PORT"
info "Backend:  http://$LOCAL_IP:$BACKEND_PORT"
echo ""

# ── 1. Verificar root ─────────────────────────────────────────────────────────
if [ "$EUID" -ne 0 ]; then
    error "Execute como root: sudo bash install.sh"
fi

# ── 2. Atualizar sistema e instalar dependências ──────────────────────────────
info "Instalando dependências do sistema..."
apt-get update -qq
apt-get install -y -qq curl python3 python3-pip nodejs npm lsof 2>/dev/null || true

# Verificar Node.js versão mínima (18+)
NODE_VER=$(node -v 2>/dev/null | sed 's/v//' | cut -d. -f1)
if [ -z "$NODE_VER" ] || [ "$NODE_VER" -lt 18 ]; then
    info "Instalando Node.js 20..."
    curl -fsSL https://deb.nodesource.com/setup_20.x | bash - -s -- -y 2>/dev/null
    apt-get install -y nodejs 2>/dev/null
fi
log "Node.js $(node -v) instalado"
log "Python $(python3 --version) instalado"

# ── 3. Criar diretório de instalação ─────────────────────────────────────────
info "Criando estrutura em $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"/{backend,frontend,db,logs}

# ── 4. Copiar arquivos do projeto ─────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
info "Copiando arquivos do projeto..."

# Backend
cp -r "$SCRIPT_DIR/backend/"* "$INSTALL_DIR/backend/"

# Frontend (arquivos fonte)
cp -r "$SCRIPT_DIR/src"            "$INSTALL_DIR/frontend/"
cp    "$SCRIPT_DIR/package.json"   "$INSTALL_DIR/frontend/"
cp    "$SCRIPT_DIR/vite.config.ts" "$INSTALL_DIR/frontend/"
cp    "$SCRIPT_DIR/tsconfig.json"  "$INSTALL_DIR/frontend/"
cp    "$SCRIPT_DIR/index.html"     "$INSTALL_DIR/frontend/"

log "Arquivos copiados"

# ── 5. Configurar .env do backend ────────────────────────────────────────────
info "Gerando configuração do backend..."
cat > "$INSTALL_DIR/backend/.env" << ENVEOF
# SOAR Platform — Configuração automática
WAZUH_URL=https://localhost:55000
WAZUH_API_USER=wazuh-wui
WAZUH_API_PASSWORD=wazuh-wui
OPENSEARCH_URL=http://localhost:9200
DB_PATH=$INSTALL_DIR/db/soar.db
ENVEOF
log "Configuração criada"

# ── 6. Instalar dependências Python ──────────────────────────────────────────
info "Instalando dependências Python..."
pip3 install flask==3.0.0 flask-cors==4.0.0 requests==2.31.0 urllib3==2.1.0 \
    --break-system-packages -q
log "Dependências Python instaladas"

# ── 7. Instalar dependências Node e fazer build do frontend ──────────────────
info "Instalando dependências Node.js (pode demorar alguns minutos)..."
cd "$INSTALL_DIR/frontend"

# Criar .env para o frontend apontar para o backend local
cat > .env.local << FRONTENV
VITE_API_URL=http://$LOCAL_IP:$BACKEND_PORT/api
FRONTENV

npm install --silent 2>/dev/null
log "Dependências Node instaladas"

info "Fazendo build do frontend..."
npm run build 2>/dev/null
log "Frontend compilado em $INSTALL_DIR/frontend/dist"

# ── 8. Instalar serve para servir o frontend ──────────────────────────────────
npm install -g serve --silent 2>/dev/null || true

# ── 9. Criar serviço systemd para o BACKEND ──────────────────────────────────
info "Criando serviço systemd para o backend..."
cat > /etc/systemd/system/soar-backend.service << SVCEOF
[Unit]
Description=SOAR Platform Backend
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR/backend
EnvironmentFile=$INSTALL_DIR/backend/.env
ExecStart=/usr/bin/python3 $INSTALL_DIR/backend/app.py
Restart=always
RestartSec=5
StandardOutput=append:$INSTALL_DIR/logs/backend.log
StandardError=append:$INSTALL_DIR/logs/backend.log

[Install]
WantedBy=multi-user.target
SVCEOF

# ── 10. Criar serviço systemd para o FRONTEND ────────────────────────────────
info "Criando serviço systemd para o frontend..."
cat > /etc/systemd/system/soar-frontend.service << SVCEOF
[Unit]
Description=SOAR Platform Frontend
After=network.target soar-backend.service

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR/frontend
ExecStart=/usr/bin/npx serve dist -l $FRONTEND_PORT --no-clipboard
Restart=always
RestartSec=5
StandardOutput=append:$INSTALL_DIR/logs/frontend.log
StandardError=append:$INSTALL_DIR/logs/frontend.log

[Install]
WantedBy=multi-user.target
SVCEOF

# ── 11. Habilitar e iniciar serviços ─────────────────────────────────────────
info "Iniciando serviços..."
systemctl daemon-reload
systemctl enable soar-backend soar-frontend
systemctl restart soar-backend
sleep 3
systemctl restart soar-frontend
sleep 2

# ── 12. Abrir firewall (se ufw ativo) ────────────────────────────────────────
if command -v ufw &>/dev/null && ufw status | grep -q "Status: active"; then
    ufw allow $FRONTEND_PORT/tcp comment "SOAR Frontend" 2>/dev/null || true
    ufw allow $BACKEND_PORT/tcp comment "SOAR Backend"  2>/dev/null || true
    log "Firewall liberado nas portas $FRONTEND_PORT e $BACKEND_PORT"
fi

# ── 13. Verificar status ──────────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║                 ✅ INSTALAÇÃO CONCLUÍDA                  ║"
echo "╠══════════════════════════════════════════════════════════╣"
printf "║  🌐 Acesse:  http://%-36s ║\n" "$LOCAL_IP:$FRONTEND_PORT"
echo "║  👤 Login:   qualquer usuário / qualquer senha           ║"
echo "║  🔒 Não é necessária nenhuma credencial!                 ║"
echo "╠══════════════════════════════════════════════════════════╣"
echo "║  Comandos úteis:                                         ║"
echo "║    sudo systemctl status soar-backend                    ║"
echo "║    sudo systemctl status soar-frontend                   ║"
printf "║    tail -f %-45s ║\n" "$INSTALL_DIR/logs/backend.log"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

# Mostrar status dos serviços
BACK_STATUS=$(systemctl is-active soar-backend 2>/dev/null || echo "inativo")
FRONT_STATUS=$(systemctl is-active soar-frontend 2>/dev/null || echo "inativo")
echo -e "  Backend:  ${GREEN}$BACK_STATUS${NC}"
echo -e "  Frontend: ${GREEN}$FRONT_STATUS${NC}"
echo ""
