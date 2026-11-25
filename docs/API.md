# API overview (`/api/v1`)

Base URL: `{API_URL}/api/v1`. Auth: `Authorization: Bearer <access_token>` unless noted.

## Auth (Phase 1)

Accounts are identified publicly by `username` and sign in with **username + password**. `email` is
accepted as an alternative sign-in identifier for someone who has forgotten their username, and is
the only identifier used for password recovery. Read endpoints are open to unauthenticated visitors —
send no `Authorization` header to browse as a visitor or guest.

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/auth/signup` | — | Register `email` + `password`; mails a 6-digit OTP and returns `{ status: "pending_verification", email }` (no tokens) |
| POST | `/auth/resend-verification` | — | Re-mail the OTP for `{ email }`; min 30s between sends — throttled 5/min |
| POST | `/auth/verify-email` | — | Confirm `{ email, otp }` (`code` accepted as an alias); returns `{ registrationToken }` (one-token, `purpose: "username"`, 30 min) |
| POST | `/auth/username` | registration token | Set `{ username }` with the registration JWT; returns access + refresh |
| GET | `/auth/suggest-username` | — | Suggest an unused playful `username` (3 digits, collision-checked) |
| POST | `/auth/login` | — | Sign in with `username` **or** `email` + `password`; returns access + refresh |
| POST | `/auth/devices/enroll` | user | Enroll this browser/device for biometric login `{ id (uuid, client-generated), deviceName }` |
| POST | `/auth/devices/login` | — | Passwordless device login `{ id, deviceSecret }`; returns access + refresh with `deviceInfo` claims |
| GET | `/auth/devices` | user | List enrolled devices |
| DELETE | `/auth/devices/:id` | user | Revoke a device |
| POST | `/auth/refresh` | — | Rotate refresh token |
| POST | `/auth/logout` | refresh | Revoke refresh token |
| POST | `/auth/forgot-password` | — | Request reset email |
| POST | `/auth/reset-password` | — | Reset with single-use token |
| GET | `/auth/sessions` | user | List active sessions |
| DELETE | `/auth/sessions/:id` | user | Remote logout |

### Email verification + username (signup flow)

Signup mints a single-use OTP, stored hashed (SHA-256) in `email_verifications`, with a 15-minute TTL
and a 5-attempt cap — exceeding the cap burns the code and forces a resend. The account is created as
`pending_verification` and **cannot sign in** until verified (`401` → `403 EMAIL_NOT_VERIFIED`).
`/auth/resend-verification` invalidates outstanding codes (so only the newest works) and returns the
same response for unknown emails, so it is not an enumeration oracle.

Verified accounts advance to `pending_username`. The `registrationToken` issued by `/auth/verify-email`
is a short-lived JWT with `purpose: "username"`; one call to `/auth/username` consumes it and returns
the real access + refresh pair, moving the account to `active`.

### Biometric / passwordless device login

`POST /auth/devices/enroll` takes a client-generated UUID (`id`) and stores a SHA-256 hash of the
`deviceSecret`; enroll twice with the same `id` just rotates the secret (the timestamp-tied
HMAC dance is the mobile client's job). `POST /auth/devices/login` compares the presented secret with
`timingSafeEqual`, rejects revoked/inactive-device accounts, and issues a token pair whose
`deviceId` / `deviceName` / `biometric: "true"` claims are embedded in the access token. `GET
/auth/devices` lists active enrollments; `DELETE /auth/devices/:id` revokes one. The device login
route is throttled at 10/min.

`/auth/login` accepts exactly one identifier, resolved from a single column, so a value can never
match two accounts. If both are sent, `username` wins. An unknown identifier returns the same
`401 Invalid credentials` as a wrong password, so login is not an enumeration oracle. Omitting both
returns `400`.

`username` must match `^[a-zA-Z0-9_]{3,20}$` and must not be reserved (`admin`, `moderator`,
`support`, `shuk`, `system`, `root`, `guest`, …). Uniqueness is case-insensitive; a taken username
returns `409 Username taken`.

Guest mode is **client-side only**: no account row and no tokens are created, so there is no guest
endpoint. Guests and visitors are indistinguishable to the API and both hit the `JwtAuthGuard`
rejection on any write route.

## Health

| Method | Path | Description |
|--------|------|-------------|
| GET | `/health` | Liveness |
| GET | `/health/ready` | DB + Redis readiness |

## Communities (Phase 2)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/communities` | optional | List public communities (cursor) |
| GET | `/communities/:slug` | optional | Community detail + rules |
| POST | `/communities` | user | Create community (creator = lead mod) |
| POST | `/communities/:id/join` | user | Join community |
| POST | `/communities/:id/leave` | user | Leave community |
| PATCH | `/communities/:id/rules` | mod | Replace rules list |
| PATCH | `/communities/:id/settings` | mod | Update settings |

