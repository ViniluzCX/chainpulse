package handler

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/ViniluzCX/chainpulse/api/internal/model"
)

var (
	alice = "0x" + strings.Repeat("a", 40)
	bob   = "0x" + strings.Repeat("b", 40)
)

// fakeStore records what the handlers ask for, or fails with err.
type fakeStore struct {
	err     error
	address string
	page    model.Pagination
}

func (f *fakeStore) ListTransfers(_ context.Context, address string, page model.Pagination) ([]model.Transfer, int64, error) {
	f.address, f.page = address, page
	return nil, 0, f.err
}

func (f *fakeStore) Stats(context.Context) (model.Stats, error) {
	return model.Stats{}, f.err
}

func (f *fakeStore) Get(_ context.Context, address string) (model.Balance, error) {
	f.address = address
	return model.Balance{Address: address, Balance: "0"}, f.err
}

func (f *fakeStore) Ping(context.Context) error {
	return f.err
}

func serve(store *fakeStore, target string) *httptest.ResponseRecorder {
	routes := Routes(Health{DB: store}, Events{Store: store}, Balances{Store: store})
	response := httptest.NewRecorder()
	routes.ServeHTTP(response, httptest.NewRequest(http.MethodGet, target, nil))
	return response
}

func TestPagination(t *testing.T) {
	tests := []struct {
		query   string
		status  int
		page    int
		perPage int
	}{
		{"", http.StatusOK, 1, 20},
		{"?page=3&per_page=50", http.StatusOK, 3, 50},
		{"?page=0", http.StatusOK, 1, 20},
		{"?page=-5", http.StatusOK, 1, 20},
		{"?per_page=0", http.StatusOK, 1, 20},
		{"?per_page=-1", http.StatusOK, 1, 20},
		{"?per_page=100", http.StatusOK, 1, 100},
		{"?per_page=101", http.StatusOK, 1, 100},
		{"?page=abc", http.StatusBadRequest, 0, 0},
		{"?per_page=1.5", http.StatusBadRequest, 0, 0},
		{"?page=9223372036854775807", http.StatusBadRequest, 0, 0},
		{"?page=99999999999999999999", http.StatusBadRequest, 0, 0},
	}

	for _, test := range tests {
		t.Run(test.query, func(t *testing.T) {
			store := &fakeStore{}
			response := serve(store, "/api/v1/transfers"+test.query)

			if response.Code != test.status {
				t.Fatalf("status = %d, want %d: %s", response.Code, test.status, response.Body)
			}
			if store.page.Page != test.page || store.page.PerPage != test.perPage {
				t.Errorf("page = %+v, want page %d and per_page %d", store.page, test.page, test.perPage)
			}
		})
	}
}

func TestEmptyListIsAnArray(t *testing.T) {
	response := serve(&fakeStore{}, "/api/v1/transfers")

	want := `{"data":[],"pagination":{"page":1,"per_page":20,"total":0}}`
	if got := strings.TrimSpace(response.Body.String()); got != want {
		t.Errorf("body = %s, want %s", got, want)
	}
}

func TestInvalidAddresses(t *testing.T) {
	for _, target := range []string{
		"/api/v1/transfers?address=",
		"/api/v1/transfers?address=0x123",
		"/api/v1/balances/0x123",
		"/api/v1/balances/not-an-address",
	} {
		t.Run(target, func(t *testing.T) {
			if response := serve(&fakeStore{}, target); response.Code != http.StatusBadRequest {
				t.Errorf("status = %d, want 400", response.Code)
			}
		})
	}
}

func TestInternalErrorsAreHidden(t *testing.T) {
	store := &fakeStore{err: errors.New("secret detail")}

	for _, target := range []string{"/api/v1/transfers", "/api/v1/balances/" + alice, "/api/v1/stats"} {
		t.Run(target, func(t *testing.T) {
			response := serve(store, target)

			if response.Code != http.StatusInternalServerError {
				t.Errorf("status = %d, want 500", response.Code)
			}
			if strings.Contains(response.Body.String(), "secret") {
				t.Errorf("body leaks the cause: %s", response.Body)
			}
		})
	}
}

func TestHealth(t *testing.T) {
	tests := []struct {
		name   string
		err    error
		status int
		body   healthResponse
	}{
		{"database up", nil, http.StatusOK, healthResponse{Status: "ok", DB: "connected"}},
		{"database down", errors.New("down"), http.StatusServiceUnavailable, healthResponse{Status: "error", DB: "disconnected"}},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			response := serve(&fakeStore{err: test.err}, "/health")

			var body healthResponse
			if err := json.NewDecoder(response.Body).Decode(&body); err != nil {
				t.Fatal(err)
			}
			if body.Timestamp.IsZero() {
				t.Error("timestamp is missing")
			}
			if response.Code != test.status || body.Status != test.body.Status || body.DB != test.body.DB {
				t.Errorf("got %d %+v", response.Code, body)
			}
		})
	}
}
