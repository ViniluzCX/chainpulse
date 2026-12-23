# ChainPulse Indexer

Indexes PulseToken events from Ethereum into PostgreSQL.
See [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md).

## Running

Set `ETHEREUM_WS_URL` in `.env`, and the contract address and deployment block
in `config/dev.exs`. From the repository root:

    docker compose run --rm --build indexer mix test
    docker compose run --rm --build indexer mix ecto.setup
    docker compose up --build indexer
