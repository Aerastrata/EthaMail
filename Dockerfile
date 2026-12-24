# ---- Flutter website build ----
FROM ghcr.io/cirruslabs/flutter:3.44.0 AS app
WORKDIR /src/app
COPY app/pubspec.yaml app/pubspec.lock ./
RUN flutter pub get
COPY app/ ./
RUN flutter build web --release

# ---- API server ----
FROM node:22-alpine
WORKDIR /app

# Install deps first (better layer caching). Root + both workspaces.
COPY package.json package-lock.json ./
COPY server/package.json server/package.json
COPY web/package.json web/package.json
RUN npm ci

COPY server/ server/
RUN npm run build --workspace=server

# The server serves the Flutter build from app/build/web.
COPY --from=app /src/app/build/web app/build/web

ENV PORT=4000
EXPOSE 4000
CMD ["node", "server/dist/index.js"]
