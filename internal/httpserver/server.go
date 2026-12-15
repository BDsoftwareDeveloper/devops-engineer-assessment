package httpserver

import (
	"encoding/json"
	"fmt"
	"log/slog"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"
)

var durationBuckets = []float64{
	0.005, 0.01, 0.025, 0.05, 0.1,
	0.25, 0.5, 1, 2.5, 5,
}

type response struct {
	Status string `json:"status"`
	App    string `json:"app,omitempty"`
	Env    string `json:"environment,omitempty"`
}

type metricKey struct {
	method string
	route  string
	status int
}

type metricValue struct {
	count    uint64
	duration float64
	buckets  []uint64
}

type Server struct {
	cfg     Config
	logger  *slog.Logger
	mu      sync.Mutex
	metrics map[metricKey]metricValue
}

func New(cfg Config, logger *slog.Logger) *http.Server {
	s := &Server{cfg: cfg, logger: logger, metrics: make(map[metricKey]metricValue)}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /", s.instrument("/", s.home))
	mux.HandleFunc("GET /health", s.instrument("/health", s.health))
	mux.HandleFunc("GET /metrics", s.metricsHandler)

	return &http.Server{
		Addr: cfg.Address, Handler: mux,
		ReadHeaderTimeout: 5 * time.Second,
		IdleTimeout:       60 * time.Second,
	}
}

func (s *Server) instrument(route string, next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		rec := &statusWriter{ResponseWriter: w, status: http.StatusOK}
		next(rec, r)
		seconds := time.Since(start).Seconds()

		s.mu.Lock()
		key := metricKey{method: r.Method, route: route, status: rec.status}
		value := s.metrics[key]

		if value.buckets == nil {
			value.buckets = make([]uint64, len(durationBuckets))
		}

		value.count++
		value.duration += seconds

		for i, upperBound := range durationBuckets {
			if seconds <= upperBound {
				value.buckets[i]++
			}
		}

		s.metrics[key] = value
		s.mu.Unlock()

		s.logger.Info("http request",
			"method", r.Method, "route", route, "status", rec.status,
			"duration_seconds", seconds, "remote_addr", r.RemoteAddr)
	}
}

func (s *Server) home(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, response{Status: "ok", App: s.cfg.AppName, Env: s.cfg.Environment})
}

func (s *Server) health(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, response{Status: "healthy", App: s.cfg.AppName})
}

func (s *Server) metricsHandler(w http.ResponseWriter, _ *http.Request) {
	s.mu.Lock()
	defer s.mu.Unlock()

	w.Header().Set("Content-Type", "text/plain; version=0.0.4; charset=utf-8")

	_, _ = fmt.Fprintln(w, "# HELP http_requests_total Total HTTP requests.")
	_, _ = fmt.Fprintln(w, "# TYPE http_requests_total counter")

	_, _ = fmt.Fprintln(w, "# HELP http_request_duration_seconds HTTP request duration in seconds.")
	_, _ = fmt.Fprintln(w, "# TYPE http_request_duration_seconds histogram")

	for key, value := range s.metrics {
		labels := fmt.Sprintf(
			`method="%s",route="%s",status="%d"`,
			escapeLabel(key.method),
			escapeLabel(key.route),
			key.status,
		)

		_, _ = fmt.Fprintf(w, "http_requests_total{%s} %d\n", labels, value.count)

		for i, upperBound := range durationBuckets {
			bucketLabels := labels + `,le="` + strconv.FormatFloat(upperBound, 'f', -1, 64) + `"`
			_, _ = fmt.Fprintf(
				w,
				"http_request_duration_seconds_bucket{%s} %d\n",
				bucketLabels,
				value.buckets[i],
			)
		}

		infiniteLabels := labels + `,le="+Inf"`
		_, _ = fmt.Fprintf(
			w,
			"http_request_duration_seconds_bucket{%s} %d\n",
			infiniteLabels,
			value.count,
		)

		_, _ = fmt.Fprintf(
			w,
			"http_request_duration_seconds_sum{%s} %s\n",
			labels,
			strconv.FormatFloat(value.duration, 'f', 6, 64),
		)

		_, _ = fmt.Fprintf(
			w,
			"http_request_duration_seconds_count{%s} %d\n",
			labels,
			value.count,
		)
	}
}

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(body)
}

type statusWriter struct {
	http.ResponseWriter
	status int
}

func (w *statusWriter) WriteHeader(status int) {
	w.status = status
	w.ResponseWriter.WriteHeader(status)
}

func escapeLabel(value string) string {
	return strings.NewReplacer(
		`\\`, `\\\\`,
		`"`, `\"`,
		"\n", `\n`,
	).Replace(value)
}
