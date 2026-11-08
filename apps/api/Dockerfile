FROM node:20-alpine AS base
WORKDIR /app
RUN corepack enable && corepack prepare pnpm@9.15.0 --activate

FROM base AS development
COPY package.json pnpm-workspace.yaml pnpm-lock.yaml* .npmrc ./
COPY apps/api/package.json apps/api/
COPY libs/shared/package.json libs/shared/
RUN pnpm install --filter @shuk/api...
COPY libs/shared libs/shared
COPY apps/api apps/api
RUN pnpm exec tsc -p libs/shared/tsconfig.build.json
COPY docker/entrypoint-api.sh /entrypoint.sh
RUN sed -i 's/\r$//' /entrypoint.sh && chmod +x /entrypoint.sh
WORKDIR /app
ENTRYPOINT ["/entrypoint.sh"]
CMD ["pnpm", "--filter", "@shuk/api", "start:dev"]

FROM base AS build
COPY package.json pnpm-workspace.yaml pnpm-lock.yaml* .npmrc ./
COPY apps/api/package.json apps/api/
COPY libs/shared/package.json libs/shared/
RUN pnpm install --filter @shuk/api...
COPY libs/shared libs/shared
COPY apps/api apps/api
RUN pnpm exec tsc -p libs/shared/tsconfig.build.json && pnpm --filter @shuk/api build

FROM node:20-alpine AS production
WORKDIR /app
RUN addgroup -S shuk && adduser -S shuk -G shuk
USER shuk
COPY --from=build /app/apps/api/dist ./dist
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/apps/api/package.json ./
ENV NODE_ENV=production
# Keep the heap below the 512 MB instances used by Render's free plan and
# similar small containers.
ENV NODE_OPTIONS=--max-old-space-size=400
CMD ["node", "dist/main.js"]
