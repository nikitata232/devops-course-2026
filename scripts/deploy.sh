#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "Ошибка: $*" >&2
    exit 1
}

DRY_RUN=false

if [[ $# -gt 1 ]]; then
    fail "Использование: deploy.sh [--dry-run]"
fi

if [[ $# -eq 1 ]]; then
    [[ "$1" == "--dry-run" ]] ||
        fail "Неизвестный аргумент: $1"
    DRY_RUN=true
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel)" ||
    fail "Не найден Git-репозиторий"

REMOTE="devops"
REMOTE_DIR="/var/www/devops-site/"
SITE_URL="https://devops.local/"
CA_CERT="${HOME}/devops.crt"
SERVER_IP="$(ssh -G "$REMOTE" 2>/dev/null | awk '$1 == "hostname" {print $2}')" ||
    fail "Не удалось получить адрес из SSH-конфига"

[[ -n "$SERVER_IP" ]] ||
    fail "Адрес сервера не указан"
[[ -f "$ROOT/site/index.html" ]] ||
    fail "Отсутствует site/index.html. Доставка отменена"

STATUS="$(git -C "$ROOT" status --porcelain --untracked-files=all)" ||
    fail "Не удалось проверить состояние Git"

[[ -z "$STATUS" ]] ||
    fail "Есть незафиксированные изменения. Проверь git status"

COMMIT="$(git -C "$ROOT" rev-parse --short HEAD)" ||
    fail "Не удалось определить коммит"

# На Mac используем установленный через Homebrew rsync.
RSYNC="rsync"
if command -v brew >/dev/null 2>&1; then
    BREW_PREFIX="$(brew --prefix)" ||
        fail "Не удалось определить путь Homebrew"
    if [[ -x "$BREW_PREFIX/bin/rsync" ]]; then
        RSYNC="$BREW_PREFIX/bin/rsync"
    fi
fi

ARGS=(-avz --delete --chmod=D755,F644)
ARGS+=(-e "ssh -o BatchMode=yes -o ConnectTimeout=5 -o ConnectionAttempts=1")

if [[ "$DRY_RUN" == true ]]; then
    ARGS+=(--dry-run)
else
    [[ -r "$CA_CERT" ]] ||
        fail "Не найден доступный сертификат: $CA_CERT"
fi

if ! "$RSYNC" "${ARGS[@]}" "$ROOT/site/" "$REMOTE:$REMOTE_DIR"; then
    fail "Передача через rsync завершилась ошибкой"
fi

if [[ "$DRY_RUN" == true ]]; then
    echo "Пробный запуск завершён. Коммит: $COMMIT"
    exit 0
fi

if ! curl --fail --silent --show-error \
    --connect-timeout 5 --max-time 15 \
    --resolve "devops.local:443:${SERVER_IP}" \
    --cacert "$CA_CERT" \
    --output /dev/null "$SITE_URL"; then
    fail "Файлы переданы, но проверка HTTPS не пройдена"
fi

echo "Деплой выполнен. Доставлен коммит: $COMMIT"
