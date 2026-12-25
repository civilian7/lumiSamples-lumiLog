// go run .
package main

import (
	"fmt"
	"log/slog"

	"lumilog"
)

func main() {
	lumilog.Start("GoSample")

	// 1. straight to the viewer
	lumilog.Info("db", "connected")
	lumilog.Warn("cache", "miss ratio 41%")
	lumilog.Fail("http", "request failed")
	lumilog.LogObject(lumilog.Information, "order", "created", map[string]any{"id": "20261225-0032", "total": 48000})
	lumilog.LogBytes(lumilog.Debug, "packet", "received 16 bytes", []byte{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15})

	// 2. through log/slog
	logger := slog.New(lumilog.NewHandler("GoSample", slog.LevelDebug)).WithGroup("orders")
	logger.Info("order paid", "id", "20261225-0032")
	logger.Error("order failed", "id", "20261225-0033", "reason", "stock is short")

	lumilog.Stop()
	fmt.Println("sent")
}
