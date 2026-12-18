# Publishing Deening (Android first)

What is needed before this version can go to the Play Store. Checked on 2026-12-18 against the code on branch `cleanup-and-auth-hardening`.

**Where things stand:** the code works (all tests pass, and a release APK builds), but the items below are still open. "You" marks decisions, accounts and content only the owner can provide; "Code" marks changes to make in this repository.

## 1. Accounts and decisions (You)

- [x] **Google Play developer account.** Done.
- [ ] **Hosting:** create free accounts on Render (API) and Neon (database); neither needs a card. Setup is in section 3.
- [ ] **A domain** (about US$10 a year, paid by card). It is needed for the email sender, and is nice to have for the privacy policy and account-deletion pages. The API can use Render's free `.onrender.com` address without one.
- [ ] **Email sender.** Verify the domain in Resend, then pick a sender such as `no-reply@yourdomain`. Resend cannot send from a Gmail address. Until this is done, password-recovery emails won't send; everything else works.
- [ ] **Card.** The free setup needs none. A domain, or a paid upgrade later, does. If you use someone else's card, get their agreement for each payment, and avoid attaching it to services that bill monthly. An international debit card or virtual prepaid card in your own name, from your bank, is the long-term answer.
- [ ] **City search licence.** Open-Meteo's free geocoding is for non-commercial use. Check whether a donation-funded app counts; if not, take their paid plan and set `GEOCODING_URL` and `GEOCODING_API_KEY`. Only city search depends on it; GPS location does not.
- [ ] **App icon:** artwork for the launcher icon and the 512×512 Play Store icon.
- [ ] **Confirm the permanent app ID.** Proposed: `com.anilondevs.deening`. It can never change once published.

## 2. App changes (Code)

- [ ] Set the app ID to the confirmed value: `applicationId` in `frontend/android/app/build.gradle.kts`, and the iOS bundle ID. Today both are `com.example.frontend`, which the Play Store rejects.
- [ ] Rename the app to "Deening": `android:label` in `AndroidManifest.xml` (now "frontend") and `CFBundleDisplayName` in `ios/Runner/Info.plist` (now "Frontend").
- [ ] Replace the default Flutter launcher icon.
- [ ] Release signing: create an upload key (You keep it safe and backed up; losing it blocks future updates), then read it from an untracked `android/key.properties` in `build.gradle.kts`. Release builds are signed with the debug key today.
- [ ] Allow plain HTTP only in debug builds. Move `android:usesCleartextTraffic="true"` out of the main manifest, so release builds use HTTPS only.
- [ ] **Account deletion** (required by Google Play for apps with sign-up):
  - a backend endpoint that deletes the account and all its data;
  - a "Delete account" action in the app;
  - a public web page where someone can request deletion without the app.
- [ ] Remove the personal email address used as the default `EMAIL_FROM` in `backend/app/core/config.py`; make it an environment value only.
- [ ] Optional: read the version from `pubspec.yaml` (`version: 1.0.0+1`) and increase the number after `+` for every upload.

## 3. Deploy the backend (free: Render + Neon)

General rules are in `backend/DEPLOYMENT.md`. This is the free setup, which needs no card. Free plans change; check each provider's pricing page when signing up.

**Before you start:** merge `cleanup-and-auth-hardening` into `main` on GitHub. Render deploys `main`, and redeploys by itself whenever `backend/` changes there.

**Step 1. Database: Neon (free plan)**

- [ ] Sign up at neon.com (no card). Create a project in **AWS Asia Pacific (Singapore)**, close to the users in Bangladesh and to the Render region.
- [ ] On the dashboard, click **Connect**, turn **Connection pooling off**, and copy the connection string. It looks like `postgresql://...neon.tech/neondb?sslmode=require&channel_binding=require`. Paste it as is: the backend converts it for both of its database drivers. Don't use the pooled string (its host contains `-pooler`); the backend's driver has trouble with it.
- [ ] Limits: about 0.5–1 GB of storage. The database pauses after 5 idle minutes, and the first query after that takes about a second longer.

**Step 2. API: Render (free web service)**

