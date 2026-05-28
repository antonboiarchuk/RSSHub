#!/bin/bash

# ============================================
# GitHub Auto-Sync Script
# Запустіть один раз для налаштування
# ============================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$HOME/.github-sync.conf"

# Кольори для виводу
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

print_ok()   { echo -e "${GREEN}✓ $1${NC}"; }
print_warn() { echo -e "${YELLOW}⚠ $1${NC}"; }
print_err()  { echo -e "${RED}✗ $1${NC}"; }

echo ""
echo "============================================"
echo "       GitHub Auto-Sync Setup"
echo "============================================"
echo ""

# --- Завантажуємо конфіг якщо є ---
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
    echo "Знайдено існуючий конфіг:"
    echo "  Репозиторій : $REPO_URL"
    echo "  Локальна папка: $LOCAL_PATH"
    echo "  Гілка      : $BRANCH"
    echo ""
    read -p "Використати ці налаштування? (y/n): " USE_EXISTING
    if [ "$USE_EXISTING" != "y" ]; then
        unset REPO_URL LOCAL_PATH BRANCH
    fi
fi

# --- Збираємо дані якщо немає конфігу ---
if [ -z "$REPO_URL" ]; then
    read -p "Введіть URL репозиторію GitHub (https://github.com/user/repo): " REPO_URL
fi

if [ -z "$LOCAL_PATH" ]; then
    DEFAULT_PATH="$HOME/Desktop/$(basename $REPO_URL .git)"
    read -p "Куди зберегти проект? [${DEFAULT_PATH}]: " LOCAL_PATH
    LOCAL_PATH="${LOCAL_PATH:-$DEFAULT_PATH}"
fi

if [ -z "$BRANCH" ]; then
    read -p "Яку гілку синхронізувати? [main]: " BRANCH
    BRANCH="${BRANCH:-main}"
fi

read -p "Інтервал синхронізації в хвилинах? [5]: " INTERVAL
INTERVAL="${INTERVAL:-5}"

# --- Зберігаємо конфіг ---
cat > "$CONFIG_FILE" <<EOF
REPO_URL="$REPO_URL"
LOCAL_PATH="$LOCAL_PATH"
BRANCH="$BRANCH"
INTERVAL="$INTERVAL"
EOF
print_ok "Конфіг збережено: $CONFIG_FILE"

# --- Клонуємо або оновлюємо репо ---
echo ""
if [ -d "$LOCAL_PATH/.git" ]; then
    print_ok "Репозиторій вже існує, оновлюємо..."
    git -C "$LOCAL_PATH" pull origin "$BRANCH"
else
    echo "Клонуємо репозиторій в: $LOCAL_PATH"
    git clone "$REPO_URL" "$LOCAL_PATH"
    if [ $? -ne 0 ]; then
        print_err "Помилка клонування. Перевірте URL та доступ."
        exit 1
    fi
    print_ok "Репозиторій склоновано"
fi

# --- Налаштовуємо cron ---
echo ""
echo "Налаштовуємо автоматичну синхронізацію кожні ${INTERVAL} хвилин..."

SYNC_CMD="cd \"$LOCAL_PATH\" && git pull origin $BRANCH >> \"$HOME/.github-sync.log\" 2>&1"
CRON_JOB="*/${INTERVAL} * * * * $SYNC_CMD"

# Видаляємо старий запис якщо є
(crontab -l 2>/dev/null | grep -v "github-sync\|$LOCAL_PATH") | crontab -

# Додаємо новий
(crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -

if [ $? -eq 0 ]; then
    print_ok "Cron-задача встановлена: кожні ${INTERVAL} хвилин"
else
    print_err "Не вдалося встановити cron. Спробуйте вручну:"
    echo "  crontab -e"
    echo "  Додайте: $CRON_JOB"
fi

# --- Фінальний звіт ---
echo ""
echo "============================================"
print_ok "Готово! Налаштування завершено."
echo ""
echo "  Проект     : $LOCAL_PATH"
echo "  Гілка      : $BRANCH"
echo "  Синхронізація: кожні ${INTERVAL} хв"
echo "  Лог файл   : $HOME/.github-sync.log"
echo ""
echo "Корисні команди:"
echo "  Переглянути лог  : tail -f ~/.github-sync.log"
echo "  Вимкнути авто-sync: crontab -e  (видаліть рядок з $LOCAL_PATH)"
echo "  Ручна синхронізація: cd $LOCAL_PATH && git pull"
echo "============================================"
