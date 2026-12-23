// Package handler implements the HTTP endpoints.
package handler

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"math"
	"net/http"
	"net/url"
	"strconv"

	"github.com/ViniluzCX/chainpulse/api/internal/model"
)

const (
	defaultPerPage = 20
	maxPerPage     = 100
)

// EventStore is the data the event endpoints read.
type EventStore interface {
	ListTransfers(ctx context.Context, address string, page model.Pagination) ([]model.Transfer, int64, error)
	Stats(ctx context.Context) (model.Stats, error)
}

// Events serves the transfer and statistics endpoints.
type Events struct {
	Store EventStore
}

// ListTransfers handles GET /api/v1/transfers.
func (h Events) ListTransfers(w http.ResponseWriter, r *http.Request) {
	query := r.URL.Query()

	page, err := parsePagination(query)
	if err != nil {
		writeError(w, http.StatusBadRequest, err.Error())
		return
	}

	address := ""
	if query.Has("address") {
		var ok bool
		if address, ok = model.ParseAddress(query.Get("address")); !ok {
			writeError(w, http.StatusBadRequest, "invalid address")
			return
		}
	}

	transfers, total, err := h.Store.ListTransfers(r.Context(), address, page)
	if err != nil {
		writeInternalError(w, r, err)
		return
	}
	if transfers == nil {
		transfers = []model.Transfer{}
	}

	page.Total = total
	writeJSON(w, http.StatusOK, model.Page[model.Transfer]{Data: transfers, Pagination: page})
}

// Stats handles GET /api/v1/stats.
func (h Events) Stats(w http.ResponseWriter, r *http.Request) {
	stats, err := h.Store.Stats(r.Context())
	if err != nil {
		writeInternalError(w, r, err)
		return
	}
	writeJSON(w, http.StatusOK, stats)
}

// parsePagination reads page and per_page. Values out of range are clamped:
// page below 1 becomes 1, per_page below 1 becomes the default and per_page
// above the maximum becomes the maximum.
func parsePagination(query url.Values) (model.Pagination, error) {
	page, err := intParam(query, "page", 1)
	if err != nil {
		return model.Pagination{}, err
	}
	perPage, err := intParam(query, "per_page", defaultPerPage)
	if err != nil {
		return model.Pagination{}, err
	}

	page = max(page, 1)
	if perPage < 1 {
		perPage = defaultPerPage
	}
	perPage = min(perPage, maxPerPage)

	// Keeps the row offset within an int64.
	if int64(page) > math.MaxInt64/int64(perPage) {
		return model.Pagination{}, errors.New("page is too large")
	}

	return model.Pagination{Page: page, PerPage: perPage}, nil
}

func intParam(query url.Values, name string, fallback int) (int, error) {
	raw := query.Get(name)
	if raw == "" {
		return fallback, nil
	}

	value, err := strconv.Atoi(raw)
	if err != nil {
		return 0, errors.New(name + " must be an integer")
	}
	return value, nil
}

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	// The status is already sent: an error here only means the client left.
	_ = json.NewEncoder(w).Encode(body)
}

func writeError(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, map[string]string{"error": message})
}

// writeInternalError logs the cause and hides it from the client.
func writeInternalError(w http.ResponseWriter, r *http.Request, err error) {
	slog.ErrorContext(r.Context(), "request failed", "path", r.URL.Path, "error", err)
	writeError(w, http.StatusInternalServerError, "internal server error")
}
