FROM node:24-alpine AS app
WORKDIR /app
COPY package*.json ./
RUN npm ci --no-audit --no-fund
COPY src ./src

FROM app AS test
COPY test ./test
RUN node --test

FROM app
USER node
EXPOSE 8080
CMD ["node", "src/start.js"]
