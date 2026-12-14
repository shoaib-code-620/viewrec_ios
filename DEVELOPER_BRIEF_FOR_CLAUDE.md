# Brief: add the backend features the ViewRec mobile app needs for Google Play

**How to use this file.** It is written to be given to a coding assistant (Claude) that works inside the ViewRec website backend repository. Read it fully, then work through it in the order given. Where this file says a shape is "in MOBILE_API.md", open that file; it has the exact request and response examples. If you cannot see `MOBILE_API.md` or `BACKEND_HANDOFF.md`, stop and ask the developer to add them to the repository or paste them in.

## Context
- The ViewRec Flutter mobile app is finished and tested. It talks to the website API at `https://viewrec.com/api/v1` with `Authorization: Bearer <token>`, the same refresh flow, and the same workspace header the website API already uses.
- Some features exist only as placeholder data inside the app because the website API does not expose them yet. A temporary server on Render held some of them. It is being switched off, so everything must now live in the website backend, behind the same sign-in.
- We want to publish the Android app on Google Play. Google has rules that need server support: account deletion, sign-in, content reporting, and (maybe) payments. That is why Priority 1 comes first.
- Checked on 10 Dec against production, the endpoints that already exist (no work): `meta`, `overview`, `customers`, `videos`, `leads` and lead messages, `posts`, `insights`, `accounts`, `notifications`, `billing`, `automations`, `profile`, `workspaces`, `support/thread`, `gallery/folders`, `gallery/items`, `POST invitations`. Please re-check each one yourself before building; do not trust this list blindly.

## Rules for the work
1. Do not break or rename any endpoint the website or the live app uses today. Add new routes; extend responses only by adding fields.
2. Reuse the website's existing logic (the dashboard already does almost all of this). Expose it as JSON under `/api/v1`, with the same auth, the same error shape (a plain sentence plus a code), and cursor paging (`?cursor=`, next cursor in the `X-Next-Cursor` header).
3. Do not send anything a business switched off on a public page.
4. Uploads: multipart, up to 100 MB. Return a public `https` `url` for every stored file. Files must be kept permanently on real storage.
5. Add tests for each group. Never put secrets, keys or tokens in the repository or in your reply.
6. Do one priority at a time. After each priority, update the status table (see "What to give back") so the mobile team can see progress.

---

## Priority 1: Google Play will reject the app without these
1. **Delete my account.** The app already calls `POST /api/v1/account/delete` (item A5 in `MOBILE_API.md`: schedule deletion in 30 days, owner only, answer 202) and `POST /api/v1/account/export` (A4). Please implement exactly those two, and make deletion sign out every device. Google also requires a public web page where a person can request deletion without the app: give us its URL.
2. **Public legal pages.** A live Privacy Policy and Terms URL covering what we collect: name, email, phone, video, audio, customer lists, device push tokens. State how long data is kept after deletion.
3. **Sign in with Google and Apple.** `POST /auth/google` and `POST /auth/apple`: the app sends the provider's ID token; the server verifies it and returns the same access and refresh tokens as email sign-in, creating the account if new. Report which Google client IDs are accepted. If this will not be built, say so (the app then removes the two buttons).
4. **Email sign-in basics.** Password reset by email, email verification, and sign-up (`POST /auth/register` if missing). Report which of these exist today and their paths.
5. **Reviewer account.** One permanent production account with sample data, no 2FA and no email code, for Google's reviewers. It must stay alive as long as the app is listed. Give the credentials to the developer, not in this repository.
6. **Report and block (Media tab).** `POST /reports`, `GET /blocks`, `PUT` and `DELETE /blocks/:businessId`, and a way for the team to review and act on reports within 24 hours. If the Media tab will not be live at launch, say so and the app hides it.
7. **HTTPS only.** Every URL the API returns, including file URLs, must be `https`.

## Priority 2: screens that are placeholder data in the app today
For each item: build it, or report "will not add" (the app then hides that screen).

