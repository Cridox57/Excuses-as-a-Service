FROM node:24-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build && npm prune --omit=dev

FROM node:24-alpine
# Le serveur démarre directement avec node. npm reste dans l’étage de build.
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
LABEL org.opencontainers.image.source="https://github.com/Cridox57/Excuses-as-a-Service"
WORKDIR /app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY package.json .
ARG GIT_SHA=local
ARG BUILD_DATE
ENV NODE_ENV=production GIT_SHA=$GIT_SHA BUILD_DATE=$BUILD_DATE
USER node
EXPOSE 3000
CMD ["node","dist/main.js"]
