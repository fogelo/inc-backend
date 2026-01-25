# Секция 2: VPS базовая настройка

## Цель
Настроить VPS сервер для деплоя приложений: установить Docker, GitLab Runner, Nginx и настроить базовую безопасность.

## Что понадобится
- IP адрес вашего VPS
- Root доступ или пользователь с sudo правами
- SSH клиент (встроен в Mac/Linux)

---

## Шаги

### 2.1. Подключение к VPS по SSH

**2.1.1. Проверка SSH ключей на локальной машине**

```bash
# Проверяем есть ли SSH ключи
ls -la ~/.ssh/
# Ищем файлы id_rsa и id_rsa.pub (или id_ed25519 и id_ed25519.pub)

# Если ключей нет, создаём новый
ssh-keygen -t ed25519 -C "your_email@example.com"
# -t ed25519       → тип ключа (современный и безопасный алгоритм)
# -C "email"       → комментарий для идентификации ключа
# Нажимаем Enter для сохранения в стандартное место (~/.ssh/id_ed25519)
# Можно установить пароль для ключа (или оставить пустым)

# Просмотр публичного ключа (его нужно добавить на VPS)
cat ~/.ssh/id_ed25519.pub
```

**2.1.2. Первое подключение к VPS**

```bash
# Подключение по паролю (если SSH ключ ещё не настроен на VPS)
ssh root@YOUR_VPS_IP
# root          → имя пользователя
# YOUR_VPS_IP   → замените на IP адрес вашего VPS
# При первом подключении появится вопрос о добавлении хоста - вводим yes

# Если на VPS уже настроен SSH ключ
ssh -i ~/.ssh/id_ed25519 root@YOUR_VPS_IP
# -i ~/.ssh/id_ed25519  → путь к приватному ключу
```

**2.1.3. Копирование SSH ключа на VPS (если ещё не настроено)**

```bash
# На локальной машине:
ssh-copy-id -i ~/.ssh/id_ed25519.pub root@YOUR_VPS_IP
# ssh-copy-id   → утилита для копирования ключа
# -i            → путь к публичному ключу
# Вводим пароль root пользователя при запросе

# Теперь можно подключаться без пароля:
ssh root@YOUR_VPS_IP
```

---

### 2.2. Базовая настройка безопасности

**ВАЖНО:** Все команды ниже выполняются на VPS (после подключения по SSH).

**2.2.1. Обновление системы**

```bash
# Обновляем список пакетов
apt update
# apt update → загружает информацию о доступных обновлениях из репозиториев

# Устанавливаем обновления
apt upgrade -y
# apt upgrade   → устанавливает обновления для всех пакетов
# -y            → автоматически отвечает "yes" на все вопросы

# Устанавливаем полезные утилиты
apt install -y curl wget git vim htop net-tools
# curl      → для HTTP запросов
# wget      → для скачивания файлов
# git       → система контроля версий
# vim       → текстовый редактор
# htop      → интерактивный мониторинг процессов
# net-tools → сетевые утилиты (ifconfig, netstat)
```

**2.2.2. Настройка firewall (UFW)**

```bash
# Устанавливаем UFW (Uncomplicated Firewall)
apt install -y ufw

# Настраиваем правила firewall
ufw default deny incoming
# Запрещаем все входящие соединения по умолчанию

ufw default allow outgoing
# Разрешаем все исходящие соединения

ufw allow 22/tcp
# Разрешаем SSH (порт 22)
# ВАЖНО: сделайте это ДО включения firewall, иначе потеряете доступ!

ufw allow 80/tcp
# Разрешаем HTTP (порт 80) для Nginx

ufw allow 443/tcp
# Разрешаем HTTPS (порт 443) для Nginx

# Включаем firewall
ufw enable
# При вопросе вводим 'y'

# Проверяем статус
ufw status verbose
# Должен показать список разрешённых портов
```

**2.2.3. Создание пользователя для деплоя (опционально, но рекомендуется)**

