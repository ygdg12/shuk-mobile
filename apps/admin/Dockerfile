FROM node:20-alpine AS base
WORKDIR /app
RUN corepack enable && corepack prepare pnpm@9.15.0 --activate

FROM base AS development
COPY package.json pnpm-workspace.yaml pnpm-lock.yaml* .npmrc ./
COPY apps/admin/package.json apps/admin/
COPY libs/shared/package.json libs/shared/
RUN pnpm install --filter @shuk/admin...
COPY libs/shared libs/shared
COPY apps/admin apps/admin
RUN pnpm exec tsc -p libs/shared/tsconfig.build.json
COPY docker/entrypoint-admin.sh /entrypoint.sh
RUN sed -i 's/\r$//' /entrypoint.sh && chmod +x /entrypoint.sh
WORKDIR /app
ENTRYPOINT ["/entrypoint.sh"]
CMD ["pnpm", "--filter", "@shuk/admin", "start:dev"]

FROM base AS build
COPY package.json pnpm-workspace.yaml pnpm-lock.yaml* .npmrc ./
COPY apps/admin/package.json apps/admin/
COPY libs/shared/package.json libs/shared/
RUN pnpm install --filter @shuk/admin...
COPY libs/shared libs/shared
COPY apps/admin apps/admin
RUN pnpm exec tsc -p libs/shared/tsconfig.build.json && pnpm --filter @shuk/admin build

FROM node:20-alpine AS production
WORKDIR /app
RUN addgroup -S shuk && adduser -S shuk -G shuk
USER shuk
COPY --from=build /app/apps/admin/dist ./dist
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/apps/admin/package.json ./
COPY --from=build /app/apps/admin/dist/views ./dist/views
ENV NODE_ENV=production
CMD ["node", "dist/main.js"]
