package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/cookiejar"
	"net/url"
	"os"
	"strings"
	"time"
)

type apiEnvelope struct {
	Success bool            `json:"success"`
	Msg     string          `json:"msg"`
	Obj     json.RawMessage `json:"obj"`
}

// Example Go client demonstrating authenticated status and Fail2ban queries
// against a Hunnter-UI v2.0.1 management panel.
func main() {
	base := strings.TrimRight(os.Getenv("HUNNTER_URL"), "/")
	if base == "" {
		base = "http://127.0.0.1:2053"
	}
	user := os.Getenv("HUNNTER_USER")
	pass := os.Getenv("HUNNTER_PASS")
	if user == "" {
		user = "admin"
	}
	if pass == "" {
		pass = "admin"
	}

	jar, _ := cookiejar.New(nil)
	client := &http.Client{Jar: jar, Timeout: 10 * time.Second}

	csrf, err := fetchCSRF(client, base)
	if err != nil {
		fmt.Fprintf(os.Stderr, "csrf error: %v\n", err)
		os.Exit(1)
	}

	form := url.Values{"username": {user}, "password": {pass}}
	req, _ := http.NewRequest(http.MethodPost, base+"/login", strings.NewReader(form.Encode()))
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	req.Header.Set("X-CSRF-Token", csrf)
	req.Header.Set("Origin", base)

	resp, err := client.Do(req)
	if err != nil {
		fmt.Fprintf(os.Stderr, "login failed: %v\n", err)
		os.Exit(1)
	}
	defer resp.Body.Close()

	statusResp, err := client.Get(base + "/panel/api/fail2ban/status")
	if err != nil {
		fmt.Fprintf(os.Stderr, "status request failed: %v\n", err)
		os.Exit(1)
	}
	defer statusResp.Body.Close()

	var env apiEnvelope
	if err := json.NewDecoder(statusResp.Body).Decode(&env); err != nil {
		fmt.Fprintf(os.Stderr, "decode error: %v\n", err)
		os.Exit(1)
	}
	fmt.Printf("Hunnter-UI Fail2ban API success=%v payload=%s\n", env.Success, string(env.Obj))
}

func fetchCSRF(client *http.Client, base string) (string, error) {
	resp, err := client.Get(base + "/csrf-token")
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	var env struct {
		Obj string `json:"obj"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&env); err != nil {
		return "", err
	}
	return env.Obj, nil
}
