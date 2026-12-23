# Arquitetura

## Visão de Alto Nível

O ChainPulse segue uma arquitetura de microserviços com separação clara entre **ingestão** e **serving**:

```
                    ┌─────────────────┐
                    │   Ethereum      │
                    │   (Sepolia)     │
                    └────────┬────────┘
                             │
                     eth_subscribe
                     (WebSocket)
                             │
                             ▼
┌─────────────────────────────────────────────────┐
│                 chainpulse-indexer               │
│                   (Elixir/OTP)                   │
│                                                  │
│  ┌─────────────────────────────────────────┐     │
│  │            Application                   │     │
│  │  (Supervision Tree)                      │     │
│  │                                          │     │
│  │  ┌──────────────┐  ┌─────────────────┐  │     │
│  │  │ BlockWatcher │  │  ChainState     │  │     │
│  │  │ (GenServer)  │  │  (GenServer)    │  │     │
│  │  │              │  │                 │  │     │
│  │  │ • Conecta ao │  │ • Último bloco  │  │     │
│  │  │   nó via WS  │  │   processado   │  │     │
│  │  │ • Detecta    │  │ • Chain ID     │  │     │
│  │  │   novos      │  │ • Status da    │  │     │
│  │  │   blocos     │  │   conexão      │  │     │
│  │  └──────┬───────┘  └─────────────────┘  │     │
│  │         │                                │     │
│  │         ▼                                │     │
│  │  ┌──────────────────┐                    │     │
│  │  │ EventProcessor   │                    │     │
│  │  │ (Broadway)       │                    │     │
│  │  │                  │                    │     │
│  │  │ • Filtra eventos │                    │     │
│  │  │   por contrato   │                    │     │
│  │  │ • Decodifica     │                    │     │
│  │  │   logs           │                    │     │
│  │  │ • Backpressure   │                    │     │
│  │  └──────┬───────────┘                    │     │
│  │         │                                │     │
│  └─────────┼────────────────────────────────┘     │
│            │                                      │
└────────────┼──────────────────────────────────────┘
             │
             │  Ecto (INSERT)
             ▼
      ┌──────────────┐
      │  PostgreSQL   │
      │              │
      │  • blocks    │
      │  • transfers │
      │  • balances  │
      │  • events    │
      └──────┬───────┘
             │
             │  pgx (SELECT)
             ▼
┌──────────────────────────────────────┐
│          chainpulse-api              │
│            (Go)                      │
│                                      │
│  ┌────────────────────────────────┐  │
│  │          HTTP Router           │  │
│  │                                │  │
│  │  GET /api/transfers            │  │
│  │  GET /api/transfers/:address   │  │
│  │  GET /api/balances/:address    │  │
│  │  GET /api/blocks               │  │
│  │  GET /api/blocks/:number       │  │
│  │  GET /api/stats                │  │
│  │  GET /api/health               │  │
│  └────────────────────────────────┘  │
│                                      │
│  ┌──────────┐  ┌──────────────────┐  │
│  │ Handler  │→ │   Repository     │  │
│  │ (HTTP)   │  │   (PostgreSQL)   │  │
│  └──────────┘  └──────────────────┘  │
│                                      │
└──────────────────────────────────────┘
```

---

## Componentes

### 1. contracts/ — Smart Contracts (Solidity)

**Responsabilidade:** Definir o token ERC-20 e seus eventos.

- `PulseToken.sol` — Token ERC-20 baseado em OpenZeppelin
- Eventos emitidos: `Transfer(address from, address to, uint256 value)` e `Approval(address owner, address spender, uint256 value)`
- Deploy via Hardhat na testnet Sepolia

O contrato é simples por design — o foco do projeto é a infraestrutura de indexação, não a complexidade do contrato.

### 2. indexer/ — Indexador (Elixir/OTP)

**Responsabilidade:** Capturar eventos on-chain em tempo real e persistir no banco.

#### Processos OTP

| Processo | Tipo | Responsabilidade |
|---|---|---|
| `BlockWatcher` | GenServer | Mantém conexão WebSocket com o nó. Recebe notificação de novos blocos e envia para processamento. |
| `EventProcessor` | Broadway | Recebe blocos do BlockWatcher, busca logs/eventos do contrato, decodifica e persiste no PostgreSQL. Controla backpressure. |
| `ChainState` | GenServer | Mantém estado compartilhado: último bloco processado, chain ID, status da conexão. Permite retomar de onde parou após restart. |

