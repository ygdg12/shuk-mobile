#!/bin/sh
set -e
cd /app
pnpm exec tsc -p libs/shared/tsconfig.build.json
exec "$@"
