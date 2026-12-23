package handler

import "net/http"

// Routes registers every endpoint.
func Routes(health Health, events Events, balances Balances) *http.ServeMux {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", health.Get)
	mux.HandleFunc("GET /api/v1/transfers", events.ListTransfers)
	mux.HandleFunc("GET /api/v1/balances/{address}", balances.Get)
	mux.HandleFunc("GET /api/v1/stats", events.Stats)
	return mux
}
