#!/usr/bin/env bash
set -uo pipefail
export LC_ALL=C

PASS=0
FAIL=0
CERT_DAYS="${CERT_DAYS:-30}"

check() {
    local desc="$1" expected="$2" actual="$3"

    if [[ "$actual" == "$expected" ]]; then
        printf '[OK] %s\n' "$desc"
        PASS=$((PASS + 1))
    else
        printf '[FAIL] %s: expected=%s actual=%s\n' \
            "$desc" "$expected" "$actual"
        FAIL=$((FAIL + 1))
    fi
}

sudo -v || exit 1

SSH_CFG=$(sudo /usr/sbin/sshd -T) || exit 1
UFW_CFG=$(sudo ufw status verbose) || exit 1

value() {
    awk -v k="$1" '$1==k {print $2}' <<< "$SSH_CFG"
}

echo "[1] SSH"

check "Root login disabled" no "$(value permitrootlogin)"
check "Password auth disabled" no "$(value passwordauthentication)"
check "Keyboard auth disabled" no "$(value kbdinteractiveauthentication)"
check "SSH port" 2222 "$(value port)"
check "MaxAuthTries" 3 "$(value maxauthtries)"

echo "[2] Firewall"

check "UFW active" active "$(awk '/^Status:/ {print $2}' <<< "$UFW_CFG")"
check "Incoming policy" deny "$(sed -n 's/^Default: \([^ ]*\) (incoming).*/\1/p' <<< "$UFW_CFG")"

echo "[3] Local users"

awk -F: '$3>=1000 && $3<65534 {print $1}' /etc/passwd

echo "[4] Web server"

check "Nginx active" active "$(systemctl is-active nginx)"

check "Nginx configuration" 0 "$(sudo nginx -t >/dev/null 2>&1; echo $?)"

if [[ ! "$CERT_DAYS" =~ ^[1-9][0-9]{0,3}$ ]]; then
    echo "Invalid certificate threshold" >&2
    exit 1
fi

check "Certificate valid for $CERT_DAYS days" 0 \
    "$(openssl x509 -in /etc/ssl/certs/devops.crt \
        -noout -checkend "$((CERT_DAYS * 86400))" >/dev/null 2>&1; echo $?)"

KEY_MODE=$(sudo stat -c '%a' /etc/ssl/private/devops.key)
SAFE=no

if WRITABLE=$(find /var/www/devops-site -perm -o+w) &&
   [[ -z "$WRITABLE" && "$KEY_MODE" == "600" ]]; then
    SAFE=yes
fi

check "Website and TLS key permissions" yes "$SAFE"
echo "[5] Контейнеризация"

check "Docker active" active \
    "$(systemctl is-active docker)"

check "PostgreSQL healthy" healthy \
    "$(docker inspect -f '{{.State.Health.Status}}' app-db-1)"

PORTS_SAFE=no

if ss -H -tln | awk '
    $4 ~ /:(5000|5432)$/ && $4 !~ /^127[.]0[.]0[.]1:/ {
        bad = 1
    }
    END { exit bad + 0 }
'; then
    PORTS_SAFE=yes
fi

check "Container port restrictions" yes "$PORTS_SAFE"

check "Environment file permissions" 600 \
    "$(stat -c '%a' "$HOME/app/.env")"
echo "Passed: $PASS; failed: $FAIL"

if [[ "$FAIL" -eq 0 ]]; then
    exit 0
else
    exit 1
fi
