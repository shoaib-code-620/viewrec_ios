# ViewRec mobile app: backend requirements for the Google Play launch (FINAL, version 2, 14 Dec 2026)

**This document is final and complete. It replaces the first version of this brief, the first WhatsApp message, and section 7 ("Order of work") of `BACKEND_HANDOFF.md`. If you already built something from the first version, keep it. Nothing here asks you to redo finished work; just mark it as done in `API_STATUS.md` (see section 7).**

How to use it: give this file, `MOBILE_API.md`, `BACKEND_HANDOFF.md` and the Render reference zip (`viewrec-render-server-reference.zip`) to a coding assistant (Claude) working inside the ViewRec website backend repository. Read this file fully, then work through it in order. If any file is missing, stop and ask for it.

---

## 1. Context

- The ViewRec Flutter mobile app is built and tested (472 automated tests). It is going on Google Play.
- The app talks **only** to the website API: `https://viewrec.com/api/v1`, `Authorization: Bearer <token>`, the same refresh flow and workspace header the website API already uses. A temporary server on Render held the features the website API did not have. It is being shut down, so **every feature below must live in the website backend**.
- Until an endpoint exists, the app shows that screen with sample data and a note. For the store release, screens that cannot work are hidden, so every endpoint you add makes another screen real. Google also has rules that need server support (sign-in, account deletion, content reporting, in-app payments). That is Priority 1.
- **Decisions already made by the business owner** (do not ask again):
  1. People can pay **both on the website and inside the app** (Google Play Billing in the app).
  2. The **Media tab stays in the app** (Instagram-style feed, stories, reels). Its backend is part of the launch.
  3. The app uses the website API only; Render goes away.

## 2. Files and how to use them

| File | What it is | Use it for |
| --- | --- | --- |
| `DEVELOPER_BRIEF_FOR_CLAUDE.md` (this file) | The complete requirements, in priority order | What to build and in what order |
| `MOBILE_API.md` | Every endpoint the app calls, numbered 1 to 75 and A1 to A19, with exact request and response shapes | The shapes. Its numbering is the master list (section 6) |
| `BACKEND_HANDOFF.md` | Database tables, flows, the "Added 10 Dec" and "Added 11 Dec" sections | Data model and the newest additions (review page, business page, AI script length, invitations list) |
| `viewrec-render-server-reference.zip` | The temporary Render server. It already implements the Media tab, templates, review links, bundles, embeds, team, security and more, with tests | Reference for behaviour. Move the logic into the website backend. The tests show expected results |

If two files disagree, this file wins, then `BACKEND_HANDOFF.md` ("Added" sections), then `MOBILE_API.md`.

## 3. Rules for all the work

1. Do not break, rename or remove any endpoint the website or the live app uses today. Add routes; extend responses only by adding fields.
2. Reuse the website's existing logic (the dashboard already does most of this). Expose it as JSON under `/api/v1`, with the same auth, plan and role checks, and the same error shape (a plain sentence the app can show, plus a code).
3. Cursor paging on lists: `?cursor=`, with the next cursor in the `X-Next-Cursor` header.
4. Uploads: multipart, up to 100 MB. Return a public `https` `url` (and a `thumbnail` for videos) for every stored file. Files are kept permanently on real storage, never on a disk that is wiped.
5. Never send or show anything a business switched off on a public page.
6. Everything is `https`. No plain http URL in any response.
7. Add automated tests for each group. Never put secrets, keys or tokens in the repository or in messages.
8. Before building an item, check whether it already exists on production. Do not trust this file's list of what exists; the last check was on 10 Dec.

## 4. Priorities (do them in this order)

### Priority 1: Google Play will reject the app without these
1. **Account deletion and export.** `POST /account/delete` (owner only, schedules deletion in 30 days, answer 202, signs out every device) and `POST /account/export` (emails the owner a download link, 202). Shapes: `MOBILE_API.md` A4 and A5. Google also requires a **public web page** where a person can request account deletion without the app. Build it and give us the URL. State how long data is kept after deletion.
2. **Public legal pages.** `https://viewrec.com/privacy` and `https://viewrec.com/terms` already exist. Please update the privacy policy to cover the mobile app: camera and microphone used on the phone to record; push notification tokens; fingerprint sign-in (stays on the phone and is never sent); how to delete the account in the app and on the web, and the retention period; the service is for businesses and people 18 and over; payments made through Google Play (Google handles the card, we receive the plan status). Tell us the final URLs.
3. **Sign in with Google.** `POST /auth/google` `{ idToken }`: verify the Google ID token, then return exactly the body that `POST /auth/login` returns (access token, refresh token, `expiresIn`, user). If the Google email matches an existing account, sign into it; otherwise create the account. Tell us which Google OAuth client IDs the server accepts (we will provide the Android one; see section 8).
4. **Sign in with Apple.** `POST /auth/apple` `{ idToken, name? }`, same response. This is needed only for the iPhone app. **Android launches first, so build it after everything else in this list**, but plan for it.
5. **Email accounts.** Confirm these exist, or build them: sign-up (`POST /auth/register`), email verification, password reset (`POST /auth/password/forgot` and `/reset`, MOBILE_API items 6 and 7), change password (A3), and the 2-step code (`POST /auth/2fa`). Tell us the exact paths.
6. **A reviewer account.** One permanent production account with realistic sample data (customers, a few testimonials, leads, a connected account), **no 2FA and no email code**, so Google's reviewers can sign in. It must stay alive as long as the app is listed. Send the credentials to the business owner privately, never in the repository.
7. **Report and block (Media).** `POST /reports` `{ type: post|comment|profile, id, reason, note? }`, `GET /blocks`, `PUT` and `DELETE /blocks/:businessId`. Blocked businesses are hidden from the blocker's feed, comments and search. The business team must be able to see reports and remove content within 24 hours (an admin page or email is enough).
8. **https only** (rule 6 above).

