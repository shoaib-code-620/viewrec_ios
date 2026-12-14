# ViewRec progress report

Last updated: 14 December 2026. Covers the mobile app (Flutter) and our stand-in backend (`viewrec-api`).

Work is now aimed at one goal: a Google Play release. The app uses only the website API (`https://viewrec.com/api/v1`); the Render server is no longer used and will be shut down once the website has the missing endpoints.

## 10 to 14 December: moving to the website API and getting ready for Google Play

**Website parity**
- Compared the app with the signed-in website dashboard and closed the gaps: review page and business page editors, share buttons, "Help me connect", the reconnect state on accounts, script length (30/60/90 s), a self-scrolling teleprompter with slides, new post formats and saved designs, matching billing and trial wording.
- The app now uses the website API only. The iOS build no longer points at the Render server.

**Fixes found on a real phone**
- Reviews, Home and Gallery now show real video pictures instead of plain colour; the gallery video viewer plays full screen; gallery files open.
- Hard-coded "Hartley Roofing" replaced by the real business name; the invitations screen explains why it can list fewer than Home counts.
- Sign-in animation made calmer and more refined (slower orbit, depth, softer tiles, lighter rings); its test no longer depends on the wall clock.

**Play Store readiness**
- Phase 2 (release): upload keystore created (kept outside the project, ignored by git), release signed with it, plain http turned off, version 1.0.0+1, code shrinking on, `.aab` builds and verifies.
- Launch mode (`--dart-define=LAUNCH_MODE=true`): on live accounts it hides every screen that still runs on sample data (Media, templates, verification, review requests, embeds, referrals, video settings, security, team, marketing email, Additional services, Admin control), swaps the Media tab for Gallery, drops Apple sign-in on Android, and leaves them out of search.
- Account deletion and data export now really call the website (before, they pretended to work on live accounts). Privacy Policy and Terms links added to sign-in and Data & privacy.
- Play listing text, 512 px icon and feature graphic prepared in `play_store/`.
- One brief for the website developer (`DEVELOPER_BRIEF_FOR_CLAUDE.md`) lists everything the app needs from the backend, in priority order. Payments decision: people can pay on the website and in the app (Google Play Billing), so the backend must verify Play purchases.

**Still open**
- Website endpoints from the other developer (see the brief and `API_STATUS.md` he will keep).
- Test the shrunk store build on real phones, take store screenshots, create the Play developer account and Firebase project, wire Google Play Billing and Google sign-in in the app once the backend is ready.
- The 26 November task list: several items still need decisions from the owner.
- 472 app tests pass.

## Today, 1 December

**Navbar water (Special mode)**
- Moved the water from the page background into the bottom bar only, and fixed it tilting the wrong way.
- Rebuilt it as a wave simulation: tilting makes the water slosh to the low end, hit the wall, splash and fall back; ripples travel along the surface and bounce off both walls.
- Rendered and reviewed stills, then redrew it with real depth: ocean swell with sharper crests, rising bubbles, light shafts, foam on crests and at the walls, glass-wall shading.
- Touch: tapping the bar drops a ripple, dragging stirs the water. The navbar buttons still work.

**Sign-in screen**
- Replaced the testimonial cards with the accounts a business can connect (Facebook, Instagram, YouTube, Google, LinkedIn, TikTok, Pinterest, website).
- The icons now orbit the play button on a ring, and can be dragged and flung; they spring back and bump into each other.

**Embed page**
- No code to copy any more. New embed asks for the website host, address and login; Submit shows a lock closing, then "Sent"; each embed shows its status.
- Backend endpoint stores the website login encrypted and never returns it.

**Bug fixes**
- Email, SMS and WhatsApp share text no longer shows "+" for spaces.
- Fake QR code on Your pages replaced with a real QR of the video link.
- Logo upload added to the server so the "Add your logo" checklist step ticks; Home now reloads after saving automations, a logo or an embed.
- Trial shows as a live countdown in hours, minutes and seconds (Home and Plan and billing).
- Keyboard no longer covers forms in pop-up sheets.
- iPhone camera showing turned on its side: the preview is now locked to portrait and sized the same way on every phone (needs a check on a real iPhone).

**Automations (lead-gen automation, first version)**
- Wait before inviting after a job, follow-up for people who have not recorded, private low ratings, instant reply to new requests, weekly summary, and an activity log.
- Backend runs these once a minute. Messages are recorded only; nothing is really sent yet.

**Quality**
- 51 backend tests and 426 app tests pass. Several builds installed on a phone during the day.

## Against the meeting list (Viewrec items)

| Item | Status |
| --- | --- |
| Request review link | Built 2 Dec, both ways: the business sends a customer a personal link (Review requests > Send a review link, with Sent, Opened, Reviewed status), and a customer asks a business for one from its profile (Request review link button). Backend and app done; tested. |
| Request information (no charge for hot leads message) | Built 3 Dec: a Request information button on a business profile (what you need, name, contact, message), hot leads arrive tagged "Hot lead · no charge" with a "Hot leads are free" line on Leads. Backend endpoint and tests on our server; sample data on the live build. |
| Badges (Verified, Trusted, Recommended, blue/green tick) | Blue-tick verification screen only |
| Investor dashboard | UI built 2 Dec on sample data (Overview, Payments, Investor benefits, Data room, Deal terms; Admin preview; payment schedule logic with unit tests). Legal wording is a marked placeholder until the website text is supplied. Uploads are off. |
| Lead-gen automation | First version (automations) plus the LeadBeast UI built 2 Dec on sample data (Overview, Ideal customer, Leads, Outreach, Inbox, Deals, Market, Settings). Nothing is searched or sent. |
| Marketing services listings | Built 3 Dec on sample data in Additional services: six listings with prices, filters, what is included, and Ask about this. |
| Viewrec Premium locked button | Built 3 Dec in Additional services: a locked, coming-soon page with a preview of the Approve, Send link and Reply quick buttons. |
| About 10 test accounts with sample content | Done on the backend 2 Dec: test01 to test10 @viewrec.com, each with its own business, customers, testimonials and requests, in different verification states. Needs a backend restart to appear. |
| Web download of the app | APK exists; needs hosting |
| Search bar and public profile | Search screen exists; not yet checked against the brief |
| Instant preview / before and after tool | Scoping only |

