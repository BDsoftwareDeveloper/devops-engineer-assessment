.PHONY: test build run docker-build compose-up compose-down

test:
	go test -race -cover ./...

build:
	go build ./...

run:
	go run ./cmd/server

docker-build:
	docker build -t assessment-api:local .

compose-up:
	docker compose up --build -d

compose-down:
	docker compose down