## Posts (Phase 2)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/posts` | user | Create text or link post |
| GET | `/posts/:id` | optional | Post detail |
| GET | `/communities/:communityId/posts` | — | List published posts (cursor) |

## Media (Phase 2)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/media/upload-url` | user | Presigned PUT URL (quarantine) |

## Comments (Phase 3)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/posts/:postId/comments` | optional | Thread roots + replies |
| POST | `/posts/:postId/comments` | user | Create comment/reply |
| PATCH | `/posts/:postId/comments/:id` | user | Edit own |
| DELETE | `/posts/:postId/comments/:id` | user | Soft-delete own |

## Votes (Phase 3)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/votes` | user | Up/down post or comment (`value`: 1 or -1) — poll votes and comment votes still exist server-side, but the mobile app no longer offers up/down voting |

## Preferences (Phase 3)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/preferences/topics` | - | Interest catalog: `data` of `{ slug, label, blurb }` plus `minSelections` |
| GET | `/preferences/me` | user | `{ topics, onboardingCompleted, updatedAt }` |
| PUT | `/preferences/me` | user | Replace topics (`topics`, min `minSelections`); `completeOnboarding` defaults to true |

## Feed (Phase 3)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/feed?kind=home\|popular\|new` | optional | Cursor-paginated; ranking by `comment_count` |

`kind=home` is personalised: joined communities first, and — for a member who
has joined nothing — public communities matching their saved interests. When
neither yields any community, it falls back to all public posts.

## Users (Phase 3)

| Method | Path | Description |
|--------|------|-------------|
| GET | `/users/me` | Current profile |
| PATCH | `/users/me` | Update bio/avatar |
| GET | `/users/:username` | Public profile |
| GET | `/users/:username/posts` | User post history |

## Post actions (Phase 3)

| Method | Path | Description |
|--------|------|-------------|
| POST | `/posts/:id/save` | Save post |
| DELETE | `/posts/:id/save` | Unsave |
| POST | `/posts/:id/hide` | Hide from feeds |

## Search (Phase 4)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/search?q=` | optional | Communities, then posts, then comments (ILIKE) |

## Notifications (Phase 4)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/notifications` | user | List notifications (cursor) |
| GET | `/notifications/unread-count` | user | Unread count |
| PATCH | `/notifications/:id/read` | user | Mark read |
| POST | `/notifications/read-all` | user | Mark all read |

WebSocket: namespace `/notifications`, auth via handshake `auth.token` or `Authorization` header. Events: `notification`, `ping`/`pong`. Optional mobile push when `FCM_ENABLED=true` (stub logs in dev).

Two types carry the data the recipient needs to act on, because the payload is the
only place it ever appears: `room_invite` includes `roomId`, `roomName`,
`fromUserId` and `invitationLink`; `dm_message` includes `conversationId`,
`fromUserId` and `messageId`.

## Reports (Phase 5)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/reports` | user | Report post/comment/user |
| GET | `/communities/:communityId/reports` | mod | Moderation queue |

## Moderation (Phase 5)

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | `/communities/:communityId/moderation/posts/:postId/remove` | mod | Remove post |
| POST | `/communities/:communityId/moderation/comments/:commentId/remove` | mod | Remove comment |
| POST | `/communities/:communityId/moderation/ban` | mod | Ban user |
| PATCH | `/communities/:communityId/moderation/reports/:reportId/resolve` | mod | Resolve report |

## Payments & lo_keys (Phase 6)