### Priority 2: the Media tab (Instagram-style). Required for launch
The Media tab stays in the app. It is the largest piece, so **start it early and run it in parallel with the rest**. The Render zip already implements all of it; use it for behaviour and `MOBILE_API.md` items 40 to 54, A15 and A18 for shapes.
- Feed and stories: `GET /feed`, `GET /stories`, `POST /stories/:groupId/seen`.
- Posting: `POST /posts` (video or image upload and caption), `DELETE /posts/:id`. Stories, reels and posts behave as on the Render server.
- Likes, saves, comments: `PUT` and `DELETE /posts/:id/like` and `/save`, `GET` and `POST /posts/:id/comments`, `DELETE /comments/:id`.
- Follow and profiles: `PUT` and `DELETE /accounts/:businessId/follow`, `GET /profiles/:handle` (with `highlights`, A15), `/followers`, `/following`.
- Insights: `GET /insights/media?days=7|30|90` (A18).
- Safety: report and block from Priority 1.
- **The feed must never be empty at launch.** For a business that follows nobody, fill the feed from public, approved testimonial videos and posts of businesses that allowed public use (the directory). Tell us what rule you will use.
- Permanent storage for videos and images, with a `url` and `thumbnail` per post, a size limit, and (if you can) video compression so a feed scrolls smoothly on mobile data.
- Only content a business marked public may appear anywhere.

### Priority 3: the rest of the website's tools, as JSON
For each item: build it, or report "will not add" (the app then hides that screen). Shapes are in `MOBILE_API.md` and `BACKEND_HANDOFF.md`.
1. **Review page:** `GET` and `PUT /review-page` `{ headline, description, website, brandColor, acceptVideo, starRating, live }`. The public page `/r/:handle` must use them. (`BACKEND_HANDOFF.md`, "Added 10 Dec".)
2. **Business page:** `GET` and `PUT /business-page` `{ category, oneLine, city, country, address, phone, email, tradingSince, showPhone, showAddress, showEmail, listPublicly }`; `GET` also returns `badges: [{ id, label, earned, note }]`.
3. **AI script writer:** `POST /ai/script` `{ topic, tone: friendly|professional|punchy, business, seconds: 30|60|90 }` returns `{ script }` (A2 plus the length). Rate limit per business. Also **`POST /ai/transcribe`** (A1: speech to text with timing, used for captions).
4. **Invitations list:** `GET /invitations` (today only POST works; GET answers 405). Rows: `{ id, name, contact, channel, status: sent|opened|submitted|expired, createdAt, openedAt, remindersSent, remindersMax, link }`, including link-only invitations and people not in the phonebook. Home already shows the website's own count, so the list must match it.
5. **Connected accounts:** `GET /accounts` must show when a link has stopped working (for example the value "Needs reconnecting").
6. **Gallery:** every item from `GET /gallery/items` has a `url` the phone can open; `POST /gallery/upload`, `PATCH` and `DELETE /gallery/items/:id`, folders `GET` and `POST /gallery/folders`.
7. **Templates** (67 to 71), **verification** (72, 73), **review requests** (74 and the approve and decline calls), **review links** and their public routes, **referrals**, **video settings**, **embeds**, **contact bundles** (61 to 65 and A7, A13), **calendar** and reminders (66, A9), **marketing email**, **security** (2FA, devices, sign out others), **team and admin access** (A12), **publishing destinations** (A11), **workspace switching** (`POST /workspaces/:id/switch`). All as in `MOBILE_API.md`.
8. **Lead chat:** messages, attachments, edit, delete, reactions, call log (34 to 39, A10). **Support chat:** attachments, edit, delete. **Automations:** the newer options and `GET /automations/log`. **Logo upload:** `POST /profile/logo`.
9. **Testimonial details, checklist and overview extras:** A14, A17 (avatar field on upload), A19.

