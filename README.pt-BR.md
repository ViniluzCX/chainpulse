# ChainPulse

[English](README.md) · **Português**

Indexador de blockchain em tempo real: acompanha um smart contract na Ethereum, persiste os eventos no PostgreSQL e os disponibiliza através de uma API REST.

## O problema

Consultar dados diretamente de um nó Ethereum é lento e não permite queries complexas. Etherscan, Dune e The Graph resolvem isso transformando dados on-chain em dados consultáveis. O ChainPulse faz o mesmo em escala menor, para um token ERC-20.

## Visão geral

```
Ethereum node (local Hardhat or Sepolia)
        │
        │ WebSocket (newHeads)
        ▼
┌──────────────────────────┐
│   indexer (Elixir/OTP)   │
└──────────┬───────────────┘
           │ grava
           ▼
      PostgreSQL
           │ lê
           ▼
┌──────────────────────────┐
│   api (Go)               │──▶ REST
└──────────────────────────┘
```

Os serviços só se comunicam através do banco de dados.

| Componente | Tecnologia | Papel |
|---|---|---|
| Smart contract | Solidity, Hardhat | Token ERC-20 (PulseToken), testes e deploy |
| Indexador | Elixir/OTP, Broadway | Acompanha os blocos novos e grava os eventos `Transfer` |
| API | Go, `net/http`, pgx | Serve os dados indexados |
| Banco de dados | PostgreSQL | Blocos, transferências e saldos |

## Como rodar

Só é preciso ter Docker e `make`.

```bash
make up      # sobe PostgreSQL, nó Hardhat local, deploy do contrato, indexador e API
make logs    # acompanha os logs
make test    # roda os testes de cada componente, em containers
make down    # para tudo
make reset   # apaga os dados e sobe de novo
```

```bash
curl http://localhost:8080/api/v1/stats
```

A API fica em <http://localhost:8080> e o nó local em <http://localhost:8545>. As portas só são publicadas em `127.0.0.1`. As credenciais padrão são apenas para desenvolvimento; para mudá-las, copie [.env.example](.env.example) para `.env`.

> A chain local não é persistida, mas o banco é. Depois de um `make down` (ou de reiniciar o Docker ou o nó), use `make reset`, senão o banco mistura dados da chain antiga com os da nova.

## API

| Rota | Retorna |
|---|---|
| `GET /health` | Estado da API e do banco |
| `GET /api/v1/transfers?page=1&per_page=20&address=0x…` | Transferências, das mais novas às mais antigas, com filtro opcional por endereço |
| `GET /api/v1/balances/{address}` | Saldo de um endereço |
| `GET /api/v1/stats` | Total de transferências, último bloco e endereços únicos |

Valores uint256 são enviados como string. Detalhes em [api/README.md](api/README.md) (em inglês).

## Sepolia

Para fazer o deploy do contrato, copie `contracts/.env.example` para `contracts/.env`, preencha com uma carteira de testnet descartável e rode:

```bash
docker compose run --rm --build --no-deps --env-from-file contracts/.env hardhat-node npm run deploy:sepolia
```

Para indexá-lo, defina `RPC_URL` (WebSocket), `CONTRACT_ADDRESS` e `PULSE_TOKEN_START_BLOCK` (o bloco do deploy) no `.env` da raiz e rode `make reset`.

## Recursos

- Reconecta com backoff exponencial e preenche os blocos perdidos
- Salvar o mesmo bloco duas vezes é seguro, e um bloco substituído por reorg é revertido
- Logs estruturados na API

Ainda não implementado: eventos `Approval` e métricas.

## Estrutura do repositório

```
chainpulse/
├── contracts/            # Smart contracts (Solidity + Hardhat)
│   ├── contracts/        # PulseToken.sol
│   ├── ignition/         # Módulo do deploy local
│   ├── scripts/          # Scripts de deploy
│   └── test/
├── indexer/              # Indexador (Elixir/OTP)
│   ├── lib/
│   ├── priv/repo/        # Migrations do banco (dono do schema)
│   └── test/
├── api/                  # API REST (Go)
│   ├── cmd/server/
│   └── internal/
├── docs/                 # ARCHITECTURE.md, DECISIONS.md
├── docker-compose.yml
└── Makefile
```

Mais em [docs/](docs/).

## Licença

[MIT](LICENSE)
