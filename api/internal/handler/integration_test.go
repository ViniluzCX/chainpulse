package handler_test

import (
	"context"
	"encoding/json"
	"math/big"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/ViniluzCX/chainpulse/api/internal/handler"
	"github.com/ViniluzCX/chainpulse/api/internal/model"
	"github.com/ViniluzCX/chainpulse/api/internal/repository"
	"github.com/ViniluzCX/chainpulse/api/internal/testdb"
)

var (
	zero  = "0x" + strings.Repeat("0", 40)
	alice = "0x" + strings.Repeat("a", 40)
	bob   = "0x" + strings.Repeat("b", 40)

	// The largest uint256, which no float or int64 can hold.
	maxUint256 = new(big.Int).Sub(new(big.Int).Lsh(big.NewInt(1), 256), big.NewInt(1)).String()
)

// seed mints maxUint256 to alice in block 10, then alice sends 1 to bob in
// block 11 and bob sends 1 back in block 12.
func seed(t *testing.T, pool *pgxpool.Pool) {
	t.Helper()
	ctx := context.Background()

	for _, block := range []int{10, 11, 12} {
		_, err := pool.Exec(ctx,
			`INSERT INTO blocks (number, hash, "timestamp") VALUES ($1, $2, '2026-01-01 12:00:00')`,
			block, "0xhash")
		if err != nil {
			t.Fatal(err)
		}
	}

	transfers := []struct {
		tx       string
		block    int
		from, to string
		value    string
	}{
		{"0x1", 10, zero, alice, maxUint256},
		{"0x2", 11, alice, bob, "1"},
		{"0x3", 12, bob, alice, "1"},
	}
	for _, transfer := range transfers {
		_, err := pool.Exec(ctx, `
			INSERT INTO transfers (tx_hash, block_number, log_index, from_address, to_address, value, "timestamp")
			VALUES ($1, $2, 0, $3, $4, $5::text::numeric, '2026-01-01 12:00:00')`,
			transfer.tx, transfer.block, transfer.from, transfer.to, transfer.value)
		if err != nil {
			t.Fatal(err)
		}
	}
}

func server(pool *pgxpool.Pool) http.Handler {
	return handler.Routes(
		handler.Health{DB: pool},
		handler.Events{Store: repository.NewEvents(pool)},
		handler.Balances{Store: repository.NewBalances(pool)},
	)
}

func get[T any](t *testing.T, routes http.Handler, target string) T {
	t.Helper()

	response := httptest.NewRecorder()
	routes.ServeHTTP(response, httptest.NewRequest(http.MethodGet, target, nil))
	if response.Code != http.StatusOK {
		t.Fatalf("GET %s = %d: %s", target, response.Code, response.Body)
	}

	var body T
	if err := json.NewDecoder(response.Body).Decode(&body); err != nil {
		t.Fatalf("GET %s: %v", target, err)
	}
	return body
}

func TestTransfers(t *testing.T) {
	pool := testdb.New(t)
	seed(t, pool)
	routes := server(pool)

	tests := []struct {
		query string
		total int64
		txs   string
	}{
		{"", 3, "0x3 0x2 0x1"},
		{"?per_page=2", 3, "0x3 0x2"},
		{"?per_page=2&page=2", 3, "0x1"},
		{"?page=9", 3, ""},
		{"?address=" + bob, 2, "0x3 0x2"},
		{"?address=0x" + strings.Repeat("B", 40), 2, "0x3 0x2"},
		{"?address=" + zero, 1, "0x1"},
		{"?address=0x" + strings.Repeat("c", 40), 0, ""},
	}

	for _, test := range tests {
		t.Run(test.query, func(t *testing.T) {
			page := get[model.Page[model.Transfer]](t, routes, "/api/v1/transfers"+test.query)

			txs := []string{}
			for _, transfer := range page.Data {
				txs = append(txs, transfer.TxHash)
			}
			if got := strings.Join(txs, " "); got != test.txs || page.Pagination.Total != test.total {
				t.Errorf("got %q of %d, want %q of %d", got, page.Pagination.Total, test.txs, test.total)
			}
		})
	}

	oldest := get[model.Page[model.Transfer]](t, routes, "/api/v1/transfers?page=3&per_page=1").Data[0]
	if oldest.Value != maxUint256 {
		t.Errorf("value = %s, want %s", oldest.Value, maxUint256)
	}
}

func TestBalances(t *testing.T) {
	pool := testdb.New(t)
	seed(t, pool)
	routes := server(pool)

	tests := []struct{ address, balance string }{
		{alice, maxUint256},
		{bob, "0"},
		{"0x" + strings.Repeat("c", 40), "0"},
	}

	for _, test := range tests {
		got := get[model.Balance](t, routes, "/api/v1/balances/"+test.address)

		if got.Address != test.address || got.Balance != test.balance {
			t.Errorf("got %+v, want balance %s", got, test.balance)
		}
		if got.BlockNumber == nil || *got.BlockNumber != 12 {
			t.Errorf("block_number = %v, want 12", got.BlockNumber)
		}
	}
}

func TestStats(t *testing.T) {
	pool := testdb.New(t)
	routes := server(pool)

	empty := get[model.Stats](t, routes, "/api/v1/stats")
	if empty.TotalTransfers != 0 || empty.UniqueAddresses != 0 || empty.LastBlock != nil {
		t.Errorf("empty database: %+v", empty)
	}

	seed(t, pool)

	got := get[model.Stats](t, routes, "/api/v1/stats")
	// The zero address is not counted.
	if got.TotalTransfers != 3 || got.UniqueAddresses != 2 || got.LastBlock == nil || *got.LastBlock != 12 {
		t.Errorf("got %+v", got)
	}
}

func TestHealthWithDatabase(t *testing.T) {
	body := get[map[string]string](t, server(testdb.New(t)), "/health")

	if body["status"] != "ok" || body["db"] != "connected" {
		t.Errorf("got %v", body)
	}
}
