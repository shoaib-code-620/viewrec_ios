# ViewRec: adding the mobile app's missing backend features to the website backend

Written 2 December 2026, from the ViewRec Flutter app project. This is one self-contained file. It is meant to be given to Claude (or any developer) who works in the **existing website backend** (Next.js), so that every feature the mobile app needs exists on the live API and the app works fully.

---

## 0. Instructions for the Claude reading this

You are adding endpoints to an **existing** backend. Work like this:

1. **Look at the existing backend first.** Find where `/api/v1` routes live, how requests are authenticated, which database and ORM or query layer is used, how migrations are done, how errors are returned, and how tests are run. Match those conventions. Do not rewrite or restructure anything that already works.
2. **Port the behaviour, not the framework.** The reference code in the appendices is Node, Express and SQLite. The website backend is different. Keep the same URLs, request and response shapes, validation messages, status codes and business rules. Use the website's own database, auth and helpers.
3. **One feature at a time.** For each feature: write the migration, write the routes, write tests from the reference tests in Appendix E, run everything, then move on. Keep each feature in its own change so it can be reviewed and reverted separately.
4. **Do not break existing endpoints.** Section 2 lists what is already live. Only add fields to existing responses (never rename or remove one), and only where section 3 says so.
5. **Do not deploy to production, and do not seed the test accounts or sample data into production.** The reference seed files are for local testing only.
6. **No secrets in code.** Keys come from environment variables.
7. **Ask before guessing.** Section 9 lists open questions. If something is not in this file, say so and ask the owner instead of inventing behaviour.
8. When done, report: what was added, what was left out and why, what needs an environment variable or a scheduler, and any difference from this file.

The reference implementation is `viewrec-api` (Node and Express with a SQLite file). Its tests are the acceptance tests: 56 tests pass against it.

---

## 1. Contract basics (matches what the live API already does)

- Base path `/api/v1`. JSON in and out. `Authorization: Bearer <accessToken>` on everything except the `/public/...` routes.
- **Errors** are always `{ "error": "Human readable message", "code": "invalid" }`, with `"fields": { "name": "message" }` added for validation errors. The app shows `error` directly to the user, so write them as short plain sentences. Codes and statuses used: `401 unauthorized`, `403 plan_required` (a feature the plan does not include), `404 not_found`, `409 conflict`, `413 too_large`, `422 invalid`.
- **Multi-tenancy:** every query is limited to the signed-in business. Asking for another business's id gives `404`, never `403`.
- **Times:** lists give a human text in `when` ("2 h ago", "Yesterday") and an ISO time in `at`.
- IDs are strings. Money is shown as text or cents as documented per feature.
- Uploads are `multipart/form-data`. Check what a file really is by its content, not its name. Limits: photos 15 MB, logo 5 MB, other files 25 MB.

### Already live (checked 2 December 2026 with a real test login; do not rebuild)

`/me`, `/overview`, `/customers`, `/videos`, `/leads`, `/notifications`, `/insights`, `/posts`, `/accounts`, `/automations` (old fields only), `/profile`, `/billing`, `/gallery/folders`, `/gallery/items`, `/support/thread`, `/workspaces`, plus sign-in and the customer recording endpoints.

---

## 2. What is missing on the live API (these returned 404 on 2 December 2026)

| Endpoint(s) | Feature | Reference code | Priority |
| --- | --- | --- | --- |
| `GET/POST /review-links`, `GET /public/review-links/:token`, `POST /public/review-links/:token/written`, `POST /public/businesses/:handle/review-link-request` | Request Review Link, both ways | tools.js, "review links" | 1 |
| `POST /public/businesses/:handle/information-request` | Request Information: a customer asks a business for information; it arrives as a hot lead, no charge | tools.js, "information-request" (just before "referrals") | 1 |
| `GET/POST/DELETE /embeds`, `POST /embeds/:id/access` | Embeds on the business's own website | tools.js, "embeds" | 1 |
| `GET /review-requests`, `POST /review-requests/:id/approve`, `/decline` | People asking to review you | tools.js, "review requests" | 1 |
| `GET /verification`, `POST /verification/documents` | Blue tick verification | tools.js, "verification" | 1 |
| `POST /profile/logo` (plus `hasLogo`, `logoUrl` on profile and overview) | Logo upload that ticks the Get started checklist | business.js, "automations and the business profile" | 1 |
| `trialEndsAt` on `GET /billing` | Live trial countdown | business.js, "billing" | 1 |
| `GET /templates` and the other template routes | Review templates | tools.js, "review templates" | 2 |
| `GET /referrals` | Referrals | tools.js, "referrals" | 2 |
| `GET/PUT /video-settings` | Subtitles and watermark | tools.js, "video settings" | 2 |
| `GET/POST /bundles` and sending | Contact bundles | tools.js, "contact bundles" | 2 |
| `GET /security` and the two-step routes | Two-step sign-in, devices | tools.js, "security" | 2 |
| New fields on `/automations`, plus `GET /automations/log` and a runner | Automations | business.js, "automations" | 2 |
| `GET /feed`, `GET /stories`, post, like, save, comment, follow, profile, report, block, `GET /insights/media` | The Media tab | app.js, "feed and stories" to "Media insights" | 3 (largest) |
| `GET /calendar?month=YYYY-MM` | Calendar | tools.js, "calendar" | 3 |
| `POST /devices`, `DELETE /devices/:token` | Push notification tokens | app.js, "auth" section | 3 |

---

## 3. Changes to endpoints that already exist (add fields only)

1. **`GET /billing`:** add `trialEndsAt`, an ISO time (`trial_start + trial_length days`). The app shows a ticking hours, minutes and seconds countdown when it is present and falls back to "day X of 15" when it is not.
2. **`GET /profile`:** add `hasLogo` (boolean) and `logoUrl` (string or null). `PUT /profile` stays as it is.
3. **`GET /overview`:** `hasLogo` must become true once a logo is uploaded (it is on the response already, but nothing sets it). `remindersSet` must become true once the business has saved its automations at least once.
4. **`GET/PUT /automations`:** the app now sends and expects these extra fields on top of the old ones. Anything left out of a PUT keeps its current value, so an older app still works.

   | Field | Type | Default | Rule |
   | --- | --- | --- | --- |
   | `sendAfterHours` | integer | 2 | 0 to 72. Wait this long after a job before inviting. |
   | `followUpUnrecorded` | boolean | true | Nudge someone who was invited but has not recorded. |
   | `followUpHours` | integer | 24 | 1 to 168. |
   | `lowRatingPrivate` | boolean | true | Keep low ratings private. |
   | `lowRatingMax` | integer | 3 | 1 to 3. Ratings at or below this are kept private. |
   | `leadAutoReply` | boolean | true | Answer a new request straight away. |
   | `leadReplyText` | string | a polite default | At least 5 characters when `leadAutoReply` is on, at most 300. |
   | `weeklySummary` | boolean | true | One summary notification a week. |

5. **Recording and written-review submission** (`POST /public/invites/:token/video` and `/written`): if the business has `lowRatingPrivate` on and the rating is at or below `lowRatingMax`, set the testimonial's consent places to none, write an automation log entry, and make the notification "Private feedback from NAME (N stars)" instead of the normal one. See `received()` in Appendix C.

---

## 4. Features the app expects that are NOT built in the reference code either

Be clear with the owner that these still need a product decision before they can be built:

- **Badges:** Verified, Trusted, Recommended, and blue and green ticks. The reference only has a verification status (`none`, `in_review`, `verified`). The rules for Trusted and Recommended are not written down. Ask the owner.
- **Charging rules for leads.** The reference only records that a request is a hot lead (`source` "Request information"). What is charged for other leads, and how, is not defined. Ask the owner.
- **Viewrec Premium** (a locked "coming soon" button). Not built.
- **Investor dashboard** and **marketing services listings**. Not built.

---

## 5. New endpoint shapes (the ones added most recently; the rest are in the reference code and tests)

### 5.1 Review links

`POST /review-links` (business sends a customer a personal link)

```json
{ "name": "Maya Brooks", "contact": "maya@example.com" }
```
Returns `201`:
```json
{ "id": "rl_...", "name": "Maya Brooks", "contact": "maya@example.com", "link": "https://viewrec.com/review/<token>", "status": "sent", "when": "just now", "at": "2026-12-02T10:00:00.000Z" }
```
- `name` 2 to 120 characters. `contact` is an email or a phone number with at least 7 digits. Errors use `422` with `fields.name` and `fields.contact`.
- One waiting link per person: a second link to the same contact while the first is not reviewed gives `409` ("NAME already has a link waiting for a review").
- `status` is `sent`, `opened` or `reviewed`. `GET /review-links` returns the newest first, at most 100.
- The token is random (at least 12 bytes, base64url).

`GET /public/review-links/:token` (no login): marks the link opened and returns `{ "business": "...", "customer": "...", "alreadyReviewed": false }`. `404` if the token is unknown.

`POST /public/review-links/:token/written` (no login): body `{ "rating": 1-5, "text": "...", "consent": { "agreed": true } }`. Text 10 to 4000 characters, consent required (`422` otherwise), `409` if already reviewed. Creates a written testimonial waiting for approval, marks the link reviewed, notifies the business ("NAME wrote a review").

`POST /public/businesses/:handle/review-link-request` (no login): a customer asks a business for a link. Body `{ "name", "contact", "message" }`. The handle may be given with or without `@`. `404` if unknown, `422` for bad details, `409` if the same contact already has a pending request. It adds a row to that business's review requests (the contact is stored in the existing `email` field) and a notification "NAME asked for a review link". Returns `201 { "received": true }`.

### 5.1b Request Information (hot leads)

