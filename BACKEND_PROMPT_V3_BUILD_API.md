# Prompt for the backend developer's Claude (v3): build the mobile API

How to use it: open the ViewRec **website** project in Claude Code, attach `MOBILE_API.md` and `viewrec-api/README.md` from the mobile project, then paste everything below the line.

---

You already wrote the handoff report for the ViewRec mobile app (the one with sections 1 to 7, the K1 to K14 faults and the PROPOSED endpoints). Thank you, it was exactly what we needed.

The situation, in one line: the website has a real backend and database, but no API the app can call (pages read the database directly, writes go through 184 internal Server Actions, and login is a browser cookie). The mobile app is finished and tested on sample data. **Now please build the mobile API inside the website project, so the app can use the same backend and database.**

Attached: `MOBILE_API.md` (the exact requests and responses the app expects, with the app's field names) and `viewrec-api/README.md` (a small separate service I built for the mobile-only parts, as a reference).

## Rules (please follow them strictly)

1. **Work on a branch and a staging copy.** Never run anything against production data. No staging site exists yet, so step 0 creates one.
2. **Reuse the website's own rules.** Move the checks (plan and trial, staff permissions per section and `view` or `edit`, consent, send gate, rate limits, verification) into shared functions that both the website and the API call. Do **not** call only the repo functions, because that would skip those rules.
3. **Database changes only add things:** new tables or new nullable columns, as migrations. Show me each migration before you run it anywhere that matters.
4. **Never invent.** If something is not in the code, say so. No secrets in your answers: names of environment variables only.
5. **Every endpoint gets a test** and a working `curl` example with a real response from staging.
6. **Ask me before changing existing production behaviour.** New `/api/v1` routes are fine. Changing the website's current routes is not, except the fixes in step 0.
7. **Keep `/api/review/submit` and `/api/review/submit-video` unchanged** (the app will use them for now).

## Build in this order. Stop after each step and show me the result.

### Step 0: staging, fixes, test data
- Create a **staging site** with HTTPS, its own empty MySQL database, its own file folder and its own `AUTH_SECRET`. Email, SMS and social keys blank or test only; `AUTHORIZENET_ENV=sandbox`.
- Run the schema and all migrations (including `043-own-posts.sql`).
- Fix **K1** (block `documents/` and `investor-documents/` from the open `/uploads` and `/api/media` routes, keep the public folders working) and **K2** (the v6 `UPDATE … FROM` statements, in one transaction, and never delete the file after the database save). Tell me how you tested both.
- Tell me your decision on **K3** (should `expired` links stop working?) and **K4** (fill in `consented_at` on new reviews), and what you recommend for K5.
- Create the **test data**: one business account (owner), one staff member with limited permissions, sample customers, reviews (written, video, voice), leads, notifications, a billing row, plus **three invitation tokens** (fresh, used, expired). Give me the logins and tokens through a password manager, not in chat.

### Step 1: mobile sign-in (your section 2.6)
- `POST /api/v1/auth/login`, `/two-factor`, `/refresh`, `/logout`, `GET /me`, with the `mobile_sessions` table, hashed tokens, a 15-minute access token, a 30-day refresh token that rotates, and revoke-the-family on reuse.
- Bearer middleware that checks the account is not suspended or blocked and reuses the website's sign-in limits.
- `X-Workspace-Id` for staff, checked against the membership. Every v1 endpoint must check the section permission itself.
- Password change, reset and "sign out everywhere" must also revoke mobile sessions.
- Sign-up from the app is optional for now: the app can open the website's reserve page.

### Step 2: read-only data (names as close to `MOBILE_API.md` as you can; otherwise give me a mapping table)
`GET /overview`, `/testimonials` (the app must support `rejected`), `/customers`, `/leads`, `/notifications` (and the two read endpoints), `/posts`, `/billing`, `/connections`, `/business-profile`, `/automation-settings`.
Rules: lists use `?limit=&cursor=` and return `{items, nextCursor}`; errors are `{error:{code,message,fields?}}`; dates are ISO UTC; return **null, not 0**, for anything not measured.
Also, for the customer side:
- `GET /api/v1/invites/{token}` (your item 17: business name, customer name, logo, colours, templates, avatars list, which kinds are allowed, expiry). It must **not** change anything, so link previews do not mark an invitation as opened.
- `POST /api/v1/invites/{token}/capture-session`.
- Safe retries for uploads with an `Idempotency-Key` (the `api_idempotency` table).

### Step 3: changes
Testimonial status; customers create, edit and invite (with the new nullable columns); lead status and the lead **decision** as a separate action (approving a lead emails contact details and cannot be undone, so it must not be triggered by a "won" change); business profile; automation settings (reject values above the plan's limit, do not silently lower them); billing through **the hosted Authorize.Net page** (`POST /billing/checkout` returning a one-time URL). **The app must never collect card details.**

### Step 4: the rest
Device tokens for push (`PUT` and `DELETE /devices/{installationId}`), the app-link files (`assetlinks.json`, `apple-app-site-association`; I will send the Android package and signing fingerprint, and the Apple Team ID and bundle ID), team members, opt-outs, connecting Facebook through a bearer-safe flow, lead conversations (after we agree how messages reach the lead), and insights tracking (after we agree on privacy).

### The Media tab
Items 13 to 16 (stories, feed, follow, like, save, comments, reports, blocks) do not exist. I already built working versions in `viewrec-api` (SQLite, 17 tests). **Please recommend:** move them into your backend and database (I will send the route and table list), or keep `viewrec-api` as a separate service that accepts your bearer tokens. Reports and blocks must work before the Media tab is public.

## What I need back after each step
- A short list of what you built, with the **real request and response** from staging for every endpoint (a `curl` example each).
- The migrations you added, and how to undo them.
- Any place where your field names differ from `MOBILE_API.md`, as a table (my name, your name).
- An updated **OpenAPI 3 file** that includes the new `/api/v1` endpoints.
- What you could not do, and why.

At the very end, give me one paragraph: what is finished, what is left, and the three riskiest things.
