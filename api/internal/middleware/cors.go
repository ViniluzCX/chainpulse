package middleware

import (
	"net/http"
	"slices"
	"strings"
)

// CORS allows browser requests from origins, a comma separated list or "*".
func CORS(origins string, next http.Handler) http.Handler {
	var allowed []string
	for origin := range strings.SplitSeq(origins, ",") {
		allowed = append(allowed, strings.TrimSpace(origin))
	}
	allowAll := slices.Contains(allowed, "*")

	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		origin := r.Header.Get("Origin")

		switch {
		case allowAll:
			w.Header().Set("Access-Control-Allow-Origin", "*")
		default:
			// The answer depends on the origin, so caches must not mix them.
			w.Header().Add("Vary", "Origin")
			if origin != "" && slices.Contains(allowed, origin) {
				w.Header().Set("Access-Control-Allow-Origin", origin)
			}
		}

		// Preflight request.
		if r.Method == http.MethodOptions && r.Header.Get("Access-Control-Request-Method") != "" {
			w.Header().Set("Access-Control-Allow-Methods", "GET, OPTIONS")
			w.Header().Set("Access-Control-Allow-Headers", "Content-Type")
			w.Header().Set("Access-Control-Max-Age", "600")
			w.WriteHeader(http.StatusNoContent)
			return
		}

		next.ServeHTTP(w, r)
	})
}
