package httpserver

import (
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func testServer() http.Handler {
	logger := slog.New(slog.NewTextHandler(io.Discard, nil))
	return New(Config{
		AppName:         "test-api",
		Environment:     "test",
		Address:         ":0",
		ShutdownTimeout: time.Second,
	}, logger).Handler
}

func TestRootReturnsJSON(t *testing.T) {
	rec := httptest.NewRecorder()
	testServer().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))

	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"status":"ok"`) {
		t.Fatalf("unexpected response: code=%d body=%s", rec.Code, rec.Body.String())
	}
}

func TestHealthReturnsHealthy(t *testing.T) {
	rec := httptest.NewRecorder()
	testServer().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/health", nil))

	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"status":"healthy"`) {
		t.Fatalf("unexpected response: code=%d body=%s", rec.Code, rec.Body.String())
	}
}

func TestMetricsEndpoint(t *testing.T) {
	handler := testServer()

	handler.ServeHTTP(
		httptest.NewRecorder(),
		httptest.NewRequest(http.MethodGet, "/", nil),
	)

	rec := httptest.NewRecorder()
	handler.ServeHTTP(
		rec,
		httptest.NewRequest(http.MethodGet, "/metrics", nil),
	)

	body := rec.Body.String()

	expected := []string{
		"http_requests_total",
		"# TYPE http_request_duration_seconds histogram",
		`http_request_duration_seconds_bucket{method="GET",route="/",status="200",le="0.005"}`,
		`http_request_duration_seconds_bucket{method="GET",route="/",status="200",le="+Inf"} 1`,
		"http_request_duration_seconds_sum",
		"http_request_duration_seconds_count",
	}

	if rec.Code != http.StatusOK {
		t.Fatalf("unexpected status: %d", rec.Code)
	}

	for _, metric := range expected {
		if !strings.Contains(body, metric) {
			t.Errorf("metrics output missing %q:\n%s", metric, body)
		}
	}
}