#### Supervision Tree

```
Application
└── Supervisor (rest_for_one)
    ├── ChainState
    ├── BlockWatcher
    └── EventProcessor (Broadway)
```

Estratégia `rest_for_one`: se o BlockWatcher cair, o EventProcessor também reinicia, garantindo consistência. O ChainState sobrevive independentemente para preservar o estado.

#### Fluxo de Dados

1. `BlockWatcher` recebe notificação de novo bloco via `eth_subscribe("newHeads")`
2. `BlockWatcher` envia o número do bloco para o `EventProcessor`
3. `EventProcessor` chama `eth_getLogs` para buscar eventos do contrato naquele bloco
4. Eventos são decodificados (ABI decode) e inseridos no PostgreSQL via Ecto
5. `ChainState` é atualizado com o último bloco processado

### 3. api/ — API REST (Go)

**Responsabilidade:** Servir os dados indexados via HTTP.

#### Estrutura

```
api/
├── cmd/server/main.go          # Entrypoint
├── internal/
│   ├── handler/                # HTTP handlers
│   │   ├── transfers.go
│   │   ├── balances.go
│   │   ├── blocks.go
│   │   └── stats.go
│   ├── repository/             # Acesso ao banco
│   │   └── postgres.go
│   └── model/                  # Structs de domínio
│       ├── transfer.go
│       ├── balance.go
│       └── block.go
├── go.mod
└── go.sum
```

#### Endpoints

| Método | Rota | Descrição |
|---|---|---|
| GET | `/api/health` | Health check |
| GET | `/api/transfers` | Lista transfers com paginação |
| GET | `/api/transfers/:address` | Transfers de/para um endereço |
| GET | `/api/balances/:address` | Saldo atual de um endereço |
| GET | `/api/blocks` | Blocos indexados recentes |
| GET | `/api/blocks/:number` | Detalhes de um bloco |
| GET | `/api/stats` | Estatísticas gerais |

---

## Banco de Dados

### Schema

```sql
CREATE TABLE blocks (
    number       BIGINT PRIMARY KEY,
    hash         VARCHAR(66) NOT NULL,
    timestamp    TIMESTAMP NOT NULL,
    indexed_at   TIMESTAMP DEFAULT NOW()
);

CREATE TABLE transfers (
    id              BIGSERIAL PRIMARY KEY,
    tx_hash         VARCHAR(66) NOT NULL,
    block_number    BIGINT REFERENCES blocks(number),
    log_index       INTEGER NOT NULL,
    from_address    VARCHAR(42) NOT NULL,
    to_address      VARCHAR(42) NOT NULL,
    value           NUMERIC NOT NULL,
    timestamp       TIMESTAMP NOT NULL,

    UNIQUE(tx_hash, log_index)
);

CREATE TABLE balances (
    address     VARCHAR(42) PRIMARY KEY,
    balance     NUMERIC NOT NULL DEFAULT 0,
    updated_at  TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_transfers_from ON transfers(from_address);
CREATE INDEX idx_transfers_to ON transfers(to_address);
CREATE INDEX idx_transfers_block ON transfers(block_number);
CREATE INDEX idx_transfers_timestamp ON transfers(timestamp);
```

---

## Comunicação Entre Serviços

Os serviços se comunicam **apenas através do banco de dados**:

- **Indexer → PostgreSQL**: INSERT de blocos, transfers e atualização de balances
- **PostgreSQL → API**: SELECT para consultas

Não há comunicação direta entre o indexador e a API. Isso simplifica a arquitetura e permite que cada serviço escale e faça deploy independentemente.

---

## Ambiente de Desenvolvimento

- **Rede Ethereum**: Sepolia testnet (ou Hardhat Network local para desenvolvimento)
- **Nó Ethereum**: Alchemy ou Infura (plano gratuito, acesso via WebSocket)
- **PostgreSQL**: Local via Docker
- **Containers**: Docker Compose para subir todos os serviços localmente
