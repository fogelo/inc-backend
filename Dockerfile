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

# Копируем весь исходный код
# В dev-режиме это будет перезаписано volumes из docker-compose
COPY . .

# Компилируем TypeScript первый раз
RUN pnpm run build

# Открываем порт 3000
EXPOSE 3000

# Открываем порт 9229 для отладки Node.js
EXPOSE 9229

# Запускаем в dev режиме:
# 1. tsc -w → следит за изменениями в src/ и компилирует в dist/
# 2. nodemon → следит за изменениями в dist/ и перезапускает сервер
CMD pnpm run watch & pnpm run dev


# ============================================
# Stage 3: Production - для продакшена
# ============================================
FROM base AS production

# Для установки зависимостей временное, ⚠️ ВРЕМЕННОЕ РЕШЕНИЕ - НЕ ДЛЯ ПРОДАКШЕНА!
# 
# ИСТОРИЯ ПРОБЛЕМЫ:
# Изначально здесь было: RUN pnpm install --frozen-lockfile --prod
# Это устанавливало только production зависимости (без devDependencies).
# Проблема: TypeScript компилятор (tsc) находится в devDependencies,
# поэтому команда "pnpm run build" падала с ошибкой "sh: tsc: not found"
#
# ТЕКУЩЕЕ РЕШЕНИЕ (временное):
# Убрали флаг --prod, теперь устанавливаются ВСЕ зависимости.
# Это работает, но НЕПРАВИЛЬНО, потому что:
# - Увеличивает размер образа на 50-100 МБ
# - В production попадают ненужные пакеты (typescript, eslint, jest, prettier и т.д.)
# - Увеличивается attack surface (больше потенциальных уязвимостей в зависимостях)
# - Не соответствует Docker best practices
# 
# ПРАВИЛЬНОЕ РЕШЕНИЕ (TODO):
# Использовать multi-stage build с отдельным builder stage:
#
# Stage 3: Builder (новый stage)
# FROM base AS builder
# RUN pnpm install --frozen-lockfile  # Все зависимости для компиляции
# COPY . .
# RUN pnpm run build                   # Компилируем TS → JS
#
# Stage 4: Production (финальный образ)
# FROM base AS production
# RUN pnpm install --frozen-lockfile --prod  # Только runtime зависимости
# COPY --from=builder /app/dist ./dist       # Копируем скомпилированный код
# CMD ["node", "dist/index.js"]
#
# Пример: https://docs.docker.com/build/building/multi-stage/
RUN pnpm install --frozen-lockfile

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