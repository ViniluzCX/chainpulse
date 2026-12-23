# ChainPulse

**English** · [Português](README.pt-BR.md)

Real time blockchain indexer: it follows a smart contract on Ethereum, stores its events in PostgreSQL and serves them through a REST API.

## Why

Reading data straight from an Ethereum node is slow and does not allow rich queries. Etherscan, Dune and The Graph solve this by turning on-chain data into queryable data. ChainPulse does it on a small scale, for one ERC-20 token.

## Overview

```
Ethereum node (local Hardhat or Sepolia)
        │
        │ WebSocket (newHeads)
        ▼
┌──────────────────────────┐
│   indexer (Elixir/OTP)   │
└──────────┬───────────────┘
           │ writes
           ▼
      PostgreSQL
           │ reads
           ▼
┌──────────────────────────┐
│   api (Go)               │──▶ REST
└──────────────────────────┘
```

The services only talk to each other through the database.

| Component | Technology | Role |
|---|---|---|
| Smart contract | Solidity, Hardhat | ERC-20 token (PulseToken), tests and deploy |
| Indexer | Elixir/OTP, Broadway | Follows new blocks and stores `Transfer` events |
| API | Go, `net/http`, pgx | Serves the indexed data |
| Database | PostgreSQL | Blocks, transfers and balances |

## Getting started

You only need Docker and `make`.

```bash
make up      # start PostgreSQL, a local Hardhat node, the contract deploy, the indexer and the API
make logs    # follow the logs
make test    # run the tests of every component, in containers
make down    # stop everything
make reset   # erase the data and start again
```

```bash
curl http://localhost:8080/api/v1/stats
```

The API listens on <http://localhost:8080> and the local node on <http://localhost:8545>. Ports are only published on `127.0.0.1`. The default credentials are for development only; to change them, copy [.env.example](.env.example) to `.env`.

> The local chain is not persisted, but the database is. After `make down` (or restarting Docker or the node), run `make reset`, otherwise the database mixes data from the old chain and the new one.

## API

| Route | Returns |
|---|---|
| `GET /health` | API and database status |
| `GET /api/v1/transfers?page=1&per_page=20&address=0x…` | Transfers, newest first, optionally of one address |
| `GET /api/v1/balances/{address}` | Balance of an address |
| `GET /api/v1/stats` | Total transfers, last block and unique addresses |

uint256 amounts are sent as strings. Details in [api/README.md](api/README.md).

## Sepolia

To deploy the contract, copy `contracts/.env.example` to `contracts/.env`, fill it in with a throwaway testnet wallet and run:

```bash
docker compose run --rm --build --no-deps --env-from-file contracts/.env hardhat-node npm run deploy:sepolia
```

To index it, set `RPC_URL` (WebSocket), `CONTRACT_ADDRESS` and `PULSE_TOKEN_START_BLOCK` (the deploy block) in the root `.env`, then run `make reset`.

## Features

- Reconnects with exponential backoff and fills the gap of missed blocks
- Saving a block twice is safe, and a block replaced by a reorg is reverted
- Structured logs in the API

Not implemented yet: `Approval` events and metrics.

## Repository layout

```
chainpulse/
├── contracts/            # Smart contracts (Solidity + Hardhat)
│   ├── contracts/        # PulseToken.sol
│   ├── ignition/         # Local deploy module
│   ├── scripts/          # Deploy scripts
│   └── test/
├── indexer/              # Indexer (Elixir/OTP)
│   ├── lib/
│   ├── priv/repo/        # Database migrations (the schema owner)
│   └── test/
├── api/                  # REST API (Go)
│   ├── cmd/server/
│   └── internal/
├── docs/                 # ARCHITECTURE.md, DECISIONS.md
├── docker-compose.yml
└── Makefile
```

More in [docs/](docs/) (in Portuguese).

## License

[MIT](LICENSE)