## Wednesday 2 December

**Connected to the live website API**
- Found the live API at `https://viewrec.com/api/v1` (no staging address exists). Checked it with a read-only script that makes GET requests only and prints field names, never values (`tools/check_live_api.ps1`).
- Live and matching what the app reads: sign-in, `/me`, Home, customers, testimonials, leads, notifications, insights, publishing, connected accounts, automations (older settings), profile, billing, gallery, support (text) and workspaces.
- Not on the live API (404): the Media tab and Media insights, templates, contact bundles, verification, review requests, referrals, video settings, embeds, review links, security.
- The app now uses the live API for everything it has, and the app's sample data for the rest, exactly as before (`LiveRepo` and `LiveWebRepo`). The demo sign-in can be switched off (`DUMMY_LOGIN=false`); the live builds have it off.
- On the live API the newer automation options are hidden and only the older settings are sent; Support sends text only.
- Wrote `BACKEND_HANDOFF.md` (about 1,900 lines): one file for the website developer's Claude, with the missing endpoints, the field changes, request and response shapes, security notes, the reference code and the tests. It is kept out of the iOS repository on purpose.

**New screens (UI on sample data, for the boss to see)**
- Investor Dashboard: Overview, Payments (with CSV export), Investor benefits, Data room, Deal terms; Admin preview; the payment schedule logic (15th or next business day, grace period, rate steps 10%, 12%, 15%) has 7 unit tests. Legal wording is a marked placeholder. Uploads are off so ID and tax documents are never kept on a phone.
- LeadBeast: Overview (funnel, cost guard, needs attention), Ideal customer with Launch Lab, Leads with consent locks, Outreach with A/B tests, Inbox where AI drafts need approval, Deals board, Market, Settings. Nothing is searched or sent.
- Both now sit inside More, Additional services, and in search.

**Request Review Link (both ways) and test accounts**
- A business sends a customer a personal link (Sent, Opened, Reviewed), and a customer asks a business for one from its profile. Backend and app, tested.
- Ten test accounts, test01 to test10 @viewrec.com, each with its own business, customers, testimonials and requests, in different verification states (backend, needs a restart).

**Navbar water, second pass**
- A rolling wave that runs to the wall, climbs the rounded end, curls over and rolls back; the straight lines, bubbles and foam were removed for a cleaner two-wave look.

**iPhone IPA pipeline**
- The iOS workflow now builds against the live API with the demo sign-in off. Three pushes reached GitHub (`9f0919e`, `f455f96`, `2290934`). The first GitHub run failed because GitHub had no macOS machine free (their capacity, not our code).
- The latest change (`31800a6`, moving the two screens into Additional services) is committed but not pushed yet.

**Quality**
- 56 backend tests and 445 app tests pass. Several Android builds were made and installed on a phone.

## Thursday 3 December

- Request Information, ViewRec Premium (locked) and Marketing services listings built (see the table above). 57 backend tests and 451 app tests pass.
- Live-site honesty: screens that run on sample data while the app is connected to the live website now show a small "Sample data. This part is not connected to the live website yet." note.
- Live automations: only reminders can be changed (the live API's rule), so the other options are greyed out with a note; the newer options stay hidden.
- Live leads: replies are text only; photos, files, voice notes, editing, reactions, deleting and calls say "coming soon" instead of failing.
- Threads added as a platform; features now unlock from `canCollect` as the website API doc asks. Most of the other changes in the website API doc were already in the app (consent places, session before recording, the customer's name, idempotency keys, workspace header, null handling, new statuses). Still open: avatar recordings (audio only with an avatar, and using the avatar list the website returns). For now the app tells the customer to record with their face.
- Pushed the Additional services move and the report to GitHub (`2290934..a395ed8`) so the iOS build can start.

## Plan for the rest of the week

- Done early: investor dashboard and LeadBeast screens (UI on sample data), test accounts, review links, live API connection.
- Thu 3 Dec: Request Information flow with the "no charge for hot leads" message; Premium "coming soon" button.
- Fri 4 Dec: Badges (Verified, Trusted, Recommended, blue and green tick). The rules still need a decision from the owner.
- Sat 5 Dec: search and profile polish; mark unfinished features "coming soon"; full test run; demo build and IPA.
- After the demo: marketing listings, instant preview, and the real backend work once the website developer adds the missing endpoints from `BACKEND_HANDOFF.md`.

## Risks

- The live API is missing embeds, review links, verification, templates, the Media tab and more (see above). Those screens run on sample data until the website backend has them. Do not save or send anything on the live screens: it reaches the website the boss reviews.
- Real email, SMS, payments and push notifications are not connected; the backend only records them.
- iPhone builds cannot be made on this Windows PC. They need a cloud Mac (GitHub Actions), and GitHub's macOS queue can be busy.
- Investor legal wording, exact rate terms and the badge rules are not in the app yet and need the real text and decisions.
- Asking customers for hosting passwords is a security risk; a temporary limited-access user is safer.
