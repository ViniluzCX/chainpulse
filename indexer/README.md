# ChainPulse Indexer

Indexes PulseToken events from Ethereum into PostgreSQL.
See [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md).

## Running

From the repository root, `make up` runs the indexer against the local Hardhat
node, and `make test` runs the tests.

To index another chain, set `RPC_URL`, `CONTRACT_ADDRESS` and
`PULSE_TOKEN_START_BLOCK` in the root `.env` (see `.env.example`), then run
`make reset`, which erases the local data.
