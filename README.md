# 🛡️ SOAR Platform — Wazuh Integration

**Security Orchestration, Automation & Response** integrado ao Wazuh.

> ⚡ **Sem credenciais necessárias para o login** — qualquer usuário/senha funciona.

---

## 🗑️ Passo 1 — Desinstalar instalação anterior

```bash
# Baixar e executar o script de desinstalação
sudo bash uninstall.sh
```

---

## 📦 Passo 2 — Instalar via Git

```bash
# Clonar o repositório
git clone https://github.com/SEU_USUARIO/soar-platform.git
cd soar-platform

# Dar permissão e instalar
chmod +x install.sh uninstall.sh
sudo bash install.sh
```

---

## 🌐 Acessar a plataforma

Após a instalação, acesse no navegador:

```
http://IP_DO_SERVIDOR:5173
```

- **Usuário:** qualquer coisa (ex: `admin`)
- **Senha:** qualquer coisa (ex: `123`)
- Não há validação — o login é automático!

---

## ⚙️ Configurar credenciais do Wazuh (opcional)

Se quiser que a plataforma busque dados reais do Wazuh, edite:

```bash
sudo nano /opt/soar/backend/.env
```

```env
WAZUH_URL=https://localhost:55000
WAZUH_API_USER=wazuh-wui
WAZUH_API_PASSWORD=SUA_SENHA_AQUI
OPENSEARCH_URL=http://localhost:9200
```

Para descobrir os usuários da API do Wazuh:

```bash
sudo /var/ossec/framework/python/bin/python3 -c "
import sqlite3
conn = sqlite3.connect('/var/ossec/api/configuration/security/security.db')
print(conn.execute('SELECT id, username FROM users').fetchall())
"
```

Após editar, reinicie:

```bash
sudo systemctl restart soar-backend
```

---

## 🔧 Comandos úteis

```bash
# Ver status dos serviços
sudo systemctl status soar-backend
sudo systemctl status soar-frontend

# Ver logs em tempo real
sudo tail -f /opt/soar/logs/backend.log
sudo tail -f /opt/soar/logs/frontend.log

# Reiniciar tudo
sudo systemctl restart soar-backend soar-frontend

# Parar tudo
sudo systemctl stop soar-backend soar-frontend
```

---

## 🏗️ Arquitetura

```
Navegador (porta 5173)
    ↓
Frontend React + Vite
    ↓
Backend Flask (porta 55050)
    ↓
API REST Wazuh (porta 55000)
```

---

## 📁 Estrutura do projeto

```
soar-platform/
├── install.sh          ← Instalação automática
├── uninstall.sh        ← Desinstalação completa
├── backend/
│   ├── app.py          ← Backend Flask (sem autenticação obrigatória)
│   └── requirements.txt
├── src/                ← Frontend React/TypeScript
├── package.json
├── vite.config.ts
└── index.html
```
