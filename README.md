# ChainPulse

Indexador de blockchain em tempo real que monitora eventos de smart contracts na rede Ethereum, persiste os dados e os disponibiliza através de uma API REST.

## O Problema

Blockchains são append-only logs distribuídos. Consultar dados diretamente de um nó Ethereum é lento, limitado e não permite queries complexas. Projetos como Etherscan, Dune Analytics e The Graph existem para resolver exatamente isso: transformar dados on-chain em dados consultáveis.

O ChainPulse resolve esse problema em escala menor — monitora contratos específicos, captura seus eventos em tempo real via WebSocket, e persiste tudo em PostgreSQL para consulta rápida.

## Visão Geral

O projeto é composto por três serviços independentes, cada um escrito na linguagem que melhor se encaixa no seu papel:

```
Ethereum (Sepolia Testnet)
        │
        │ WebSocket (eventos em tempo real)
        ▼
┌──────────────────────────┐
│   chainpulse-indexer     │
│   (Elixir/OTP)           │
│                          │
│   • Escuta eventos       │
│   • Processa blocos      │
│   • Persiste no banco    │
└──────────┬───────────────┘
           │
           ▼
      PostgreSQL
           │
           │ leitura
           ▼
┌──────────────────────────┐
│   chainpulse-api         │
│   (Go)                   │
│                          │
│   • REST API             │
│   • Consulta de eventos  │
│   • Saldos e histórico   │
└──────────────────────────┘
```

O smart contract (Solidity) é deployado na testnet e serve como fonte dos eventos que o indexador captura.

## Stack

| Componente | Linguagem | Papel |
|---|---|---|
| Smart Contracts | Solidity | Token ERC-20, emissão de eventos on-chain |
| Indexador | Elixir/OTP | Captura e processamento de eventos em tempo real |
| API | Go | Servir dados indexados via REST |
| Banco de Dados | PostgreSQL | Persistência dos eventos e estado processado |
| Deploy de Contratos | Hardhat | Compilação, testes e deploy na testnet |

## Estrutura do Repositório

```
chainpulse/
├── contracts/          # Smart contracts (Solidity + Hardhat)
│   ├── contracts/      # Código Solidity
│   ├── scripts/        # Scripts de deploy
│   ├── test/           # Testes dos contratos
│   └── hardhat.config.js
│
├── indexer/            # Indexador (Elixir/OTP)
│   ├── lib/
│   │   ├── chainpulse/
│   │   │   ├── application.ex
│   │   │   ├── block_watcher.ex      # GenServer - monitora novos blocos
│   │   │   ├── event_processor.ex    # Broadway - processa eventos
│   │   │   └── chain_state.ex        # GenServer - estado da chain
│   │   └── chainpulse.ex
│   └── mix.exs
│
├── api/                # API REST (Go)
│   ├── cmd/
│   │   └── server/
│   │       └── main.go
│   ├── internal/
│   │   ├── handler/
│   │   ├── repository/
│   │   └── model/
│   └── go.mod
│
├── docs/               # Documentação adicional
│   ├── ARCHITECTURE.md
│   └── DECISIONS.md
│
└── README.md
```

## Resultado Esperado

Ao final do projeto, o ChainPulse será capaz de:

1. **Deploy de contrato** — Um token ERC-20 deployado na testnet Sepolia com eventos de `Transfer` e `Approval`
2. **Indexação em tempo real** — O serviço Elixir conecta ao nó via WebSocket, detecta novos blocos, filtra eventos do contrato e persiste no PostgreSQL
3. **Resiliência** — Se a conexão com o nó cair, o Supervisor do OTP reinicia o processo e ele reconecta a partir do último bloco processado
4. **API de consulta** — Endpoints REST em Go para consultar:
   - Histórico de transferências de um endereço
   - Saldo atual de um endereço
   - Estatísticas gerais (total de transfers, volume, holders)
   - Eventos recentes em tempo real
5. **Observabilidade** — Logs estruturados e métricas básicas de cada serviço

## Como Rodar

Só é preciso ter Docker e `make`.

```bash
make up      # sobe PostgreSQL, nó Hardhat local, deploy do contrato, indexador e API
make logs    # acompanha os logs
make test    # roda os testes de cada componente, em containers
make down    # para tudo
make reset   # apaga os dados e sobe de novo
```

A API fica em <http://localhost:8080> e o nó local em <http://localhost:8545>. As portas só são publicadas em `127.0.0.1`. As credenciais padrão são apenas para desenvolvimento; para mudá-las, copie [.env.example](.env.example) para `.env`.

> A chain local não é persistida, mas o banco é. Depois de um `make down` (ou de reiniciar o Docker ou o nó), use `make reset`: senão o banco mistura dados da chain antiga com os da nova.

Para deploy na Sepolia, preencha `contracts/.env` e rode:

```bash
docker compose run --rm --build --no-deps --env-from-file contracts/.env hardhat-node npm run deploy:sepolia
```

## Licença

MIT
