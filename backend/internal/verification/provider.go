package verification

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"
)

type Provider interface {
	Start(context.Context, string) error
	Confirm(context.Context, string, string) (bool, error)
}

// TwilioVerify uses Twilio's Verify API. Credentials are read from environment
// by the server and are never returned to or logged by this package.
type TwilioVerify struct {
	accountSID, authToken, serviceSID string
	client                            *http.Client
}

func NewTwilio(accountSID, authToken, serviceSID string) *TwilioVerify {
	return &TwilioVerify{accountSID: accountSID, authToken: authToken, serviceSID: serviceSID, client: &http.Client{Timeout: 10 * time.Second}}
}
func (t *TwilioVerify) request(ctx context.Context, endpoint string, values url.Values) (int, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, strings.NewReader(values.Encode()))
	if err != nil {
		return 0, err
	}
	req.SetBasicAuth(t.accountSID, t.authToken)
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := t.client.Do(req)
	if err != nil {
		return 0, err
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return resp.StatusCode, fmt.Errorf("verification provider returned HTTP %d", resp.StatusCode)
	}
	var body struct {
		Status string `json:"status"`
	}
	if err = json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return 0, err
	}
	if body.Status == "canceled" || body.Status == "failed" {
		return resp.StatusCode, fmt.Errorf("verification provider reported %s", body.Status)
	}
	return resp.StatusCode, nil
}
func (t *TwilioVerify) Start(ctx context.Context, phone string) error {
	endpoint := fmt.Sprintf("https://verify.twilio.com/v2/Services/%s/Verifications", url.PathEscape(t.serviceSID))
	_, err := t.request(ctx, endpoint, url.Values{"To": {phone}, "Channel": {"sms"}})
	return err
}
func (t *TwilioVerify) Confirm(ctx context.Context, phone, code string) (bool, error) {
	endpoint := fmt.Sprintf("https://verify.twilio.com/v2/Services/%s/VerificationCheck", url.PathEscape(t.serviceSID))
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, strings.NewReader(url.Values{"To": {phone}, "Code": {code}}.Encode()))
	if err != nil {
		return false, err
	}
	req.SetBasicAuth(t.accountSID, t.authToken)
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := t.client.Do(req)
	if err != nil {
		return false, err
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return false, fmt.Errorf("verification provider returned HTTP %d", resp.StatusCode)
	}
	var body struct {
		Status string `json:"status"`
	}
	if err = json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return false, err
	}
	return body.Status == "approved", nil
}
