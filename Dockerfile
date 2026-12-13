# syntax=docker/dockerfile:1.7
FROM golang:1.25.5-alpine3.22 AS build
WORKDIR /src
RUN apk add --no-cache ca-certificates
COPY go.mod ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/server ./cmd/server

FROM alpine:3.22.2
RUN apk add --no-cache ca-certificates \
    && addgroup -S app && adduser -S -G app -u 10001 app
WORKDIR /app
COPY --from=build --chown=app:app /out/server /app/server
USER app:app
EXPOSE 8080
ENV HTTP_ADDR=:8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/health || exit 1
LABEL org.opencontainers.image.title="devops-engineer-assessment-api" \
      org.opencontainers.image.description="Go HTTP service for DevOps assessment"
ENTRYPOINT ["/app/server"]
