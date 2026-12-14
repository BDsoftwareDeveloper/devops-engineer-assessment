# syntax=docker/dockerfile:1.7

FROM golang:1.26.12-alpine3.25 AS build

WORKDIR /src

# hadolint ignore=DL3018
RUN apk add --no-cache ca-certificates

COPY go.mod ./
RUN go mod download

COPY . .

RUN CGO_ENABLED=0 GOOS=linux \
    go build -trimpath -ldflags="-s -w" \
    -o /out/server ./cmd/server

FROM alpine:3.25

# hadolint ignore=DL3018
RUN apk update && apk upgrade --no-cache && \
    apk add --no-cache ca-certificates && \
    addgroup -S -g 10001 app && \
    adduser -S -u 10001 -G app app

WORKDIR /app

COPY --from=build --chown=10001:10001 /out/server /app/server

USER 10001:10001

EXPOSE 8080

ENV HTTP_ADDR=:8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/health"]

LABEL org.opencontainers.image.title="devops-engineer-assessment-api" \
      org.opencontainers.image.description="Go HTTP service for DevOps assessment"

ENTRYPOINT ["/app/server"]
