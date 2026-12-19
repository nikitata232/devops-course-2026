## 8. Веб-сервер

- Веб-сервер: Nginx.
- Установка: `sudo apt install -y nginx`.
- Доменное имя: `devops.local`.
- Порты: 80 (HTTP), 443 (HTTPS).
- Перенаправление HTTP на HTTPS: код 301.
- Файл конфигурации: `/etc/nginx/sites-available/devops-site`.
- Символическая ссылка: `/etc/nginx/sites-enabled/devops-site`.
- Каталог сайта: `/var/www/devops-site`.
- Владелец и группа каталога: `devops:devops`.
- Права каталогов: 755.
- Права файлов: 644.
- Сертификат: `/etc/ssl/certs/devops.crt`, права 644.
- Закрытый ключ: `/etc/ssl/private/devops.key`, владелец root, права 600.
- Протоколы: TLS 1.2 и TLS 1.3.
- Срок действия сертификата: 365 дней.

**Команда формирования сертификата:**

```bash
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/devops.key \
  -out /etc/ssl/certs/devops.crt \
  -subj "/CN=devops.local" \
  -addext "subjectAltName=DNS:devops.local"
```

**Проверка и применение конфигурации:**

```bash
sudo nginx -t && sudo systemctl reload nginx
```

Доставка содержимого сайта осуществляется сценарием `scripts/deploy.sh` с использованием rsync через SSH.
