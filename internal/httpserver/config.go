package httpserver

import (
	"os"
	"time"
)

type Config struct {
	AppName         string
	Environment     string
	Address         string
	ShutdownTimeout time.Duration
}

func LoadConfig() Config {
	return Config{
		AppName:         env("APP_NAME", "assessment-api"),
		Environment:     env("APP_ENV", "development"),
		Address:         env("HTTP_ADDR", ":8080"),
		ShutdownTimeout: durationEnv("SHUTDOWN_TIMEOUT", 10*time.Second),
	}
}

func env(key, fallback string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return fallback
}

func durationEnv(key string, fallback time.Duration) time.Duration {
	value := os.Getenv(key)
	if value == "" {
		return fallback
	}
	d, err := time.ParseDuration(value)
	if err != nil || d <= 0 {
		return fallback
	}
	return d
}
