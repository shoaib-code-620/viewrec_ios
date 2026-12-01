# Tasks for the next work day (given on Thu 26 Nov 2026)

Written down exactly as given, then grouped. Items marked (?) need a question answered before starting.

## As given
- plan price change
- referrals in the pricing page
- add a card and other pages
- "automatic" in the appearance, replace with the "special mode" (?)
- camera in the record video; written review remove; create your own avatar and it should be relatable
- insights should be like Instagram
- inbox, leads and requests should be in the directory phase of ViewRec (?)
- followers should be listed on the public profile, so people can trust them
- add highlights in the media profiles
- business description
- get started button and sign in button should be on top and bottom both
- good evening and good morning messaging (?)
- message icon update, make it like Instagram's share icon
- Instagram design: copy all of it (?)
- leads and review request (?)
- main goal: make it agentic, like Systematic. LONG-RUN GOAL, NOT the first priority (confirmed by the user on 26 Nov).
- "change your plan" option

## Grouped
**Plans and billing:** change plan prices (?: the new prices), referrals on the pricing page, an Add a card page and "other pages" (?), a Change your plan option.
**Welcome and Home:** Get started and Sign in at the top and bottom of Welcome; good morning / good evening messages (?).
**Record flow (customer):** keep the camera, remove the written review option, an avatar the customer creates that looks like them.
**Media and profiles:** Instagram-style look (?), message icon becomes the paper-plane share icon, highlights on a media profile, a business description (bio), followers shown on the public profile.
**Insights:** Instagram-style insights.
**Directory:** Inbox, Leads and Requests, and Review requests placed under the directory side of ViewRec (?).
**Settings:** Appearance: replace "Automatic" with a "special mode" (?).
**Main goal (long run, not first priority):** an agentic app, in the style of Systematic.

## Questions to answer first
See the chat reply on 26 Nov.

## Answers received on 26 Nov
- Agentic is a long-run goal. The boss wants it, but there is time, so it is not first priority.
- Pricing is the website's Plan & billing page (below).

## Website: Plan & billing (the reference for the plan tasks)
The page has two tabs: **Plan & billing** and **Refer and earn** (so referrals belong inside billing, not on their own).

**Your plan** card: Pro, $149/month, Active. "Your subscription": Plan, Status, Billed to. Text: pay $1 today and the 15 days run on Pro with every feature on; after them Pro continues on the same card at $149 a month; move down to Standard or stop any time before then. A **Change your plan** button.

**Change your plan** lists four plans, each with its features and an "On this plan" list of what is switched on (some marked "in build"):
- **Standard, $49/month.** For small businesses that want to start collecting video reviews. Unlimited video testimonials; a review page and a free public listing; email and text invitations written for you; one reminder after 3 days; jobsite video combined with the review; show your reviews on your own website; referral credit.
- **Pro, $149/month.** For busy businesses that want more customers, not just more reviews. Everything in Standard; your logo on invitations and thank-you pages; up to 5 reminders on your own schedule; posting to Facebook and Instagram with no monthly limit; embeds, testimonial wall and video subtitles; request button and Pro badge in the directory; avatar mode for camera-shy customers; your questions answered first. (Customer Loyalty rewards: in build.)
- **Pro Plus, $299/month.** For businesses that want their marketing to run with more automation and content. Everything in Pro; posting on 11 platforms, 22 posts a month; plan a full month of posts in one sitting; design tools, templates and content workflows; discount coupons for customers who review you; Customer Loyalty rewards up to 15 a month; a setup call. (Several marked "in build".)
- **Managed Services, Custom/month.** For businesses that want the ViewRec team to run their marketing. Everything in Pro Plus; your own agent around the clock; we run your Google, Meta and Local Services ads; business profiles kept active; customer rewards handled by the team; scope and fee tailored.

**Payments** list: activation payments of $1 with Visa ending digits, date, Paid or Pending.
**Stop your subscription:** "Nothing more is charged, and you keep the month you have paid for."

## What the app has today (for comparison)
- Prices already match: $49, $149, $299. Managed Services is a "Talk to our team" card.
- Feature lists in the app are shorter and worded differently from the website's.
- The app's billing page has Usage, Payment and Invoices, and a Change plan button. It does not have the Refer and earn tab, the "On this plan" lists, the Payments list with Paid and Pending, or Stop your subscription.

## Special mode (answer from the user, 26 Nov)
"Special mode" is a unique mood where the app feels like Instagram or Meta on pro mode: lots of animation, more aesthetic and premium UI, like moving from an Android to an iPhone 18 Pro Max. It is for **the Media page** and the **navigation at the bottom**: when it is on, the bottom navigation is replaced with an Instagram-style navigation on the Media page. The Media page should have the features and UI of Instagram, "on the home page only" (to confirm: Home and Media, or only the Home/feed part of Media). It replaces "Automatic" in Appearance.

## Avatar (answer from the user, 26 Nov)
An avatar for the customer's face, for when they are camera-shy: relatable, looks like them.

