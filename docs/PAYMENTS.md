# Payments (lo_keys)

Mock provider for development. Set `PAYMENT_PROVIDER=mock` in `.env`.

## Flow

1. `GET /payments/packages` — list active packages.
2. `POST /payments/orders` with `{ packageId }` — creates pending order + checkout URL.
3. Complete payment via `POST /payments/mock/complete` with `{ orderId }` (dev only) or provider webhook.
4. On success, one `lo_key` is minted per quantity and linked to the order.

## Using a lo_key

- `POST /room-requests` with `{ username, name, loKeyId }` — proposes a room; the key is
  consumed when the invitee accepts (`POST /room-requests/:id/accept`), never on decline.
- Later invites to that room use `POST /rooms/:id/invite`; others join with the
  `invitationLink` it returns via `POST /rooms/join?token=…`.

## Production

Implement `PaymentProvider` (Stripe, etc.), verify webhooks with signature, set `PAYMENT_PROVIDER` accordingly.
