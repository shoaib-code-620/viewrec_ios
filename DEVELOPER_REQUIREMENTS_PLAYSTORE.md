# What we need from the website developer: ViewRec mobile app, Google Play launch

Goal: publish the ViewRec Android app on Google Play. The app is built and tested. What stops us is the backend: some features exist only as sample data in the app, and Google Play has rules that need server support (sign-in, account deletion, content reporting, payments).

This is the complete list, in one place. Please answer it in one go (see "What we need back" at the end).

Reference files (same folder as this one): `MOBILE_API.md` (request and response shapes), `BACKEND_HANDOFF.md` (database tables, flows, the "Added 10 Dec / 11 Dec" sections), `DEVELOPER_PROMPT_MOVE_BACKEND.md` (the full endpoint-by-endpoint list; this document is the priority order of it).

Base: `https://viewrec.com/api/v1`, `Authorization: Bearer <token>`, the same refresh flow and workspace header as today. The mobile app will use ONLY this API. The temporary server on Render will be shut down.

---

## Priority 1: Google Play will reject the app without these

1. **Delete my account.** `DELETE /account` (signed in, asks for confirmation text). Deletes or anonymises the person's data and signs out every device. Play requires deletion from inside the app AND a public web page where a person can request deletion (give us that URL).
2. **Public legal pages.** A live Privacy Policy URL and a Terms URL, covering what we collect (name, email, phone, video, audio, customer lists, device push tokens). Needed for the Play listing and the Data safety form. Tell us how long data is kept after deletion.
3. **Sign in with Google and Apple.** `POST /auth/google` and `POST /auth/apple`: the app sends the provider's ID token, the server verifies it and returns the same access and refresh tokens as email sign-in (creating the account if new). Tell us the Google client IDs to use. If you do not want this, say so and we will remove the two buttons.
4. **Email sign-in basics.** Password reset by email, email verification, and sign-up (`POST /auth/register` if it is not already there). Say what the current endpoints are.
5. **A reviewer account.** Google's reviewers sign in to test the app. Give us one permanent account with sample data, no 2FA and no email code, on production. Keep it alive for as long as the app is listed.
6. **Reporting and blocking people's content (Media tab).** Play's rule for apps with user-made content: `POST /reports`, `GET /blocks`, `PUT` and `DELETE /blocks/:businessId`, and a way for your team to see and act on reports within 24 hours. If the Media tab is not going live at launch, tell us and we will hide it instead.
7. **HTTPS only.** Everything, including uploaded file URLs, must be `https`. (The app currently allows plain http; we are turning that off.)

## Priority 2: the screens that are sample data in the app today

The app shows these with a "Sample data" note until they exist. For a store launch we should not ship screens that show invented content. For each one, either build it, or tell us to hide it.

A. Website pages and tools (the dashboard already does all of these; the app needs them as JSON):
1. Review page: `GET` and `PUT /review-page` `{ headline, description, website, brandColor, acceptVideo, starRating, live }`. The public page `/r/:handle` must use them.
2. Business page: `GET` and `PUT /business-page` `{ category, oneLine, city, country, address, phone, email, tradingSince, showPhone, showAddress, showEmail, listPublicly }` and `badges` on `GET`.
3. AI script writer: `POST /ai/script` `{ topic, tone, business, seconds: 30|60|90 }` returns `{ script }`.
4. Invitations list: `GET /invitations` (today only POST works; GET answers 405). Rows: `{ id, name, contact, channel, status, createdAt, openedAt, remindersSent, remindersMax, link }`. Home already shows the website's count (3), but the list can show only 1 because of this.
5. Connected accounts: `GET /accounts` must show when a link has expired ("Needs reconnecting").
6. Gallery: a `url` the phone can open on every item; `POST /gallery/upload`, `PATCH` and `DELETE /gallery/items/:id`.
7. Review templates, verification, review requests, review links, referrals, video settings, embeds, contact bundles, calendar, marketing email, security (2FA, devices), team and admin access, publishing destinations. Shapes are in `DEVELOPER_PROMPT_MOVE_BACKEND.md`, section B.
8. Lead chat: attachments, edit, delete, reactions, call log. Automations log. Logo upload (`POST /profile/logo`). Workspace switching.

B. The Media tab (Instagram-style feed): feed, stories, posting, likes, saves, comments, follow, public profiles with followers and highlights, `GET /insights/media`. Needs permanent file storage. If it is not ready for launch, tell us and we hide the tab and ship without it.

## Priority 3: real delivery (the app can only record these today)

1. **Push notifications.** `POST /devices` and `DELETE /devices/:token` to register the phone's token, and the server sending through Firebase (FCM). We will send you the Firebase setup once the Play account exists.
2. **Real email sending** for invitations and reminders.
3. **Real SMS sending** for invitations, or tell us it is not available (the app already shows "No SMS provider is connected yet").
4. **Avatar recordings:** accept a recording submitted with an avatar (`avatar` field already sent by the app) so "Use an avatar" works end to end.

## Priority 4: payments, needs a decision before anything is built

The app shows "$1 for 15 days, then $149 a month". Google Play may require subscriptions sold inside the app to use Google Play Billing (Google keeps a share). Please decide with the business, then tell us which one:

- **Option A (simplest):** the app does not sell anything. People sign up and pay on the website; the app only shows their plan and a "Manage on viewrec.com" button. Nothing extra needed from you except `GET /billing` as it is today.
- **Option B:** sell in the app with Google Play Billing. Then we need `POST /billing/play-purchase` (receives the purchase token, verifies it with Google, activates the plan) and webhook handling for renewals and cancellations.

Existing card endpoints we also need if the app keeps showing "Add a card": `POST /billing/card-setup`, `POST /billing/card`, `DELETE /billing/card`, `GET /billing/checkout-link`.

## Priority 5: so we can ship safely and keep it running

1. `GET /meta` returns `{ minAppVersion, latestAppVersion, features }`, so we can force an update if a bad version ships.
2. Permanent file storage for every upload (videos, gallery, logos). Not a disk that is wiped.
3. Stable error shape with a plain sentence the app can show, and rate limits that do not lock out a normal person.
4. Tests for each group, and a changelog of API changes so the app does not break without warning.

---

## What we need back (one reply)

1. For every item above: **exists today / will add (date) / will not add**. For anything "will not add", we hide that screen before launch.
2. **A staging URL** and test accounts with sample data (like `test01` to `test10`), so we can switch the app over and test without touching real customers.
3. The decision on Priority 4 (payments), and the Google client IDs for Priority 1 item 3.
4. The privacy policy, terms and account-deletion web URLs.
5. The reviewer account from Priority 1 item 5.

Suggested order of work: Priority 1 first (it blocks the Play review), then Priority 2 section A and Priority 5, then Priority 3, and Priority 2 section B (Media) last, since we can launch without the Media tab if needed.

When this is live, we remove the Render server, run the final test round, and submit to Google Play.
