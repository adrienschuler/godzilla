FROM golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS build
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY cmd/ ./cmd/
COPY gen/ ./gen/
RUN CGO_ENABLED=0 go build -trimpath -ldflags='-s -w' -o server ./cmd

FROM scratch
COPY --from=build /app/server /server
USER 65532
EXPOSE 50051
CMD ["/server"]
