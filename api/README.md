# ChainPulse API

Read-only REST API over the data written by the indexer. Go, `net/http` and
pgx, without frameworks or ORM.

## Running

From the repository root. The indexer owns the database schema, so run its
migrations first:

    docker compose run --rm --build indexer mix ecto.setup
    docker compose up --build api

The API listens on <http://localhost:8080>.

## Testing

    docker compose run --rm api-test

Integration tests use the database in `TEST_DATABASE_URL`, each inside a
temporary schema, and are skipped when it is not set (they fail on CI). Their
tables come from `internal/testdb/schema.sql`: update it when the indexer
migrations change.

## Configuration

| Variable | Default |
|---|---|
| `DATABASE_URL` | `postgres://postgres:postgres@localhost:5432/chain_pulse_dev` |
| `PORT` | `8080` |
| `CORS_ORIGINS` | `*` (or a comma separated list) |

Docker Compose sets `DATABASE_URL` to the `chainpulse_dev` database, the one the
indexer writes to.

## Endpoints

| Route | Response |
|---|---|
| `GET /health` | `{"status","db","timestamp"}`, 503 when the database is down |
| `GET /api/v1/transfers?page=1&per_page=20&address=0x…` | `{"data":[…],"pagination":{"page","per_page","total"}}` |
| `GET /api/v1/balances/{address}` | `{"address","balance","block_number"}` |
| `GET /api/v1/stats` | `{"total_transfers","last_block","unique_addresses"}` |

- `value` and `balance` are uint256 amounts, sent as strings.
- `address` matches the sender or the recipient, in any letter case.
- `page` below 1 becomes 1. `per_page` below 1 becomes 20, above 100 becomes 100.
- `block_number` and `last_block` are `null` before the first indexed block.
- `unique_addresses` does not count the zero address.
- Errors are `{"error":"…"}`.

Approvals are not available yet: the indexer does not store them.
