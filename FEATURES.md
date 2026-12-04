# Deening — Feature Status

Last updated: 2026-12-04

This document tracks what is implemented, what is partially implemented, and what remains. See `ARCHITECTURE.md` for how the pieces fit together.

## Status Legend

| Status | Meaning |
|---|---|
| `DONE` | Implemented and verified by tests or manual checks. |
| `PARTIAL` | Some implementation exists, but the feature is incomplete or verification is pending. |
| `TODO` | Not implemented. |

## Feature Summary

| Feature | Backend | Frontend | Overall |
|---|---|---|---|
| Authentication core (register, login, refresh, logout, `/me`) | `DONE` | `DONE` | `DONE` |
| Session lifecycle and token refresh | `DONE` | `PARTIAL` | `PARTIAL` |
| Auth rate limiting | `DONE` | N/A | `DONE` |
| Password recovery and reset | `DONE` | `PARTIAL` | `PARTIAL` |
| Prayer log/unlog | `DONE` | `DONE` | `DONE` |
| Monthly prayer data and daily status | `DONE` | `DONE` | `DONE` |
| Prayer screens and swipe-to-mark | N/A | `DONE` | `DONE` |
| Home dashboard | N/A | `DONE` | `DONE` |
| Prayer times and current-prayer detection | `DONE` | `DONE` | `DONE` |
| Location and timezone sync | `DONE` | `DONE` | `DONE` |
| Statistics and streaks | `DONE` | `PARTIAL` | `PARTIAL` |
| Tiers and leaderboard | `TODO` | `TODO` | `TODO` |
| Profile and settings | `TODO` | `TODO` | `TODO` |
| Notifications and reminders | `TODO` | `TODO` | `TODO` |
| Offline support | `TODO` | `TODO` | `TODO` |
| Tests | `PARTIAL` | `PARTIAL` | `PARTIAL` |
| CI | `TODO` | `TODO` | `TODO` |
| Deployment | `PARTIAL` | `PARTIAL` | `PARTIAL` |

## Authentication and Session

### Done

- Registration, login, refresh, logout and `/auth/me` endpoints.
- Sign-in accepts a username or registered email in one field; email lookup ignores case and surrounding spaces.
- Passwords hashed with bcrypt. Registration and reset require 8 characters.
- Access tokens last 60 minutes and refresh tokens 90 days. Every request also checks the server-side login session, so logout and password reset take effect immediately.
- Logout revokes only the current login; password reset revokes all of the user's sessions.
- Flutter stores tokens in `flutter_secure_storage`, attaches the access token, refreshes on `401` (one shared refresh for concurrent requests, retry once), and returns to `/login` when refresh fails.
- Rate limits on login, registration, recovery and reset (see below).
- Recovery codes are generated with `secrets` and compared in constant time.

### Rate limits

Counted in memory per backend process (`backend/app/core/rate_limit.py`). Over the limit, the API returns `429` with a `Retry-After` header. The app shows "Too many attempts. Please wait a few minutes and try again."

| Endpoint | Per client IP | Per account / email |
|---|---|---|
| `POST /auth/login` | 30 per 15 min | 10 failed logins per 15 min |
| `POST /auth/register` | 10 per hour | — |
| `POST /auth/recover` | 10 per hour | 3 emails per 15 min |
| `POST /auth/reset` | 30 per 15 min | 5 wrong codes per 15 min |

### Partial / pending

- Live recovery-email delivery has not been verified on a device with a configured sender.
- Auth state is not restored into `AuthNotifier` on launch; the router only checks whether a token exists. `getMe()` exists in the repository but nothing calls it.
- Refresh-token rotation and reuse detection.
- Rate limits are per process. Move them to Redis before running several workers or replicas.

### Key files

- `backend/app/routers/auth.py`, `backend/app/services/auth_service.py`, `backend/app/services/session_service.py`
- `backend/app/core/security.py`, `backend/app/core/rate_limit.py`, `backend/app/core/email.py`
- `frontend/lib/core/api/interceptors/auth_interceptor.dart`, `frontend/lib/core/api/session_events.dart`
- `frontend/lib/features/auth/`

## Prayer Tracking

### Done

