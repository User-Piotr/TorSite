// Liveness probe for the nginx container, replacing `curl -I --unix-socket`.
// The hardened runtime has no curl, no package manager, and busybox nc has no
// -U, so the probe has to be a dependency-free static binary.
package main

import (
	"context"
	"fmt"
	"net"
	"net/http"
	"os"
	"time"
)

func main() {
	socket := os.Getenv("NGINX_SOCKET")
	if socket == "" {
		socket = "/run/app/sock"
	}

	client := &http.Client{
		Timeout: 5 * time.Second,
		Transport: &http.Transport{
			DialContext: func(ctx context.Context, _, _ string) (net.Conn, error) {
				return (&net.Dialer{}).DialContext(ctx, "unix", socket)
			},
		},
	}

	resp, err := client.Head("http://localhost/")
	if err != nil {
		fmt.Fprintf(os.Stderr, "healthcheck: %v\n", err)
		os.Exit(1)
	}
	defer resp.Body.Close()

	if resp.StatusCode >= 400 {
		fmt.Fprintf(os.Stderr, "healthcheck: HTTP %d\n", resp.StatusCode)
		os.Exit(1)
	}
}
