# Секция 1: Локальная разработка с Docker и Worktree

## Цель
Настроить локальную среду разработки с worktree структурой и Docker для каждого урока.

## Шаги

### 1.1. Установка Docker на локальной машине

**Mac:**
- Скачать Docker Desktop: https://www.docker.com/products/docker-desktop
- Установить и запустить приложение

**Проверка установки:**
```bash
docker --version
# Показывает версию Docker CLI

docker compose version
# Показывает версию Docker Compose
# ВАЖНО: В новых версиях Docker Desktop команда изменилась:
# Старая версия: docker-compose (с дефисом, отдельная утилита)
# Новая версия: docker compose (без дефиса, подкоманда docker)
```

---

### 1.2. Создание worktree структуры

**Текущая структура:**
```
/Users/antor/Desktop/learn2/inc/backend/
└── main/  (текущая директория)
```

**Создание worktree для уроков:**
```bash
cd /Users/antor/Desktop/learn2/inc/backend/main

# Создаём worktree для урока 1
git worktree add -b l1 ../l1
# -b l1          → создаёт новую ветку с именем "l1"
# ../l1          → создаёт директорию l1 на уровень выше (рядом с main/)
# Эта команда создаёт новую ветку l1 и чекаутит её в директорию ../l1

# Создаём worktree для урока 2
git worktree add -b l2 ../l2
# Аналогично создаёт ветку l2 и директорию ../l2

# Создаём worktree для урока 3
git worktree add -b l3 ../l3

# Создаём worktree для урока 4
git worktree add -b l4 ../l4
```

**Результат:**
```
/Users/antor/Desktop/learn2/inc/backend/
├── main/   (ветка main)
├── l1/     (ветка l1)
├── l2/     (ветка l2)
├── l3/     (ветка l3)
└── l4/     (ветка l4)
```

**Проверка:**
```bash
git worktree list
# Показывает список всех worktree и их ветки
```

---

### 1.3. Создание Dockerfile

В директории `main/` создать файл `Dockerfile`:

```dockerfile
# ============================================
# Stage 1: Base - общий слой для dev и prod
# ============================================
FROM node:20-alpine AS base

# Устанавливаем рабочую директорию внутри контейнера
WORKDIR /app

# Копируем package.json и pnpm-lock.yaml для установки зависимостей
# Копируем отдельно, чтобы использовать Docker layer caching
# Если эти файлы не изменились, Docker использует кэш и не переустанавливает зависимости
COPY package.json pnpm-lock.yaml ./

# Устанавливаем pnpm глобально
RUN npm install -g pnpm@10.10.0


# ============================================
# Stage 2: Development - для локальной разработки
# ============================================
FROM base AS development

# Устанавливаем ВСЕ зависимости (включая devDependencies)
RUN pnpm install --frozen-lockfile
# --frozen-lockfile → не обновляет pnpm-lock.yaml, использует точные версии
#                     (аналог npm ci)

# Устанавливаем nodemon глобально для hot-reload
RUN npm install -g nodemon

# Копируем весь исходный код
# В dev-режиме это будет перезаписано volumes из docker compose
COPY . .

# Компилируем TypeScript
RUN pnpm run build

# Открываем порт 3000
EXPOSE 3000

# Открываем порт 9229 для отладки Node.js
EXPOSE 9229

# Запускаем в dev режиме через nodemon
CMD ["pnpm", "run", "dev"]


# ============================================
# Stage 3: Production - для продакшена
# ============================================
FROM base AS production

# Устанавливаем ТОЛЬКО production зависимости
RUN pnpm install --frozen-lockfile --prod
# --prod → не устанавливает devDependencies

# Копируем исходный код
COPY . .

# Компилируем TypeScript в JavaScript
RUN pnpm run build

# Удаляем исходники TypeScript, оставляем только скомпилированный код
RUN rm -rf src tsconfig.json

# Открываем порт 3000
EXPOSE 3000

# Запускаем скомпилированный код
CMD ["node", "dist/index.js"]
```

---

### 1.4. Создание docker compose.dev.yml для локальной разработки

В директории `main/` создать файл `docker compose.dev.yml`:

**ВАЖНО:** Этот файл использует переменные окружения из `.env` файла. Это позволяет:
- Использовать один и тот же файл во всех worktree (main, l1, l2...)
- Избежать конфликтов при мерже веток
- Легко настраивать разные порты для каждого контура