- Log and unlog a prayer for a prayer date; one row per user, date and prayer (unique constraint), so repeats are harmless.
- Monthly counts, per-day month detail and daily status with the current prayer.
- One parameterized `PrayerScreen` serves `/fazr`, `/zuhr`, `/asr`, `/maghrib` and `/isha`; per-prayer colours, icon and Isha's stars live in `PrayerScreenTheme`.
- Swipe-to-mark fetches fresh status first so the correct prayer date is used (Isha after midnight belongs to the previous day).
- Home dashboard: monthly progress gauge, current streak, five prayer cards for the active prayer day, menu with Location and logout.
- Logging and unlogging invalidate status, monthly data and stats.

### Pending

- Better empty states for months with no logs.
- Optional: edit or backfill prayers from the month grid. The `/prayers` grid screen can still only log/unlog today's Fazr.

### Key files

- `backend/app/routers/prayers.py`, `backend/app/services/prayer_service.py`, `backend/app/models/prayer_log.py`
- `frontend/lib/features/prayers/ui/screens/prayer_screen.dart`, `home_screen.dart`
- `frontend/lib/features/prayers/ui/widgets/` (`home_header.dart`, `month_gauge.dart`, `home_prayer_cards.dart`, `mark_prayer.dart`, `swipe_to_mark.dart`)
- `frontend/lib/features/prayers/ui/providers/prayer_provider.dart`

## Prayer Times and Location

### Done

- Prayer times from `adhanpy` (Muslim World League), aligned to the local date, including date-line regions, DST and polar cases.
- Automatic GPS checks on launch, sign-in and resume when the last check is 6+ hours old or the timezone changed; updates on 5 km movement or timezone change.
- Home menu → Location: explicit refresh and city search (Open-Meteo/GeoNames); manual city pauses automatic updates.
- Failed checks keep saved settings and retry after 15 minutes.
- The app opens the current prayer's screen once per session if it is unmarked.

### Pending

- Selectable calculation method and madhab.
- Configurable polar estimation rule.
- Optional: prayer-time display on the home screen.

### Key files

- `backend/app/services/prayer_times.py`, `backend/app/routers/users.py`
- `frontend/lib/core/location/`

## Statistics and Streaks

### Done

- `/api/v1/stats` returns total prayed, current streak and longest streak (streaks recomputed from fully completed days).
- Stats screen: month navigation, month/year picker, progress bar, and a per-day grid with a prayer-dot view and a level view.
- Home shows the current streak.

### Pending

- Show the longest streak (fetched but not displayed anywhere).
- Error and retry states on Stats (errors are shown as plain text).
- Tier calculation and display. `TierBadge`, tier names and thresholds exist but are unused.
- Leaderboard endpoint and UI (`user_stats.total_prayed` is already indexed for it).

### Key files

- `backend/app/routers/stats.py`, `backend/app/models/user_stats.py`
- `frontend/lib/features/stats/ui/screens/stats_screen.dart`
- `frontend/lib/features/stats/ui/widgets/` (`stats_header.dart`, `month_picker_dialog.dart`, `month_calendar_grid.dart`)
- `frontend/lib/shared/widgets/tier_badge.dart`, `frontend/lib/core/constants/app_constants.dart`

## Profile and Settings — `TODO`

- Profile screen with username and account information.
- Email management and verification.
- Notification preferences.
- Account deletion.
- App theme and general settings.

## Notifications and Offline Support — `TODO`

- Prayer reminders and local notifications, with a permission flow.
- Offline caching for prayer logs and stats; an offline write queue with sync.
- Celery and Redis are kept in the backend dependencies for these background jobs. Nothing uses them yet, so `REDIS_URL` is optional.

## Infrastructure, Testing, and Developer Setup

### Done

- FastAPI + PostgreSQL with async SQLAlchemy and Alembic migrations.
- Flutter app with Riverpod, GoRouter, Dio and secure storage.
- Backend Dockerfile and deployment guide (`backend/DEPLOYMENT.md`).
- API base URL from `--dart-define=BASEURL=...`, falling back to `frontend/.env`.
- CORS is configured with `CORS_ORIGINS`; development allows any origin, other environments allow none unless listed.
- Backend tests (`backend/tests`): sessions/logout, login identifiers, rate limits, locations, prayer dates across regions and DST, recovery email.
- Frontend tests (`frontend/test`): auth flow, logout, location screen and sync, prayer provider, routing review fixes.

### Pending

- CI for formatting, analysis, tests and migrations.
- A hosted deployment (account, hostname, database) and device verification against it.
- More frontend coverage (interceptor refresh, Stats).

## Verification Commands

