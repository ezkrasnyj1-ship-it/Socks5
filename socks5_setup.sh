#!/bin/bash
# ================================================
#  SOCKS5 Proxy Setup (dante, без аутентификации)
#  Использование: curl -fsSL https://raw.githubusercontent.com/YOUR/REPO/main/socks5_setup.sh | bash
# ================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

SOCKS_PORT=${SOCKS_PORT:-1080}

echo -e "${GREEN}"
echo "========================================"
echo "   SOCKS5 Proxy Installer (dante)"
echo "========================================"
echo -e "${NC}"

# Проверка root
if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}Ошибка: запустите скрипт от root (sudo bash)${NC}"
    exit 1
fi

# Определение дистрибутива
if command -v apt-get &>/dev/null; then
    PKG_MANAGER="apt-get"
    PKG_NAME="dante-server"
elif command -v yum &>/dev/null; then
    PKG_MANAGER="yum"
    PKG_NAME="dante"
else
    echo -e "${RED}Ошибка: поддерживается только apt/yum${NC}"
    exit 1
fi

echo -e "${YELLOW}[1/4] Установка dante...${NC}"
$PKG_MANAGER update -y -q
$PKG_MANAGER install -y -q "$PKG_NAME"

echo -e "${YELLOW}[2/4] Определение сетевого интерфейса...${NC}"
IFACE=$(ip route | awk '/default/ {print $5; exit}')
if [[ -z "$IFACE" ]]; then
    echo -e "${RED}Ошибка: не удалось определить интерфейс${NC}"
    exit 1
fi
echo "Интерфейс: $IFACE"

echo -e "${YELLOW}[3/4] Запись конфигурации...${NC}"
cat > /etc/danted.conf << EOF
logoutput: /var/log/danted.log

internal: 0.0.0.0 port = $SOCKS_PORT
external: $IFACE

socksmethod: none
clientmethod: none

user.privileged: root
user.unprivileged: nobody

client pass {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    log: error
}

socks pass {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    socksmethod: none
    log: error
}
EOF

echo -e "${YELLOW}[4/4] Запуск службы...${NC}"
systemctl enable danted
systemctl restart danted

# Получаем внешний IP
PUBLIC_IP=$(curl -s --max-time 5 ifconfig.me || curl -s --max-time 5 api.ipify.org || echo "не удалось определить")

echo ""
echo -e "${GREEN}========================================"
echo "   Готово!"
echo "========================================"
echo -e "${NC}"
echo "  Адрес:  $PUBLIC_IP"
echo "  Порт:   $SOCKS_PORT"
echo ""
echo -e "${YELLOW}Тест с вашей машины:${NC}"
echo "  curl --socks5 $PUBLIC_IP:$SOCKS_PORT https://ifconfig.me"
echo ""
echo -e "${RED}Внимание: прокси открыт для всех!"
echo -e "Ограничьте доступ по IP:${NC}"
echo "  ufw allow from <ВАШ_IP> to any port $SOCKS_PORT"
echo "  ufw deny $SOCKS_PORT"
echo "  ufw reload"
echo ""
