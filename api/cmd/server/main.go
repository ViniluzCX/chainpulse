// Command server runs the ChainPulse REST API.
package main

import (
	"cmp"
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/ViniluzCX/chainpulse/api/internal/handler"
	"github.com/ViniluzCX/chainpulse/api/internal/middleware"
	"github.com/ViniluzCX/chainpulse/api/internal/repository"
)

const (
	defaultDatabaseURL = "postgres://postgres:postgres@localhost:5432/chain_pulse_dev"
	shutdownTimeout    = 10 * time.Second
)

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	slog.SetDefault(logger)

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	if err := run(ctx, logger); err != nil {
		logger.Error("server stopped", "error", err)
		os.Exit(1)
	}
}

func run(ctx context.Context, logger *slog.Logger) error {
	// The pool connects on demand, so the API starts even with the database down
	// and /health reports it.
	pool, err := pgxpool.New(ctx, cmp.Or(os.Getenv("DATABASE_URL"), defaultDatabaseURL))
	if err != nil {
		return fmt.Errorf("configure database: %w", err)
	}
	defer pool.Close()

	routes := handler.Routes(
		handler.Health{DB: pool},
		handler.Events{Store: repository.NewEvents(pool)},
		handler.Balances{Store: repository.NewBalances(pool)},
	)

	server := &http.Server{
		Addr:              net.JoinHostPort("", cmp.Or(os.Getenv("PORT"), "8080")),
		Handler:           middleware.Logging(logger, middleware.CORS(cmp.Or(os.Getenv("CORS_ORIGINS"), "*"), routes)),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       2 * time.Minute,
	}

	failed := make(chan error, 1)
	go func() {
		logger.Info("listening", "address", server.Addr)
		failed <- server.ListenAndServe()
	}()

	select {
	case err := <-failed:
		return fmt.Errorf("serve: %w", err)
	case <-ctx.Done():
	}

	logger.Info("shutting down")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), shutdownTimeout)
	defer cancel()

	if err := server.Shutdown(shutdownCtx); err != nil {
		return fmt.Errorf("shut down: %w", err)
	}
	if err := <-failed; !errors.Is(err, http.ErrServerClosed) {
		return fmt.Errorf("serve: %w", err)
	}
	return nil
}
