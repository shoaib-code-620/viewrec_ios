# Tasks broken into phases (1 Dec 2026)

Source: NEXT_DAY_TASKS.md and hamza_api/. The goal is a first launch before the end of December, so the phases are ordered by what a launch needs.

## Phase 1: Backend for the website tools (DONE 1 Dec: src/tools.js, 14 new tests, 43 backend tests pass)
Our own backend (viewrec-api) gets the tools the website API does not have yet, so every screen in the app works against a server.
Endpoints 61 to 94 of MOBILE_API.md: gallery, contact bundles, calendar, review templates, verification, review requests, referrals, video settings, embeds, support chat (text, attachments, edit, delete), security and devices, workspaces, marketing email.
Done when: 12+ backend tests pass and the app's network code reads each one.

## Phase 2: Connect the app to Hamza's real API (waits for staging)
The 12 changes in hamza_api/ViewRec-App-API.md section 2: consent places, avatar audio only, avatars from the link, customer name, session before recording, sent/skipped checks, null values, new status values, canCollect, X-Workspace-Id, no refresh after failed login, Idempotency-Key. Replace the card form with the checkout link.
Blocked on: staging site, test login and tokens.

## Phase 3: Launch core, in the app (1 Dec: embed flow now asks for the website login and shows a lock then Sent; sign-up animation done; request information, request review link and video download still to do). See PROGRESS_REPORT.md
Finish what a first version needs: embed website flow with the booklet and email, "Website" button, request information and request review link, sign-up page animation, content video download.
Done when: the core screens run on staging data on real phones.

## Phase 4: Extra features (after launch if time is short)
Investor dashboard, seller badges (documents only; documents and some jobs; documents, jobs and all five stars), business news and content feed, motion-driven weather icon in the navigation bar, and the water effect in Special mode that follows the phone's gyroscope (Special mode only).

## Phase 5: Release
Apple and Google accounts, privacy policy, store listings, TestFlight and Play internal test, store review, launch.
