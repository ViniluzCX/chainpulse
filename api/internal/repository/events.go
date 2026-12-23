// Package repository reads the data written by the indexer.
package repository

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/ViniluzCX/chainpulse/api/internal/model"
)

// Events reads indexed events.
type Events struct {
	pool *pgxpool.Pool
}

// NewEvents returns a repository backed by pool.
func NewEvents(pool *pgxpool.Pool) *Events {
	return &Events{pool: pool}
}

// ListTransfers returns a page of transfers, newest first, and the total number
// of matching transfers. An empty address matches every transfer.
func (r *Events) ListTransfers(ctx context.Context, address string, page model.Pagination) ([]model.Transfer, int64, error) {
	where, args := "", []any{}
	if address != "" {
		where = "WHERE from_address = $1 OR to_address = $1"
		args = append(args, address)
	}

	var (
		transfers []model.Transfer
		total     int64
	)

	// One snapshot, so the total agrees with the page while the indexer writes.
	options := pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly}
	err := pgx.BeginTxFunc(ctx, r.pool, options, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, "SELECT COUNT(*) FROM transfers "+where, args...).Scan(&total); err != nil {
			return fmt.Errorf("count transfers: %w", err)
		}

		query := fmt.Sprintf(`
			SELECT tx_hash, block_number, log_index, from_address, to_address, value::text, timestamp
			FROM transfers %s
			ORDER BY block_number DESC, log_index DESC, id DESC
			LIMIT $%d OFFSET $%d`, where, len(args)+1, len(args)+2)

		rows, err := tx.Query(ctx, query, append(args, page.PerPage, page.Offset())...)
		if err != nil {
			return fmt.Errorf("query transfers: %w", err)
		}

		transfers, err = pgx.CollectRows(rows, pgx.RowToStructByPos[model.Transfer])
		if err != nil {
			return fmt.Errorf("read transfers: %w", err)
		}
		return nil
	})

	return transfers, total, err
}

// Stats returns totals over the indexed data. The zero address, source of mints
// and target of burns, is not counted as an address.
func (r *Events) Stats(ctx context.Context) (model.Stats, error) {
	const query = `
		SELECT
			(SELECT COUNT(*) FROM transfers),
			(SELECT MAX(number) FROM blocks),
			(SELECT COUNT(*) FROM (
				SELECT from_address AS address FROM transfers
				UNION
				SELECT to_address FROM transfers
			) AS a WHERE address <> '0x0000000000000000000000000000000000000000')`

	var stats model.Stats
	err := r.pool.QueryRow(ctx, query).Scan(&stats.TotalTransfers, &stats.LastBlock, &stats.UniqueAddresses)
	if err != nil {
		return model.Stats{}, fmt.Errorf("query stats: %w", err)
	}

	return stats, nil
}
