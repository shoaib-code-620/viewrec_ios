# Prompt for the backend developer's Claude (v2)

How to use it: open the ViewRec **website** project in Claude Code, attach or paste `MOBILE_API.md` and the `viewrec-api/README.md` from the mobile project, then paste everything below the line.

---

I am building the ViewRec mobile app (Flutter, Android and iOS). The app is finished and tested on sample data. It must now run on the SAME backend and database as the ViewRec website. I need you to read the real code of this project, not guess, and give me what is needed to connect the app.

Attached:
- `MOBILE_API.md`: every request the app makes, with the exact request and response shape. Sections 3.1 to 3.6 and 3b (A1 to A19) are the endpoints. Section 5 lists new tables. Section 7 lists decisions that are still open.
- `viewrec-api/README.md`: a first, separate service I built for the mobile-only features (sign-in with refresh tokens, push device tokens, the Media tab, Media insights, the customer's avatar choice). It runs on SQLite with sample data. Treat it as a reference implementation, not as final.

Rules for you:
- Read the real code and database. If you cannot find something, say "not found" and where you looked. Never invent a table, route or field.
- Do not include secrets, keys or real customer data. Names of environment variables only.
- Keep the answer plain and short where you can. Use tables.

## What I need back: ONE markdown document with these sections

### 1. Overview
- Language, framework, database engine and ORM, where files and videos are stored, where it is hosted.
- The BASE URL of a **staging copy** that a phone can reach over HTTPS (and the production URL if it exists). If no staging copy exists, say what is needed to create one and how long it would take.
- How to run it locally, and the names of the environment variables it needs.
- CORS and rate limits.

### 2. Sign-in and users
- How sign-in works today (email and password, Google, magic link). Exact endpoints, bodies and responses, with one curl example each.
- Can it give the mobile app a **short-lived access token (15 minutes) plus a refresh token (30 days)**, stored hashed in the existing `sessions` table with a new `client = 'mobile'`, so the website's security panel can list and sign out the phone? If not, what is the closest option?
- Is there two-step sign-in? Password reset by code? Roles (owner, staff, admin) and what each can do?
- How invitation tokens work for customers: where they come from, expiry, what the link looks like.
- **Create a test business account** with sample data (customers, testimonials, leads, a connected account, a billing plan) and give me its login, plus at least **three valid invitation tokens** (one fresh, one already used, one expired). Put them in a section called "Test data" with the exact values.

### 3. Database schema
Every table with columns, types, nullable and default, primary and foreign keys, indexes, and every enum or status value (customer, video, lead status; plan and billing status). Add a short relationship diagram in text.

### 4. Match against the app: the main table
For EVERY numbered endpoint in section 2 of `MOBILE_API.md` and every item A1 to A19, give one row:

| # | Method and path | EXISTS (same shape) / EXISTS BUT DIFFERENT / MISSING | If different: the difference (path, field names, status values) | If missing: what you would add, and how big the job is (small / medium / large) |

Be exact about field names. The app reads these names today; if yours differ, show the mapping and I will change the app.

### 5. The mobile-only features
These are NOT on the website: the Media tab (feed, stories, posts, likes, saves, comments, follows, profiles with highlights, reports, blocks), Media insights (`GET /insights/media`), device tokens for push, the avatar field on the customer video upload, and the Get started checklist fields on `GET /overview` (`approved`, `published`, `hasLogo`, `verified`, `hasGroup`, `remindersSet`, `hasCard`).
- Do you want these inside your backend and database (the tables in section 5 of `MOBILE_API.md` become your migrations), or as a separate service like `viewrec-api`? Give a recommendation with the reason.
- If inside yours: list the migrations you would write, and which of my `viewrec-api` routes you can reuse.

### 6. Uploads and video
- Upload endpoints, multipart field names, allowed types, size limits, where files are stored, how a public playable URL is built, whether URLs are signed or expire.
- Is `ffmpeg` (or an outside video service) available on the host? Can you make a poster picture and an MP4 copy, and check the 3-minute limit?
- How a testimonial video from the customer side (`POST /public/invites/:token/video`, fields `video`, `consent`, `duration`, `rating`, `avatar`) is saved today.

### 7. Sending, billing and push
- Invitations and reminders by SMS, email and WhatsApp: which providers exist, and how the **send gate** works (opt-outs, 180-day frequency cap, reminder cap, quiet hours). The app must go through the same gate.
- Billing: provider, how a plan changes, how a subscription is stopped and resumed, and whether a card can be saved by sending number, name, expiry and code to the server, or whether the provider needs its own hosted fields. (The app has a short card form; it will switch to a provider page if required.)
- Push notifications: is Firebase set up? Who creates the Apple and Google push keys?

### 8. Decisions
Answer these with a clear recommendation (a default I can accept) and the reason:
1. Who is a "user" in the Media tab: businesses only, or viewers with their own accounts?
2. Which plans get Media posting and push?
3. Where is the Inbox customer side delivered (SMS reply, email reply, or a web page)?
4. Can the host run background jobs for video processing?
5. Sign-up: should the app open the website's reserve page, or create accounts itself?

### 9. Plan to make the app work
A numbered build order I can follow, with who does each part (you or me), the endpoints involved, and a rough size. Put the smallest set that lets the app **sign in, load Home, list customers and testimonials, approve a testimonial and send an invitation** first.

### 10. What you need from me
Anything you need from the mobile side (an OpenAPI file, a change of field names, test builds).

At the end, give me a one-paragraph summary: what already works, what is missing, and the first three things to build.

If something in `MOBILE_API.md` cannot be done as written, say so and propose the change you prefer. If you are able to, you may also write the missing endpoints in a branch and list how to test them with curl, but ask me before you change any existing production behaviour.
