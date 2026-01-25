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