- [ ] Sign up at render.com with GitHub, and give Render access to the `deening` repository.
- [ ] **New > Blueprint**, pick the repository. Render reads `render.yaml` from the repository root, which sets up `deening-api` for you:
  - free plan, Singapore;
  - built from `backend/Dockerfile`;
  - health check `/health`;
  - a generated `SECRET_KEY`;
  - `ENVIRONMENT=production`;
  - `FORWARDED_ALLOW_IPS=*`, because only Render's proxy reaches the server;
  - `RUN_MIGRATIONS=true`, so the database is upgraded each time the server starts.
- [ ] When it asks for `DATABASE_URL`, paste the Neon string from step 1. Then apply.
- [ ] Wait for the deploy to show **Live**. The log should show `alembic` upgrading the database, then Uvicorn starting. If it fails, the log says why (usually a mistyped `DATABASE_URL`).
- [ ] Open `https://deening-api.onrender.com/health` in a browser (Render shows the exact address); it should say `{"status":"ok"}`.

**Step 3. Keep it awake**

- [ ] Free services shut down after 15 minutes without requests, and the next request waits about a minute, which looks broken in the app. Sign up at cron-job.org (free, no card) and add a job that opens the `/health` address every 10 minutes.
- [ ] **Hours:** the free plan gives 750 hours a month, and running non-stop uses about 744. That covers this one service only; a second free service would run out the hours and suspend both until the next month.

**Step 4. Check from a phone**

- [ ] Build the app against the server: `flutter run --release --dart-define=BASEURL=https://deening-api.onrender.com` (with your service's address). On mobile data, not Wi-Fi: register, finish setup, mark a prayer, open Stats.

**Later**

- [ ] **Email:** once a domain is verified in Resend, add `RESEND_API_KEY` and `EMAIL_FROM` under the service's **Environment** in Render. Until then, password recovery says "Password recovery by email isn't available yet." and everything else works.
- [ ] **Backups:** Neon's free plan can only restore the last 6 hours. Run your own `pg_dump` regularly (at least weekly), keep copies off Neon, and test one restore.
- [ ] Render runs a single instance, which the in-memory login limits need. Don't scale it up.
- [ ] **Do not use Render's free database:** it is deleted after 30 days and has no backups.

## 4. Build the release

```sh
cd frontend
flutter build appbundle --release --dart-define=BASEURL=https://YOUR-SERVICE.onrender.com
```

`BASEURL` is the server's HTTPS origin, without `/api/v1`. Without it the app falls back to `.env`, which points at the development PC. The Play Store takes the `.aab` file from `build/app/outputs/bundle/release/`.

## 5. Play Console (You)

- [ ] **Store listing:**
  - app name;
  - short description (up to 80 characters) and full description;
  - 512×512 icon and a 1024×500 feature graphic;
  - at least 2 phone screenshots.
- [ ] **Privacy policy URL.** The policy must say what is collected (username, email, location coordinates and timezone, prayer marks), why, where it is stored, and how to delete it.
- [ ] **Account deletion URL:** the web page from section 2.
- [ ] Without a domain, both pages can be hosted free on GitHub Pages (no card), at an address like `https://<github-username>.github.io/deening/privacy`.
- [ ] **Data safety form:**
  - collected: email, approximate and precise location, app activity (prayer marks);
  - encrypted in transit;
  - users can request deletion;
  - nothing is shared with third parties. City search sends only the typed city name to the geocoding service.
- [ ] **App access:** sign-in is required, so give reviewers a test account with setup already done.
- [ ] Content rating questionnaire, target audience, and ads declaration (no ads).
- [ ] **Closed test first.** New personal developer accounts must run a closed test with at least 12 testers for 14 days before they can publish to production. The early users in Bangladesh can be these testers.

Play Console rules change from time to time; check the current requirements when filling these in.

## 6. Before going public

- [ ] Test the release build on a few real phones, including older and smaller ones: sign-up, setup, marking, kaza, stats, location change, recovery email.
- [ ] Compare the prayer times shown on the Location page with a local mosque timetable in the first users' cities.

## Later: iOS

Not needed for the Android launch. When it's time:

- an Apple Developer account (US$99 a year);
- the bundle ID and app name from section 2;
- location permission text in `Info.plist` (`NSLocationWhenInUseUsageDescription`). It is missing today; iOS refuses the location request without it;
- in-app account deletion, which Apple also requires.

## Known limits that do not block publishing

- Marking a prayer needs an internet connection; there is no offline queue.
- No prayer reminders or notifications yet.
- No profile or settings screen yet, apart from Location.
