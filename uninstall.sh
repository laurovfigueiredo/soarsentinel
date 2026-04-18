#!/bin/bash
# ============================================================
# SOAR Platform - DESINSTALAÇÃO COMPLETA
# Remove absolutamente tudo relacionado à instalação anterior
# ============================================================
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
log()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
info() { echo -e "${RED}[x]${NC} $1"; }

echo ""
echo "╔══════════════════════════════════════════╗"
echo "║    SOAR Platform — Desinstalação Total   ║"
echo "╚══════════════════════════════════════════╝"
echo ""

# 1. Parar e remover serviços systemd
for svc in soar soar-backend soar-frontend soar-platform; do
    if systemctl list-units --full -all 2>/dev/null | grep -q "$svc"; then
        systemctl stop "$svc"   2>/dev/null || true
        systemctl disable "$svc" 2>/dev/null || true
        rm -f "/etc/systemd/system/${svc}.service"
        log "Serviço $svc removido"
    fi
done
systemctl daemon-reload 2>/dev/null || true

# 2. Matar processos nas portas usadas pelo SOAR
for port in 5173 55050 4173; do
    pid=$(lsof -ti tcp:$port 2>/dev/null || true)
    if [ -n "$pid" ]; then
        kill -9 $pid 2>/dev/null || true
        log "Processo na porta $port encerrado (PID $pid)"
    fi
done

# 3. Matar processos pelo nome
pkill -f "app.py"        2>/dev/null || true
pkill -f "soar"          2>/dev/null || true
pkill -f "vite.*5173"    2>/dev/null || true
log "Processos SOAR encerrados"

# 4. Remover diretórios de instalação (todos os locais possíveis)
for dir in \
    /opt/soar \
    /opt/soar-platform \
    /home/*/soar \
    /home/*/soar-* \
    /root/soar \
    /root/soar-* \
    /var/www/soar \
    /srv/soar; do
    for d in $dir; do
        if [ -d "$d" ]; then
            rm -rf "$d"
            log "Diretório removido: $d"
        fi
    done
done

# 5. Remover banco de dados SQLite
for db in /opt/soar/soar.db /tmp/soar.db /var/lib/soar/soar.db; do
    if [ -f "$db" ]; then
        rm -f "$db"
        log "Banco removido: $db"
    fi
done

# 6. Remover logs
rm -f /var/log/soar*.log /tmp/soar*.log
log "Logs removidos"

# 7. Remover arquivos de configuração
rm -f /etc/soar.conf /etc/soar/*.conf
log "Configurações removidas"

echo ""
echo -e "${GREEN}✅ Desinstalação concluída! Sistema limpo.${NC}"
echo ""