```yaml
version: '3.8'

services:
  # ============================================
  # Сервис приложения (Node.js)
  # ============================================
  app:
    # Имя контейнера формируется из переменной CONTAINER_PREFIX
    # Пример: main-app-dev, l1-app-dev, l2-app-dev
    container_name: ${CONTAINER_PREFIX:-main}-app-dev
    # ${CONTAINER_PREFIX:-main} → берёт значение из .env, если нет - использует "main"

    # Собираем образ из Dockerfile в текущей директории
    build:
      context: .              # Путь к Dockerfile (текущая директория)
      target: development     # Используем stage "development" из Dockerfile

    # Монтируем volumes для hot-reload
    volumes:
      - ./src:/app/src                      # Монтируем исходники
      - ./package.json:/app/package.json    # Монтируем package.json
      - ./tsconfig.json:/app/tsconfig.json  # Монтируем tsconfig.json
      # НЕ монтируем node_modules и dist - они остаются в контейнере

    # Пробрасываем порты (используем переменные из .env)
    ports:
      - "${APP_PORT:-3000}:3000"      # Внешний порт из .env, внутренний всегда 3000
      - "${DEBUG_PORT:-9229}:9229"    # Порт для отладчика Node.js
    # Пример: для main будет 3000:3000, для l1 будет 3001:3000

    # Переменные окружения
    environment:
      - NODE_ENV=development
      - PORT=3000
      - MONGODB_URI=mongodb://mongodb:27017/${DB_NAME:-main_dev}
      # mongodb - это имя сервиса БД (Docker автоматически резолвит DNS)
      # 27017 - стандартный порт MongoDB ВНУТРИ контейнера
      # ${DB_NAME} - имя базы данных из .env

    # Зависимости - app запустится только после mongodb
    depends_on:
      - mongodb

    # Подключаем к сети
    networks:
      - dev-network

    # Автоматический перезапуск при падении
    restart: unless-stopped


  # ============================================
  # Сервис MongoDB
  # ============================================
  mongodb:
    # Используем готовый образ MongoDB
    image: mongo:7.0

    # Имя контейнера формируется из переменной
    container_name: ${CONTAINER_PREFIX:-main}-mongodb-dev

    # Пробрасываем порт (чтобы подключаться из MongoDB Compass)
    ports:
      - "${MONGO_PORT:-27017}:27017"
    # Пример: для main будет 27017:27017, для l1 будет 27018:27017

    # Volume для сохранения данных БД
    # Имя volume тоже динамическое, чтобы каждый worktree имел свою БД
    volumes:
      - ${CONTAINER_PREFIX:-main}_mongodb_data:/data/db
      # Пример: main_mongodb_data, l1_mongodb_data, l2_mongodb_data
      # /data/db - путь внутри контейнера, где MongoDB хранит данные

    # Переменные окружения для MongoDB
    environment:
      - MONGO_INITDB_DATABASE=${DB_NAME:-main_dev}
      # Создаёт базу данных при первом запуске

    # Подключаем к сети
    networks:
      - dev-network

    # Автоматический перезапуск
    restart: unless-stopped


# ============================================
# Volumes - хранилища данных
# ============================================
# Volumes создаются автоматически Docker при первом запуске
# Имена: main_mongodb_data, l1_mongodb_data и т.д. (из переменной CONTAINER_PREFIX)


# ============================================
# Networks - сети для связи контейнеров
# ============================================
networks:
  dev-network:
    # Создаём изолированную сеть для контейнеров
    # Все сервисы в этой сети могут общаться друг с другом по имени сервиса
    driver: bridge
    # driver: bridge → использует драйвер "bridge" для создания виртуальной сети
    # Это стандартный драйвер Docker, создаёт изолированную сеть между контейнерами
    # Альтернативы: host (использует сеть хоста), overlay (для Docker Swarm)
```

**Пояснения про драйверы в Docker Compose:**

1. **Volume drivers (для хранения данных):**
   - `local` - хранит данные на локальном диске хоста (по умолчанию в `/var/lib/docker/volumes/`)
   - Это стандартный драйвер, данные физически находятся на вашем компьютере/сервере
   - Альтернативы: `nfs` (сетевое хранилище), `s3` (AWS S3), и другие плагины для облачных решений

2. **Network drivers (для связи контейнеров):**
   - `bridge` - создаёт виртуальную сеть, изолированную от хоста. Контейнеры могут общаться друг с другом по имени сервиса
   - `host` - контейнер использует сеть хоста напрямую (нет изоляции, но быстрее)
   - `overlay` - для Docker Swarm, позволяет контейнерам на разных хостах общаться
   - `none` - контейнер без сети

---

### 1.5. Обновление package.json скриптов

В `main/package.json` добавить/обновить скрипты:

```json
{
  "scripts": {
    "build": "tsc",
    "watch": "tsc -w",
    "dev": "nodemon --inspect=0.0.0.0:9229 dist/index.js",
    "start": "node dist/index.js",
    "jest": "jest -i",
    "lint": "eslint --fix .",
    "format": "prettier --write ."
  }
}
```

