FROM node:26-alpine

# Used by the node healthcheck.
RUN apk add --no-cache curl

RUN mkdir /app /shared && chown node:node /app /shared
WORKDIR /app
USER node

COPY --chown=node:node package.json package-lock.json ./
RUN npm ci

COPY --chown=node:node . .
# Downloads the Solidity compiler at build time.
RUN npx hardhat build

EXPOSE 8545
CMD ["npx", "hardhat", "node", "--hostname", "0.0.0.0"]
