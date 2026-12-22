package main

import (
	"context"
	"database/sql"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/amiruljusticia0507/omnimchat/backend/internal/api"
	"github.com/amiruljusticia0507/omnimchat/backend/internal/store"
	"github.com/amiruljusticia0507/omnimchat/backend/internal/verification"
	_ "github.com/jackc/pgx/v5/stdlib"
)

func main() {
	dsn := strings.TrimSpace(os.Getenv("DATABASE_URL"))
	secret := os.Getenv("JWT_SECRET")
	if dsn == "" || len(secret) < 32 {
		log.Fatal("DATABASE_URL and JWT_SECRET (at least 32 characters) are required")
	}
	db, err := sql.Open("pgx", dsn)
	if err != nil {
		log.Fatal(err)
	}
	defer db.Close()
	db.SetMaxOpenConns(20)
	db.SetMaxIdleConns(5)
	db.SetConnMaxLifetime(30 * time.Minute)
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err = db.PingContext(ctx); err != nil {
		log.Fatal(err)
	}
	if err = store.Migrate(ctx, db); err != nil {
		log.Fatal(err)
	}

	svc := api.New(store.New(db), []byte(secret))
	svc.SetAllowedOrigins(strings.Split(os.Getenv("ALLOWED_ORIGINS"), ","))
	if sid, token, service := os.Getenv("TWILIO_ACCOUNT_SID"), os.Getenv("TWILIO_AUTH_TOKEN"), os.Getenv("TWILIO_VERIFY_SERVICE_SID"); sid != "" && token != "" && service != "" {
		svc.SetVerificationProvider(verification.NewTwilio(sid, token, service))
	}
	server := &http.Server{Addr: env("LISTEN_ADDR", ":8080"), Handler: svc.Handler(), ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 15 * time.Second, WriteTimeout: 30 * time.Second, IdleTimeout: 60 * time.Second}
	go func() {
		log.Printf("listening on %s", server.Addr)
		if e := server.ListenAndServe(); e != nil && !errors.Is(e, http.ErrServerClosed) {
			log.Fatal(e)
		}
	}()
	go func() {
		ticker := time.NewTicker(time.Hour)
		defer ticker.Stop()
		for range ticker.C {
			ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
			if err := store.New(db).PurgeExpired(ctx); err != nil {
				log.Printf("message retention cleanup failed: %v", err)
			}
			cancel()
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)
	<-stop
	ctx, cancel = context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := server.Shutdown(ctx); err != nil {
		log.Printf("shutdown: %v", err)
	}
}

func env(k, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(k)); v != "" {
		return v
	}
	return fallback
}
