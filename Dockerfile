# Two flavours from one file:
#   full : ffmpeg + yt-dlp baked in (default)  -> docker build -t lastcast:latest .
#   slim : ffmpeg only, no yt-dlp              -> docker build --build-arg MEDIA_TOOLS=0 -t lastcast:slim .
#
# The binary is built in a Go builder stage, so `docker build` needs no local pmbin.
FROM golang:1.26-alpine AS build
WORKDIR /src
ARG VERSION=dev
COPY go.mod go.sum ./
RUN go mod download
COPY *.go ./
COPY web ./web
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w -X main.version=${VERSION}" -o /out/lastcast .

FROM alpine:latest
ARG MEDIA_TOOLS=1
ARG VERSION=dev
RUN apk add --no-cache ca-certificates ffmpeg && \
    if [ "$MEDIA_TOOLS" = "1" ]; then apk add --no-cache yt-dlp; fi
LABEL org.opencontainers.image.title="Lastcast" \
      org.opencontainers.image.description="Self-hosted podcast/video library with streaming playback, TTS and gPodder sync" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.licenses="MIT"
WORKDIR /app
COPY --from=build /out/lastcast /app/lastcast
COPY web /app/web
# Create the data directory owned by the runtime user (65532). Without this,
# named-volume mounts (e.g. fnOS app packages) land root-owned and the
# non-root container cannot create its SQLite DB -> SQLITE_CANTOPEN.
RUN mkdir -p /data/cache/tmp && chown -R 65532:65532 /data
ENV PORT=8563 DATA_DIR=/data WEB_DIR=/app/web HOME=/data TMPDIR=/data/cache/tmp
EXPOSE 8563
USER 65532:65532
ENTRYPOINT ["/app/lastcast"]
