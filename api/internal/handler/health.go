package handler

import (
	"context"
	"log/slog"
	"net/http"
	"time"
)

const pingTimeout = 2 * time.Second

// Pinger checks that the database answers.
type Pinger interface {
	Ping(ctx context.Context) error
}

// Health serves the health endpoint.
type Health struct {
	DB Pinger
}

type healthResponse struct {
	Status    string    `json:"status"`
	DB        string    `json:"db"`
	Timestamp time.Time `json:"timestamp"`
}

// Get handles GET /health. It answers 503 when the database is unreachable.
func (h Health) Get(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), pingTimeout)
	defer cancel()

	response := healthResponse{Status: "ok", DB: "connected", Timestamp: time.Now().UTC()}
	status := http.StatusOK

	if err := h.DB.Ping(ctx); err != nil {
		slog.WarnContext(ctx, "database ping failed", "error", err)
		response.Status, response.DB = "error", "disconnected"
		status = http.StatusServiceUnavailable
	}

	writeJSON(w, status, response)
}