### Priority 4: payments (website and in-app, Google Play Billing)
Because the app sells subscriptions, Google requires Google Play Billing for the in-app purchase. The website keeps its own payment flow. Please build:
1. `POST /billing/play-purchase` `{ productId, purchaseToken }`: verify the purchase with the Google Play Developer API, then activate or extend that business's plan. Return the same body as `GET /billing`.
2. A Google Play **real-time developer notification** endpoint (Pub/Sub push) handling renewals, cancellations, grace periods, refunds and expiry, so the plan on the website always matches what Google says.
3. No double payment: if the plan is active through the website, the app shows it active, and the reverse. A business has one active plan.
4. `GET /billing` gains `billedVia: "website" | "google_play"` so the app can send the person to the right place to manage or cancel. It already returns the plan, `cardLabel`, `stopped`, `endsOn` and invoices (A16).
5. The plan ids are `std`, `pro`, `plus`. The mobile team will create the matching Play subscription products and tell you their ids. You will need a Google Cloud **service account** with Play Console access (section 8).
6. If the app keeps an "Add a card" screen: `POST /billing/card-setup`, `POST /billing/card`, `DELETE /billing/card`, `GET /billing/checkout-link`, `GET /checkout/:ticket`; plan changes `PUT /billing/plan` and `POST /billing/stop` (A16).

### Priority 5: real delivery
1. **Push notifications.** `POST /devices` `{ token, platform: android|ios }` and `DELETE /devices/:token` (MOBILE_API items 8 and 9); the server sends through Firebase (FCM) for new testimonials, new leads and replies. The mobile team provides the Firebase setup (section 8).
2. **Real email sending** for invitations, reminders and marketing email.
3. **Real SMS sending** for invitations, or tell us it is not available (the app then shows "No SMS provider is connected yet").
4. **Avatar recordings:** accept a recording submitted with an `avatar` field (A17) so "Use an avatar" works end to end.

### Priority 6: keep it safe and running
1. `GET /meta` returns `{ minAppVersion, latestAppVersion, features }`, so we can force an update if a bad version ships (item 1).
2. Permanent storage for every upload. Rate limits that do not lock out normal use. A stable error shape.
3. A short changelog of API changes, so the app does not break without warning.

## 5. Final checklist for the Google Play listing (you give, we use)
Public URLs: privacy policy, terms, account deletion page. A support contact email for the listing. The reviewer account (privately). Which Google OAuth client IDs are accepted.

## 6. Master list: everything in MOBILE_API.md is in scope
Every numbered item in `MOBILE_API.md` (1 to 75 and beyond, and A1 to A19) is something the app calls. Items marked ✅ may already exist on the website; 🆕 and 🔁 need building or exposing. Report the status of **every number** in `API_STATUS.md` (next section), not only the ones named above.

## 7. What to send back
Keep a file named **`API_STATUS.md`** in the repository and update it as you go. One row per item:
`item (MOBILE_API number or the Priority above) | status: exists / added / will add on <date> / will not add | exact path | notes`.
Then, as each is ready, tell us:
1. A **staging base URL** with the new endpoints, and test accounts with sample data (like `test01` to `test10` on the Render server), including a few businesses that follow each other and have posts.
2. The **privacy, terms and account-deletion URLs**.
3. The **reviewer account** (privately).
4. The **Google client IDs** your server accepts, and any shape you changed from `MOBILE_API.md` (say exactly how).
5. **A date for each priority.** Please send these dates in your first reply, even if rough. We are already late. Priority 1 and the Media endpoints on staging come first; we will test each as it lands.

## 8. What the mobile team will provide to you
- The Google Play developer account, and the **Play subscription product ids** (monthly `std`, `pro`, `plus`).
- A **Google Cloud service account** with Play Console access, for purchase verification (the business owner creates it once the Play account exists; we will tell you when).
- The **Firebase project** (server key or service account for FCM) for push.
- The **Android OAuth client ID** for Google sign-in.
- Test builds of the app, pointed at your staging URL once you send it.

## 9. How the app is tested against your work
We switch the app's base URL to your staging URL, run its automated tests and a manual pass on real phones, and tell you exactly which call failed and what the app expected. Please do not change a response shape without telling us first.

## 10. What changed since the first version of this brief (so nothing is redone)
- Media moved from "last and optional" to **required for launch** (Priority 2), with report and block, a never-empty feed, and storage rules.
- Account deletion is `POST /account/delete` and `POST /account/export` (MOBILE_API A4 and A5), not `DELETE /account`.
- Payments decided: website and in-app (Priority 4). The earlier "Option A or B" is gone.
- Added: `POST /ai/transcribe`, reminders and calendar, plan change and stop, `billedVia`, `POST /auth/google` and `/auth/apple` shapes, the reviewer account rule, Firebase and service-account hand-over, privacy-policy additions, status-file rules, and dates per priority.
- `BACKEND_HANDOFF.md` section 7 ("Media last") is replaced by Priority 2 above.