`POST /public/businesses/:handle/information-request` (no login). Body `{ "name", "contact", "topic", "message" }`. `topic` is one of `A quote`, `A booking`, `Opening hours`, `Something else`. `message` 5 to 1000 characters. The handle may be given with or without `@`. `404` if unknown, `422` with `fields` for bad details, `409` if the same contact already has a new request waiting. It creates a lead with `source` "Request information" and status `new` (the contact goes in the lead's `phone` field, which holds a phone number or an email), adds the message as the first message in the lead's conversation, and notifies the business: "NAME asked for information", subtitle "TOPIC · hot lead, no charge · just now". Returns `201 { "received": true, "hotLead": true }`. The app shows these leads with a "Hot lead · no charge" tag and the line "Hot leads are free."

### 5.2 Embeds and the website access request

`POST /embeds/:id/access`: the business tells our team how to put the embed on its site. Body `{ "host", "site", "username", "password", "note" }`. `host` must be one of Hostinger, GoDaddy, Wix, Squarespace, WordPress, Namecheap, Bluehost, Other. Returns `201 { "received": true, "status": "received" }` and never returns the login. `GET /embeds` adds `"setup": "none" | "received"` to each embed.

**Security warning, please read:** the reference stores the login encrypted (AES-256-GCM, key from an environment variable) and never returns it, but collecting hosting passwords is risky. A safer design is to ask the customer to add the team as a limited, temporary user on their host and send only "ready". If passwords are kept, they need a staff-only screen, automatic deletion once the job is done, an access log, and a warning to change the password afterwards. Ask the owner which design to use before building it.

### 5.3 Logo

`POST /profile/logo`: multipart with one `file`. Must really be an image (`422` otherwise), at most 5 MB (`413`). Stores it, sets `hasLogo` true and the business avatar, and returns the profile with `hasLogo` and `logoUrl`.

### 5.4 Automations activity log

`GET /automations/log` returns up to 40 entries, newest first: `{ "id", "kind", "text", "when", "at" }`. `kind` is `invite`, `follow_up`, `lead_reply`, `low_rating` or `weekly_summary`. Write an entry whenever an automation acts. Nothing in the log is ever shown to another business.

### 5.5 The automations runner (needs a scheduler)

The reference runs `runAutomations()` once a minute inside the server (Appendix C). On the website this needs a scheduled job (for example Vercel Cron, or a queue). Rules, per business that has saved its automations at least once, and only for customers and requests created after it first saved:

1. **Invite:** customers with status `approved`, older than `sendAfterHours`, when `requestAfterJob` and `autoInvite` are on, become `invited` with `sent_at` now (log `invite`).
2. **Follow up:** invited customers who have not recorded, `followUpHours` after the invitation, while their nudge count is below `reminderCount` and reminders are on: add a nudge (log `follow_up`, once per customer).
3. **Lead reply:** new requests with status `new`: add the `leadReplyText` as a business message (log `lead_reply`, once per request).
4. **Weekly summary:** at most once every 7 days, a notification with the counts for the week (log `weekly_summary`).
5. With `politeHours` on, rules 1 and 2 do nothing between 8pm and 8am (the business's local time; the reference uses the server's).

**Nothing in the reference really sends anything.** It records the action. Real sending needs an email provider, an SMS provider and push (Apple and Google). Ask the owner which providers to use.

---

## 6. Test accounts (for local testing only)

Ten accounts, `test01@viewrec.com` to `test10@viewrec.com`, password `password`, each with its own business, customers, testimonials, requests and a different verification state. They are created by `seed_testers.js` in the reference. **Do not create them in production.** Use them in a local or test database so the reference tests have data to run against.

---

## 7. Order of work

1. Section 3 changes (small, they unblock the Home checklist and the trial countdown).
2. Review links, embeds, review requests, logo upload.
3. Verification, referrals, templates, video settings, bundles, security.
4. Automations extra fields, log and the scheduled runner.
5. The Media tab. It is the biggest piece and needs video and image storage, so start it early and run it in parallel with the rest. **Update 14 Dec: Media is part of the Google Play launch (the tab stays in the app), so it is required, not optional. Disregard the old note that the app copes with it being absent. The order in `DEVELOPER_BRIEF_FOR_CLAUDE.md` replaces this section 7.**

---

## 8. Hosting notes

- Uploads (videos, photos, logos) must go to object storage (S3, Cloudflare R2 or Vercel Blob), not the server's disk. The reference stores them on disk and serves them from `/uploads`.
- The automations runner needs a scheduler.
- HTTPS is required. iPhone apps block plain `http://`.
- Set a long random secret for any token signing and a separate key for encrypted data, both from environment variables.

---

## 9. Questions for the owner (please ask, do not guess)

1. Embeds: collect the website login, or ask the customer to add our team as a limited user?
2. Badges: what are the exact rules for Verified, Trusted, Recommended, and the blue and green ticks?
3. Which providers should send email, SMS and push?
4. Where should uploaded files live?
5. Should the website's own tables be used for customers, testimonials and leads exactly as they are today (yes, assumed), and are there fields the website names differently from the app?

---

## Appendices (reference source code, copied unchanged)

- **A.** Database schema (SQLite): every table the mobile features use. Convert to the website's database and migration tool.
- **B.** `src/tools.js`: gallery, contact bundles, calendar, review templates, verification, review requests, review links, referrals, video settings, embeds, support chat, security, workspaces, marketing email.
- **C.** `src/business.js` excerpts: low-rating handling when a testimonial arrives, automations, the runner, profile and logo, billing.
- **D.** `src/app.js` excerpt: the Media tab (feed, stories, creating posts, likes, saves, comments, follows, profiles, reports, blocks, Media insights).
- **E.** Tests: `tools.test.js`, `automations.test.js`, `reviewlinks.test.js`. They run against sample data created by seed files that are not included here; use them as a list of cases to cover and adapt the data setup.


---

## Appendix A. Database schema (SQLite, `src/db.js`)

All tables used by the mobile features. Tables the website already has (businesses, customers, videos, leads, billing and so on) should keep the website's own definitions; map the reference columns onto them.

````sql
const SCHEMA = `
CREATE TABLE IF NOT EXISTS businesses (
  id TEXT PRIMARY KEY, handle TEXT UNIQUE NOT NULL, name TEXT NOT NULL, category TEXT NOT NULL DEFAULT '',
  about TEXT NOT NULL DEFAULT '', verified INTEGER NOT NULL DEFAULT 1, avatar_url TEXT,
  rating REAL NOT NULL DEFAULT 0, testimonials INTEGER NOT NULL DEFAULT 0,
  owner TEXT NOT NULL DEFAULT '', phone TEXT NOT NULL DEFAULT '', email TEXT NOT NULL DEFAULT '', website TEXT NOT NULL DEFAULT '',
  area TEXT NOT NULL DEFAULT '', has_logo INTEGER NOT NULL DEFAULT 0, embeds INTEGER NOT NULL DEFAULT 0, avg_watch INTEGER NOT NULL DEFAULT 72
);
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), email TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'account', password_hash TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY, user_id TEXT NOT NULL REFERENCES users(id), refresh_hash TEXT UNIQUE NOT NULL,
  client TEXT NOT NULL DEFAULT 'mobile', platform TEXT, created_at INTEGER NOT NULL, expires_at INTEGER NOT NULL, revoked INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS devices (
  token TEXT PRIMARY KEY, user_id TEXT NOT NULL REFERENCES users(id), platform TEXT, app_version TEXT, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS posts (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), kind TEXT NOT NULL,
  caption TEXT NOT NULL DEFAULT '', reviewer TEXT NOT NULL DEFAULT '', rating INTEGER NOT NULL DEFAULT 0,
  duration TEXT NOT NULL DEFAULT '', hue TEXT NOT NULL DEFAULT '#3E94F5', media_url TEXT, thumb_url TEXT,
  is_video INTEGER NOT NULL DEFAULT 0, edits TEXT, status TEXT NOT NULL DEFAULT 'ready',
  views INTEGER NOT NULL DEFAULT 0, hidden INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS posts_by_business ON posts(business_id, created_at);
CREATE TABLE IF NOT EXISTS likes (post_id TEXT NOT NULL, business_id TEXT NOT NULL, created_at INTEGER NOT NULL, PRIMARY KEY (post_id, business_id));
CREATE TABLE IF NOT EXISTS saves (post_id TEXT NOT NULL, business_id TEXT NOT NULL, created_at INTEGER NOT NULL, PRIMARY KEY (post_id, business_id));
CREATE TABLE IF NOT EXISTS comments (
  id TEXT PRIMARY KEY, post_id TEXT NOT NULL REFERENCES posts(id), business_id TEXT NOT NULL REFERENCES businesses(id),
  author TEXT NOT NULL, text TEXT NOT NULL, hidden INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS comments_by_post ON comments(post_id, created_at);
CREATE TABLE IF NOT EXISTS follows (follower_id TEXT NOT NULL, followee_id TEXT NOT NULL, created_at INTEGER NOT NULL, PRIMARY KEY (follower_id, followee_id));
CREATE TABLE IF NOT EXISTS blocks (blocker_id TEXT NOT NULL, blocked_id TEXT NOT NULL, created_at INTEGER NOT NULL, PRIMARY KEY (blocker_id, blocked_id));
CREATE TABLE IF NOT EXISTS reports (
  id TEXT PRIMARY KEY, reporter_id TEXT NOT NULL, target_type TEXT NOT NULL, target_id TEXT NOT NULL,
  reason TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'open', created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS stories (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), text TEXT NOT NULL DEFAULT '',
  hue TEXT NOT NULL DEFAULT '#5B3FE0', media_url TEXT, is_video INTEGER NOT NULL DEFAULT 0, edits TEXT, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS story_seen (business_id TEXT NOT NULL, viewer_id TEXT NOT NULL, seen_at INTEGER NOT NULL, PRIMARY KEY (business_id, viewer_id));
CREATE TABLE IF NOT EXISTS highlights (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, title TEXT NOT NULL, hue TEXT NOT NULL DEFAULT '#3E94F5', pos INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS highlight_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT, highlight_id TEXT NOT NULL REFERENCES highlights(id),
  text TEXT NOT NULL DEFAULT '', hue TEXT NOT NULL DEFAULT '#3E94F5', media_url TEXT, is_video INTEGER NOT NULL DEFAULT 0, pos INTEGER NOT NULL DEFAULT 0
);
-- One row for each time something was seen or tapped. The Media insights page is counted from these.
CREATE TABLE IF NOT EXISTS events (
  id INTEGER PRIMARY KEY AUTOINCREMENT, business_id TEXT NOT NULL, post_id TEXT, kind TEXT NOT NULL,
  viewer_id TEXT, follower INTEGER NOT NULL DEFAULT 0, source TEXT NOT NULL DEFAULT '', at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS events_by_business ON events(business_id, at);
-- The business dashboard.
CREATE TABLE IF NOT EXISTS customers (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), name TEXT NOT NULL, job TEXT NOT NULL DEFAULT '',
  phone TEXT NOT NULL DEFAULT '', email TEXT NOT NULL DEFAULT '', reason TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'approved',
  created_at INTEGER NOT NULL, sent_at INTEGER, nudges INTEGER NOT NULL DEFAULT 0, token TEXT UNIQUE NOT NULL
);
CREATE INDEX IF NOT EXISTS customers_by_business ON customers(business_id, created_at);
-- A testimonial: a video, a voice recording or a written review, sent from the customer's invitation link.
CREATE TABLE IF NOT EXISTS videos (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), customer_id TEXT, customer_name TEXT NOT NULL, job TEXT NOT NULL DEFAULT '',
  duration TEXT NOT NULL DEFAULT '', quote TEXT NOT NULL DEFAULT '', transcript TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'pending',
  views INTEGER NOT NULL DEFAULT 0, hue TEXT NOT NULL DEFAULT '#3b2a6b', platforms TEXT NOT NULL DEFAULT '[]', rating INTEGER NOT NULL DEFAULT 5,
  written INTEGER NOT NULL DEFAULT 0, consent TEXT NOT NULL DEFAULT '[]', template TEXT NOT NULL DEFAULT 'Friendly', capture_verified INTEGER NOT NULL DEFAULT 1,
  capture_signals TEXT NOT NULL DEFAULT '[]', capture_notes TEXT NOT NULL DEFAULT '[]', ai_summary TEXT NOT NULL DEFAULT '',
  media_url TEXT, avatar TEXT NOT NULL DEFAULT '', created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS videos_by_business ON videos(business_id, created_at);
CREATE TABLE IF NOT EXISTS leads (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), name TEXT NOT NULL, service TEXT NOT NULL DEFAULT '',
  message TEXT NOT NULL DEFAULT '', source TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'new', phone TEXT NOT NULL DEFAULT '', created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS lead_messages (
  id TEXT PRIMARY KEY, lead_id TEXT NOT NULL REFERENCES leads(id), sender TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'text', text TEXT NOT NULL DEFAULT '',
  file_name TEXT NOT NULL DEFAULT '', url TEXT, size INTEGER NOT NULL DEFAULT 0, duration_ms INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'sent',
  edited INTEGER NOT NULL DEFAULT 0, my_reaction TEXT, their_reaction TEXT, created_at INTEGER NOT NULL, deleted INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS lead_messages_by_lead ON lead_messages(lead_id, created_at);
CREATE TABLE IF NOT EXISTS notifications (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL REFERENCES businesses(id), kind TEXT NOT NULL, title TEXT NOT NULL, subtitle TEXT NOT NULL DEFAULT '',
  ref_id TEXT, is_read INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS connected_accounts (business_id TEXT NOT NULL, platform_id TEXT NOT NULL, label TEXT NOT NULL, connected_at INTEGER NOT NULL, PRIMARY KEY (business_id, platform_id));
CREATE TABLE IF NOT EXISTS pub_posts (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL, title TEXT NOT NULL, platform TEXT NOT NULL, when_text TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'scheduled',
  reactions INTEGER NOT NULL DEFAULT 0, pos INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS automation_settings (business_id TEXT PRIMARY KEY, settings TEXT NOT NULL);
-- What each automation did, shown to the business as its activity log. ref is the customer, lead or video it was about.
CREATE TABLE IF NOT EXISTS automation_log (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, kind TEXT NOT NULL, text TEXT NOT NULL, ref TEXT, created_at INTEGER NOT NULL);
CREATE INDEX IF NOT EXISTS automation_log_by_business ON automation_log(business_id, created_at);
CREATE TABLE IF NOT EXISTS billing (
  business_id TEXT PRIMARY KEY, plan_id TEXT NOT NULL DEFAULT 'pro', status TEXT NOT NULL DEFAULT 'trial', trial_start INTEGER NOT NULL, trial_length INTEGER NOT NULL DEFAULT 15,
  billing_email TEXT NOT NULL DEFAULT '', card_label TEXT NOT NULL DEFAULT '', stopped INTEGER NOT NULL DEFAULT 0, ends_on TEXT NOT NULL DEFAULT '',
  posts_used INTEGER NOT NULL DEFAULT 0, rewards_used INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS payments (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL, title TEXT NOT NULL, amount TEXT NOT NULL, date_text TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'paid', created_at INTEGER NOT NULL
);
-- The website tools.
CREATE TABLE IF NOT EXISTS gallery_folders (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS gallery_items (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, kind TEXT NOT NULL, bytes INTEGER NOT NULL DEFAULT 0,
  folder_id TEXT, url TEXT, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS bundles (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, last_sent INTEGER, created_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS bundle_members (bundle_id TEXT NOT NULL, customer_id TEXT NOT NULL, PRIMARY KEY (bundle_id, customer_id));
CREATE TABLE IF NOT EXISTS bundle_sends (id TEXT PRIMARY KEY, bundle_id TEXT NOT NULL, business_id TEXT NOT NULL, subject TEXT NOT NULL, sent INTEGER NOT NULL, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS templates (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, questions TEXT NOT NULL DEFAULT '[]', is_default INTEGER NOT NULL DEFAULT 0, pos INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS verification (business_id TEXT PRIMARY KEY, status TEXT NOT NULL DEFAULT 'none');
CREATE TABLE IF NOT EXISTS verification_docs (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', created_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS review_requests (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, email TEXT NOT NULL DEFAULT '', message TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'pending', created_at INTEGER NOT NULL);
-- A personal review link the business sent to a customer. opened_at is set when the customer opens it, reviewed_at when they leave a review.
CREATE TABLE IF NOT EXISTS review_links (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, contact TEXT NOT NULL, token TEXT UNIQUE NOT NULL, created_at INTEGER NOT NULL, opened_at INTEGER, reviewed_at INTEGER);
CREATE TABLE IF NOT EXISTS referred (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, status TEXT NOT NULL, credit_cents INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS video_settings (business_id TEXT PRIMARY KEY, subtitles INTEGER NOT NULL DEFAULT 0, watermark INTEGER NOT NULL DEFAULT 1);
CREATE TABLE IF NOT EXISTS embeds (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, name TEXT NOT NULL, layout TEXT NOT NULL, count INTEGER NOT NULL, created_at INTEGER NOT NULL);
-- Website access the business sent so our team can set an embed up. The login is stored encrypted and is never sent back to any app.
CREATE TABLE IF NOT EXISTS embed_access (id TEXT PRIMARY KEY, embed_id TEXT NOT NULL, business_id TEXT NOT NULL, host TEXT NOT NULL, site TEXT NOT NULL, login_enc TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'received', created_at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS support_messages (
  id TEXT PRIMARY KEY, business_id TEXT NOT NULL, sender TEXT NOT NULL, kind TEXT NOT NULL DEFAULT 'text', text TEXT NOT NULL DEFAULT '',
  file_name TEXT NOT NULL DEFAULT '', url TEXT, size INTEGER NOT NULL DEFAULT 0, duration_ms INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'sent', edited INTEGER NOT NULL DEFAULT 0, deleted INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS two_factor (user_id TEXT PRIMARY KEY, enabled INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS workspace_members (user_id TEXT NOT NULL, business_id TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'Member', PRIMARY KEY (user_id, business_id));
CREATE TABLE IF NOT EXISTS marketing_sends (id TEXT PRIMARY KEY, business_id TEXT NOT NULL, subject TEXT NOT NULL, audience TEXT NOT NULL, sent INTEGER NOT NULL, at INTEGER NOT NULL);
`;
````


## Appendix B. `src/tools.js` (website tools)

````js
'use strict';
// The website tools in the mobile API (items 55 to 94 of MOBILE_API.md): gallery, contact bundles, calendar, review templates,
// verification, review requests, referrals, video settings, embeds, support chat, security, workspaces and marketing email.
// Nothing is sent from this server: sends are recorded and counted, as in the rest of this stand-in backend.
const crypto = require('crypto');

const DAY = 24 * 3600 * 1000;
const RANK = { std: 0, pro: 1, plus: 2 };
const list = (s) => { try { const v = JSON.parse(s || '[]'); return Array.isArray(v) ? v : []; } catch { return []; } };
const iso = (ms) => new Date(ms).toISOString();

function ago(ms) {
  const m = Math.floor((Date.now() - ms) / 60000);
  if (m < 1) return 'just now';
  if (m < 60) return `${m} min ago`;
  const h = Math.floor(m / 60);
  if (h < 24) return `${h} h ago`;
  const d = Math.floor(h / 24);
  if (d < 2) return 'Yesterday';
  if (d < 14) return `${d} days ago`;
  if (d < 60) return `${Math.floor(d / 7)} weeks ago`;
  return `${Math.floor(d / 30)} months ago`;
}

module.exports = function registerTools(app, c) {
  const { db, auth, fail, uid, mediaUrl, uploadOne, dropFile, sniff } = c;
  const me = (req) => req.me.businessId;
  const bad = (res, msg, fields) => res.status(422).json({ error: msg, code: 'invalid', ...(fields ? { fields } : {}) });
  const rank = (b) => { const r = db.get('SELECT plan_id FROM billing WHERE business_id = ?', [b]); return r ? RANK[r.plan_id] : 1; };
  /** Sends `403 plan_required` when the business's plan is below `needs` ("pro" or "plus"). */
  const needPlan = (req, res, needs) => {
    if (rank(me(req)) >= RANK[needs === 'plus' ? 'plus' : 'pro']) return false;
    res.status(403).json({ error: `This is part of ${needs === 'plus' ? 'Pro Plus' : 'Pro'}. Change your plan to use it.`, code: 'plan_required', needs });
    return true;
  };
  const isId = (v) => typeof v === 'string' && v.length > 0 && v.length < 80;

  // ---------------------------------------------------------------- gallery (55 to 60)
  const GB = 1024 * 1024 * 1024;
  const folderJson = (f) => ({ id: f.id, name: f.name });
  const itemJson = (req, g) => ({ id: g.id, name: g.name, kind: g.kind, bytes: g.bytes, folderId: g.folder_id, url: mediaUrl(req, g.url) || '', when: ago(g.created_at), at: iso(g.created_at) });
  app.get('/api/v1/gallery/folders', auth, (req, res) => res.json(db.all('SELECT * FROM gallery_folders WHERE business_id = ? ORDER BY name', [me(req)]).map(folderJson)));
  app.post('/api/v1/gallery/folders', auth, (req, res) => {
    const name = String((req.body && req.body.name) || '').trim();
    if (name.length < 1 || name.length > 60) return bad(res, 'Give the folder a name');
    if (db.get('SELECT 1 x FROM gallery_folders WHERE business_id = ? AND lower(name) = lower(?)', [me(req), name])) return fail(res, 409, 'You already have a folder with that name', 'conflict');
    const id = uid('f');
    db.run('INSERT INTO gallery_folders (id, business_id, name) VALUES (?,?,?)', [id, me(req), name]);
    res.status(201).json({ id, name });
  });
  app.get('/api/v1/gallery/items', auth, (req, res) => res.json(db.all('SELECT * FROM gallery_items WHERE business_id = ? ORDER BY created_at DESC', [me(req)]).map((g) => itemJson(req, g))));
  app.post('/api/v1/gallery/upload', auth, uploadOne('file'), (req, res) => {
    const f = req.file;
    const kind = String(req.body.kind || '');
    if (!f || !['image', 'video', 'document'].includes(kind)) { dropFile(f); return bad(res, 'Choose a photo, a video or a document'); }
    const real = sniff(f.path);
    if ((kind === 'image' || kind === 'video') && real !== kind) { dropFile(f); return bad(res, kind === 'image' ? 'That is not a photo' : 'That is not a video'); }
    if (kind === 'document' && real) { dropFile(f); return bad(res, 'Send photos and videos as photos and videos'); }
    const folder = req.body.folderId ? String(req.body.folderId) : null;
    if (folder && !db.get('SELECT 1 x FROM gallery_folders WHERE id = ? AND business_id = ?', [folder, me(req)])) { dropFile(f); return fail(res, 404, 'That folder is not there any more', 'not_found'); }
    const used = db.get('SELECT COALESCE(SUM(bytes),0) c FROM gallery_items WHERE business_id = ?', [me(req)]).c;
    if (used + f.size > 2 * GB) { dropFile(f); return fail(res, 413, 'Your gallery is full (2 GB)', 'too_large'); }
    const id = uid('g');
    db.run('INSERT INTO gallery_items (id, business_id, name, kind, bytes, folder_id, url, created_at) VALUES (?,?,?,?,?,?,?,?)',
      [id, me(req), String(f.originalname || 'file').slice(0, 120), kind, f.size, folder, `/uploads/${f.filename}`, Date.now()]);
    res.status(201).json(itemJson(req, db.get('SELECT * FROM gallery_items WHERE id = ?', [id])));
  });
  app.patch('/api/v1/gallery/items/:id', auth, (req, res) => {
    const g = db.get('SELECT * FROM gallery_items WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
    if (!g) return fail(res, 404, 'That file is not there any more', 'not_found');
    const body = req.body || {};
    if (!('folderId' in body)) return bad(res, 'Choose a folder');
    const folder = body.folderId === null ? null : String(body.folderId);
    if (folder && !db.get('SELECT 1 x FROM gallery_folders WHERE id = ? AND business_id = ?', [folder, me(req)])) return fail(res, 404, 'That folder is not there any more', 'not_found');
    db.run('UPDATE gallery_items SET folder_id = ? WHERE id = ?', [folder, g.id]);
    res.json(itemJson(req, db.get('SELECT * FROM gallery_items WHERE id = ?', [g.id])));
  });
  app.delete('/api/v1/gallery/items/:id', auth, (req, res) => {
    const r = db.run('DELETE FROM gallery_items WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
    if (!r.changes) return fail(res, 404, 'That file is not there any more', 'not_found');
    res.status(204).end();
  });

  // ---------------------------------------------------------------- contact bundles (61 to 65)
  const bundleJson = (b) => ({
    id: b.id, name: b.name, memberIds: db.all('SELECT customer_id FROM bundle_members WHERE bundle_id = ? ORDER BY customer_id', [b.id]).map((m) => m.customer_id),
    lastSent: b.last_sent ? ago(b.last_sent) : '',
  });
  const getBundle = (req) => db.get('SELECT * FROM bundles WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
  /** Checks the name and members of a bundle; returns the clean values or sends the error. */
  const bundleInput = (req, res) => {
    const name = String((req.body && req.body.name) || '').trim();
    const ids = Array.isArray(req.body && req.body.memberIds) ? [...new Set(req.body.memberIds.map(String))] : null;
    if (name.length < 2 || name.length > 80) { bad(res, 'Give the group a name'); return null; }
    if (!ids || ids.length < 10 || ids.length > 20) { bad(res, 'A group needs 10 to 20 customers'); return null; }
    const mine = db.all(`SELECT id FROM customers WHERE business_id = ? AND id IN (${ids.map(() => '?').join(',')})`, [me(req), ...ids]).length;
    if (mine !== ids.length) { bad(res, 'Some of those customers are not in your phonebook'); return null; }
    return { name, ids };
  };
  const saveMembers = (id, ids) => {
    db.run('DELETE FROM bundle_members WHERE bundle_id = ?', [id]);
    for (const m of ids) db.run('INSERT INTO bundle_members (bundle_id, customer_id) VALUES (?,?)', [id, m]);
  };
  app.get('/api/v1/bundles', auth, (req, res) => res.json(db.all('SELECT * FROM bundles WHERE business_id = ? ORDER BY created_at DESC', [me(req)]).map(bundleJson)));
  app.post('/api/v1/bundles', auth, (req, res) => {
    if (needPlan(req, res, 'pro')) return;
    const v = bundleInput(req, res);
    if (!v) return;
    const id = uid('b');
    db.run('INSERT INTO bundles (id, business_id, name, created_at) VALUES (?,?,?,?)', [id, me(req), v.name, Date.now()]);
    saveMembers(id, v.ids);
    res.status(201).json(bundleJson(db.get('SELECT * FROM bundles WHERE id = ?', [id])));
  });
  app.put('/api/v1/bundles/:id', auth, (req, res) => {
    if (needPlan(req, res, 'pro')) return;
    const b = getBundle(req);
    if (!b) return fail(res, 404, 'That group is not there any more', 'not_found');
    const v = bundleInput(req, res);
    if (!v) return;
    db.run('UPDATE bundles SET name = ? WHERE id = ?', [v.name, b.id]);
    saveMembers(b.id, v.ids);
    res.json(bundleJson(db.get('SELECT * FROM bundles WHERE id = ?', [b.id])));
  });
  app.delete('/api/v1/bundles/:id', auth, (req, res) => {
    const b = getBundle(req);
    if (!b) return fail(res, 404, 'That group is not there any more', 'not_found');
    db.run('DELETE FROM bundle_members WHERE bundle_id = ?', [b.id]);
    db.run('DELETE FROM bundles WHERE id = ?', [b.id]);
    res.status(204).end();
  });
  app.post('/api/v1/bundles/:id/send', auth, (req, res) => {
    if (needPlan(req, res, 'pro')) return;
    const b = getBundle(req);
    if (!b) return fail(res, 404, 'That group is not there any more', 'not_found');
    const subject = String((req.body && req.body.subject) || '').trim();
    const body = String((req.body && req.body.body) || '').trim();
    if (!subject || subject.length > 150) return bad(res, 'Write a subject');
    if (body.length < 5 || body.length > 5000) return bad(res, 'Write the message');
    const members = db.all('SELECT c.* FROM customers c JOIN bundle_members m ON m.customer_id = c.id WHERE m.bundle_id = ?', [b.id]);
    const reachable = members.filter((m) => m.status !== 'skipped' && m.email);
    const now = Date.now();
    db.run('INSERT INTO bundle_sends (id, bundle_id, business_id, subject, sent, at) VALUES (?,?,?,?,?,?)', [uid('bs'), b.id, me(req), subject, reachable.length, now]);
    db.run('UPDATE bundles SET last_sent = ? WHERE id = ?', [now, b.id]);
    res.json({ sent: reachable.length, skipped: members.length - reachable.length }); // recorded only: nothing leaves this server
  });

  // ---------------------------------------------------------------- calendar (66)
  app.get('/api/v1/calendar', auth, (req, res) => {
    const m = /^(\d{4})-(\d{2})$/.exec(String(req.query.month || ''));
    if (!m || +m[2] < 1 || +m[2] > 12) return bad(res, 'Choose a month like 2026-11');
    const from = Date.UTC(+m[1], +m[2] - 1, 1), to = Date.UTC(+m[1], +m[2], 1);
    const b = me(req);
    const items = [];
    const add = (id, at, title, kind, who) => { if (at >= from && at < to) items.push({ id, date: iso(Date.UTC(new Date(at).getUTCFullYear(), new Date(at).getUTCMonth(), new Date(at).getUTCDate())), at: iso(at), title, kind, who }); };
    const gap = (() => { const r = db.get('SELECT settings FROM automation_settings WHERE business_id = ?', [b]); try { return (r && JSON.parse(r.settings).gapDays) || 3; } catch { return 3; } })();
    const total = (() => { const r = db.get('SELECT settings FROM automation_settings WHERE business_id = ?', [b]); try { return r ? JSON.parse(r.settings).reminderCount : 2; } catch { return 2; } })();
    for (const cu of db.all("SELECT * FROM customers WHERE business_id = ? AND sent_at IS NOT NULL", [b])) {
      add(`inv_${cu.id}`, cu.sent_at, 'Invitation sent', 'invite', cu.name);
      for (let n = 1; n <= cu.nudges; n++) add(`rem_${cu.id}_${n}`, cu.sent_at + n * gap * DAY, `Reminder ${n} sent`, 'reminder', cu.name);
      if (cu.status === 'invited') for (let n = cu.nudges + 1; n <= total; n++) add(`due_${cu.id}_${n}`, cu.sent_at + n * gap * DAY, `Reminder ${n} due`, 'automation', cu.name);
    }
    for (const s of db.all("SELECT s.*, COALESCE(bu.name, 'A group you deleted') AS bname FROM bundle_sends s LEFT JOIN bundles bu ON bu.id = s.bundle_id WHERE s.business_id = ?", [b])) add(s.id, s.at, s.subject, 'bundle', s.bname);
    for (const s of db.all('SELECT * FROM marketing_sends WHERE business_id = ?', [b])) add(s.id, s.at, s.subject, 'bundle', 'Marketing email');
    items.sort((x, y) => x.at.localeCompare(y.at));
    res.json(items);
  });

  // ---------------------------------------------------------------- review templates (67 to 71)
  const templateJson = (t) => ({ id: t.id, name: t.name, questions: list(t.questions), isDefault: !!t.is_default });
  const getTemplate = (req) => db.get('SELECT * FROM templates WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
  const templateInput = (req, res) => {
    const name = String((req.body && req.body.name) || '').trim();
    const q = Array.isArray(req.body && req.body.questions) ? req.body.questions.map((x) => String(x).trim()).filter(Boolean) : null;
    if (name.length < 2 || name.length > 60) { bad(res, 'Give the template a name'); return null; }
    if (!q || q.length < 1 || q.length > 6) { bad(res, 'A template needs 1 to 6 questions'); return null; }
    if (q.some((x) => x.length > 200)) { bad(res, 'Keep each question under 200 characters'); return null; }
    return { name, q };
  };
  app.get('/api/v1/templates', auth, (req, res) => res.json(db.all('SELECT * FROM templates WHERE business_id = ? ORDER BY pos, rowid', [me(req)]).map(templateJson)));
  app.post('/api/v1/templates', auth, (req, res) => {
    const v = templateInput(req, res);
    if (!v) return;
    const id = uid('t');
    const first = !db.get('SELECT 1 x FROM templates WHERE business_id = ?', [me(req)]);
    const pos = db.get('SELECT COALESCE(MAX(pos),-1)+1 p FROM templates WHERE business_id = ?', [me(req)]).p;
    db.run('INSERT INTO templates (id, business_id, name, questions, is_default, pos) VALUES (?,?,?,?,?,?)', [id, me(req), v.name, JSON.stringify(v.q), first ? 1 : 0, pos]);
    res.status(201).json(templateJson(db.get('SELECT * FROM templates WHERE id = ?', [id])));
  });
  app.put('/api/v1/templates/:id', auth, (req, res) => {
    const t = getTemplate(req);
    if (!t) return fail(res, 404, 'That template is not there any more', 'not_found');
    const v = templateInput(req, res);
    if (!v) return;
    db.run('UPDATE templates SET name = ?, questions = ? WHERE id = ?', [v.name, JSON.stringify(v.q), t.id]);
    res.json(templateJson(db.get('SELECT * FROM templates WHERE id = ?', [t.id])));
  });
  app.delete('/api/v1/templates/:id', auth, (req, res) => {
    const t = getTemplate(req);
    if (!t) return fail(res, 404, 'That template is not there any more', 'not_found');
    if (db.get('SELECT COUNT(*) c FROM templates WHERE business_id = ?', [me(req)]).c <= 1) return bad(res, 'Keep at least one template');
    db.run('DELETE FROM templates WHERE id = ?', [t.id]);
    if (t.is_default) db.run('UPDATE templates SET is_default = 1 WHERE id = (SELECT id FROM templates WHERE business_id = ? ORDER BY pos, rowid LIMIT 1)', [me(req)]);
    res.status(204).end();
  });
  app.put('/api/v1/templates/:id/default', auth, (req, res) => {
    const t = getTemplate(req);
    if (!t) return fail(res, 404, 'That template is not there any more', 'not_found');
    db.run('UPDATE templates SET is_default = 0 WHERE business_id = ?', [me(req)]);
    db.run('UPDATE templates SET is_default = 1 WHERE id = ?', [t.id]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- verification (72, 73)
  const verificationJson = (b) => {
    const row = db.get('SELECT status FROM verification WHERE business_id = ?', [b]);
    const biz = db.get('SELECT verified FROM businesses WHERE id = ?', [b]);
    const status = row ? row.status : (biz && biz.verified ? 'verified' : 'none');
    const note = { none: 'Add a document and a ViewRec reviewer will check it.', in_review: 'A ViewRec reviewer will check your documents.', verified: 'Your business is verified.', rejected: 'We could not verify your documents. Add a clearer one and try again.' }[status];
    return { status, note, docs: db.all('SELECT * FROM verification_docs WHERE business_id = ? ORDER BY created_at DESC', [b]).map((d) => ({ id: d.id, name: d.name, status: d.status, when: ago(d.created_at) })) };
  };
  app.get('/api/v1/verification', auth, (req, res) => res.json(verificationJson(me(req))));
  app.post('/api/v1/verification/documents', auth, uploadOne('file'), (req, res) => {
    const f = req.file;
    if (!f) return bad(res, 'Choose a document to send');
    const real = sniff(f.path);
    const head = require('fs').readFileSync(f.path).subarray(0, 5).toString();
    if (!(real === 'image' || head === '%PDF-')) { dropFile(f); return bad(res, 'Send a PDF or a photo of the document'); }
    db.run('INSERT INTO verification_docs (id, business_id, name, status, created_at) VALUES (?,?,?,?,?)', [uid('d'), me(req), String(f.originalname || 'document').slice(0, 120), 'pending', Date.now()]);
    const cur = verificationJson(me(req)).status;
    if (cur !== 'verified') db.run('INSERT OR REPLACE INTO verification (business_id, status) VALUES (?,?)', [me(req), 'in_review']);
    res.status(201).json(verificationJson(me(req)));
  });

  // ---------------------------------------------------------------- review requests (74 to 76)
  const requestJson = (r) => ({ id: r.id, name: r.name, email: r.email, message: r.message, when: ago(r.created_at), at: iso(r.created_at), status: r.status });
  app.get('/api/v1/review-requests', auth, (req, res) => res.json(db.all('SELECT * FROM review_requests WHERE business_id = ? ORDER BY created_at DESC', [me(req)]).map(requestJson)));
  const decide = (status) => (req, res) => {
    const r = db.get('SELECT * FROM review_requests WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
    if (!r) return fail(res, 404, 'That request is not there any more', 'not_found');
    if (r.status !== 'pending') return fail(res, 409, 'You already answered that one', 'conflict');
    if (status === 'approved' && !db.get('SELECT 1 x FROM customers WHERE business_id = ? AND email = ?', [me(req), r.email])) {
      // approving adds the person as a customer who has been invited, so their recording link exists
      db.run('INSERT INTO customers (id, business_id, name, job, phone, email, reason, status, created_at, sent_at, token) VALUES (?,?,?,?,?,?,?,?,?,?,?)',
        [uid('c'), me(req), r.name, '', '', r.email, 'Asked to leave a review', 'invited', Date.now(), Date.now(), crypto.randomBytes(16).toString('base64url')]);
    }
    db.run('UPDATE review_requests SET status = ? WHERE id = ?', [status, r.id]);
    res.status(204).end();
  };
  app.post('/api/v1/review-requests/:id/approve', auth, decide('approved'));
  app.post('/api/v1/review-requests/:id/decline', auth, decide('declined'));

  // ---------------------------------------------------------------- review links
  // Two ways to get a customer reviewing: the business sends them a personal link, or the customer asks the business for one from its public profile.
  const contactOk = (v) => {
    const c = String(v || '').trim();
    if (!c) return 'Add a phone number or an email address';
    if (c.includes('@')) return /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(c) ? '' : 'That email address does not look right';
    return c.replace(/\D/g, '').length >= 7 ? '' : 'That phone number does not look right';
  };
  const linkJson = (l) => ({
    id: l.id, name: l.name, contact: l.contact, link: `https://viewrec.com/review/${l.token}`,
    status: l.reviewed_at ? 'reviewed' : l.opened_at ? 'opened' : 'sent', when: ago(l.created_at), at: iso(l.created_at),
  });
  app.get('/api/v1/review-links', auth, (req, res) => res.json(db.all('SELECT * FROM review_links WHERE business_id = ? ORDER BY created_at DESC LIMIT 100', [me(req)]).map(linkJson)));
  app.post('/api/v1/review-links', auth, (req, res) => {
    const b = req.body || {};
    const name = String(b.name || '').trim();
    const contact = String(b.contact || '').trim();
    const fields = {};
    if (name.length < 2 || name.length > 120) fields.name = "Enter the customer's name";
    const why = contactOk(contact);
    if (why) fields.contact = why;
    if (Object.keys(fields).length) return bad(res, 'Check the details and try again', fields);
    // Sending the same person a second link while the first is still waiting would only confuse them.
    const open = db.get('SELECT * FROM review_links WHERE business_id = ? AND contact = ? AND reviewed_at IS NULL', [me(req), contact]);
    if (open) return fail(res, 409, `${open.name} already has a link waiting for a review`, 'conflict');
    const id = uid('rl');
    db.run('INSERT INTO review_links (id, business_id, name, contact, token, created_at) VALUES (?,?,?,?,?,?)', [id, me(req), name, contact, crypto.randomBytes(12).toString('base64url'), Date.now()]);
    res.status(201).json(linkJson(db.get('SELECT * FROM review_links WHERE id = ?', [id])));
  });

  // The customer's side of a review link: opening it is noted, and leaving a review answers it.
  const linkOf = (token) => db.get('SELECT l.*, b.name AS business FROM review_links l JOIN businesses b ON b.id = l.business_id WHERE l.token = ?', [String(token || '')]);
  app.get('/api/v1/public/review-links/:token', (req, res) => {
    const l = linkOf(req.params.token);
    if (!l) return fail(res, 404, 'This link is not valid any more', 'not_found');
    if (!l.opened_at) db.run('UPDATE review_links SET opened_at = ? WHERE id = ?', [Date.now(), l.id]);
    res.json({ business: l.business, customer: l.name, alreadyReviewed: !!l.reviewed_at });
  });
  app.post('/api/v1/public/review-links/:token/written', (req, res) => {
    const l = linkOf(req.params.token);
    if (!l) return fail(res, 404, 'This link is not valid any more', 'not_found');
    if (l.reviewed_at) return fail(res, 409, 'Thank you, you have already left a review', 'conflict');
    const { rating, text, consent } = req.body || {};
    if (!consent || consent.agreed !== true) return bad(res, 'Please agree before sending');
    const t = String(text || '').trim();
    if (t.length < 10) return bad(res, 'Write at least a sentence or two');
    if (t.length > 4000) return bad(res, 'That is a little long. Keep it under 4000 characters');
    const id = uid('v');
    const stars = Math.min(5, Math.max(1, parseInt(rating, 10) || 5));
    db.run('INSERT INTO videos (id, business_id, customer_name, job, duration, quote, transcript, status, rating, written, consent, created_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)',
      [id, l.business_id, l.name, '', '', t, t, 'pending', stars, 1, JSON.stringify(['Website', 'Social media', 'Marketing']), Date.now()]);
    db.run('UPDATE review_links SET reviewed_at = ? WHERE id = ?', [Date.now(), l.id]);
    db.run('INSERT INTO notifications (id, business_id, kind, title, subtitle, ref_id, created_at) VALUES (?,?,?,?,?,?,?)', [uid('n'), l.business_id, 'video', `${l.name} wrote a review`, 'Ready for your approval · just now', id, Date.now()]);
    res.status(201).json({ id });
  });

  // A customer asking a business for a review link, from the business's public profile. It lands in the business's Review requests.
  app.post('/api/v1/public/businesses/:handle/review-link-request', (req, res) => {
    const key = String(req.params.handle || '').replace(/^@/, '');
    const biz = db.get('SELECT * FROM businesses WHERE id = ? OR handle = ?', [key, `@${key}`]);
    if (!biz) return fail(res, 404, 'We could not find that business', 'not_found');
    const b = req.body || {};
    const name = String(b.name || '').trim();
    const contact = String(b.contact || '').trim();
    const message = String(b.message || '').trim().slice(0, 500);
    const fields = {};
    if (name.length < 2 || name.length > 120) fields.name = 'Enter your name';
    const why = contactOk(contact);
    if (why) fields.contact = why;
    if (Object.keys(fields).length) return bad(res, 'Check the details and try again', fields);
    if (db.get("SELECT 1 x FROM review_requests WHERE business_id = ? AND email = ? AND status = 'pending'", [biz.id, contact])) return fail(res, 409, 'You have already asked. They will get back to you soon.', 'conflict');
    db.run('INSERT INTO review_requests (id, business_id, name, email, message, status, created_at) VALUES (?,?,?,?,?,?,?)', [uid('a'), biz.id, name, contact, message || 'I would like to leave a review.', 'pending', Date.now()]);
    db.run('INSERT INTO notifications (id, business_id, kind, title, subtitle, ref_id, created_at) VALUES (?,?,?,?,?,?,?)', [uid('n'), biz.id, 'invite', `${name} asked for a review link`, 'In your Review requests · just now', null, Date.now()]);
    res.status(201).json({ received: true });
  });

  // A customer asking a business for information (a quote, a booking, a question) from its public profile. It arrives as a hot lead,
  // which the business is not charged for. The contact goes in the lead's phone field, which holds a phone number or an email address.
  app.post('/api/v1/public/businesses/:handle/information-request', (req, res) => {
    const key = String(req.params.handle || '').replace(/^@/, '');
    const biz = db.get('SELECT * FROM businesses WHERE id = ? OR handle = ?', [key, `@${key}`]);
    if (!biz) return fail(res, 404, 'We could not find that business', 'not_found');
    const b = req.body || {};
    const name = String(b.name || '').trim();
    const contact = String(b.contact || '').trim();
    const topic = String(b.topic || '').trim();
    const message = String(b.message || '').trim();
    const fields = {};
    if (name.length < 2 || name.length > 120) fields.name = 'Enter your name';
    const why = contactOk(contact);
    if (why) fields.contact = why;
    if (!['A quote', 'A booking', 'Opening hours', 'Something else'].includes(topic)) fields.topic = 'Choose what you need';
    if (message.length < 5 || message.length > 1000) fields.message = 'Write a short message (5 to 1000 characters)';
    if (Object.keys(fields).length) return bad(res, 'Check the details and try again', fields);
    if (db.get("SELECT 1 x FROM leads WHERE business_id = ? AND phone = ? AND source = 'Request information' AND status = 'new'", [biz.id, contact])) return fail(res, 409, 'You have already asked. They will get back to you soon.', 'conflict');
    const id = uid('l');
    db.run('INSERT INTO leads (id, business_id, name, service, message, source, status, phone, created_at) VALUES (?,?,?,?,?,?,?,?,?)', [id, biz.id, name, topic, message, 'Request information', 'new', contact, Date.now()]);
    db.run('INSERT INTO lead_messages (id, lead_id, sender, kind, text, created_at) VALUES (?,?,?,?,?,?)', [uid('m'), id, 'customer', 'text', message, Date.now()]);
    db.run('INSERT INTO notifications (id, business_id, kind, title, subtitle, ref_id, created_at) VALUES (?,?,?,?,?,?,?)', [uid('n'), biz.id, 'lead', `${name} asked for information`, `${topic} · hot lead, no charge · just now`, id, Date.now()]);
    res.status(201).json({ received: true, hotLead: true });
  });

  // ---------------------------------------------------------------- referrals (77)
  app.get('/api/v1/referrals', auth, (req, res) => {
    const biz = db.get('SELECT handle FROM businesses WHERE id = ?', [me(req)]);
    const code = `${biz.handle.replace('@', '').toUpperCase().slice(0, 10)}-${crypto.createHash('sha1').update(me(req)).digest('hex').slice(0, 3).toUpperCase()}`;
    const referred = db.all('SELECT * FROM referred WHERE business_id = ? ORDER BY created_at DESC', [me(req)]);
    res.json({
      link: `https://viewrec.com/join/${code}`, code, creditCents: referred.reduce((n, r) => n + r.credit_cents, 0),
      referred: referred.map((r) => ({ name: r.name, status: r.status, creditCents: r.credit_cents, when: ago(r.created_at) })),
    });
  });

  // ---------------------------------------------------------------- video settings (78, 79)
  const settingsJson = (b) => { const r = db.get('SELECT * FROM video_settings WHERE business_id = ?', [b]); return { subtitles: r ? !!r.subtitles : false, watermark: r ? !!r.watermark : true }; };
  app.get('/api/v1/video-settings', auth, (req, res) => res.json(settingsJson(me(req))));
  app.put('/api/v1/video-settings', auth, (req, res) => {
    const { subtitles, watermark } = req.body || {};
    if (typeof subtitles !== 'boolean' || typeof watermark !== 'boolean') return bad(res, 'Check the switches and try again');
    const cur = settingsJson(me(req));
    if (subtitles && !cur.subtitles && needPlan(req, res, 'pro')) return;
    if (!watermark && cur.watermark && needPlan(req, res, 'plus')) return;
    db.run('INSERT OR REPLACE INTO video_settings (business_id, subtitles, watermark) VALUES (?,?,?)', [me(req), subtitles ? 1 : 0, watermark ? 1 : 0]);
    res.json({ subtitles, watermark });
  });

  // ---------------------------------------------------------------- embeds (80 to 82)
  const embedJson = (e) => ({ id: e.id, name: e.name, layout: e.layout, count: e.count, created: ago(e.created_at), setup: db.get('SELECT 1 AS x FROM embed_access WHERE embed_id = ?', [e.id]) ? 'received' : 'none' });
  const syncEmbeds = (b) => db.run('UPDATE businesses SET embeds = (SELECT COUNT(*) FROM embeds WHERE business_id = ?) WHERE id = ?', [b, b]);
  app.get('/api/v1/embeds', auth, (req, res) => res.json(db.all('SELECT * FROM embeds WHERE business_id = ? ORDER BY created_at DESC', [me(req)]).map(embedJson)));
  app.post('/api/v1/embeds', auth, (req, res) => {
    if (needPlan(req, res, 'pro')) return;
    const { name, layout, count } = req.body || {};
    const nm = String(name || '').trim();
    if (nm.length < 2 || nm.length > 60) return bad(res, 'Give the embed a name');
    if (!['wall', 'carousel'].includes(layout)) return bad(res, 'Choose a wall or a carousel');
    if (!Number.isInteger(count) || count < 3 || count > 12) return bad(res, 'Show between 3 and 12 testimonials');
    const id = uid('e');
    db.run('INSERT INTO embeds (id, business_id, name, layout, count, created_at) VALUES (?,?,?,?,?,?)', [id, me(req), nm, layout, count, Date.now()]);
    syncEmbeds(me(req));
    res.status(201).json(embedJson(db.get('SELECT * FROM embeds WHERE id = ?', [id])));
  });
  app.delete('/api/v1/embeds/:id', auth, (req, res) => {
    const r = db.run('DELETE FROM embeds WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
    if (!r.changes) return fail(res, 404, 'That embed is not there any more', 'not_found');
    syncEmbeds(me(req));
    res.status(204).end();
  });

  // The business sends the login for its website so our team can put the embed on it. The login is encrypted (AES-256-GCM) before it is stored,
  // is never returned by any endpoint, and is never written to a log. The key comes from EMBED_ACCESS_KEY, or from a key file created next to the database.
  const accessKey = (() => {
    if (process.env.EMBED_ACCESS_KEY) return crypto.createHash('sha256').update(process.env.EMBED_ACCESS_KEY).digest();
    const fs = require('fs');
    const path = require('path');
    const file = path.join(__dirname, '..', '.embed_access_key');
    try { return Buffer.from(fs.readFileSync(file, 'utf8').trim(), 'hex'); } catch { /* first run */ }
    const k = crypto.randomBytes(32);
    fs.writeFileSync(file, k.toString('hex'), { mode: 0o600 });
    return k;
  })();
  const seal = (obj) => {
    const iv = crypto.randomBytes(12);
    const cipher = crypto.createCipheriv('aes-256-gcm', accessKey, iv);
    const body = Buffer.concat([cipher.update(JSON.stringify(obj), 'utf8'), cipher.final()]);
    return [iv, cipher.getAuthTag(), body].map((x) => x.toString('base64')).join('.');
  };
  const HOSTS = ['Hostinger', 'GoDaddy', 'Wix', 'Squarespace', 'WordPress', 'Namecheap', 'Bluehost', 'Other'];
  app.post('/api/v1/embeds/:id/access', auth, (req, res) => {
    const e = db.get('SELECT * FROM embeds WHERE id = ? AND business_id = ?', [req.params.id, me(req)]);
    if (!e) return fail(res, 404, 'That embed is not there any more', 'not_found');
    const b = req.body || {};
    const host = String(b.host || '').trim();
    const site = String(b.site || '').trim().slice(0, 200);
    const username = String(b.username || '').trim().slice(0, 200);
    const password = String(b.password || '').slice(0, 300);
    const note = String(b.note || '').trim().slice(0, 500);
    const fields = {};
    if (!HOSTS.includes(host)) fields.host = 'Choose where your website is hosted';
    if (site.length < 3) fields.site = 'Enter your website address';
    if (!username) fields.username = 'Enter the login email or username';
    if (!password) fields.password = 'Enter the password';
    if (Object.keys(fields).length) return bad(res, 'Check the details and try again', fields);
    const id = uid('ea');
    db.run('DELETE FROM embed_access WHERE embed_id = ?', [e.id]); // a new submission replaces the old one
    db.run('INSERT INTO embed_access (id, embed_id, business_id, host, site, login_enc, note, status, created_at) VALUES (?,?,?,?,?,?,?,?,?)',
      [id, e.id, me(req), host, site, seal({ username, password }), note, 'received', Date.now()]);
    res.status(201).json({ received: true, status: 'received' });
  });

  // ---------------------------------------------------------------- support chat (83 to 87)
  const supportJson = (req, m) => ({
    id: m.id, from: m.sender, text: m.text, when: ago(m.created_at), at: iso(m.created_at), kind: m.kind, fileName: m.file_name, url: mediaUrl(req, m.url), size: m.size,
    durationMs: m.duration_ms, status: m.status, edited: !!m.edited, reactions: {},
  });
  const addSupport = (b, f) => {
    const id = uid('sm');
    db.run('INSERT INTO support_messages (id, business_id, sender, kind, text, file_name, url, size, duration_ms, status, created_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)',
      [id, b, 'business', f.kind || 'text', f.text || '', f.fileName || '', f.url || null, f.size || 0, f.durationMs || 0, 'sent', Date.now()]);
    return db.get('SELECT * FROM support_messages WHERE id = ?', [id]);
  };
  app.get('/api/v1/support/thread', auth, (req, res) => res.json(db.all('SELECT * FROM support_messages WHERE business_id = ? AND deleted = 0 ORDER BY created_at ASC, rowid ASC', [me(req)]).map((m) => supportJson(req, m))));
  app.post('/api/v1/support/thread', auth, (req, res) => {
    const text = String((req.body && req.body.text) || '').trim();
    if (!text || text.length > 2000) return bad(res, 'Write a message first');
    res.status(201).json(supportJson(req, addSupport(me(req), { text })));
  });
  app.post('/api/v1/support/thread/attachment', auth, uploadOne('file'), (req, res) => {
    const f = req.file;
    const kind = String(req.body.kind || '');
    if (!f || !['image', 'file', 'voice'].includes(kind)) { dropFile(f); return bad(res, 'Choose a photo, a file or a voice note'); }
    if (kind === 'image' && sniff(f.path) !== 'image') { dropFile(f); return bad(res, 'That is not a photo'); }
    if (kind === 'image' && f.size > 15 * 1024 * 1024) { dropFile(f); return fail(res, 413, 'Photos can be up to 15 MB', 'too_large'); }
    if (kind === 'file' && f.size > 25 * 1024 * 1024) { dropFile(f); return fail(res, 413, 'Files can be up to 25 MB', 'too_large'); }
    if (kind === 'voice' && f.size > 10 * 1024 * 1024) { dropFile(f); return fail(res, 413, 'Voice notes can be up to 10 MB', 'too_large'); }
    res.status(201).json(supportJson(req, addSupport(me(req), { kind, fileName: String(f.originalname || '').slice(0, 120), url: `/uploads/${f.filename}`, size: f.size, durationMs: Math.max(0, parseInt(req.body.durationMs, 10) || 0) })));
  });
  const ownSupport = (req) => db.get("SELECT * FROM support_messages WHERE id = ? AND business_id = ? AND deleted = 0", [req.params.id, me(req)]);
  app.patch('/api/v1/support/thread/messages/:id', auth, (req, res) => {
    const m = ownSupport(req);
    if (!m) return fail(res, 404, 'That message is not there any more', 'not_found');
    if (m.sender !== 'business' || m.kind !== 'text') return fail(res, 403, 'You can only edit your own text messages', 'forbidden');
    const text = String((req.body && req.body.text) || '').trim();
    if (!text || text.length > 2000) return bad(res, 'Write a message first');
    db.run('UPDATE support_messages SET text = ?, edited = 1 WHERE id = ?', [text, m.id]);
    res.json(supportJson(req, db.get('SELECT * FROM support_messages WHERE id = ?', [m.id])));
  });
  app.delete('/api/v1/support/thread/messages/:id', auth, (req, res) => {
    const m = ownSupport(req);
    if (!m) return fail(res, 404, 'That message is not there any more', 'not_found');
    if (m.sender !== 'business') return fail(res, 403, 'You can only delete your own messages', 'forbidden');
    db.run('UPDATE support_messages SET deleted = 1 WHERE id = ?', [m.id]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- security (88 to 91)
  app.get('/api/v1/security', auth, (req, res) => {
    const tf = db.get('SELECT enabled FROM two_factor WHERE user_id = ?', [req.me.userId]);
    const devices = db.all('SELECT * FROM sessions WHERE user_id = ? AND revoked = 0 ORDER BY created_at DESC', [req.me.userId]).map((s) => ({
      id: s.id, device: s.id === req.me.sid ? 'This phone' : (s.platform === 'ios' ? 'iPhone' : s.platform === 'android' ? 'Android phone' : 'Another device'),
      place: '', when: s.id === req.me.sid ? 'Active now' : ago(s.created_at), current: s.id === req.me.sid,
    }));
    res.json({ twoFactor: !!(tf && tf.enabled), devices });
  });
  app.put('/api/v1/security/two-factor', auth, (req, res) => {
    const on = req.body && req.body.enabled;
    if (typeof on !== 'boolean') return bad(res, 'Choose on or off');
    db.run('INSERT OR REPLACE INTO two_factor (user_id, enabled) VALUES (?,?)', [req.me.userId, on ? 1 : 0]);
    res.json({ twoFactor: on });
  });
  app.delete('/api/v1/security/devices/:id', auth, (req, res) => {
    if (req.params.id === req.me.sid) return fail(res, 409, 'This is the phone you are using. Sign out from Settings instead.', 'conflict');
    const r = db.run('UPDATE sessions SET revoked = 1 WHERE id = ? AND user_id = ? AND revoked = 0', [req.params.id, req.me.userId]);
    if (!r.changes) return fail(res, 404, 'That device is not signed in any more', 'not_found');
    res.status(204).end();
  });
  app.post('/api/v1/security/sign-out-others', auth, (req, res) => {
    db.run('UPDATE sessions SET revoked = 1 WHERE user_id = ? AND id != ?', [req.me.userId, req.me.sid]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- workspaces (92, 93)
  const workspacesJson = (req) => {
    const user = db.get('SELECT * FROM users WHERE id = ?', [req.me.userId]);
    const home = db.get('SELECT name FROM businesses WHERE id = ?', [user.business_id]);
    const out = [{ id: user.business_id, name: home.name, role: 'Owner', current: me(req) === user.business_id }];
    for (const w of db.all('SELECT w.*, b.name AS bname FROM workspace_members w JOIN businesses b ON b.id = w.business_id WHERE w.user_id = ?', [req.me.userId])) {
      out.push({ id: w.business_id, name: w.bname, role: w.role, current: me(req) === w.business_id });
    }
    return out;
  };
  app.get('/api/v1/workspaces', auth, (req, res) => res.json(workspacesJson(req)));
  app.post('/api/v1/workspaces/:id/switch', auth, (req, res) => {
    const user = db.get('SELECT business_id FROM users WHERE id = ?', [req.me.userId]);
    const ok = req.params.id === user.business_id || db.get('SELECT 1 x FROM workspace_members WHERE user_id = ? AND business_id = ?', [req.me.userId, req.params.id]);
    if (!ok) return fail(res, 403, 'You do not have access to that business', 'forbidden');
    // Nothing is saved here: the app sends X-Workspace-Id with every call after this one.
    res.json(workspacesJson(req).map((w) => ({ ...w, current: w.id === req.params.id })));
  });

  // ---------------------------------------------------------------- marketing email (94)
  app.post('/api/v1/marketing/email', auth, (req, res) => {
    const { subject, body, audience } = req.body || {};
    const s = String(subject || '').trim(), t = String(body || '').trim();
    if (!s || s.length > 150) return bad(res, 'Write a subject');
    if (t.length < 5 || t.length > 5000) return bad(res, 'Write the message');
    if (!['all', 'approved'].includes(audience)) return bad(res, 'Choose who to send it to');
    const rows = db.all('SELECT * FROM customers WHERE business_id = ?', [me(req)]);
    const day = Date.now() - 180 * DAY;
    const ok = rows.filter((r) => r.email && r.status !== 'skipped' && !(r.sent_at && r.sent_at > day) && (audience === 'all' || r.status === 'approved'));
    db.run('INSERT INTO marketing_sends (id, business_id, subject, audience, sent, at) VALUES (?,?,?,?,?,?)', [uid('ms'), me(req), s, audience, ok.length, Date.now()]);
    res.json({ sent: ok.length, excluded: rows.length - ok.length }); // recorded only: nothing leaves this server
  });
};

````


## Appendix C. `src/business.js` excerpts

### C1. `received()`: what happens when a customer's testimonial arrives (includes the private low-rating rule)

````js
  const received = (i, vid, written, rating = 5) => {
    db.run("UPDATE customers SET status = 'recorded' WHERE id = ?", [i.id]);
    const auto = autoSettings(i.business_id);
    // A low rating can be kept private: it is never offered for the website, social media or marketing, and the owner is told straight away.
    const priv = auto._saved && auto.lowRatingPrivate && rating <= auto.lowRatingMax;
    if (priv) {
      db.run('UPDATE videos SET consent = ? WHERE id = ?', ['[]', vid]);
      logAuto(i.business_id, 'low_rating', `${i.name} left ${rating} ${rating === 1 ? 'star' : 'stars'}. Kept private and not offered for your public pages.`, vid);
    }
    db.run('INSERT INTO notifications (id, business_id, kind, title, subtitle, ref_id, created_at) VALUES (?,?,?,?,?,?,?)',
      [uid('n'), i.business_id, 'video', priv ? `Private feedback from ${i.name} (${rating} ${rating === 1 ? 'star' : 'stars'})` : `${i.name} ${written ? 'wrote a review' : 'recorded a video'}`,
        priv ? 'Kept private, not shown on your public pages · just now' : 'Ready for your approval · just now', vid, Date.now()]);
  };
````

### C2. Automations, the runner, profile and logo, billing (lines 347 to 527)

````js
  // ---------------------------------------------------------------- automations and the business profile
  const DEFAULT_AUTO = {
    requestAfterJob: true, autoInvite: true, thankYou: true, reminders: true, autoPublish: false, politeHours: true, reminderCount: 2, gapDays: 3, channel: 'sms_email',
    // The five automations added with the activity log.
    sendAfterHours: 2, // wait this long after a job before inviting
    followUpUnrecorded: true, followUpHours: 24, // nudge someone who was invited but has not recorded
    lowRatingPrivate: true, lowRatingMax: 3, // keep 1 to 3 star feedback private
    leadAutoReply: true, leadReplyText: 'Thanks for getting in touch. We have your request and will come back to you within the hour.',
    weeklySummary: true,
  };
  const HOUR = 3600 * 1000;
  /** The business's automation settings, with defaults filled in. `_saved` says whether the business has ever saved them (nothing runs until it has). */
  function autoSettings(b) {
    const r = db.get('SELECT settings FROM automation_settings WHERE business_id = ?', [b]);
    const stored = r ? JSON.parse(r.settings) : {};
    return { ...DEFAULT_AUTO, ...stored, _saved: !!r, _since: stored._since || 0 };
  }
  function logAuto(b, kind, text, ref) {
    db.run('INSERT INTO automation_log (id, business_id, kind, text, ref, created_at) VALUES (?,?,?,?,?,?)', [uid('al'), b, kind, text, ref || null, Date.now()]);
  }
  const publicAuto = (s) => Object.fromEntries(Object.keys(DEFAULT_AUTO).map((k) => [k, s[k]]));
  app.get('/api/v1/automations', auth, (req, res) => res.json(publicAuto(autoSettings(me(req)))));
  app.put('/api/v1/automations', auth, (req, res) => {
    const s = req.body || {};
    const cur = autoSettings(me(req));
    for (const k of ['requestAfterJob', 'autoInvite', 'thankYou', 'reminders', 'autoPublish', 'politeHours']) if (typeof s[k] !== 'boolean') return bad(res, 'Check the switches and try again');
    if (!Number.isInteger(s.reminderCount) || s.reminderCount < 0 || s.reminderCount > 5) return bad(res, 'Reminders can be 0 to 5');
    if (!Number.isInteger(s.gapDays) || s.gapDays < 1 || s.gapDays > 30) return bad(res, 'The gap can be 1 to 30 days');
    if (!CHANNELS.includes(s.channel)) return bad(res, 'Choose how to reach your customers');
    // The newer settings are optional, so an older app keeps working: anything left out keeps its current value.
    const next = { ...publicAuto(cur), ...Object.fromEntries(Object.keys(DEFAULT_AUTO).filter((k) => s[k] !== undefined).map((k) => [k, s[k]])) };
    for (const k of ['followUpUnrecorded', 'lowRatingPrivate', 'leadAutoReply', 'weeklySummary']) if (typeof next[k] !== 'boolean') return bad(res, 'Check the switches and try again');
    if (!Number.isInteger(next.sendAfterHours) || next.sendAfterHours < 0 || next.sendAfterHours > 72) return bad(res, 'Wait between 0 and 72 hours before inviting');
    if (!Number.isInteger(next.followUpHours) || next.followUpHours < 1 || next.followUpHours > 168) return bad(res, 'Follow up after 1 to 168 hours');
    if (!Number.isInteger(next.lowRatingMax) || next.lowRatingMax < 1 || next.lowRatingMax > 3) return bad(res, 'Keep ratings of 1, 2 or 3 stars and below private');
    next.leadReplyText = String(next.leadReplyText || '').trim().slice(0, 300);
    if (next.leadAutoReply && next.leadReplyText.length < 5) return bad(res, 'Write the reply new requests should get');
    // Remember when the business first turned these on: only customers and requests from then on are handled.
    db.run('INSERT OR REPLACE INTO automation_settings (business_id, settings) VALUES (?,?)', [me(req), JSON.stringify({ ...next, _since: cur._since || Date.now() })]);
    res.json(next);
  });
  app.get('/api/v1/automations/log', auth, (req, res) => res.json(db.all('SELECT * FROM automation_log WHERE business_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 40', [me(req)])
    .map((l) => ({ id: l.id, kind: l.kind, text: l.text, when: ago(l.created_at), at: new Date(l.created_at).toISOString() }))));

  /**
   * Checks every business that has saved its automations and does what is due. Run once a minute by the server.
   * Nothing leaves this server: invitations, replies and follow-ups are recorded and counted, like the rest of this stand-in backend.
   */
  function runAutomations(now = Date.now()) {
    const hour = new Date(now).getHours();
    for (const row of db.all('SELECT business_id FROM automation_settings')) {
      const b = row.business_id;
      const s = autoSettings(b);
      if (!s._saved) continue;
      const polite = !s.politeHours || (hour >= 8 && hour < 20); // no customer is contacted at night
      const logged = (kind, ref) => !!db.get('SELECT 1 x FROM automation_log WHERE business_id = ? AND kind = ? AND ref = ?', [b, kind, ref]);

      // 1. Invite approved customers once the wait after the job is over.
      if (polite && s.requestAfterJob && s.autoInvite) {
        for (const c of db.all("SELECT * FROM customers WHERE business_id = ? AND status = 'approved' AND created_at >= ?", [b, s._since])) {
          if (now - c.created_at < s.sendAfterHours * HOUR) continue;
          db.run("UPDATE customers SET status = 'invited', sent_at = ? WHERE id = ?", [now, c.id]);
          logAuto(b, 'invite', `Invitation sent to ${c.name}${s.sendAfterHours ? ` after waiting ${s.sendAfterHours} ${s.sendAfterHours === 1 ? 'hour' : 'hours'}` : ''}.`, c.id);
        }
      }
      // 2. Follow up when someone was invited but has not recorded.
      if (polite && s.followUpUnrecorded && s.reminders) {
        for (const c of db.all("SELECT * FROM customers WHERE business_id = ? AND status = 'invited' AND sent_at IS NOT NULL AND sent_at >= ?", [b, s._since])) {
          if (now - c.sent_at < s.followUpHours * HOUR || c.nudges >= s.reminderCount || logged('follow_up', c.id)) continue;
          db.run('UPDATE customers SET nudges = nudges + 1 WHERE id = ?', [c.id]);
          logAuto(b, 'follow_up', `Follow-up sent to ${c.name}: "Need a hand? It takes two minutes."`, c.id);
        }
      }
      // 3. Answer a new request straight away.
      if (s.leadAutoReply) {
        for (const l of db.all("SELECT * FROM leads WHERE business_id = ? AND status = 'new' AND created_at >= ?", [b, s._since])) {
          if (logged('lead_reply', l.id)) continue;
          addMsg(l, { text: s.leadReplyText });
          logAuto(b, 'lead_reply', `Replied to ${l.name}'s request straight away.`, l.id);
        }
      }
      // 4. One short summary a week.
      if (s.weeklySummary && now - s._since >= 7 * 24 * HOUR) {
        const last = db.get("SELECT created_at FROM automation_log WHERE business_id = ? AND kind = 'weekly_summary' ORDER BY created_at DESC LIMIT 1", [b]);
        if (!last || now - last.created_at >= 7 * 24 * HOUR) {
          const since = now - 7 * 24 * HOUR;
          const count = (kind) => db.get('SELECT COUNT(*) c FROM automation_log WHERE business_id = ? AND kind = ? AND created_at >= ?', [b, kind, since]).c;
          const got = db.get('SELECT COUNT(*) c FROM videos WHERE business_id = ? AND created_at >= ?', [b, since]).c;
          const text = `This week: ${count('invite')} invited, ${count('follow_up')} followed up, ${got} testimonials received.`;
          db.run('INSERT INTO notifications (id, business_id, kind, title, subtitle, ref_id, created_at) VALUES (?,?,?,?,?,?,?)', [uid('n'), b, 'video', 'Your weekly summary', text, null, now]);
          logAuto(b, 'weekly_summary', text, null);
        }
      }
    }
  }
  app.runAutomations = runAutomations;

  const profileJson = (b, req) => ({ owner: b.owner, name: b.name, category: b.category, phone: b.phone, email: b.email, website: b.website, area: b.area, about: b.about, hasLogo: !!b.has_logo, logoUrl: req && b.has_logo ? mediaUrl(req, b.avatar_url) : null });
  app.get('/api/v1/profile', auth, (req, res) => res.json(profileJson(db.get('SELECT * FROM businesses WHERE id = ?', [me(req)]), req)));
  // The logo: a photo, up to 5 MB. Saving it ticks "Add your logo" on the Get started checklist.
  app.post('/api/v1/profile/logo', auth, uploadOne('file'), (req, res) => {
    const f = req.file;
    if (!f) return bad(res, 'Choose a picture for your logo');
    if (sniff(f.path) !== 'image') { dropFile(f); return bad(res, 'That is not a picture'); }
    if (f.size > 5 * 1024 * 1024) { dropFile(f); return fail(res, 413, 'Logos can be up to 5 MB', 'too_large'); }
    db.run('UPDATE businesses SET has_logo = 1, avatar_url = ? WHERE id = ?', [`/uploads/${f.filename}`, me(req)]);
    res.status(201).json(profileJson(db.get('SELECT * FROM businesses WHERE id = ?', [me(req)]), req));
  });
  app.put('/api/v1/profile', auth, (req, res) => {
    const p = req.body || {};
    const name = String(p.name || '').trim();
    if (name.length < 2 || name.length > 120) return bad(res, 'Enter your business name');
    if (p.email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(String(p.email))) return bad(res, 'That email address does not look right');
    if (p.website && !/^https?:\/\/\S+\.\S+/.test(String(p.website))) return bad(res, 'Enter the full web address, starting with https://');
    const s = (v, n) => String(v || '').slice(0, n);
    db.run('UPDATE businesses SET name = ?, category = ?, phone = ?, email = ?, website = ?, area = ?, about = ? WHERE id = ?',
      [name, s(p.category, 60), s(p.phone, 40), s(p.email, 190), s(p.website, 300), s(p.area, 160), s(p.about, 1200), me(req)]);
    res.json(profileJson(db.get('SELECT * FROM businesses WHERE id = ?', [me(req)]), req));
  });

  // ---------------------------------------------------------------- billing (nothing is charged here: it records the choices)
  const billingJson = (b) => {
    const bl = db.get('SELECT * FROM billing WHERE business_id = ?', [b]);
    if (!bl) return { plan: '', status: 'trial', trialDay: 0, trialLength: 15, afterTrialNote: '', billingEmail: '', hasCard: false, cardLabel: '', stopped: false, endsOn: '', usage: [], invoices: [] };
    const [name, price] = PLANS[bl.plan_id];
    const day = Math.min(bl.trial_length, Math.floor((Date.now() - bl.trial_start) / DAY) + 1);
    const used = (sql) => db.get(sql, [b]).c;
    return {
      plan: name, status: bl.status, trialDay: day, trialLength: bl.trial_length, trialEndsAt: new Date(bl.trial_start + bl.trial_length * DAY).toISOString(),
      afterTrialNote: bl.stopped ? 'Your subscription is stopped. Nothing more will be charged.' : `then $${price} a month on ${name}, on the same card.`,
      billingEmail: bl.billing_email, hasCard: !!bl.card_label, cardLabel: bl.card_label, stopped: !!bl.stopped, endsOn: bl.ends_on,
      usage: [
        { label: 'Invitations sent', used: used("SELECT COUNT(*) c FROM customers WHERE business_id = ? AND status IN ('invited','recorded')"), limit: 'unlimited' },
        { label: 'Reminders', used: used('SELECT COALESCE(SUM(nudges),0) c FROM customers WHERE business_id = ?'), limit: '5 per invitation' },
        { label: 'Social posts', used: bl.posts_used, limit: 22 },
        { label: 'Loyalty rewards', used: bl.rewards_used, limit: 15 },
      ],
      invoices: db.all('SELECT * FROM payments WHERE business_id = ? ORDER BY created_at DESC', [b]).map((p) => ({ title: p.title, amount: p.amount, date: p.date_text, status: p.status })),
    };
  };
  app.get('/api/v1/billing', auth, (req, res) => res.json(billingJson(me(req))));
  app.put('/api/v1/billing/plan', auth, (req, res) => {
    const id = req.body && req.body.planId;
    if (id === 'managed') return fail(res, 422, 'Managed Services is arranged with our team', 'invalid');
    if (!PLANS[id]) return bad(res, 'Choose Standard, Pro or Pro Plus');
    db.run('UPDATE billing SET plan_id = ? WHERE business_id = ?', [id, me(req)]);
    res.json(billingJson(me(req)));
  });
  app.post('/api/v1/billing/stop', auth, (req, res) => {
    const bl = db.get('SELECT * FROM billing WHERE business_id = ?', [me(req)]);
    const end = bl ? bl.trial_start + bl.trial_length * DAY : Date.now() + 30 * DAY;
    db.run('UPDATE billing SET stopped = 1, ends_on = ? WHERE business_id = ?', [`${dayText(end)} ${new Date(end).getFullYear()}`, me(req)]);
    res.json(billingJson(me(req)));
  });
  app.post('/api/v1/billing/resume', auth, (req, res) => {
    db.run("UPDATE billing SET stopped = 0, ends_on = '' WHERE business_id = ?", [me(req)]);
    res.json(billingJson(me(req)));
  });
  // A card is checked and then only its brand and last four digits are kept. The number and the code are never stored or logged.
  app.post('/api/v1/billing/card', auth, (req, res) => {
    const { number = '', name = '', expiry = '', cvc = '' } = req.body || {};
    const digits = String(number).replace(/\D/g, '');
    if (String(name).trim().length < 2) return bad(res, 'Enter the name on the card');
    if (digits.length < 13 || digits.length > 19 || !luhn(digits)) return bad(res, 'That card number does not look right');
    const m = /^(\d{2})\s*\/\s*(\d{2})$/.exec(String(expiry).trim());
    if (!m || +m[1] < 1 || +m[1] > 12) return bad(res, 'Enter the expiry as MM/YY');
    const now = new Date();
    if (2000 + +m[2] < now.getFullYear() || (2000 + +m[2] === now.getFullYear() && +m[1] < now.getMonth() + 1)) return bad(res, 'This card has expired');
    if (!/^\d{3,4}$/.test(String(cvc).trim())) return bad(res, 'The security code is 3 or 4 digits');
    const brand = digits.startsWith('4') ? 'Visa' : digits.startsWith('5') ? 'Mastercard' : digits.startsWith('3') ? 'Amex' : 'Card';
    db.run('UPDATE billing SET card_label = ? WHERE business_id = ?', [`${brand} ending ${digits.slice(-4)}`, me(req)]);
    res.json(billingJson(me(req)));
  });
  app.get('/api/v1/billing/checkout-link', auth, (req, res) => res.json({ url: `${baseUrl(req)}/api/v1/checkout/stand-in` }));
  app.get('/api/v1/checkout/:ticket', (_req, res) => res.type('html').send('<!doctype html><meta name=viewport content="width=device-width,initial-scale=1"><title>Payment page</title><body style="font-family:sans-serif;padding:24px"><h1>Payment page</h1><p>This is the stand-in server. The real payment page comes from the payment provider. Nothing was charged.</p></body>'));
  app.post('/api/v1/billing/card-setup', auth, (_req, res) => res.json({ url: null })); // a hosted payment page will come from the payment provider
  app.delete('/api/v1/billing/card', auth, (req, res) => {
    db.run("UPDATE billing SET card_label = '' WHERE business_id = ?", [me(req)]);
    res.status(204).end();
  });

````


## Appendix D. `src/app.js` excerpts (Media tab and device tokens)

### D1. Device tokens for push

````js
  app.post('/api/v1/devices', auth, (req, res) => {
    const { platform, token, appVersion } = req.body || {};
    if (typeof token !== 'string' || token.length < 8 || token.length > 4096) return fail(res, 422, 'A device token is needed', 'invalid');
    db.run('INSERT OR REPLACE INTO devices (token, user_id, platform, app_version, created_at) VALUES (?,?,?,?,?)', [token, req.me.userId, String(platform || ''), String(appVersion || ''), Date.now()]);
    res.status(204).end();
  });
  app.delete('/api/v1/devices/:token', auth, (req, res) => {
    db.run('DELETE FROM devices WHERE token = ? AND user_id = ?', [req.params.token, req.me.userId]);
    res.status(204).end();
  });

````

### D2. Feed, stories, posts, likes, saves, comments, follows, profiles, reports, blocks, Media insights (lines 159 to 424)

````js
  // ---------------------------------------------------------------- feed and stories
  app.get('/api/v1/feed', auth, (req, res) => {
    const limit = intParam(req.query.limit, 30, 1, 100);
    const offset = intParam(req.query.cursor, 0, 0, 1e6);
    const rows = db.all(`${POST_SELECT} WHERE p.hidden = 0 AND ${NOT_BLOCKED('p.business_id')} ORDER BY following DESC, p.created_at DESC LIMIT @limit OFFSET @offset`,
      { '@me': req.me.businessId, '@limit': limit + 1, '@offset': offset });
    if (rows.length > limit) res.set('X-Next-Cursor', String(offset + limit));
    res.json(rows.slice(0, limit).map((r) => postItem(req, r)));
  });

  const storyItem = (req, s) => ({ hue: s.hue, text: s.text, when: whenText(s.created_at), at: iso(s.created_at), mediaUrl: mediaUrl(req, s.media_url), isVideo: !!s.is_video, edits: parseJson(s.edits) });
  app.get('/api/v1/stories', auth, (req, res) => {
    const me = req.me.businessId;
    const since = Date.now() - DAY; // stories last 24 hours
    const rows = db.all(`SELECT s.*, b.name, b.category FROM stories s JOIN businesses b ON b.id = s.business_id
      WHERE s.created_at > @since AND ${NOT_BLOCKED('s.business_id')} ORDER BY s.created_at ASC`, { '@since': since, '@me': me });
    const groups = new Map();
    for (const r of rows) {
      if (!groups.has(r.business_id)) groups.set(r.business_id, { id: r.business_id, business: r.name, category: r.category, mine: r.business_id === me, items: [], newest: 0 });
      const g = groups.get(r.business_id);
      g.items.push(storyItem(req, r));
      g.newest = Math.max(g.newest, r.created_at);
    }
    const mine = groups.get(me) || (() => {
      const b = db.get('SELECT name, category FROM businesses WHERE id = ?', [me]);
      return { id: me, business: 'Your story', category: b ? b.category : '', mine: true, items: [], newest: 0 };
    })();
    mine.business = 'Your story';
    const seen = new Set(db.all('SELECT business_id FROM story_seen WHERE viewer_id = ?', [me]).map((r) => r.business_id));
    const others = [...groups.values()].filter((g) => g.id !== me).sort((a, b) => (seen.has(a.id) - seen.has(b.id)) || (b.newest - a.newest));
    res.json([mine, ...others].map((g) => ({ id: g.id, business: g.business, category: g.category, seen: g.mine ? false : seen.has(g.id), mine: g.mine, items: g.items })));
  });
  app.post('/api/v1/stories/:groupId/seen', auth, (req, res) => {
    db.run('INSERT OR REPLACE INTO story_seen (business_id, viewer_id, seen_at) VALUES (?,?,?)', [req.params.groupId, req.me.businessId, Date.now()]);
    if (req.params.groupId !== req.me.businessId) db.run('INSERT INTO events (business_id, kind, viewer_id, at) VALUES (?,?,?,?)', [req.params.groupId, 'story_view', req.me.businessId, Date.now()]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- creating and deleting posts
  /** Checks what the file really is, not what its name says. */
  const sniff = (file) => {
    const fd = fs.openSync(file, 'r');
    const b = Buffer.alloc(16);
    fs.readSync(fd, b, 0, 16, 0);
    fs.closeSync(fd);
    if (b[0] === 0xff && b[1] === 0xd8) return 'image';
    if (b.slice(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'image';
    if (b.slice(0, 3).toString() === 'GIF') return 'image';
    if (b.slice(0, 4).toString() === 'RIFF' && b.slice(8, 12).toString() === 'WEBP') return 'image';
    if (b.slice(4, 8).toString() === 'ftyp') return 'video'; // mp4, mov
    if (b.slice(0, 4).equals(Buffer.from([0x1a, 0x45, 0xdf, 0xa3]))) return 'video'; // webm
    return null;
  };
  const storage = multer.diskStorage({ destination: uploads, filename: (_r, f, cb) => cb(null, crypto.randomUUID() + (path.extname(f.originalname).toLowerCase().slice(0, 6) || '.bin')) });
  const upload = multer({ storage, limits: { fileSize: 100 * 1024 * 1024 } });
  const dropFile = (f) => f && fs.unlink(f.path, () => {});
  const uploadOne = (field) => (req, res, next) => upload.single(field)(req, res, (err) => {
    if (!err) return next();
    return err.code === 'LIMIT_FILE_SIZE' ? fail(res, 413, 'That file is too big', 'too_large') : fail(res, 400, 'The upload failed', 'bad_request');
  });

  app.post('/api/v1/posts', auth, uploadOne('file'), (req, res) => {
    const { kind, caption = '', duration = '', isVideo, edits } = req.body || {};
    const f = req.file;
    if (!['post', 'reel', 'story'].includes(kind)) { dropFile(f); return fail(res, 422, 'Choose post, reel or story', 'invalid'); }
    if (String(caption).length > 2200) { dropFile(f); return fail(res, 422, 'The caption is too long (up to 2200 characters)', 'invalid'); }
    const biz = db.get('SELECT * FROM businesses WHERE id = ?', [req.me.businessId]);
    if (!biz.verified) { dropFile(f); return fail(res, 403, 'Verify your business to post', 'verification_required'); }
    let type = null;
    if (f) {
      type = sniff(f.path);
      if (!type) { dropFile(f); return fail(res, 422, 'Only photos and videos can be posted', 'invalid'); }
      if (type === 'image' && f.size > 15 * 1024 * 1024) { dropFile(f); return fail(res, 413, 'Photos can be up to 15 MB', 'too_large'); }
    } else if (kind !== 'story') {
      return fail(res, 422, 'Choose a photo or a video', 'invalid');
    }
    const url = f ? `/uploads/${f.filename}` : null;
    const video = type === 'video' || (!f && isVideo === 'true');
    let editsJson = null;
    if (edits) {
      editsJson = parseJson(edits) && typeof parseJson(edits) === 'object' ? String(edits).slice(0, 20000) : null;
    }
    const now = Date.now();
    if (kind === 'story') {
      const id = uid('s');
      db.run('INSERT INTO stories (id, business_id, text, hue, media_url, is_video, edits, created_at) VALUES (?,?,?,?,?,?,?,?)', [id, biz.id, String(caption), '#5B3FE0', url, video ? 1 : 0, editsJson, now]);
      return res.status(201).json(storyItem(req, db.get('SELECT * FROM stories WHERE id = ?', [id])));
    }
    const id = uid('p');
    db.run('INSERT INTO posts (id, business_id, kind, caption, duration, hue, media_url, is_video, edits, status, created_at) VALUES (?,?,?,?,?,?,?,?,?,?,?)',
      [id, biz.id, kind, String(caption), String(duration), '#3E94F5', url, video ? 1 : 0, editsJson, 'ready', now]);
    res.status(201).json(postItem(req, getPost(req, id)));
  });

  app.delete('/api/v1/posts/:id', auth, (req, res) => {
    const p = db.get('SELECT business_id FROM posts WHERE id = ? AND hidden = 0', [req.params.id]);
    if (!p) return fail(res, 404, 'That post is not there any more', 'not_found');
    if (p.business_id !== req.me.businessId) return fail(res, 403, 'You can only delete your own posts', 'forbidden');
    db.run('UPDATE posts SET hidden = 1 WHERE id = ?', [req.params.id]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- like, save, comments
  const toggle = (table, noun) => ({
    put: (req, res) => {
      const p = getPost(req, req.params.id);
      if (!p) return fail(res, 404, 'That post is not there any more', 'not_found');
      db.run(`INSERT OR IGNORE INTO ${table} (post_id, business_id, created_at) VALUES (?,?,?)`, [p.id, req.me.businessId, Date.now()]);
      res.json(noun === 'liked' ? { liked: true, likes: db.get('SELECT COUNT(*) c FROM likes WHERE post_id = ?', [p.id]).c } : { saved: true });
    },
    del: (req, res) => {
      const p = getPost(req, req.params.id);
      if (!p) return fail(res, 404, 'That post is not there any more', 'not_found');
      db.run(`DELETE FROM ${table} WHERE post_id = ? AND business_id = ?`, [p.id, req.me.businessId]);
      res.json(noun === 'liked' ? { liked: false, likes: db.get('SELECT COUNT(*) c FROM likes WHERE post_id = ?', [p.id]).c } : { saved: false });
    },
  });
  const like = toggle('likes', 'liked'), save = toggle('saves', 'saved');
  app.put('/api/v1/posts/:id/like', auth, like.put);
  app.delete('/api/v1/posts/:id/like', auth, like.del);
  app.put('/api/v1/posts/:id/save', auth, save.put);
  app.delete('/api/v1/posts/:id/save', auth, save.del);

  const commentItem = (me, c) => ({ id: c.id, author: c.author, text: c.text, when: whenText(c.created_at), at: iso(c.created_at), mine: c.business_id === me });
  app.get('/api/v1/posts/:id/comments', auth, (req, res) => {
    if (!getPost(req, req.params.id)) return fail(res, 404, 'That post is not there any more', 'not_found');
    const rows = db.all(`SELECT c.* FROM comments c WHERE c.post_id = @id AND c.hidden = 0 AND ${NOT_BLOCKED('c.business_id')} ORDER BY c.created_at ASC`, { '@id': req.params.id, '@me': req.me.businessId });
    res.json(rows.map((c) => commentItem(req.me.businessId, c)));
  });
  app.post('/api/v1/posts/:id/comments', auth, (req, res) => {
    if (!getPost(req, req.params.id)) return fail(res, 404, 'That post is not there any more', 'not_found');
    const text = String((req.body && req.body.text) || '').trim();
    if (!text) return fail(res, 422, 'Write a comment first', 'invalid');
    if (text.length > 1000) return fail(res, 422, 'Comments can be up to 1000 characters', 'invalid');
    const biz = db.get('SELECT name FROM businesses WHERE id = ?', [req.me.businessId]);
    const id = uid('c');
    db.run('INSERT INTO comments (id, post_id, business_id, author, text, created_at) VALUES (?,?,?,?,?,?)', [id, req.params.id, req.me.businessId, biz.name, text, Date.now()]);
    res.status(201).json(commentItem(req.me.businessId, db.get('SELECT * FROM comments WHERE id = ?', [id])));
  });
  app.delete('/api/v1/comments/:id', auth, (req, res) => {
    const c = db.get('SELECT c.*, p.business_id AS owner FROM comments c JOIN posts p ON p.id = c.post_id WHERE c.id = ? AND c.hidden = 0', [req.params.id]);
    if (!c) return fail(res, 404, 'That comment is not there any more', 'not_found');
    if (c.business_id !== req.me.businessId && c.owner !== req.me.businessId) return fail(res, 403, 'You can only delete your own comments', 'forbidden');
    db.run('UPDATE comments SET hidden = 1 WHERE id = ?', [req.params.id]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- follow, profiles, lists
  app.put('/api/v1/accounts/:businessId/follow', auth, (req, res) => {
    const id = req.params.businessId, me = req.me.businessId;
    if (id === me) return fail(res, 422, 'You cannot follow yourself', 'invalid');
    if (!db.get('SELECT 1 x FROM businesses WHERE id = ?', [id]) || blockedBetween(me, id)) return fail(res, 404, 'That business is not there', 'not_found');
    db.run('INSERT OR IGNORE INTO follows (follower_id, followee_id, created_at) VALUES (?,?,?)', [me, id, Date.now()]);
    res.json({ following: true, followers: followers(id) });
  });
  app.delete('/api/v1/accounts/:businessId/follow', auth, (req, res) => {
    const id = req.params.businessId, me = req.me.businessId;
    const had = db.run('DELETE FROM follows WHERE follower_id = ? AND followee_id = ?', [me, id]).changes;
    if (had) db.run('INSERT INTO events (business_id, kind, viewer_id, at) VALUES (?,?,?,?)', [id, 'unfollow', me, Date.now()]);
    res.json({ following: false, followers: followers(id) });
  });

  const findBusiness = (key) => {
    const k = decodeURIComponent(key);
    return db.get('SELECT * FROM businesses WHERE id = ? OR handle = ? OR handle = ?', [k, k, `@${k.replace(/^@/, '')}`]);
  };
  app.get('/api/v1/profiles/:handle', auth, (req, res) => {
    const me = req.me.businessId;
    const b = findBusiness(req.params.handle);
    if (!b) return fail(res, 404, 'That profile is not there', 'not_found');
    const iBlocked = !!db.get('SELECT 1 x FROM blocks WHERE blocker_id = ? AND blocked_id = ?', [me, b.id]);
    const blockedMe = !!db.get('SELECT 1 x FROM blocks WHERE blocker_id = ? AND blocked_id = ?', [b.id, me]);
    if (blockedMe) return fail(res, 404, 'That profile is not there', 'not_found');
    if (b.id !== me) db.run('INSERT INTO events (business_id, kind, viewer_id, follower, at) VALUES (?,?,?,?,?)', [b.id, 'profile_visit', me, db.get('SELECT 1 x FROM follows WHERE follower_id = ? AND followee_id = ?', [me, b.id]) ? 1 : 0, Date.now()]);
    // A business you blocked still opens (so you can unblock it), but shows none of its content.
    const posts = iBlocked ? [] : db.all(`${POST_SELECT} WHERE p.business_id = @b AND p.hidden = 0 ORDER BY p.created_at DESC`, { '@me': me, '@b': b.id }).map((r) => postItem(req, r));
    const highlights = iBlocked ? [] : db.all('SELECT * FROM highlights WHERE business_id = ? ORDER BY pos', [b.id]).map((h) => ({
      id: h.id, title: h.title, hue: h.hue,
      items: db.all('SELECT * FROM highlight_items WHERE highlight_id = ? ORDER BY pos', [h.id]).map((i) => ({ text: i.text, hue: i.hue, mediaUrl: mediaUrl(req, i.media_url), isVideo: !!i.is_video })),
    }));
    res.json({
      businessId: b.id, handle: b.handle, name: b.name, category: b.category, about: b.about, verified: !!b.verified, mine: b.id === me,
      followers: followers(b.id), followingCount: db.get('SELECT COUNT(*) c FROM follows WHERE follower_id = ?', [b.id]).c,
      following: !!db.get('SELECT 1 x FROM follows WHERE follower_id = ? AND followee_id = ?', [me, b.id]),
      blocked: iBlocked, avatarUrl: mediaUrl(req, b.avatar_url), testimonials: b.testimonials, rating: b.rating, posts, highlights,
    });
  });

  const refs = (req, rows) => rows.map((r) => ({
    businessId: r.id, name: r.name, handle: r.handle, category: r.category, verified: !!r.verified,
    following: !!db.get('SELECT 1 x FROM follows WHERE follower_id = ? AND followee_id = ?', [req.me.businessId, r.id]),
  }));
  const listOf = (col, other) => (req, res) => {
    const b = findBusiness(req.params.handle);
    if (!b || blockedBetween(req.me.businessId, b.id)) return fail(res, 404, 'That profile is not there', 'not_found');
    const rows = db.all(`SELECT bz.* FROM follows f JOIN businesses bz ON bz.id = f.${other} WHERE f.${col} = @b AND ${NOT_BLOCKED('bz.id')} ORDER BY f.created_at DESC`, { '@b': b.id, '@me': req.me.businessId });
    res.json(refs(req, rows));
  };
  app.get('/api/v1/profiles/:handle/followers', auth, listOf('followee_id', 'follower_id'));
  app.get('/api/v1/profiles/:handle/following', auth, listOf('follower_id', 'followee_id'));

  // ---------------------------------------------------------------- reports and blocks
  app.post('/api/v1/reports', auth, (req, res) => {
    const { targetType, targetId, reason, note = '' } = req.body || {};
    if (!REPORT_TARGETS.includes(targetType) || !REPORT_REASONS.includes(reason) || typeof targetId !== 'string' || !targetId) return fail(res, 422, 'Choose what you are reporting and why', 'invalid');
    const id = uid('rep');
    db.run('INSERT INTO reports (id, reporter_id, target_type, target_id, reason, note, created_at) VALUES (?,?,?,?,?,?,?)', [id, req.me.businessId, targetType, targetId, reason, String(note).slice(0, 1000), Date.now()]);
    res.status(201).json({ id });
  });
  app.get('/api/v1/blocks', auth, (req, res) => {
    const rows = db.all('SELECT bz.* FROM blocks k JOIN businesses bz ON bz.id = k.blocked_id WHERE k.blocker_id = ? ORDER BY k.created_at DESC', [req.me.businessId]);
    res.json(rows.map((r) => ({ businessId: r.id, name: r.name, handle: r.handle, category: r.category })));
  });
  app.put('/api/v1/blocks/:businessId', auth, (req, res) => {
    const id = req.params.businessId, me = req.me.businessId;
    if (id === me) return fail(res, 422, 'You cannot block yourself', 'invalid');
    if (!db.get('SELECT 1 x FROM businesses WHERE id = ?', [id])) return fail(res, 404, 'That business is not there', 'not_found');
    db.run('INSERT OR IGNORE INTO blocks (blocker_id, blocked_id, created_at) VALUES (?,?,?)', [me, id, Date.now()]);
    db.run('DELETE FROM follows WHERE (follower_id = ? AND followee_id = ?) OR (follower_id = ? AND followee_id = ?)', [me, id, id, me]);
    res.status(204).end();
  });
  app.delete('/api/v1/blocks/:businessId', auth, (req, res) => {
    db.run('DELETE FROM blocks WHERE blocker_id = ? AND blocked_id = ?', [req.me.businessId, req.params.businessId]);
    res.status(204).end();
  });

  // ---------------------------------------------------------------- Media insights
  const hueOf = (hex) => {
    const m = /^#?([0-9a-f]{6})$/i.exec(hex || '');
    if (!m) return 210;
    const n = parseInt(m[1], 16), r = (n >> 16) / 255, g = ((n >> 8) & 255) / 255, b = (n & 255) / 255;
    const max = Math.max(r, g, b), d = max - Math.min(r, g, b);
    if (d === 0) return 0;
    const h = max === r ? ((g - b) / d) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return Math.round((h * 60 + 360) % 360);
  };
  app.get('/api/v1/insights/media', auth, (req, res) => {
    const days = [7, 30, 90].includes(parseInt(req.query.days, 10)) ? parseInt(req.query.days, 10) : 7;
    const me = req.me.businessId, now = Date.now();
    const from = now - days * DAY, prevFrom = from - days * DAY;
    const count = (kind, a, b) => db.get('SELECT COUNT(*) c FROM events WHERE business_id = ? AND kind = ? AND at > ? AND at <= ?', [me, kind, a, b]).c;
    const reachOf = (a, b) => db.get("SELECT COUNT(DISTINCT viewer_id) c FROM events WHERE business_id = ? AND kind = 'view' AND at > ? AND at <= ?", [me, a, b]).c;
    const reach = reachOf(from, now), prev = reachOf(prevFrom, from);
    const views = count('view', from, now);
    const fv = db.get("SELECT COUNT(*) c FROM events WHERE business_id = ? AND kind = 'view' AND follower = 1 AND at > ? AND at <= ?", [me, from, now]).c;
    const inPeriod = (table, col = 'created_at') => db.get(`SELECT COUNT(*) c FROM ${table} t JOIN posts p ON p.id = t.post_id WHERE p.business_id = ? AND t.${col} > ?`, [me, from]).c;
    const dayCount = Math.min(days, 30);
    const daily = [];
    for (let i = dayCount - 1; i >= 0; i--) daily.push(db.get("SELECT COUNT(DISTINCT viewer_id) c FROM events WHERE business_id = ? AND kind = 'view' AND at > ? AND at <= ?", [me, now - (i + 1) * DAY, now - i * DAY]).c);
    const top = db.all("SELECT p.*, COUNT(DISTINCT e.viewer_id) AS reach FROM posts p JOIN events e ON e.post_id = p.id AND e.kind = 'view' AND e.at > ? WHERE p.business_id = ? AND p.hidden = 0 GROUP BY p.id ORDER BY reach DESC LIMIT 3", [from, me]);
    const places = db.all("SELECT source AS platform, COUNT(*) AS views FROM events WHERE business_id = ? AND kind = 'view' AND at > ? AND source != '' GROUP BY source ORDER BY views DESC", [me, from]);
    res.json({
      days, reach, reachDelta: prev === 0 ? 0 : Math.round(((reach - prev) * 100) / prev), impressions: views,
      profileVisits: count('profile_visit', from, now), linkTaps: count('link_tap', from, now),
      likes: inPeriod('likes'), comments: inPeriod('comments'), saves: inPeriod('saves'), shares: count('share', from, now),
      followers: followers(me), followersGained: db.get('SELECT COUNT(*) c FROM follows WHERE followee_id = ? AND created_at > ?', [me, from]).c, followersLost: count('unfollow', from, now),
      daily, pctFollowers: views === 0 ? 0 : Math.round((fv * 100) / views),
      topPosts: top.map((p) => ({
        title: (p.caption.split('#')[0].trim() || 'Post').slice(0, 60), kind: p.is_video ? 'reel' : 'post', reach: p.reach,
        likes: db.get('SELECT COUNT(*) c FROM likes WHERE post_id = ?', [p.id]).c,
        comments: db.get('SELECT COUNT(*) c FROM comments WHERE post_id = ? AND hidden = 0', [p.id]).c, hue: hueOf(p.hue),
      })),
      topPlaces: places,
    });
  });

````


## Appendix E. Tests (acceptance tests; adapt the data setup to the website's test database)

### E1. `test/reviewlinks.test.js`

````js
'use strict';
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('../src/app');

let server, base;
const ready = (async () => {
  const app = createApp({ secret: 'test-secret' });
  await new Promise((ok) => { server = app.listen(0, ok); });
  base = `http://127.0.0.1:${server.address().port}`;
})();
after(() => server.close());

async function call(method, url, token, json) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (json) headers['Content-Type'] = 'application/json';
  const r = await fetch(base + url, { method, headers, body: json ? JSON.stringify(json) : undefined });
  const text = await r.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  return { status: r.status, data };
}
const login = async (email) => (await call('POST', '/api/v1/auth/login', null, { email, password: 'password' })).data.accessToken;
const api = (p) => `/api/v1${p}`;

test('a business sends a review link: validated, listed, and one at a time per person', async () => {
  await ready;
  const t = await login('test01@viewrec.com');
  assert.deepEqual((await call('GET', api('/review-links'), t)).data, []);
  const bad = await call('POST', api('/review-links'), t, { name: 'A', contact: 'nope' });
  assert.equal(bad.status, 422);
  assert.ok(bad.data.fields.name && bad.data.fields.contact);
  const ok = await call('POST', api('/review-links'), t, { name: 'Maya Brooks', contact: 'maya@example.com' });
  assert.equal(ok.status, 201);
  assert.match(ok.data.link, /^https:\/\/viewrec\.com\/review\/[\w-]{10,}$/);
  assert.equal(ok.data.status, 'sent');
  assert.equal((await call('POST', api('/review-links'), t, { name: 'Maya Brooks', contact: 'maya@example.com' })).status, 409, 'not twice while one is waiting');
  assert.equal((await call('GET', api('/review-links'), t)).data.length, 1);
  assert.equal((await call('GET', api('/review-links'))).status, 401);
  // another business never sees it
  const other = await login('test02@viewrec.com');
  assert.deepEqual((await call('GET', api('/review-links'), other)).data, []);
});

test('the customer opens the link and leaves a review; the status follows, and it works once', async () => {
  await ready;
  const t = await login('test03@viewrec.com');
  const made = (await call('POST', api('/review-links'), t, { name: 'Ollie Park', contact: '+44 7700 900555' })).data;
  const token = made.link.split('/').pop();
  assert.equal((await call('GET', api('/public/review-links/nope'))).status, 404);
  const opened = await call('GET', api(`/public/review-links/${token}`));
  assert.equal(opened.status, 200);
  assert.equal(opened.data.business, 'Redwood Roofing Co');
  assert.equal((await call('GET', api('/review-links'), t)).data[0].status, 'opened');
  assert.equal((await call('POST', api(`/public/review-links/${token}/written`), null, { rating: 5, text: 'short', consent: { agreed: true } })).status, 422);
  assert.equal((await call('POST', api(`/public/review-links/${token}/written`), null, { rating: 5, text: 'Great crew, tidy work and a fair price.', consent: { agreed: false } })).status, 422);
  const done = await call('POST', api(`/public/review-links/${token}/written`), null, { rating: 4, text: 'Great crew, tidy work and a fair price.', consent: { agreed: true } });
  assert.equal(done.status, 201);
  assert.equal((await call('GET', api('/review-links'), t)).data[0].status, 'reviewed');
  assert.equal((await call('POST', api(`/public/review-links/${token}/written`), null, { rating: 4, text: 'Great crew, tidy work and a fair price.', consent: { agreed: true } })).status, 409);
  const videos = (await call('GET', api('/videos'), t)).data;
  assert.ok(videos.some((v) => v.id === done.data.id), 'the review is waiting for approval');
  const notes = (await call('GET', api('/notifications'), t)).data;
  assert.ok(notes.some((n) => /Ollie Park wrote a review/.test(n.title)));
});

test('a customer asks a business for a review link, and the business sees it in its Review requests', async () => {
  await ready;
  const t = await login('test04@viewrec.com');
  const before = (await call('GET', api('/review-requests'), t)).data.length;
  assert.equal((await call('POST', api('/public/businesses/nobody/review-link-request'), null, { name: 'Zed', contact: 'zed@example.com' })).status, 404);
  assert.equal((await call('POST', api('/public/businesses/lumenelectricalservices/review-link-request'), null, { name: '', contact: 'x' })).status, 422);
  const ok = await call('POST', api('/public/businesses/@lumenelectricalservices/review-link-request'), null, { name: 'Zed Carter', contact: 'zed@example.com', message: 'Could you send me a link?' });
  assert.equal(ok.status, 201);
  assert.equal((await call('POST', api('/public/businesses/lumenelectricalservices/review-link-request'), null, { name: 'Zed Carter', contact: 'zed@example.com' })).status, 409, 'not twice while waiting');
  const list = (await call('GET', api('/review-requests'), t)).data;
  assert.equal(list.length, before + 1);
  assert.equal(list[0].name, 'Zed Carter');
  const notes = (await call('GET', api('/notifications'), t)).data;
  assert.ok(notes.some((n) => /Zed Carter asked for a review link/.test(n.title)));
});

test('a customer asks for information: it arrives as a hot lead with its message, and the business is told', async () => {
  await ready;
  const t = await login('test05@viewrec.com');
  const before = (await call('GET', api('/leads'), t)).data.length;
  assert.equal((await call('POST', api('/public/businesses/nobody/information-request'), null, { name: 'Zed Carter', contact: 'zed@example.com', topic: 'A quote', message: 'How much for a birthday cake?' })).status, 404);
  const bad = await call('POST', api('/public/businesses/maplelanebakery/information-request'), null, { name: '', contact: 'x', topic: 'Nothing', message: 'hi' });
  assert.equal(bad.status, 422);
  assert.ok(bad.data.fields.name && bad.data.fields.contact && bad.data.fields.topic && bad.data.fields.message);
  const ok = await call('POST', api('/public/businesses/@maplelanebakery/information-request'), null, { name: 'Zed Carter', contact: 'zed@example.com', topic: 'A quote', message: 'How much for a birthday cake for 20?' });
  assert.equal(ok.status, 201);
  assert.deepEqual(ok.data, { received: true, hotLead: true });
  assert.equal((await call('POST', api('/public/businesses/maplelanebakery/information-request'), null, { name: 'Zed Carter', contact: 'zed@example.com', topic: 'A quote', message: 'How much for a birthday cake for 20?' })).status, 409, 'not twice while waiting');
  const leads = (await call('GET', api('/leads'), t)).data;
  assert.equal(leads.length, before + 1);
  const hot = leads.find((l) => l.name === 'Zed Carter');
  assert.equal(hot.source, 'Request information');
  assert.equal(hot.status, 'new');
  const notes = (await call('GET', api('/notifications'), t)).data;
  assert.ok(notes.some((n) => /Zed Carter asked for information/.test(n.title) && /no charge/.test(n.subtitle)));
});

````

### E2. `test/automations.test.js`

````js
'use strict';
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { createApp } = require('../src/app');

let app, server, base, uploads, token, token2;
const PNG = Buffer.from('89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c6360000002000001e221bc330000000049454e44ae426082', 'hex');
const MP4 = Buffer.concat([Buffer.from([0, 0, 0, 24]), Buffer.from('ftypmp42'), Buffer.alloc(40)]);

async function call(method, url, { token: t, json, form } = {}) {
  const headers = {};
  if (t) headers.Authorization = `Bearer ${t}`;
  let body;
  if (json) { headers['Content-Type'] = 'application/json'; body = JSON.stringify(json); }
  if (form) body = form;
  const r = await fetch(base + url, { method, headers, body });
  const text = await r.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  return { status: r.status, data };
}
const login = async (email) => (await call('POST', '/api/v1/auth/login', { json: { email, password: 'password' } })).data.accessToken;
const api = (p) => `/api/v1${p}`;
const HOUR = 3600 * 1000;

// Set up once, and make every test wait for it.
const ready = (async () => {
  uploads = fs.mkdtempSync(path.join(os.tmpdir(), 'viewrec-auto-'));
  app = createApp({ uploadsDir: uploads, secret: 'test-secret' });
  await new Promise((ok) => { server = app.listen(0, ok); });
  base = `http://127.0.0.1:${server.address().port}`;
  token = await login('demo@viewrec.com');
  token2 = await login('dental@viewrec.com');
})();
before(() => ready);
after(() => { server.close(); fs.rmSync(uploads, { recursive: true, force: true }); });

const baseSettings = { requestAfterJob: true, autoInvite: true, thankYou: true, reminders: true, autoPublish: false, politeHours: false, reminderCount: 2, gapDays: 3, channel: 'sms_email' };

test('adding a logo ticks the checklist, and only for that business', async () => {
  await ready;
  assert.equal((await call('GET', api('/overview'), { token })).data.hasLogo, false);
  const none = await call('POST', api('/profile/logo'), { token });
  assert.equal(none.status, 422);
  const notPicture = new FormData();
  notPicture.append('file', new Blob([Buffer.from('just text')]), 'logo.png');
  assert.equal((await call('POST', api('/profile/logo'), { token, form: notPicture })).status, 422, 'a file is checked by what it is, not its name');
  const f = new FormData();
  f.append('file', new Blob([PNG]), 'logo.png');
  const ok = await call('POST', api('/profile/logo'), { token, form: f });
  assert.equal(ok.status, 201);
  assert.equal(ok.data.hasLogo, true);
  assert.match(ok.data.logoUrl, /\/uploads\//);
  assert.equal((await call('GET', api('/overview'), { token })).data.hasLogo, true);
  assert.equal((await call('GET', api('/overview'), { token: token2 })).data.hasLogo, false);
  assert.equal((await call('GET', api('/profile'), { token })).data.hasLogo, true);
});

test('billing tells the app exactly when the trial ends', async () => {
  await ready;
  const b = (await call('GET', api('/billing'), { token })).data;
  assert.ok(!Number.isNaN(Date.parse(b.trialEndsAt)), 'an ISO time');
  assert.ok(Date.parse(b.trialEndsAt) > 0);
});

test('automation settings: new ones have defaults, validate, and an older app still saves', async () => {
  await ready;
  const got = (await call('GET', api('/automations'), { token })).data;
  assert.equal(got.followUpUnrecorded, true);
  assert.equal(got.sendAfterHours, 2);
  assert.equal(got.lowRatingMax, 3);
  assert.equal(got._saved, undefined, 'internal fields are never sent');
  assert.equal((await call('PUT', api('/automations'), { token, json: { ...baseSettings, sendAfterHours: 99 } })).status, 422);
  assert.equal((await call('PUT', api('/automations'), { token, json: { ...baseSettings, followUpHours: 0 } })).status, 422);
  assert.equal((await call('PUT', api('/automations'), { token, json: { ...baseSettings, lowRatingMax: 5 } })).status, 422);
  assert.equal((await call('PUT', api('/automations'), { token, json: { ...baseSettings, leadAutoReply: true, leadReplyText: ' ' } })).status, 422);
  const older = await call('PUT', api('/automations'), { token, json: baseSettings }); // an older app sends none of the new keys
  assert.equal(older.status, 200);
  assert.equal(older.data.followUpUnrecorded, true);
});

test('the automations run: delayed invitation, follow-up, instant lead reply, and an activity log', async () => {
  await ready;
  // Business 2 starts from nothing, so the effects are easy to see.
  const s = await call('PUT', api('/automations'), { token: token2, json: { ...baseSettings, sendAfterHours: 2, followUpUnrecorded: true, followUpHours: 24, reminderCount: 2, leadAutoReply: true, leadReplyText: 'Thanks, we will call you within the hour.' } });
  assert.equal(s.status, 200);
  const c = await call('POST', api('/customers'), { token: token2, json: { name: 'Mia Clarke', job: 'Check-up', contact: '+44 7700 900999' } });
  assert.equal(c.status, 201);
  const id = c.data.id;
  const status = async () => (await call('GET', api('/customers'), { token: token2 })).data.find((x) => x.id === id).status;
  const before = await status();

  app.runAutomations(Date.now() + 1 * HOUR);
  assert.equal(await status(), before, 'still inside the two-hour wait');
  app.runAutomations(Date.now() + 3 * HOUR);
  assert.equal(await status(), 'invited', 'invited once the wait is over');
  app.runAutomations(Date.now() + 3 * HOUR);
  const log1 = (await call('GET', api('/automations/log'), { token: token2 })).data;
  assert.equal(log1.filter((l) => l.kind === 'invite').length, 1, 'only once');

  app.runAutomations(Date.now() + 30 * HOUR);
  const log2 = (await call('GET', api('/automations/log'), { token: token2 })).data;
  assert.equal(log2.filter((l) => l.kind === 'follow_up').length, 1, 'one follow-up a day after the invitation');
  app.runAutomations(Date.now() + 31 * HOUR);
  assert.equal((await call('GET', api('/automations/log'), { token: token2 })).data.filter((l) => l.kind === 'follow_up').length, 1, 'never twice for the same person');

  // The first business has leads, but they are from before its automations were turned on, so they are left alone.
  const lead = (await call('GET', api('/leads'), { token })).data[0];
  const thread = (await call('GET', api(`/leads/${lead.id}/messages`), { token })).data;
  app.runAutomations(Date.now() + 4 * HOUR);
  assert.equal((await call('GET', api(`/leads/${lead.id}/messages`), { token })).data.length, thread.length, 'older requests get no automatic reply');

  // Another business never sees this log.
  assert.equal((await call('GET', api('/automations/log'), { token })).data.filter((l) => /Mia Clarke/.test(l.text)).length, 0);
  assert.equal((await call('GET', api('/automations/log'))).status, 401);
});

test('polite hours: nothing is sent at night', async () => {
  await ready;
  const c = await call('POST', api('/customers'), { token: token2, json: { name: 'Noah Reid', job: 'Filling', contact: '+44 7700 900888' } });
  await call('PUT', api('/automations'), { token: token2, json: { ...baseSettings, politeHours: true, sendAfterHours: 0 } });
  const night = new Date(); night.setHours(23, 30, 0, 0);
  app.runAutomations(night.getTime() + 24 * HOUR);
  const row = (await call('GET', api('/customers'), { token: token2 })).data.find((x) => x.id === c.data.id);
  assert.notEqual(row.status, 'invited', 'a customer is not invited at 11:30 at night');
  const day = new Date(); day.setHours(10, 0, 0, 0);
  app.runAutomations(day.getTime() + 24 * HOUR);
  assert.equal((await call('GET', api('/customers'), { token: token2 })).data.find((x) => x.id === c.data.id).status, 'invited');
});

test('low ratings can be kept private', async () => {
  await ready;
  await call('PUT', api('/automations'), { token, json: { ...baseSettings, lowRatingPrivate: true, lowRatingMax: 3 } });
  const consent = JSON.stringify({ agreed: true, website: true, social: true, marketing: true });
  const f = new FormData();
  f.append('consent', consent); f.append('rating', '2'); f.append('duration', '0:30'); f.append('avatar', ''); f.append('video', new Blob([MP4]), 'v.mp4');
  const rec = await call('POST', api('/public/invites/tok_tom/video'), { form: f });
  assert.equal(rec.status, 201);
  const note = (await call('GET', api('/notifications'), { token })).data.find((n) => /Private feedback/.test(n.title));
  assert.ok(note, 'the owner is told');
  const log = (await call('GET', api('/automations/log'), { token })).data.find((l) => l.kind === 'low_rating');
  assert.match(log.text, /Kept private/);
});
````

### E3. `test/tools.test.js`

````js
'use strict';
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { createApp } = require('../src/app');

let server, base, uploads, token, token2;
const PNG = Buffer.from('89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c6360000002000001e221bc330000000049454e44ae426082', 'hex');
const MP4 = Buffer.concat([Buffer.from([0, 0, 0, 24]), Buffer.from('ftypmp42'), Buffer.alloc(40)]);

async function call(method, url, { token: t, json, form, headers: extra } = {}) {
  const headers = { ...(extra || {}) };
  if (t) headers.Authorization = `Bearer ${t}`;
  let body;
  if (json) { headers['Content-Type'] = 'application/json'; body = JSON.stringify(json); }
  if (form) body = form;
  const r = await fetch(base + url, { method, headers, body });
  const text = await r.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  return { status: r.status, data };
}
const login = async (email) => (await call('POST', '/api/v1/auth/login', { json: { email, password: 'password' } })).data.accessToken;
const form = (parts) => {
  const f = new FormData();
  for (const [k, v] of Object.entries(parts)) { if (Array.isArray(v)) f.append(k, new Blob([v[0]]), v[1]); else f.append(k, v); }
  return f;
};
const api = (p) => `/api/v1${p}`;

before(async () => {
  uploads = fs.mkdtempSync(path.join(os.tmpdir(), 'viewrec-tools-'));
  const app = createApp({ uploadsDir: uploads, secret: 'test-secret' });
  await new Promise((ok) => { server = app.listen(0, ok); });
  base = `http://127.0.0.1:${server.address().port}`;
  token = await login('demo@viewrec.com');
  token2 = await login('dental@viewrec.com');
});
after(() => { server.close(); fs.rmSync(uploads, { recursive: true, force: true }); });

test('every tool route needs a signed-in user', async () => {
  for (const p of ['/gallery/folders', '/gallery/items', '/bundles', '/calendar?month=2026-11', '/templates', '/verification', '/review-requests', '/referrals', '/video-settings', '/embeds', '/support/thread', '/security', '/workspaces']) {
    assert.equal((await call('GET', api(p))).status, 401, p);
  }
});

test('gallery: folders, uploads that are checked by content, moving and deleting', async () => {
  assert.equal((await call('GET', api('/gallery/folders'), { token })).data.length, 2);
  const f = await call('POST', api('/gallery/folders'), { token, json: { name: 'Before and after' } });
  assert.equal(f.status, 201);
  assert.equal((await call('POST', api('/gallery/folders'), { token, json: { name: 'before and AFTER' } })).status, 409);
  assert.equal((await call('POST', api('/gallery/folders'), { token, json: { name: '' } })).status, 422);

  const up = await call('POST', api('/gallery/upload'), { token, form: form({ file: [PNG, 'wall.png'], kind: 'image', folderId: f.data.id }) });
  assert.equal(up.status, 201);
  assert.equal(up.data.kind, 'image');
  assert.equal(up.data.folderId, f.data.id);
  assert.match(up.data.url, /\/uploads\//);
  // a video sent as a photo, and a photo sent as a video, are refused
  assert.equal((await call('POST', api('/gallery/upload'), { token, form: form({ file: [MP4, 'a.png'], kind: 'image' }) })).status, 422);
  assert.equal((await call('POST', api('/gallery/upload'), { token, form: form({ file: [PNG, 'a.mp4'], kind: 'video' }) })).status, 422);
  assert.equal((await call('POST', api('/gallery/upload'), { token, form: form({ file: [PNG, 'a.png'], kind: 'image', folderId: 'nope' }) })).status, 404);

  const moved = await call('PATCH', api(`/gallery/items/${up.data.id}`), { token, json: { folderId: null } });
  assert.equal(moved.data.folderId, null);
  // another business cannot touch it
  assert.equal((await call('PATCH', api(`/gallery/items/${up.data.id}`), { token: token2, json: { folderId: null } })).status, 404);
  assert.equal((await call('GET', api('/gallery/items'), { token: token2 })).data.length, 0);
  assert.equal((await call('DELETE', api(`/gallery/items/${up.data.id}`), { token })).status, 204);
  assert.equal((await call('DELETE', api(`/gallery/items/${up.data.id}`), { token })).status, 404);
});

test('contact bundles need 10 to 20 of your own customers and the Pro plan', async () => {
  const ids = [];
  for (let i = 0; i < 10; i++) {
    const r = await call('POST', api('/customers'), { token, json: { name: `Bundle Person ${i}`, contact: `bundle${i}@example.com` } });
    assert.equal(r.status, 201);
    ids.push(r.data.id);
  }
  assert.equal((await call('POST', api('/bundles'), { token, json: { name: 'Too few', memberIds: ids.slice(0, 9) } })).status, 422);
  assert.equal((await call('POST', api('/bundles'), { token, json: { name: 'Strangers', memberIds: [...ids.slice(0, 9), 'c_not_mine'] } })).status, 422);
  const b = await call('POST', api('/bundles'), { token, json: { name: 'Roof replacements', memberIds: ids } });
  assert.equal(b.status, 201);
  assert.equal(b.data.memberIds.length, 10);
  assert.equal(b.data.lastSent, '');

  const edited = await call('PUT', api(`/bundles/${b.data.id}`), { token, json: { name: 'Roofs 2026', memberIds: ids.slice(0, 10) } });
  assert.equal(edited.data.name, 'Roofs 2026');
  assert.equal((await call('POST', api(`/bundles/${b.data.id}/send`), { token, json: { subject: '', body: 'Hello there' } })).status, 422);
  // one person opts out: they are skipped, never emailed
  await call('PATCH', api(`/customers/${ids[0]}`), { token, json: { status: 'skipped' } });
  const sent = await call('POST', api(`/bundles/${b.data.id}/send`), { token, json: { subject: 'Thank you', body: 'Thanks for choosing us.' } });
  assert.deepEqual(sent.data, { sent: 9, skipped: 1 });
  assert.notEqual((await call('GET', api('/bundles'), { token })).data[0].lastSent, '');

  // the other business is not on Pro (its plan is checked), and cannot see this bundle
  assert.equal((await call('GET', api('/bundles'), { token: token2 })).data.length, 0);
  assert.equal((await call('DELETE', api(`/bundles/${b.data.id}`), { token: token2 })).status, 404);
  assert.equal((await call('DELETE', api(`/bundles/${b.data.id}`), { token })).status, 204);
});

test('plan limits: Standard cannot use Pro tools, and the answer says what is needed', async () => {
  await call('PUT', api('/billing/plan'), { token, json: { planId: 'std' } });
  const e = await call('POST', api('/embeds'), { token, json: { name: 'Wall', layout: 'wall', count: 6 } });
  assert.equal(e.status, 403);
  assert.equal(e.data.code, 'plan_required');
  assert.equal(e.data.needs, 'pro');
  assert.equal((await call('PUT', api('/video-settings'), { token, json: { subtitles: true, watermark: true } })).status, 200, 'already on, so allowed');
  await call('PUT', api('/billing/plan'), { token, json: { planId: 'pro' } });
  assert.equal((await call('PUT', api('/video-settings'), { token, json: { subtitles: true, watermark: false } })).data.code, 'plan_required');
  await call('PUT', api('/billing/plan'), { token, json: { planId: 'plus' } });
  assert.deepEqual((await call('PUT', api('/video-settings'), { token, json: { subtitles: true, watermark: false } })).data, { subtitles: true, watermark: false });
  await call('PUT', api('/billing/plan'), { token, json: { planId: 'pro' } });
});

test('calendar shows what was sent and what is due, for the month asked', async () => {
  assert.equal((await call('GET', api('/calendar?month=nope'), { token })).status, 422);
  const now = new Date();
  const month = (d) => `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
  const here = (await call('GET', api(`/calendar?month=${month(now)}`), { token })).data;
  assert.ok(here.some((x) => x.kind === 'bundle'), 'the bundle email sent just now');
  const months = [...new Set([30, 27, 24, 0].map((d) => month(new Date(Date.now() - d * 24 * 3600 * 1000))))];
  const all = [];
  for (const m of months) all.push(...(await call('GET', api(`/calendar?month=${m}`), { token })).data);
  assert.ok(all.every((x) => ['invite', 'reminder', 'automation', 'bundle'].includes(x.kind)));
  assert.ok(all.some((x) => x.kind === 'invite' && x.who === 'Tom Hendricks'), 'the invitation sent 30 days ago');
  assert.equal(all.filter((x) => x.kind === 'reminder' && x.who === 'Tom Hendricks').length, 2, 'and his two reminders');
  assert.deepEqual((await call('GET', api(`/calendar?month=${month(now)}`), { token: token2 })).data, []);
});

test('review templates: 1 to 6 questions, one default, never zero templates', async () => {
  let list = (await call('GET', api('/templates'), { token })).data;
  assert.equal(list.length, 3);
  assert.equal(list.filter((t) => t.isDefault).length, 1);
  assert.equal((await call('POST', api('/templates'), { token, json: { name: 'Empty', questions: [] } })).status, 422);
  assert.equal((await call('POST', api('/templates'), { token, json: { name: 'Lots', questions: ['1', '2', '3', '4', '5', '6', '7'] } })).status, 422);
  const t = await call('POST', api('/templates'), { token, json: { name: 'Kitchen job', questions: ['What did we fit?', ' ', 'Was it tidy?'] } });
  assert.equal(t.status, 201);
  assert.deepEqual(t.data.questions, ['What did we fit?', 'Was it tidy?'], 'blank questions are dropped');
  assert.equal((await call('PUT', api(`/templates/${t.data.id}`), { token, json: { name: 'Kitchen', questions: ['One?'] } })).data.name, 'Kitchen');
  assert.equal((await call('PUT', api(`/templates/${t.data.id}/default`), { token })).status, 204);
  list = (await call('GET', api('/templates'), { token })).data;
  assert.equal(list.find((x) => x.isDefault).id, t.data.id);
  // deleting the default hands the default to another one
  assert.equal((await call('DELETE', api(`/templates/${t.data.id}`), { token })).status, 204);
  list = (await call('GET', api('/templates'), { token })).data;
  assert.equal(list.filter((x) => x.isDefault).length, 1);
  // the other business has none, and cannot change ours
  assert.equal((await call('GET', api('/templates'), { token: token2 })).data.length, 0);
  assert.equal((await call('PUT', api(`/templates/${list[0].id}/default`), { token: token2 })).status, 404);
  for (const x of list.slice(0, -1)) await call('DELETE', api(`/templates/${x.id}`), { token });
  const last = (await call('GET', api('/templates'), { token })).data;
  assert.equal(last.length, 1);
  assert.equal((await call('DELETE', api(`/templates/${last[0].id}`), { token })).status, 422, 'keep at least one');
});

test('verification: a PDF or a photo goes to review, anything else is refused', async () => {
  const v = (await call('GET', api('/verification'), { token })).data;
  assert.equal(v.status, 'verified');
  assert.equal(v.docs.length, 1);
  assert.equal((await call('POST', api('/verification/documents'), { token: token2, form: form({ file: [Buffer.from('not a document'), 'x.txt'] }) })).status, 422);
  const none = (await call('GET', api('/verification'), { token: token2 })).data;
  assert.equal(none.status, 'verified', 'the second sample business starts verified');
  const up = await call('POST', api('/verification/documents'), { token, form: form({ file: [Buffer.from('%PDF-1.4 test'), 'Licence.pdf'] }) });
  assert.equal(up.status, 201);
  assert.equal(up.data.docs[0].name, 'Licence.pdf');
  assert.equal(up.data.docs[0].status, 'pending');
  assert.equal(up.data.status, 'verified', 'a verified business stays verified while a new document is checked');
});

test('review requests: approving adds the person with a link, answering twice is refused', async () => {
  const list = (await call('GET', api('/review-requests'), { token })).data;
  assert.equal(list.length, 2);
  assert.equal(list[0].status, 'pending');
  const a = list.find((x) => x.name === 'Tom Harding');
  assert.equal((await call('POST', api(`/review-requests/${a.id}/approve`), { token })).status, 204);
  assert.equal((await call('POST', api(`/review-requests/${a.id}/decline`), { token })).status, 409);
  const customers = (await call('GET', api('/customers'), { token })).data;
  const tom = customers.find((c) => c.name === 'Tom Harding');
  assert.equal(tom.status, 'invited');
  const b = list.find((x) => x.name === 'Ayesha Khan');
  assert.equal((await call('POST', api(`/review-requests/${b.id}/decline`), { token })).status, 204);
  assert.equal(customers.some((c) => c.name === 'Ayesha Khan'), false, 'declined people are not added');
  assert.equal((await call('POST', api(`/review-requests/${a.id}/approve`), { token: token2 })).status, 404);
});

test('referrals add up the credit earned from businesses that paid', async () => {
  const r = (await call('GET', api('/referrals'), { token })).data;
  assert.match(r.link, /^https:\/\/viewrec\.com\/join\/HARTLEYROO-[0-9A-F]{3}$/);
  assert.equal(r.code, r.link.split('/').pop());
  assert.equal(r.creditCents, 4900);
  assert.deepEqual(r.referred.map((x) => x.status).sort(), ['paid', 'signed up']);
  assert.deepEqual((await call('GET', api('/referrals'), { token: token2 })).data.referred, []);
});

test('embeds: made on Pro, counted on the overview, removed again', async () => {
  const before = (await call('GET', api('/overview'), { token })).data.embeds;
  assert.equal((await call('POST', api('/embeds'), { token, json: { name: 'x', layout: 'wall', count: 6 } })).status, 422);
  assert.equal((await call('POST', api('/embeds'), { token, json: { name: 'Home wall', layout: 'grid', count: 6 } })).status, 422);
  assert.equal((await call('POST', api('/embeds'), { token, json: { name: 'Home wall', layout: 'wall', count: 2 } })).status, 422);
  const e = await call('POST', api('/embeds'), { token, json: { name: 'Contact page', layout: 'carousel', count: 5 } });
  assert.equal(e.status, 201);
  assert.equal((await call('GET', api('/overview'), { token })).data.embeds, before + 1);
  assert.equal((await call('DELETE', api(`/embeds/${e.data.id}`), { token: token2 })).status, 404);
  assert.equal((await call('DELETE', api(`/embeds/${e.data.id}`), { token })).status, 204);
  assert.equal((await call('GET', api('/overview'), { token })).data.embeds, before);
});

test('support chat: send, attach, edit and delete only your own messages', async () => {
  const start = (await call('GET', api('/support/thread'), { token })).data;
  assert.equal(start.length, 2);
  assert.deepEqual(start.map((m) => m.from), ['business', 'customer']);
  const m = await call('POST', api('/support/thread'), { token, json: { text: 'Can you check my billing?' } });
  assert.equal(m.status, 201);
  assert.equal((await call('POST', api('/support/thread'), { token, json: { text: '   ' } })).status, 422);
  const edit = await call('PATCH', api(`/support/thread/messages/${m.data.id}`), { token, json: { text: 'Can you check my plan?' } });
  assert.equal(edit.data.edited, true);
  assert.equal((await call('PATCH', api(`/support/thread/messages/${start[1].id}`), { token, json: { text: 'x' } })).status, 403, 'the ViewRec team message is not yours');
  assert.equal((await call('PATCH', api(`/support/thread/messages/${m.data.id}`), { token: token2, json: { text: 'x' } })).status, 404);
  const photo = await call('POST', api('/support/thread/attachment'), { token, form: form({ file: [PNG, 'screen.png'], kind: 'image' }) });
  assert.equal(photo.status, 201);
  assert.equal(photo.data.kind, 'image');
  assert.equal((await call('POST', api('/support/thread/attachment'), { token, form: form({ file: [MP4, 'screen.png'], kind: 'image' }) })).status, 422);
  const voice = await call('POST', api('/support/thread/attachment'), { token, form: form({ file: [Buffer.alloc(300), 'note.m4a'], kind: 'voice', durationMs: '4200' }) });
  assert.equal(voice.data.durationMs, 4200);
  assert.equal((await call('DELETE', api(`/support/thread/messages/${m.data.id}`), { token })).status, 204);
  const after = (await call('GET', api('/support/thread'), { token })).data;
  assert.equal(after.length, 4);
  assert.equal(after.some((x) => x.id === m.data.id), false);
  assert.equal((await call('GET', api('/support/thread'), { token: token2 })).data.length, 0, 'one thread for each business');
});

test('security: two-step sign-in switch, and signing out other phones', async () => {
  assert.equal((await call('GET', api('/security'), { token })).data.twoFactor, false);
  assert.equal((await call('PUT', api('/security/two-factor'), { token, json: { enabled: 'yes' } })).status, 422);
  assert.equal((await call('PUT', api('/security/two-factor'), { token, json: { enabled: true } })).data.twoFactor, true);
  assert.equal((await call('GET', api('/security'), { token })).data.twoFactor, true);

  const other = await login('demo@viewrec.com');
  const s = (await call('GET', api('/security'), { token })).data;
  assert.ok(s.devices.length >= 2);
  const mine = s.devices.find((d) => d.current);
  assert.equal(mine.device, 'This phone');
  assert.equal((await call('DELETE', api(`/security/devices/${mine.id}`), { token })).status, 409, 'not the phone in your hand');
  const elsewhere = s.devices.find((d) => !d.current);
  assert.equal((await call('DELETE', api(`/security/devices/${elsewhere.id}`), { token })).status, 204);
  assert.equal((await call('DELETE', api(`/security/devices/${elsewhere.id}`), { token })).status, 404);
  const third = await login('demo@viewrec.com');
  assert.equal((await call('GET', api('/overview'), { token: third })).status, 200);
  assert.equal((await call('POST', api('/security/sign-out-others'), { token })).status, 204);
  assert.equal((await call('GET', api('/overview'), { token: third })).status, 401);
  assert.equal((await call('GET', api('/overview'), { token })).status, 200, 'this phone stays signed in');
  void other;
});

test('workspaces: switch checks access, and X-Workspace-Id acts in the other business', async () => {
  const list = (await call('GET', api('/workspaces'), { token })).data;
  assert.equal(list.length, 2);
  assert.deepEqual(list[0], { id: 'b0', name: 'Hartley Roofing', role: 'Owner', current: true });
  assert.equal(list[1].id, 'b1');
  const sw = await call('POST', api('/workspaces/b1/switch'), { token });
  assert.equal(sw.status, 200);
  assert.equal(sw.data.find((w) => w.current).id, 'b1');
  assert.equal((await call('POST', api('/workspaces/b5/switch'), { token })).status, 403);

  const mineOnly = (await call('GET', api('/profile'), { token })).data.name;
  const inOther = (await call('GET', api('/profile'), { token, headers: { 'X-Workspace-Id': 'b1' } })).data.name;
  assert.equal(mineOnly, 'Hartley Roofing');
  assert.equal(inOther, 'Brightside Dental');
  assert.equal((await call('GET', api('/profile'), { token, headers: { 'X-Workspace-Id': 'b5' } })).status, 403);
  assert.equal((await call('GET', api('/profile'), { token, headers: { 'X-Workspace-Id': 'b0' } })).data.name, 'Hartley Roofing', 'your own id is fine');
});

test('marketing email counts who it reaches and who is left out', async () => {
  assert.equal((await call('POST', api('/marketing/email'), { token, json: { subject: 'Hi', body: 'Hello there', audience: 'everyone' } })).status, 422);
  assert.equal((await call('POST', api('/marketing/email'), { token, json: { subject: '', body: 'Hello there', audience: 'all' } })).status, 422);
  const all = (await call('POST', api('/marketing/email'), { token, json: { subject: 'A thank you', body: 'Thank you for your trust.', audience: 'all' } })).data;
  const approved = (await call('POST', api('/marketing/email'), { token, json: { subject: 'A thank you', body: 'Thank you for your trust.', audience: 'approved' } })).data;
  const total = (await call('GET', api('/customers'), { token })).data.length;
  assert.equal(all.sent + all.excluded, total);
  assert.ok(approved.sent <= all.sent);
  assert.deepEqual((await call('POST', api('/marketing/email'), { token: token2, json: { subject: 'x', body: 'Hello there', audience: 'all' } })).data, { sent: 0, excluded: 0 });
});

test('the same answers as the website API: invitations, one read endpoint, a session before recording, a payment link', async () => {
  // invitations say what was sent and what was left out, and why
  const ok = await call('POST', api('/customers'), { token, json: { name: 'Invite Me', contact: 'inviteme@example.com' } });
  const none = await call('POST', api('/customers'), { token, json: { name: 'No Contact', contact: '+441234567890' } });
  const r1 = (await call('POST', api('/invitations'), { token, json: { customerIds: [ok.data.id], channel: 'sms_email' } })).data;
  assert.deepEqual(r1, { sent: 1, queued: 0, skipped: [] });
  const r2 = (await call('POST', api('/invitations'), { token, json: { customerIds: [ok.data.id], channel: 'sms_email' } })).data;
  assert.equal(r2.sent, 0);
  assert.equal(r2.skipped[0].reason, 'recently_contacted');
  const r3 = (await call('POST', api('/invitations'), { token, json: { customerIds: [none.data.id], channel: 'email' } })).data;
  assert.equal(r3.skipped[0].reason, 'no_contact_details');
  const skipUser = await call('PATCH', api(`/customers/${none.data.id}`), { token, json: { status: 'skipped' } });
  assert.equal(skipUser.status, 200);
  assert.equal((await call('POST', api('/invitations'), { token, json: { customerIds: [none.data.id] } })).data.skipped[0].reason, 'opted_out');
  assert.equal((await call('POST', api('/invitations'), { token, json: { customerIds: [] } })).status, 422);
  assert.equal((await call('POST', api('/invitations'), { token: token2, json: { customerIds: [ok.data.id] } })).status, 404, 'not another business customers');
  assert.equal((await call('POST', api(`/customers/${ok.data.id}/remind`), { token })).data.sent, 1);

  // notifications: ids, or all
  const n = (await call('GET', api('/notifications'), { token })).data;
  assert.ok(n.some((x) => !x.read));
  assert.equal((await call('POST', api('/notifications/read'), { token, json: { ids: [n[0].id] } })).status, 204);
  assert.equal((await call('POST', api('/notifications/read'), { token, json: {} })).status, 422);
  assert.equal((await call('POST', api('/notifications/read'), { token, json: { all: true } })).status, 204);
  assert.ok((await call('GET', api('/notifications'), { token })).data.every((x) => x.read));

  // a session starts before the camera opens, and only for a good link
  const s = await call('POST', api('/public/invites/tok_tom/session'));
  assert.equal(s.status, 201);
  assert.ok(s.data.captureSessionId);
  assert.equal((await call('POST', api('/public/invites/nope/session'))).status, 404);

  // the payment page link
  const link = (await call('GET', api('/billing/checkout-link'), { token })).data;
  assert.match(link.url, /\/api\/v1\/checkout\//);
  assert.equal((await call('GET', '/api/v1/checkout/stand-in')).status, 200);
});

test('embed website access: validated, stored encrypted, never returned, and only for its own embeds', async () => {
  const e = (await call('GET', api('/embeds'), { token })).data[0];
  assert.equal(e.setup, 'none');
  const bad = await call('POST', api(`/embeds/${e.id}/access`), { token, json: { host: 'Nowhere', site: '', username: '', password: '' } });
  assert.equal(bad.status, 422);
  assert.ok(bad.data.fields.host && bad.data.fields.site && bad.data.fields.username && bad.data.fields.password);
  const ok = await call('POST', api(`/embeds/${e.id}/access`), { token, json: { host: 'Hostinger', site: 'hartleyroofing.co.uk', username: 'owner@hartleyroofing.co.uk', password: 'Sup3r-secret-pw' } });
  assert.equal(ok.status, 201);
  assert.deepEqual(ok.data, { received: true, status: 'received' });
  assert.equal(JSON.stringify(ok.data).includes('Sup3r'), false);
  const after = (await call('GET', api('/embeds'), { token })).data.find((x) => x.id === e.id);
  assert.equal(after.setup, 'received');
  assert.equal(JSON.stringify(after).includes('Sup3r'), false);
  assert.equal((await call('POST', api(`/embeds/${e.id}/access`), { token: token2, json: { host: 'Wix', site: 'x.com', username: 'a', password: 'b' } })).status, 404);
});
````

## Added 10 Dec: what the website must add so the new app editors reach the public pages

The app now has editors for these. They save on the phone only until the website takes them.

1. **Review page** (`PUT /api/v1/review-page`): `{ headline, description, website, brandColor, acceptVideo, starRating, live }`. `GET` returns the same. The public page `/r/:handle` must read them.
2. **Business page** (`PUT /api/v1/business-page`): `{ category, oneLine, city, country, address, phone, email, tradingSince, showPhone, showAddress, showEmail, listPublicly }`. Anything switched off must not be sent to the public page at all. `GET` also returns `badges: [{ id, label, earned, note }]`.
3. **AI script** (`POST /api/v1/ai/script`): `{ topic, tone, business, seconds }` where `seconds` is 30, 60 or 90. Returns `{ script }`.
4. **Account state** (`GET /api/v1/accounts`): a link that stopped working must say so, for example the value "Needs reconnecting", so the app can show a Reconnect button.
5. **Gallery items** must return a `url` the phone can open (image, video and document), so the app can preview, download and copy the link.

## Added 11 Dec: invitations list

`GET /api/v1/invitations` answers 405 today (only POST exists). The app's Home shows the website's count of invitations (3 on the demo account), but the Invitations screen can only list phonebook customers who are "invited" or "recorded" (1), so the two numbers disagree. Please add `GET /invitations` returning one row per invitation, including link-only ones and people who are not in the phonebook:
`[{ id, name, contact, channel: email|sms|link, status: sent|opened|submitted|expired, createdAt, openedAt, remindersSent, remindersMax, link, history: [{ at, channel }] }]`.
The app will list these and the two numbers will match.
