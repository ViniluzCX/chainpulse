-- Mirrors indexer/priv/repo/migrations, which owns the schema. Keep in sync.
CREATE TABLE blocks (
    number       bigint PRIMARY KEY,
    hash         varchar(66) NOT NULL,
    "timestamp"  timestamp NOT NULL,
    indexed_at   timestamp DEFAULT now()
);

CREATE TABLE transfers (
    id            bigserial PRIMARY KEY,
    tx_hash       varchar(66) NOT NULL,
    block_number  bigint REFERENCES blocks (number),
    log_index     integer NOT NULL,
    from_address  varchar(42) NOT NULL,
    to_address    varchar(42) NOT NULL,
    value         numeric NOT NULL,
    "timestamp"   timestamp NOT NULL,
    UNIQUE (tx_hash, log_index)
);

CREATE INDEX idx_transfers_from ON transfers (from_address);
CREATE INDEX idx_transfers_to ON transfers (to_address);
CREATE INDEX idx_transfers_block ON transfers (block_number);
CREATE INDEX idx_transfers_timestamp ON transfers ("timestamp");
