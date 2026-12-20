# Настройка инфраструктуры сервера

## 9. Контейнеризация

### 9.1. Установка Docker Engine

Контейнеризация приложения реализована на виртуальной
машине Ubuntu Server 24.04.5 LTS с архитектурой ARM64.

Docker Engine установлен из официального репозитория
Docker с использованием пакетного менеджера APT.

Для установки использованы следующие пакеты:

- docker-ce
- docker-ce-cli
- containerd.io
- docker-buildx-plugin
- docker-compose-plugin

Установленные версии:

- Docker Engine — УКАЗАТЬ ВЕРСИЮ
- Docker Compose — УКАЗАТЬ ВЕРСИЮ

Проверка работоспособности:

```bash
docker version
docker compose version
docker run --rm hello-world
```

### 9.2. Настройка прав доступа

Пользователь devops добавлен в группу docker для управления
контейнерами без использования sudo.

```bash
sudo usermod -aG docker devops
```

После изменения состава групп необходимо повторно
подключиться к серверу.

Проверка членства:

```bash
getent group docker
```

### 9.3. Расположение проекта

Проект размещён в директории /home/devops/app/.

Структура проекта:

- app.py — исходный код приложения Flask;
- requirements.txt — зависимости Python;
- Dockerfile — инструкции сборки образа;
- docker-compose.yml — конфигурация сервисов;
- .dockerignore — исключения из контекста сборки;
- .env.example — шаблон переменных окружения;
- .env — рабочие переменные окружения.

Доставка файлов выполняется с хостовой системы:

```bash
rsync -avz --delete --exclude=.env app/ devops:app/
```

### 9.4. Переменные окружения

Рабочий файл переменных окружения расположен по адресу
/home/devops/app/.env.

Владелец файла — devops.
Группа — devops.
Права доступа — 600 (rw-------).

Используемые переменные:

- POSTGRES_DB — имя базы данных;
- POSTGRES_USER — пользователь базы данных;
- POSTGRES_PASSWORD — пароль пользователя;
- DB_HOST — сетевое имя сервиса PostgreSQL.

Пароль генерируется с помощью openssl rand -hex 16.

Файл .env исключён из Git и синхронизации rsync.

### 9.5. Публикация портов

Приложение Flask обслуживается сервером Gunicorn
на порту 5000 внутри контейнера.

Порт приложения публикуется на локальном интерфейсе
виртуальной машины.

```yaml
ports:
  - "127.0.0.1:5000:5000"
```

PostgreSQL использует порт 5432 внутри сети Docker.
Публикация порта СУБД на сервере отсутствует.

Взаимодействие контейнеров осуществляется через сеть
app_backend. Приложение обращается к PostgreSQL
по имени сервиса db.

### 9.6. Постоянное хранение данных

Для хранения данных PostgreSQL используется
именованный том app_db_data.

```yaml
volumes:
  - db_data:/var/lib/postgresql/data
```

Данные сохраняются при удалении и повторном
создании контейнеров командой docker compose down.

Команда docker compose down -v удаляет именованный
том вместе с содержащимися в нём данными.

### 9.7. Настройка обратного прокси-сервера

В конфигурационный файл /etc/nginx/sites-available/devops-site
внутри блока HTTPS добавлено следующее расположение:

```nginx
location /app/ {
    proxy_pass http://127.0.0.1:5000/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```

Проверка и применение конфигурации:

```bash
sudo nginx -t && sudo systemctl reload nginx
```

Доступные ресурсы:

- https://devops.local/ — статический сайт;
- https://devops.local/app/ — приложение Flask;
- https://devops.local/app/health — проверка работоспособности.

### 9.8. Управление проектом

Запуск и сборка контейнеров:

```bash
cd ~/app
docker compose up -d --build
```

Проверка состояния сервисов:

```bash
docker compose ps
```

Просмотр журналов:

```bash
docker compose logs
```

Остановка и удаление контейнеров с сохранением данных:

```bash
docker compose down
```


## 10. Ansible

Проект находится в каталоге `ansible/`. Управляющий узел — Mac с Ansible, управляемый — kr3-devops-vm на Ubuntu 24.04 ARM64 (192.168.64.4). Подключение по SSH через ключ ~/.ssh/devops_vm. Перед запуском следует сверить открытый ключ сервера.

* inventory/bootstrap.ini — пользователь student с интерактивным sudo.
* inventory/prod.ini — пользователь devops с ключом и беспарольным sudo на учебной VM.
* base проверяет узел, устанавливает пакеты и Docker. ssh создаёт пользователя, настраивает ключи и UFW.
* nginx направляет HTTP с порта 80 на 127.0.0.1:5000. app загружает образ и проверяет /health.
* Исходный образ ПР № 11 — ghcr.io/nikitata232/devops-ci-app:461a121b763e5becef64aa7ea6aabe790c529fd1. Порт приложения в контейнере — 5000.

Первичная установка на подготовленной учебной VM и повторная проверка

```bash
cd ansible
ansible-galaxy collection install -r requirements.yml
ansible-playbook -i inventory/bootstrap.ini site.yml -K --skip-tags application
ansible-playbook site.yml
ansible-playbook site.yml
ansible-playbook verify.yml
curl --fail http://192.168.64.4/health
```

После КР № 3 на этом стенде развёрнут другой коммит. Для сохранения версии при повторном применении вместо обычного вызова site.yml используйте

```bash
ansible-playbook site.yml -e app_tag=acb0c560b7d48122d0f4915e242604c8728eed9d
```
