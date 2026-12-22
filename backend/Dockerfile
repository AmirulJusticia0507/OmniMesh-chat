FROM golang:1.25-alpine AS build

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/omnimchat ./cmd/server

FROM alpine:3.22
RUN apk add --no-cache ca-certificates wget && adduser -D -H -u 10001 app
COPY --from=build /out/omnimchat /usr/local/bin/omnimchat
USER app
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/omnimchat"]