```bash
# Backend tests (from backend/, with DATABASE_URL, SECRET_KEY and RESEND_API_KEY set;
# the tests use in-memory SQLite and do not connect to PostgreSQL)
python -m unittest tests.test_auth_sessions tests.test_locations tests.test_prayer_dates \
  tests.test_recovery_email tests.test_rate_limit

# Frontend analysis and tests
cd frontend
flutter analyze
flutter test

# Backend health
curl http://127.0.0.1:8000/health
```

## Environment Notes

- Physical devices must reach the backend: same network with the backend bound to `0.0.0.0`
  (`uvicorn app.main:app --reload --host 0.0.0.0 --port 8000`), or `adb reverse tcp:8000 tcp:8000`
  with `BASEURL='http://127.0.0.1:8000'`.
- LAN IPs change between networks; update `frontend/.env` or pass `--dart-define=BASEURL=...`.

## Change Log

### Cleanup and hardening (2026-12-04)

- Merged the five prayer screens into one `PrayerScreen`; routes and visuals are unchanged.
- Split `home_screen.dart` and `stats_screen.dart` into widget files; removed empty placeholder widgets.
- Added in-memory rate limits on login, registration, recovery and reset.
- Access tokens now last 60 minutes (was 7 days); the app refreshes them automatically.
- CORS origins are configurable; production allows none by default.
- `REDIS_URL` is optional.
- Recovery codes use `secrets` and constant-time comparison.

### Logout rollout (2026-11-18)

- Migration `a391ef42b780` creates `auth_sessions`; apply it before deploying the updated backend.
- Tokens issued before this change have no session ID and require a fresh login.
- `POST /api/v1/auth/logout` takes `refresh_token` and returns idempotent `204`.
- Logout revokes only the current login; other devices remain signed in.
- Client session writes are serialized and versioned so delayed refresh/login responses cannot restore a logged-out session.
- Offline logout cannot revoke tokens on the server; server sessions remain valid until expiry or later revocation. The app reports this explicitly.
- Rebuild/reinstall the Flutter app to receive the homepage button.

### Review fixes (2026-11-20)

- Prayer marking fetches the backend date immediately before writing and returns home safely even from a root/redirected prayer route.
- Foreground status refresh runs every minute and on app resume; timers stop while the app is inactive.
- The home monthly total is independent of lifetime stats and the month selected in Stats.
- Registration validates through the Form and displays backend failures with retry support.
- Location sync runs after rendering, with bounded GPS acquisition, and refreshes prayer status after a successful update.

### After-midnight Isha date correction (2026-11-21)

- Before Fajr, active Isha marking and the automatic prompt use the previous local prayer date and its marked status. Calendar history and monthly totals retain calendar dates.
- The actual marking timestamp remains separate; existing saved logs are not rewritten. No date label is added to the prayer screen.

- Follow-up: all five home cards and their marking actions share the active prayer day, switching together at Fajr. Before Fajr, Fajr/Zuhr/Asr/Maghrib also show and mark the previous day.

### Location refresh and manual city (2026-11-21)

- Saved server location remains available immediately at startup. Automatic GPS checks run on launch/sign-in/resume when the last successful check is at least six hours old, or the device timezone changed.
- Changes of at least 5 km, timezone changes, and explicit refreshes update the backend. Failed checks retain the saved location and back off for 15 minutes; automatic retries do not repeatedly request permission.
- Home menu → Location offers an explicit refresh and city search. Manual city selection persists per account on this device and pauses automatic updates until the user chooses automatic location again.
- Coordinates and timezone update together. Backend timezone validation rejects unknown IANA names. No background location tracking or new device permissions were added.
- City search requires internet and uses Open-Meteo/GeoNames. GPS refresh and search failures remain retryable without clearing saved settings.

### Prayer routing and regional date boundaries (2026-11-25)

- Automatic entry fetches fresh prayer status. Automatically opened prayer screens follow refreshed status after resume, periodic refresh, and location updates; manually chosen screens remain untouched.
- Solar schedules align to the requested local date near the international date line. Active prayers are selected by absolute timestamps across adjacent days, preserving DST and after-midnight prayer dates.
- Unsupported polar calculations return no automatic prayer instead of guessing or breaking history. The calculation method remains Muslim World League; local authority/madhab settings and polar estimation rules are not yet configurable.
- Regression coverage includes Dhaka, New York, London, Sydney, Kathmandu, Kiritimati and Apia, exact prayer starts, Fajr rollover and DST dates.