See [PAYMENTS.md](./PAYMENTS.md).

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/payments/packages` | — | List packages |
| POST | `/payments/orders` | user | Create order + checkout URL |
| GET | `/payments/keys` | user | List owned lo_keys |
| POST | `/payments/mock/webhook` | — | Dev webhook (mock provider) |
| GET | `/payments/mock/checkout` | — | Dev checkout redirect |

## Rooms (Phase 6)

Topic-based group chats. No participant cap, invite-only by default. A room comes into
existence only through a room request the invitee approves — one member cannot create a
room around another on their own.
A room is deleted when its creator deletes it (`DELETE /rooms/:id`) or when it has been
inactive for 24 hours (activity = create, invite, join, message, leave).

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/rooms` | user | List rooms the caller belongs to |
| GET | `/room-requests` | user | Pending requests: `{ incoming, outgoing }` |
| POST | `/room-requests` | user | Ask to create a room `{ username, name, description?, isPrivate?, loKeyId? }` |
| POST | `/room-requests/:id/accept` | user | Invitee approves; creates the room |
| POST | `/room-requests/:id/decline` | user | Invitee declines; the request is dismissed |
| POST | `/rooms/join` | user | Join with invite token (`?token=`) |
| POST | `/rooms/:id/invite` | user | Creator invites a user `{ username }` |
| GET | `/rooms/:id/members` | user | List participants |
| GET | `/rooms/:id/messages` | user | List messages, oldest first (`?take=`, default 200) |
| POST | `/rooms/:id/messages` | user | Send message |
| POST | `/rooms/:id/leave` | user | Leave room |
| DELETE | `/rooms/:id` | user | Delete room (creator only) |

Shapes the mobile app depends on:

- `GET /rooms` → `[{ roomId, name, description, isPrivate, status, lastActivityAt,
  autoDeleteAt, isCreator, role }]`, newest activity first. `isCreator` mirrors
  `creatorId`, not `role` — invites and deletion check it.
- `POST /room-requests` → the pending request with `requester`/`invitee` identity
  (`{ id, username, avatarUrl }`). Nothing else exists yet.
- `POST /room-requests/:id/accept` → `{ roomId, name, status, autoDeleteAt }`, the same
  shape the room list uses, with both members already inside it (`status: "active"`).
- One `loKeyId` offered on a request is consumed only when the room is accepted —
  a declined request costs nobody.
- Requests also arrive live on the `/rooms` namespace as `room_request`
  (`{ event: created | accepted | declined, … }`), so neither side has to poll.
- `invitationLink` is `{API_URL}/api/v1/rooms/join?token=…`, minted for rooms that
  already exist. `join` is a POST that
  carries the caller's JWT, so a client opens the link's path and replays it as
  `POST /rooms/join?token=…` — it never redirects a browser. The token is
  single-use and expires after 7 days.
- `POST /rooms/:id/invite` → `{ roomId, invitationLink }`, and the invitee's
  `room_invite` notification payload carries the same `invitationLink` plus
  `roomName`.
- `GET /rooms/:id/members` → `[{ userId, username, avatarUrl, role, leftAt }]`
  (joined onto `users`/`profiles`, so a thread can render display names).
- `POST /rooms/:id/messages` → `{ id, roomId, senderId, body, createdAt }` — `body`
  is echoed in plaintext because this route is the fallback a client uses when the
  socket is down.

Messages are stored encrypted (`ROOM_ENCRYPTION_KEY`); `GET`/`POST` return plaintext.

WebSocket: namespace `/rooms`. Auth same as notifications. Client events are acked
with `{ ok: … }`: `join` `{ roomId }`, `leave` `{ roomId }`, `message` `{ roomId, text }`.
Server broadcasts `message` to the room. An `offline`/`failed` ack means the caller
should fall back to `POST /rooms/:id/messages`.

## Direct messages

Free 1-on-1 encrypted conversations. Blocks are enforced in both directions.

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/dms` | user | List conversations |
| POST | `/dms` | user | Start/get conversation `{ username }` |
| GET | `/dms/:id/messages` | user | List messages, oldest first (`?take=`, default 50) |
| POST | `/dms/:id/messages` | user | Send message |
| POST | `/dms/:id/read` | user | Mark peer messages read |

Shapes the mobile app depends on:

- `GET /dms` → `[{ id, type: "dm", peer: { id, username, avatarUrl },
  lastMessageAt, createdAt }]`, most recently active first.
- `GET /dms/:id/messages` → `[{ id, conversationId, senderId, body, readAt, createdAt }]`.
- `POST /dms/:id/messages` → the same shape, and notifies the **peer** (never the
  sender) with a `dm_message` notification carrying `conversationId`, `fromUserId`
  and `messageId`.
- `POST /dms/:id/read` → `{ read: true }`; it only stamps peer-authored rows.

WebSocket: namespace `/dms`. Auth same as notifications. Client events are acked
with `{ ok: … }`: `join` `{ conversationId }`, `leave` `{ conversationId }`,
`message` `{ conversationId, text }`, `read` `{ conversationId }`. Server broadcasts
`message` to both peers and `read { conversationId, byUserId }` to the conversation.

OpenAPI: `{API_URL}/api/docs` when `SWAGGER_ENABLED=true`.
