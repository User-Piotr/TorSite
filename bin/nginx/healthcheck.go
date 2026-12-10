// Liveness probe for the nginx container.
//
// The old healthcheck shelled out to `curl -I --fail --unix-socket`. The
// hardened runtime image ships neither curl nor a netcat that speaks AF_UNIX
// (busybox nc has no -U), and it has no package manager to add one. A static
// binary with no shared-library dependencies is the only thing that still
// works there, so the probe is compiled in a build stage and copied in.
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