```bash
# Создаём пользователя deploy
adduser deploy
# adduser   → интерактивная команда создания пользователя
# Вводим пароль и информацию о пользователе (можно пропустить)

# Добавляем пользователя в группу sudo
usermod -aG sudo deploy
# usermod   → изменение пользователя
# -aG       → добавить в группу (append to Group)
# sudo      → группа с правами sudo
# deploy    → имя пользователя

# Копируем SSH ключи для пользователя deploy
mkdir -p /home/deploy/.ssh
# -p → создать родительские директории если их нет

cp /root/.ssh/authorized_keys /home/deploy/.ssh/
# Копируем авторизованные ключи от root к deploy

chown -R deploy:deploy /home/deploy/.ssh
# chown     → изменение владельца файла
# -R        → рекурсивно (для всех файлов в директории)
# deploy:deploy → пользователь:группа

chmod 700 /home/deploy/.ssh
# chmod 700 → права доступа: rwx для владельца, --- для остальных

chmod 600 /home/deploy/.ssh/authorized_keys
# chmod 600 → права доступа: rw- для владельца, --- для остальных

# Проверка: подключаемся с локальной машины под пользователем deploy
# ssh deploy@YOUR_VPS_IP
```

---

### 2.3. Установка Docker и Docker Compose

**2.3.1. Установка Docker (упрощённый способ)**

```bash
# Скачиваем официальный установочный скрипт Docker
curl -fsSL https://get.docker.com -o get-docker.sh
# curl -fsSL    → скачивает файл с флагами:
#                 -f (fail silently on errors)
#                 -s (silent mode)
#                 -S (show errors)
#                 -L (follow redirects)
# -o get-docker.sh → сохраняет в файл get-docker.sh

# Запускаем скрипт установки
sudo sh ./get-docker.sh
# sh → запускает shell скрипт
# Скрипт автоматически определит вашу ОС и установит Docker

# Удаляем скрипт после установки
rm get-docker.sh

# Проверка установки
docker --version
# Должно показать версию Docker

# Запускаем тестовый контейнер
sudo docker run hello-world
# Должен скачать образ и вывести приветственное сообщение
```

**2.3.2. Установка Docker Compose**

```bash
# Устанавливаем Docker Compose plugin
sudo apt install -y docker-compose-plugin
# docker-compose-plugin → Docker Compose v2 (команда: docker compose)

# Проверка установки
docker compose version
# Должно показать версию Docker Compose
```

**2.3.3. Настройка Docker для пользователя deploy**

```bash
# Добавляем пользователя deploy в группу docker
sudo usermod -aG docker deploy
# Теперь deploy может запускать Docker без sudo

# Перезапускаем сессию для применения изменений
# Выходим и заходим снова под deploy:
exit
ssh deploy@YOUR_VPS_IP

# Проверяем что Docker работает без sudo
docker ps
# Должна показать пустой список контейнеров (без ошибок прав доступа)
```

---

### 2.4. Создание структуры директорий для деплоя

```bash
# Создаём директории для deployments
sudo mkdir -p /opt/deployments/{main,l1,l2,l3,l4}
# -p → создать родительские директории
# {main,l1,l2,l3,l4} → bash brace expansion, создаёт 5 директорий

# Создаём директорию для скриптов
sudo mkdir -p /opt/scripts

# Устанавливаем владельца
sudo chown -R deploy:deploy /opt/deployments
sudo chown -R deploy:deploy /opt/scripts

# Проверка
ls -la /opt/
# Должны увидеть директории deployments и scripts с владельцем deploy
```

---

### 2.5. Создание Docker сети для продакшена

```bash
# Создаём сеть prod-network для всех контуров
docker network create prod-network
# Эта сеть объединит все контейнеры (main, l1, l2...) и Nginx

# Проверка
docker network ls
# Должна появиться сеть prod-network с драйвером bridge

# Детальная информация о сети
docker network inspect prod-network
```

---

### 2.6. Установка Nginx

```bash
# Устанавливаем Nginx
sudo apt install -y nginx

# Проверяем статус
sudo systemctl status nginx
# systemctl status  → показывает статус сервиса
# Должен быть active (running)

# Если не запущен, запускаем
sudo systemctl start nginx
# systemctl start → запускает сервис

# Включаем автозапуск при старте системы
sudo systemctl enable nginx
# systemctl enable → добавляет сервис в автозагрузку

# Проверка: открываем в браузере http://YOUR_VPS_IP
# Должна появиться страница приветствия Nginx
```

**Базовая настройка Nginx:**

