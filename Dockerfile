# syntax=docker/dockerfile:1.7
FROM node:24-slim@sha256:873f586f3794f52281bd039bf02c048a0be08fde619338f9941bad1eb6b34530 AS build-base

FROM build-base AS deps
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN corepack enable \
    && pnpm install --frozen-lockfile

FROM build-base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN corepack enable \
    && pnpm run build \
    && pnpm prune --prod --ignore-scripts

# esbuild platform binaries are build-time only (Go binaries carrying
# stdlib CVE findings); nothing imports them at runtime.
RUN rm -rf node_modules/.pnpm/@esbuild+* \
    && find node_modules -xtype l -delete

FROM gcr.io/distroless/nodejs24-debian13:nonroot@sha256:675c532423b908f9e56f9d60a4e62309b63cd2a3175acb90a46b96f7ee68e121 AS runner
ENV NODE_ENV=production
ENV HOST=0.0.0.0
ENV PORT=3000
WORKDIR /app
COPY --from=builder --chown=nonroot:nonroot /app/node_modules ./node_modules
COPY --from=builder --chown=nonroot:nonroot /app/dist        ./dist
USER nonroot
EXPOSE 3000
CMD ["dist/server/entry.mjs"]
