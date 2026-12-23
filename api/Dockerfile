FROM golang:1.27.5-alpine AS builder
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -o /out/server ./cmd/server

FROM alpine:3.25
RUN adduser -D app
USER app
COPY --from=builder /out/server /server
EXPOSE 8080
CMD ["/server"]