```bash
# Удаляем дефолтный конфиг
sudo rm /etc/nginx/sites-enabled/default

# Создаём директорию для конфигов наших приложений
sudo mkdir -p /etc/nginx/sites-available
sudo mkdir -p /etc/nginx/sites-enabled

# Проверяем конфигурацию Nginx
sudo nginx -t
# nginx -t → тестирует конфигурацию на ошибки
# Должно быть: "syntax is ok" и "test is successful"

# Перезагружаем Nginx
sudo systemctl reload nginx
# systemctl reload → перезагружает конфигурацию без остановки сервиса
```

---

### 2.7. Установка GitLab Runner

**2.7.1. Установка GitLab Runner**

```bash
# Добавляем официальный репозиторий GitLab
curl -L "https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh" | sudo bash
# curl -L       → скачивает скрипт (-L следует редиректам)
# | sudo bash   → передаёт вывод в bash для выполнения с sudo правами
# Скрипт автоматически добавляет репозиторий GitLab в систему

# Устанавливаем GitLab Runner
sudo apt install -y gitlab-runner

# Проверка установки
gitlab-runner --version

# Проверка статуса сервиса
sudo systemctl status gitlab-runner
# Должен быть active (running)
```

**2.7.2. Регистрация GitLab Runner**

**ВАЖНО:** Для регистрации нужны данные из вашего GitLab проекта:
1. Откройте ваш проект в GitLab
2. Settings → CI/CD → Runners → Expand
3. Нажмите **"Create project runner"** (если еще не создан) 
4. Скопируйте registration token

```bash
# Регистрируем GitLab Runner
sudo gitlab-runner register
# Интерактивная команда, отвечаем на вопросы:

# Enter the GitLab instance URL:
# Ответ: https://gitlab.com/

# Enter the registration token:
# Ответ: вставляем токен из настроек GitLab проекта

# Enter a description for the runner:
# Ответ: vps-production-runner (или любое понятное название)

# Enter tags for the runner (comma-separated):
# Ответ: production,docker (теги для фильтрации jobs)

# Enter an executor:
# Ответ: docker

# Enter the default Docker image:
# Ответ: node:20-alpine

# Проверка регистрации
sudo gitlab-runner list
# Должен показать зарегистрированный runner
```

**2.7.3. Настройка GitLab Runner для работы с Docker**

```bash
# Добавляем gitlab-runner в группу docker
sudo usermod -aG docker gitlab-runner
# Теперь gitlab-runner может запускать Docker команды без sudo

# Перезапускаем сервис
sudo systemctl restart gitlab-runner
# systemctl restart → полностью перезапускает сервис

# Проверка: в GitLab проекте (Settings → CI/CD → Runners)
# должен появиться зелёный кружок рядом с runner
```

---

### 2.8. Проверка работы

**Тесты:**

1. **Docker работает:**
```bash
docker ps
# Должен показать пустой список контейнеров

docker network ls | grep prod-network
# Должен показать сеть prod-network
```

2. **Nginx работает:**
```bash
curl http://localhost
# Должна вывести HTML страницу приветствия Nginx

# С локальной машины:
curl http://YOUR_VPS_IP
# Должна вывести ту же страницу
```

3. **GitLab Runner зарегистрирован:**
```bash
sudo gitlab-runner verify
# Должно быть: "Runner registered successfully"

# Проверяем в GitLab:
# Settings → CI/CD → Runners
# Должен быть зелёный кружок рядом с вашим runner
```

4. **Структура директорий создана:**
```bash
ls -la /opt/
# Должны увидеть: deployments/ и scripts/

ls -la /opt/deployments/
# Должны увидеть: main/ l1/ l2/ l3/ l4/
```

5. **Firewall настроен:**
```bash
sudo ufw status
# Должно показать:
# 22/tcp   ALLOW
# 80/tcp   ALLOW
# 443/tcp  ALLOW
```

6. **Все сервисы запущены:**
```bash
sudo systemctl status docker
sudo systemctl status nginx
sudo systemctl status gitlab-runner
# Все должны быть active (running)
```

---

## Результат

После выполнения этой секции у вас будет:
- ✅ VPS с базовой настройкой безопасности (firewall, пользователь deploy)
- ✅ Docker и Docker Compose установлены
- ✅ GitLab Runner установлен и зарегистрирован
- ✅ Nginx установлен и работает
- ✅ Docker сеть prod-network создана
- ✅ Структура директорий для deployments готова (/opt/deployments/)
- ✅ Firewall настроен (порты 22, 80, 443)

Готово к следующей секции: настройка первого деплоя!
