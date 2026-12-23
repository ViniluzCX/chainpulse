FROM node:24-slim

RUN mkdir /app && chown node:node /app
WORKDIR /app
USER node

COPY --chown=node:node package.json package-lock.json ./
RUN npm ci

COPY --chown=node:node . .
# Downloads the Solidity compiler at build time.
RUN npx hardhat build

CMD ["npm", "test"]