**A. Website pages and tools** (exact shapes in `MOBILE_API.md`, and `BACKEND_HANDOFF.md` sections "Added 10 Dec" and "Added 11 Dec")
1. Review page: `GET` and `PUT /review-page` `{ headline, description, website, brandColor, acceptVideo, starRating, live }`. The public page `/r/:handle` must use them.
2. Business page: `GET` and `PUT /business-page` `{ category, oneLine, city, country, address, phone, email, tradingSince, showPhone, showAddress, showEmail, listPublicly }`; `GET` also returns `badges: [{ id, label, earned, note }]`.
3. AI script writer: `POST /ai/script` `{ topic, tone: friendly|professional|punchy, business, seconds: 30|60|90 }` returns `{ script }`. Rate limit per business.
4. Invitations list: `GET /invitations` (today only POST works; GET answers 405). Rows: `{ id, name, contact, channel, status: sent|opened|submitted|expired, createdAt, openedAt, remindersSent, remindersMax, link }`. Include link-only invitations and people not in the phonebook. The Home screen already shows the website's own count.
5. Connected accounts: `GET /accounts` must show when a link has stopped working (for example the value "Needs reconnecting").
6. Gallery: every item from `GET /gallery/items` must include a `url` the phone can open. Also `POST /gallery/upload`, `PATCH` and `DELETE /gallery/items/:id`.
7. Tools the dashboard has but the API does not expose yet (all answer 404 today):
   - Templates: `GET` and `POST /templates`, `PUT` and `DELETE /templates/:id`, `PUT /templates/:id/default`.
   - Verification: `GET /verification`, `POST /verification/documents`.
   - Review requests: `GET /review-requests`, `POST /review-requests/:id/approve` and `/decline`.
   - Review links: `GET` and `POST /review-links`, public `GET /public/review-links/:token`, `POST /public/review-links/:token/written`, `POST /public/businesses/:handle/review-link-request`, `POST /public/businesses/:handle/information-request`.
   - Referrals: `GET /referrals`.
   - Video settings: `GET` and `PUT /video-settings`.
   - Embeds: `GET` and `POST /embeds`, `DELETE /embeds/:id`, `POST /embeds/:id/access`.
   - Contact bundles: `GET` and `POST /bundles`, `PUT` and `DELETE /bundles/:id`, `POST /bundles/:id/send`.
   - Calendar: `GET /calendar`. Marketing email: `POST /marketing/email`.
   - Security: `GET /security`, `PUT /security/two-factor`, `DELETE /security/devices/:id`, `POST /security/sign-out-others`.
   - Team: `GET` and `POST /team`, `PUT /team/:id`, `DELETE /team/:id`, per-section access None, View or Edit.
   - Publishing destinations: `GET` and `POST /destinations`, `DELETE /destinations/:id`.
   - Workspaces: `POST /workspaces/:id/switch`.
8. Lead chat extras: `POST /leads/:id/messages/attachment`, `PATCH /leads/:id/messages/:mid`, delete, `PUT` and `DELETE /leads/:id/messages/:mid/reaction`, `POST /leads/:id/calls`. Support chat: attachments, edit, delete. Automations activity log `GET /automations/log`. Logo upload `POST /profile/logo`.

**B. Media tab** (Instagram-style). Do this last; the app can launch without it.
`GET /feed`, `GET /stories`, `POST /stories/:groupId/seen`, `POST /posts` (upload), `DELETE /posts/:id`, likes and saves (`PUT` and `DELETE /posts/:id/like` and `/save`), comments (`GET` and `POST /posts/:id/comments`, `DELETE /comments/:id`), follow (`PUT` and `DELETE /accounts/:businessId/follow`), profiles (`GET /profiles/:handle`, `/followers`, `/following`), `GET /insights/media`. Needs permanent file storage.

## Priority 3: real delivery
1. Push: `POST /devices` and `DELETE /devices/:token` (register the phone's token), and the server sends through Firebase (FCM). The Firebase setup comes later from the mobile team.
2. Real email sending for invitations and reminders.
3. Real SMS sending for invitations, or report that it is not available.
4. Avatar recordings: accept a recording submitted with an `avatar` field (the app already sends it), so "Use an avatar" works end to end.

## Priority 4: payments (DECIDED: people can pay both on the website and inside the app)
The app shows "$1 for 15 days, then $149 a month". Because the app sells subscriptions, Google requires Google Play Billing for the in-app purchase. Please build:
1. `POST /billing/play-purchase` `{ productId, purchaseToken }`: verify the purchase with the Google Play Developer API, then activate or extend the plan on that business. Return the same body as `GET /billing`.
2. A Google Play real-time developer notification endpoint (Pub/Sub push) that handles renewals, cancellations, grace periods, refunds and expiry, so the plan on the website always matches what Google says.
3. A rule so one business never pays twice: if the plan is active through the website (Stripe or card), the app shows it as active, and the reverse.
4. `GET /billing` must say where the plan is billed (`website` or `google_play`), so the app can send the person to the right place to manage or cancel.
The mobile team will create the Play subscription products and tell you their ids (`std`, `pro`, `plus` monthly). You will need a Google Cloud service account with access to the Play Console; ask the business owner for this when the Play account exists.
If the app keeps an "Add a card" screen: `POST /billing/card-setup`, `POST /billing/card`, `DELETE /billing/card`, `GET /billing/checkout-link`, `GET /checkout/:ticket`.

## Priority 5: keep it safe and running
1. `GET /meta` returns `{ minAppVersion, latestAppVersion, features }`.
2. Permanent storage for every upload. Stable error shape. Rate limits that do not lock out normal use.
3. A changelog of API changes.

---

## What to give back (put this in a file named `API_STATUS.md` in the repository, and keep it updated)
A table with one row per numbered item above: `item | status (exists / added / will add on <date> / will not add) | exact path | notes`. Then:
1. A **staging base URL** and test accounts with sample data, so the mobile team can test without touching real customers.
2. The **privacy policy, terms and account-deletion web URLs**.
3. The **reviewer account** (given to the developer privately, never in the repository).
4. Which Google client IDs the sign-in accepts.
5. Any shape you changed from `MOBILE_API.md`. If you must differ, say exactly how.

Suggested order: Priority 1, then Priority 2 section A and Priority 5, then Priority 3, then Priority 2 section B.
