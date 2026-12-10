# Prompt for the website developer: move the mobile backend into the website backend

Hi. The ViewRec mobile app currently talks to two servers: the website API (`https://viewrec.com/api/v1`) and a small companion server on Render (`https://viewrec-mobile-api.onrender.com`) that holds everything the website does not have yet. The Render server is on a free plan: it sleeps, and its data is wiped on every restart. We want to stop using it. Please add the features below to the website backend, behind the same sign-in the website API already uses, so the app only needs one base URL.

Please read these two files first. They have the request and response shapes, the database tables, and the rules:
- `MOBILE_API.md` (every endpoint, numbered, with examples)
- `BACKEND_HANDOFF.md` (database tables, the review-link flow, and the section "Added 10 Dec")

## What exists today (checked on 10 Dec against `https://viewrec.com/api/v1`)
Already there, no work needed: `meta`, `overview`, `customers`, `videos`, `leads` and lead messages, `posts`, `insights`, `accounts`, `notifications`, `billing`, `automations`, `profile`, `workspaces`, `support/thread`, `gallery/folders`, `gallery/items`, and `POST invitations`.

Missing (they answer 404): `feed`, `stories`, `profiles/:handle`, `blocks`, `insights/media`, `templates`, `verification`, `review-requests`, `review-links`, `referrals`, `video-settings`, `embeds`, `bundles`, `calendar`, `security`, `team`, `review-page`, `business-page`, `ai/script`, `devices`, `automations/log`. The website dashboard already does all of these on its own pages, so most of the logic exists. The app only needs them exposed as JSON on `/api/v1` with the same bearer token.

The app now uses ONLY the website API. Nothing else is needed from the Render server.

## General rules
- Same base path and token as today: `/api/v1`, `Authorization: Bearer <token>`, same refresh flow, same workspace header.
- Same error shape as the existing website API (a plain sentence the app can show, plus a code).
- Lists page with `?cursor=` and return the next cursor in the `X-Next-Cursor` header.
- Uploads: multipart, up to 100 MB a file for the gallery, videos for posts up to 100 MB. Return a public `url` for every stored file. Files must be kept permanently, on real storage (not a disk that is wiped).
- Do not send anything that the business switched off to a public page (not hidden, not sent).
- Add tests for each group.

## A. Needed for the website screens to be fully real in the app (highest priority)
1. **Review page**: `GET` and `PUT /review-page` with `{ headline, description, website, brandColor, acceptVideo, starRating, live }`. The public page `/r/:handle` must use them.
2. **Business page**: `GET` and `PUT /business-page` with `{ category, oneLine, city, country, address, phone, email, tradingSince, showPhone, showAddress, showEmail, listPublicly }`, and `badges: [{ id, label, earned, note }]` on `GET`.
3. **AI script**: `POST /ai/script` with `{ topic, tone, business, seconds }` where `seconds` is 30, 60 or 90 and tone is `friendly | professional | punchy`. Returns `{ script }`. Rate limit per business.
4. **Connected accounts**: `GET /accounts` must say when a link stopped working (for example the value "Needs reconnecting"), so the app can show a Reconnect button.
5. **Gallery**: every item from `GET /gallery/items` must include a `url` the phone can open (image, video, document). Also `POST /gallery/upload`, `PATCH /gallery/items/:id`, `DELETE /gallery/items/:id`, and the folders endpoints (`GET` and `POST /gallery/folders`).
6. **Lead chat** (today text only): attachments (`POST /leads/:id/messages/attachment`), edit (`PATCH /leads/:id/messages/:mid`), delete, reactions (`PUT` and `DELETE /leads/:id/messages/:mid/reaction`), and call logging (`POST /leads/:id/calls`).
7. **Automations**: the newer options and the activity log (`GET /automations/log`).
8. **Logo upload**: `POST /profile/logo`.

9. **Invitations list**: `GET /invitations` (today it answers 405; only POST exists). One row per invitation, including link-only ones and people not in the phonebook: `{ id, name, contact, channel, status: sent|opened|submitted|expired, createdAt, openedAt, remindersSent, remindersMax, link }`. Home already shows the website's count; the list screen needs this to match it.

## B. The mobile-only features now on the Render server (move them over)
**Media (the Instagram-style part)**: `GET /feed`, `GET /stories`, `POST /stories/:groupId/seen`, `POST /posts` (upload), `DELETE /posts/:id`, likes and saves (`PUT` and `DELETE /posts/:id/like`, `/save`), comments (`GET` and `POST /posts/:id/comments`, `DELETE /comments/:id`), follow (`PUT` and `DELETE /accounts/:businessId/follow`), public profiles (`GET /profiles/:handle`, `/followers`, `/following`), reports (`POST /reports`), blocks (`GET /blocks`, `PUT` and `DELETE /blocks/:businessId`), and `GET /insights/media`.

**Tools the website does not expose yet**:
- Review templates: `GET` and `POST /templates`, `PUT` and `DELETE /templates/:id`, `PUT /templates/:id/default`.
- Verification: `GET /verification`, `POST /verification/documents`.
- Review requests: `GET /review-requests`, `POST /review-requests/:id/approve`, `/decline`.
- Review links: `GET` and `POST /review-links`, public `GET /public/review-links/:token`, `POST /public/review-links/:token/written`, `POST /public/businesses/:handle/review-link-request`, `POST /public/businesses/:handle/information-request`.
- Referrals: `GET /referrals`.
- Video settings: `GET` and `PUT /video-settings`.
- Embeds: `GET` and `POST /embeds`, `DELETE /embeds/:id`, `POST /embeds/:id/access`.
- Contact bundles: `GET` and `POST /bundles`, `PUT` and `DELETE /bundles/:id`, `POST /bundles/:id/send`.
- Calendar: `GET /calendar`.
- Marketing email: `POST /marketing/email`.
- Security: `GET /security`, `PUT /security/two-factor`, `DELETE /security/devices/:id`, `POST /security/sign-out-others`.
- Workspaces: `POST /workspaces/:id/switch` (the list exists).
- Support chat: attachments, edit and delete (the basic thread already exists).
- Team (Admin control): `GET` and `POST /team`, `PUT /team/:id`, `DELETE /team/:id` with per-section access (None, View, Edit).
- Publishing destinations: `GET` and `POST /destinations`, `DELETE /destinations/:id` (website webhook and "post by hand" channels).
- Devices (push tokens): `POST /devices`, `DELETE /devices/:token`.
- Billing extras: `POST /billing/card-setup`, `POST /billing/card`, `DELETE /billing/card`, `GET /billing/checkout-link`, `GET /checkout/:ticket`.
- Meta: `GET /meta` returns `{ minAppVersion, latestAppVersion, features }`.

## C. Real delivery (the app can only record these today)
Real email and SMS sending, push notifications, and payments. The app shows "No SMS provider is connected yet" until SMS is on.

## What we need back
1. A list of which of the endpoints above already exist, which you will add, and a date for each group.
2. One base URL for staging so we can switch the app over and test.
3. Test accounts with sample data, like the `test01` to `test10` accounts on the Render server.

When all of this is live, we will remove the Render server and the app will use only the website API.