### Special mode, clarified (user, 26 Nov)
Special mode is a theme like Light and Dark. When it is on it applies to the WHOLE application (a more aesthetic, premium look with many animations). The Instagram-style bottom navigation and Instagram-like features and UI are ONLY on the Media page.

## Added 1 Dec 2026 (user, pasted)
- Content video download.
- Make the animation on the sign-up page relevant (to the product).
- The weather in the navigation bar should animate with the motion of the phone.
- Embed website function: when the user asks for it, the app asks for their website credentials, shown with a lock icon.
  - Give them a booklet before that step.
  - After the customer taps the lock icon, send them an email.
  - Also add a "Website" button.
- Additional services in the app (today only marketing exists):
  - Add an investor dashboard.
  - Add badges for sellers.
- Badge levels: documents only; documents and some jobs only; documents, jobs and all of them five stars.
- Request information and request review link.
- The business should be able to see information about itself on our platform: relevant content, news and similar.

## Added 1 Dec 2026: Hamza's real app API (files in hamza_api/)
Files: ViewRec-App-API.md (what is built and what differs), ViewRec-App-API.openapi.yaml (all requests and answers), ViewRec-App-API-examples.md (curl examples, recorded on a LOCAL copy, not staging).
Status: built and tested locally (291 of 291 tests). NOT on staging yet. Planned address https://staging.viewrec.com (does not exist; the site owner must create it in Hostinger). Login and three tokens come later through a password manager. App setting when ready: API_URL=https://staging.viewrec.com (no /api/v1).

### Built on his side
Login and 2-step, password reset, /me, overview, insights, notifications, testimonials (videos), customers and import, invitations and reminders, leads and replies, posts, accounts, profile, automations, billing and checkout link, gallery, support (text only), workspaces, customer recording (session, video, written).
Not built yet: Media tab, push notifications, groups/calendar/templates/verification/review requests/referrals/video settings/embeds/security/marketing email, lead attachments/edit/delete/calls, support attachments.

### Changes the app needs (his list, in his order of importance)
1. Consent must say where the review can be used: send website, social, marketing, at least one true, asked of the customer (agreed alone returns 422).
2. With an avatar, send audio only (video + avatar is refused 422). Thumbnail with voice is ignored.
3. Use the avatar ids returned with the invite link (not fox/owl; me: avatars not supported). Not limited to Pro.
4. Shared links carry no customer name: if customer is empty, ask for a name and send it as name.
5. Call POST /public/invites/{token}/session before the camera opens; send captureSessionId and captureReport with the video.
6. Check sent and skipped on every send (200 does not mean sent). Reasons: opted_out, recently_contacted, no_contact_details, quiet_hours_waiting (nothing queued, send again later), plan_limit, not_invited, send_failed.
7. Handle null: plays, linkClicks, avgWatchPercent, and monthlyLimit mean "not measured" or "no limit", not 0.
8. Handle new values: billing status none; testimonial status rejected; message status sending/failed; platform threads.
9. Use canCollect to unlock features, not status.
10. Send X-Workspace-Id on every request in another business.
11. Do not refresh tokens after a failed login or 2-step code (also 401).
12. Use Idempotency-Key (new UUID per action) on invitations, messages, replies.

### Differences from our own backend and app (to reconcile)
- Paths: his are /api/v1/... with login at /auth/login; compare with our viewrec-api and the app's ApiRepo; our stand-in can be dropped for his once staging is live.
- Card form: no POST /billing/card. Use GET /billing/checkout-link and open the url in the phone browser (Authorize.Net page), then re-read /billing. Replace the in-app card form.
- Sending rules: sending hours are 11am to 8pm US Eastern; WhatsApp and custom invite text return 422; xlsx import not supported (CSV only, 5,000 rows, dates YYYY-MM-DD).
- Automations: only reminders, reminderCount, gapDays work; channel must be sms_email.
- Accounts: connecting opens redirectUrl in the browser; only Facebook, Instagram, LinkedIn, Threads can post; Google/website/YouTube/TikTok/Pinterest return 422.
- Leads: add decision (share contact details or decline, once only); replies go by email; only sending/sent/failed.
- Plan note: $49 Standard after trial is not offered; afterTrialNote says Pro at $149/month.
- Media (feed, stories, etc.) and push are not his: they stay on our viewrec-api (features.media is false on his side).
- Known website bug: public emails containing the letter s (e.g. sales@) are refused with 422 on profile save. One-line fix, needs approval.
- Still needed from the site owner: create staging in Hostinger, then Hamza runs scripts/staging-api.mjs to record real examples. Email stays off on staging (no 2-step, reset, sent invites, lead replies).

## Added 1 Dec 2026 (later)
- Water effect in Special mode, controlled by the phone's motion sensor (gyroscope): the water moves as the phone tilts and turns. Only in Special mode, off in Light and Dark.
  - Probably the same thing as the earlier note "the weather in the navigation bar should animate with the phone's motion": confirm with the user whether the water is the navigation bar, the whole background, or both.
  - Needs a sensor package (for example sensors_plus), a fallback when a phone has no sensor, and a calm default when the user has "reduce motion" on.