**Объяснение команды dev:**
```bash
nodemon --inspect=0.0.0.0:9229 dist/index.js
# nodemon                  → следит за изменениями файлов и перезапускает процесс
# --inspect=0.0.0.0:9229   → включает отладчик Node.js на всех интерфейсах (0.0.0.0)
#                            порт 9229 (чтобы можно было подключиться из IDE)
# dist/index.js            → запускает скомпилированный файл
```

---

### 1.6. Создание .env файлов и настройка .gitignore

**1.6.1. Создание .env.example (файл-пример для коммита в git)**

В директории `main/` создать файл `.env.example`:

```bash
# Префикс для имён контейнеров и volumes
CONTAINER_PREFIX=main

# Внешний порт приложения (localhost:APP_PORT)
APP_PORT=3000

# Внешний порт для отладчика
DEBUG_PORT=9229

# Внешний порт MongoDB (для подключения через MongoDB Compass)
MONGO_PORT=27017

# Имя базы данных
DB_NAME=main_dev
```

**1.6.2. Создание .env файла для main/**

В директории `main/` создать файл `.env`:

```bash
CONTAINER_PREFIX=main
APP_PORT=3000
DEBUG_PORT=9229
MONGO_PORT=27017
DB_NAME=main_dev
```

**1.6.3. Обновление .gitignore**

Добавить в `main/.gitignore`:

```bash
# Environment variables
.env

# Не игнорируем .env.example (он должен коммититься как референс)
!.env.example
```

**1.6.4. Коммит файлов в main ветку**

```bash
cd main

# Добавляем файлы для коммита
git add Dockerfile docker compose.dev.yml .env.example .gitignore

# Коммитим
git commit -m "Add Docker configuration for local development"

# Пушим в GitLab
git push origin main
```

**1.6.5. Создание .env файлов для других worktree**

После того как файлы закоммичены в main, переходим в каждый worktree и создаём там .env:

```bash
# Переходим в l1/
cd ../l1

# l1 наследует файлы из main (Dockerfile, docker compose.dev.yml, .gitignore)
# Создаём только .env с уникальными настройками
cat > .env << 'EOF'
CONTAINER_PREFIX=l1
APP_PORT=3001
DEBUG_PORT=9230
MONGO_PORT=27018
DB_NAME=l1_dev
EOF

# Переходим в l2/
cd ../l2

cat > .env << 'EOF'
CONTAINER_PREFIX=l2
APP_PORT=3002
DEBUG_PORT=9231
MONGO_PORT=27019
DB_NAME=l2_dev
EOF

# Переходим в l3/
cd ../l3

cat > .env << 'EOF'
CONTAINER_PREFIX=l3
APP_PORT=3003
DEBUG_PORT=9232
MONGO_PORT=27020
DB_NAME=l3_dev
EOF

# Переходим в l4/
cd ../l4

cat > .env << 'EOF'
CONTAINER_PREFIX=l4
APP_PORT=3004
DEBUG_PORT=9233
MONGO_PORT=27021
DB_NAME=l4_dev
EOF
```

**Объяснение команды `cat > .env << 'EOF'`:**
```bash
cat > .env << 'EOF'
# cat        → команда для вывода/записи текста
# >          → перенаправление вывода в файл (создаёт или перезаписывает)
# .env       → имя файла для записи
# << 'EOF'   → heredoc синтаксис, позволяет писать многострочный текст
#              'EOF' - маркер окончания текста (можно использовать любое слово)
#              Весь текст до EOF будет записан в файл
```

**Важно:** Файлы `.env` НЕ коммитятся в git (они в .gitignore), поэтому:
- При мерже l1 → main конфликтов не будет
- Каждый worktree имеет свои уникальные настройки
- CI/CD будет создавать свои .env динамически

---

### 1.7. Создание docker compose.prod.yml для продакшена

В директории `main/` создать файл `docker compose.prod.yml`:

**ВАЖНО:** В продакшене порты НЕ пробрасываются наружу. Все контейнеры работают в одной Docker сети, Nginx проксирует запросы.

```yaml
version: '3.8'

services:
  # ============================================
  # Сервис приложения (Node.js)
  # ============================================
  app:
    # Имя контейнера формируется из переменной (main-app, l1-app, l2-app)
    container_name: ${CONTAINER_PREFIX:-main}-app

    # Используем готовый образ из GitLab Container Registry
    image: ${CI_REGISTRY_IMAGE}:${CI_COMMIT_REF_NAME}
    # CI_REGISTRY_IMAGE - адрес GitLab Registry
    # CI_COMMIT_REF_NAME - имя ветки (main, l1, l2...)
    # Пример: registry.gitlab.com/username/project:main

    # В продакшене НЕ пробрасываем порты наружу!
    # Контейнер доступен только внутри Docker сети по имени "app"
    # Nginx будет проксировать на app:3000

    # Переменные окружения
    environment:
      - NODE_ENV=production
      - PORT=3000
      - MONGODB_URI=mongodb://mongodb:27017/${DB_NAME}

    # Зависимости
    depends_on:
      - mongodb

    # Подключаем к общей сети
    networks:
      - app-network

    # Автоматический перезапуск
    restart: unless-stopped


  # ============================================
  # Сервис MongoDB
  # ============================================
  mongodb:
    # Имя контейнера
    container_name: ${CONTAINER_PREFIX:-main}-mongodb

    # Используем готовый образ MongoDB
    image: mongo:7.0

    # В продакшене НЕ пробрасываем порт наружу
    # MongoDB доступна только внутри Docker сети

    # Volume для сохранения данных БД
    volumes:
      - ${CONTAINER_PREFIX:-main}_mongodb_data:/data/db

    # Переменные окружения для MongoDB
    environment:
      - MONGO_INITDB_DATABASE=${DB_NAME}

    # Подключаем к общей сети
    networks:
      - app-network

    # Автоматический перезапуск
    restart: unless-stopped


# ============================================
# Networks - общая сеть для всех контуров
# ============================================
networks:
  app-network:
    # Используем внешнюю сеть, которая уже создана на VPS
    # Все контуры (main, l1, l2...) и Nginx находятся в этой сети
    external: true
    name: prod-network
    # external: true → сеть создаётся вручную на VPS, а не Docker Compose
    # name: prod-network → имя сети, которую мы создадим на VPS
```

**Коммит docker compose.prod.yml:**

```bash
cd main

git add docker compose.prod.yml
git commit -m "Add production Docker Compose configuration"
git push origin main
```

**Примечание:** На VPS нужно будет создать сеть `prod-network` вручную:
```bash
docker network create prod-network
# Эту команду выполним позже на VPS в секции 2
```

---

### 1.8. Проверка работы

**Запуск в main/:**
```bash
cd main

# Собираем образы и запускаем контейнеры
docker compose -f docker compose.dev.yml up
# -f docker compose.dev.yml  → указываем файл конфигурации
# up                          → создаёт и запускает контейнеры
# (без флага -d контейнеры работают в foreground и показывают логи)

# Для запуска в фоне:
docker compose -f docker compose.dev.yml up -d
# -d → detached mode (фоновый режим)

# Просмотр логов:
docker compose -f docker compose.dev.yml logs -f
# logs  → показывает логи
# -f    → follow (следит за новыми логами в реальном времени)

# --no-cache - пересобрать образы без использования кеша (полная пересборка):
docker compose -f docker-compose.dev.yml build --no-cache

# Чтобы запустить Docker Compose с пересборкой образов, используй флаг --build: 
docker compose -f docker-compose.dev.yml up -d --build
```



**Тесты для main/:**
1. Открыть http://localhost:3000 → должно показать "Hello World"
2. Изменить код в `src/index.ts` → сервер автоматически перезапустится
3. Проверить MongoDB: подключиться через MongoDB Compass к `mongodb://localhost:27017/main_dev`
4. Проверить имена контейнеров: `docker ps` → должны быть `main-app-dev` и `main-mongodb-dev`

**Тесты для одновременного запуска нескольких worktree:**

```bash
# В первом терминале запускаем main
cd main
docker compose -f docker-compose.dev.yml up -d

# Во втором терминале запускаем l1
cd ../l1
docker compose -f docker-compose.dev.yml up -d

# Проверяем что оба работают
curl http://localhost:3000  # main
curl http://localhost:3001  # l1

# Проверяем контейнеры
docker ps
# Должны увидеть:
# main-app-dev, main-mongodb-dev (порты 3000, 27017)
# l1-app-dev, l1-mongodb-dev (порты 3001, 27018)
```

**Проверка изоляции баз данных:**
1. Подключиться к MongoDB Compass
2. Подключение 1: `mongodb://localhost:27017` → база `main_dev`
3. Подключение 2: `mongodb://localhost:27018` → база `l1_dev`
4. Создать коллекцию в `main_dev` → она НЕ должна появиться в `l1_dev`

**Остановка:**
```bash
docker compose -f docker compose.dev.yml down
# down → останавливает и удаляет контейнеры, но НЕ удаляет volumes

# Остановка с удалением volumes (все данные БД удалятся):
docker compose -f docker compose.dev.yml down -v
# -v → удаляет volumes
```

---

## Результат

После выполнения этой секции у вас будет:
- ✅ Worktree структура для удобной работы с разными уроками
- ✅ Docker окружение для локальной разработки с hot-reload
- ✅ Изолированные MongoDB для каждого worktree
- ✅ Возможность запускать несколько версий приложения одновременно
