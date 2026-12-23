package repository

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/ViniluzCX/chainpulse/api/internal/model"
)

// Balances computes balances from the indexed transfers.
type Balances struct {
	pool *pgxpool.Pool
}

// NewBalances returns a repository backed by pool.
func NewBalances(pool *pgxpool.Pool) *Balances {
	return &Balances{pool: pool}
}

// Get returns the amount received minus the amount sent by address. The sums run
// in PostgreSQL, on NUMERIC, and arrive as text.
func (r *Balances) Get(ctx context.Context, address string) (model.Balance, error) {
	// A single statement, so both sums and the block see the same data.
	const query = `
		SELECT
			(COALESCE((SELECT SUM(value) FROM transfers WHERE to_address = $1), 0)
			 - COALESCE((SELECT SUM(value) FROM transfers WHERE from_address = $1), 0))::text,
			(SELECT MAX(number) FROM blocks)`

	balance := model.Balance{Address: address}
	if err := r.pool.QueryRow(ctx, query, address).Scan(&balance.Balance, &balance.BlockNumber); err != nil {
		return model.Balance{}, fmt.Errorf("query balance: %w", err)
	}

	return balance, nil
}
