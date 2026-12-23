package middleware

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestCORS(t *testing.T) {
	next := http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
	})

	tests := []struct {
		name      string
		origins   string
		method    string
		origin    string
		allow     string
		status    int
		preflight bool
	}{
		{"any origin", "*", http.MethodGet, "http://a.test", "*", http.StatusOK, false},
		{"listed origin", "http://a.test, http://b.test", http.MethodGet, "http://b.test", "http://b.test", http.StatusOK, false},
		{"unlisted origin", "http://a.test", http.MethodGet, "http://c.test", "", http.StatusOK, false},
		{"preflight", "*", http.MethodOptions, "http://a.test", "*", http.StatusNoContent, true},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			request := httptest.NewRequest(test.method, "/", nil)
			request.Header.Set("Origin", test.origin)
			if test.preflight {
				request.Header.Set("Access-Control-Request-Method", http.MethodGet)
			}
			response := httptest.NewRecorder()

			CORS(test.origins, next).ServeHTTP(response, request)

			if got := response.Header().Get("Access-Control-Allow-Origin"); got != test.allow {
				t.Errorf("allow origin = %q, want %q", got, test.allow)
			}
			if response.Code != test.status {
				t.Errorf("status = %d, want %d", response.Code, test.status)
			}
		})
	}
}
