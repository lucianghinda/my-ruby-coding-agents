# Plan: outgoing webhooks

## Goal

Customers want to receive an HTTP POST when an order is paid, shipped or
refunded, so they can update their own systems. About 40 accounts asked for
it; we expect up to 200 endpoints and 50k deliveries a day.

## Design

Add a `WebhookEndpoint` model (account, url, secret, event types) and a
`WebhookDelivery` model (endpoint, event, payload, attempts, last error).

Each model that emits events gets an `after_commit` callback that calls
`Webhooks.publish(event_type, record)`. `publish` finds the account's
endpoints for that event type, creates one `WebhookDelivery` per endpoint,
and enqueues `WebhookDeliveryJob` for each.

`WebhookDeliveryJob` signs the JSON payload with the endpoint secret
(HMAC-SHA256 in a `Webhook-Signature` header), POSTs it with a 10 second
timeout, and retries with exponential backoff up to 8 times over about a day.
After the last failure it marks the delivery failed and emails the account
owner.

The payload is the record's `as_json` plus `event_type` and `occurred_at`.

## Steps

1. Migrations and models.
2. `Webhooks.publish` and the callbacks on `Order` and `Refund`.
3. `WebhookDeliveryJob` with signing and retries.
4. Settings page to add and remove endpoints.
5. Tests for signing, retries and the callbacks.
