FROM node:26-alpine@sha256:5f34ae846dc28d3666d2929d94301a3cf79ca946c36f467525ee869dfb171e33
WORKDIR /srv/services/chat
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY src/ ./src/
COPY --from=proto presence.proto /srv/proto/
USER 65532
EXPOSE 3000
CMD ["node", "src/server.js"]
