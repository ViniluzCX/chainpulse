# Decisões Técnicas

Este documento explica as escolhas de linguagens e ferramentas do ChainPulse, e por que cada uma foi escolhida para o seu papel.

---

## Por que três linguagens?

Cada serviço do ChainPulse tem um perfil de execução diferente. Em vez de forçar uma linguagem em um papel que não é o seu forte, escolhemos a ferramenta certa para cada trabalho:

- **Solidity** — é a linguagem dos smart contracts no Ethereum. Não há escolha aqui: se o contrato roda na EVM, é Solidity (ou Vyper, mas Solidity tem ecossistema maior).
- **Elixir/OTP** — indexação é um problema de processos de longa duração, conexões persistentes e recuperação de falhas. OTP foi construído para isso.
- **Go** — servir uma API REST de alta performance com binário único e deploy simples. Go é direto ao ponto para esse tipo de serviço.

---

## Solidity — Smart Contracts

### O que faz no projeto
Define o token ERC-20 que será deployado na testnet Sepolia. O contrato emite eventos (`Transfer`, `Approval`) que são a fonte de dados do indexador.

### Por que Solidity
- Linguagem padrão para smart contracts na EVM
- Ecossistema maduro: OpenZeppelin para contratos auditados, Hardhat para desenvolvimento
- Maior quantidade de documentação, tutoriais e ferramentas disponíveis

### Alternativas consideradas
- **Vyper** — mais simples e seguro por design, mas ecossistema menor. Para um ERC-20 padrão, Solidity com OpenZeppelin é mais prático.

---

## Elixir/OTP — Indexador

### O que faz no projeto
Conecta a um nó Ethereum via WebSocket, escuta eventos dos contratos monitorados, processa os dados e persiste no PostgreSQL.

### Por que Elixir/OTP

**GenServer para estado e conexões persistentes:**
O indexador precisa manter uma conexão WebSocket aberta com o nó Ethereum e rastrear qual foi o último bloco processado. Um GenServer encapsula esse estado e essa conexão em um processo isolado.

**Supervision trees para resiliência:**
Conexões com nós Ethereum caem. O nó reinicia, a rede oscila, o rate limit é atingido. Com OTP, o Supervisor detecta a falha e reinicia o processo automaticamente, com backoff configurável. O indexador reconecta e retoma do último bloco salvo — sem intervenção manual.

**Concorrência leve para múltiplos contratos:**
Se quisermos monitorar vários contratos, cada um pode ter seu próprio processo (GenServer). Processos no BEAM são extremamente leves (~2KB cada), então escalar para centenas de contratos monitorados é trivial.

**Broadway/GenStage para backpressure:**
Quando o indexador está processando um range grande de blocos históricos (backfill), Broadway permite controlar a taxa de processamento para não sobrecarregar o banco de dados.

**Hot code reloading:**
Em um indexador que roda 24/7, poder atualizar a lógica de processamento sem derrubar o serviço é valioso.

### Alternativas consideradas
- **Go** — excelente para concorrência com goroutines, mas gerenciar reconexão, estado e supervisão exige código manual que o OTP dá de graça.
- **Rust** — performance máxima, mas overengineering para um indexador. O gargalo é I/O (rede e banco), não CPU.
- **Node.js** — ethers.js é ótimo para interagir com Ethereum, mas o modelo single-thread com event loop não é ideal para processos de longa duração com múltiplas conexões.

---

## Go — API REST

### O que faz no projeto
Lê os dados indexados no PostgreSQL e os serve via endpoints REST. É o ponto de entrada para qualquer cliente que queira consultar os dados on-chain processados.

### Por que Go

**Performance para servir requests:**
Go compila para um binário nativo com garbage collector de baixa latência. Para uma API que recebe muitas requests de leitura, é difícil bater a combinação de performance e simplicidade.

**Binário único, deploy simples:**
`go build` gera um único executável sem dependências. Facilita containerização e deploy.

**Tipagem forte na serialização:**
Structs Go mapeiam diretamente para JSON e para rows do banco. Sem surpresas na serialização.

**Ecossistema Ethereum em Go:**
O go-ethereum (geth) fornece o `abigen` para gerar bindings tipados a partir da ABI do contrato. Se a API precisar fazer chamadas diretas ao contrato (read calls), os bindings já estão prontos.

### Alternativas consideradas
- **Elixir/Phoenix** — poderia servir a API também, mas usar Go aqui demonstra a linguagem e mantém a separação clara entre ingestão (Elixir) e serving (Go).
- **Rust (Axum/Actix)** — excelente performance, mas tempo de compilação e complexidade desnecessários para uma API CRUD de leitura.

---

## PostgreSQL — Banco de Dados

### Por que PostgreSQL
- Suporte nativo a tipos úteis para blockchain: `NUMERIC` para valores wei (uint256), `BYTEA` para endereços e hashes
- JSONB para dados flexíveis de eventos
- Índices eficientes para queries por endereço, bloco e timestamp
- Ambos os serviços (Elixir com Ecto, Go com pgx/sqlx) têm drivers maduros

### Alternativas consideradas
- **ClickHouse** — melhor para analytics em grande escala, mas adiciona complexidade operacional. PostgreSQL é suficiente para o escopo do projeto e pode ser substituído depois se necessário.

---

## Hardhat — Tooling de Contratos

### Por que Hardhat
- Rede local para desenvolvimento (Hardhat Network)
- Deploy scriptável em JavaScript/TypeScript
- Plugin do Etherscan para verificação de contratos
- Integração com OpenZeppelin

### Alternativas consideradas
- **Foundry** — mais rápido, testes em Solidity. Excelente ferramenta, mas Hardhat tem mais tutoriais e plugins para quem está começando.
