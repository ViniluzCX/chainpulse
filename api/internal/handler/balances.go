package handler

import (
	"context"
	"net/http"

	"github.com/ViniluzCX/chainpulse/api/internal/model"
)

// BalanceStore is the data the balance endpoint reads.
type BalanceStore interface {
	Get(ctx context.Context, address string) (model.Balance, error)
}

// Balances serves the balance endpoint.
type Balances struct {
	Store BalanceStore
}

// Get handles GET /api/v1/balances/{address}.
func (h Balances) Get(w http.ResponseWriter, r *http.Request) {
	address, ok := model.ParseAddress(r.PathValue("address"))
	if !ok {
		writeError(w, http.StatusBadRequest, "invalid address")
		return
	}

	balance, err := h.Store.Get(r.Context(), address)
	if err != nil {
		writeInternalError(w, r, err)
		return
	}
	writeJSON(w, http.StatusOK, balance)
}
