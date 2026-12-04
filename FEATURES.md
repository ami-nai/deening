# Deening — Feature Status

Last updated: 2026-11-20

This document tracks what is implemented, what is partially implemented, and what remains.

## Status Legend

| Status | Meaning |
|---|---|
| `DONE` | Implemented and verified by tests or manual checks. |
| `PARTIAL` | Some implementation exists, but the feature is incomplete or verification is pending. |
| `TODO` | Not implemented. |
| `BUG` | Known defect or mismatch that needs fixing. |

## Feature Summary

| Feature | Backend | Frontend | Overall |
|---|---|---|---|
| Authentication core (register, login, refresh, `/me`) | `DONE` | `DONE` | `DONE` |
| Session lifecycle and token refresh | `DONE` | `PARTIAL` | `PARTIAL` |
| Password recovery and reset | `DONE` | `PARTIAL` | `PARTIAL` |
| Prayer log/unlog | `DONE` | `DONE` | `DONE` |
| Monthly prayer data and daily status | `DONE` | `DONE` | `DONE` |
| Prayer screens and swipe-to-mark | N/A | `DONE` | `DONE` |
| Home dashboard | N/A | `PARTIAL` | `PARTIAL` |
| Prayer times and current-prayer detection | `DONE` | `PARTIAL` | `PARTIAL` |
| Location and timezone sync | `DONE` | `PARTIAL` | `PARTIAL` |
| Statistics and streaks | `DONE` | `PARTIAL` | `PARTIAL` |
| Tiers and leaderboard | `TODO` | `TODO` | `TODO` |
| Profile and settings | `TODO` | `TODO` | `TODO` |
| Notifications and reminders | `TODO` | `TODO` | `TODO` |
| Offline support | `TODO` | `TODO` | `TODO` |
| Backend tests and CI | `PARTIAL` | `PARTIAL` | `PARTIAL` |

## Authentication and Session

### Done

- Backend registration, login, refresh, and `/auth/me` endpoints.
- Access and refresh JWTs.
- Passwords hashed with bcrypt.
- Flutter login and registration screens with validation.
- Sign-in accepts a username or registered email in one field; email lookup ignores case and trims surrounding spaces.
- Tokens stored with `flutter_secure_storage`.
- Access token attached to API requests automatically.
- `401` handling now refreshes the token before requests fail.
- Concurrent `401`s share one refresh request.
- Original request is retried once after a successful refresh.
- Refresh failure clears stored tokens and redirects to `/login`.
- Refresh endpoint validates that the user exists and is active.
- Backend refresh verified: valid token returns `200`, invalid token returns `401`.

### Partial

- Recovery UI now supports requesting/resending a code, resetting a password, and displaying errors. Live email delivery verification remains pending.
- Recovery and reset use the existing auth repository from the recovery form.
- Auth state is not restored into `AuthNotifier` on app launch; the router only checks whether a token exists.
- Home now has a logout button with confirmation, duplicate-submit protection, and storage-error retry. Logout clears session keys and user caches, replaces protected navigation, and revokes the current server session when reachable. Offline logout clears this device and reports that server revocation was not confirmed.
- Frontend refresh behavior is implemented and `flutter analyze` is clean, but end-to-end device verification with a forced expiry is still pending.

### Pending

- Verify recovery and reset on a device with a configured email sender.
- Load the current user on startup.
- Registration and reset require 8 characters; login accepts any nonempty password, matching the backend.
- Server sessions are revocable per login; access and refresh requests validate session state. Password reset revokes all sessions. Refresh-token rotation/reuse detection remains pending.

### Bugs and gaps

- Recovery emails now use the requested recipient.
- The email sender now uses `EMAIL_FROM`; configure an authorized sender for live delivery.
- No rate limiting on login, registration, or recovery.

### Key files

- `backend/app/routers/auth.py`
- `backend/app/services/auth_service.py`
- `backend/app/core/security.py`
- `backend/app/core/email.py`
- `frontend/lib/core/api/api_client.dart`
- `frontend/lib/core/api/interceptors/auth_interceptor.dart`
- `frontend/lib/core/api/session_events.dart`
- `frontend/lib/features/auth/`
- `frontend/lib/app.dart`

## Prayer Tracking

### Done

- Log a prayer for a date.
- Unlog a prayer for a date.
- One row per user, date, and prayer enforced by a unique constraint.
- Monthly prayer counts.
- Per-day, per-prayer month detail.
- Today's prayer status.
- Prayer screens for Fazr, Zuhr, Asr, Maghrib, and Isha.
- Swipe-to-mark interaction.
- Prayer grid screen with previous/next month navigation.
- Backend stats and month detail verified with `200` responses.

### Partial

- Home has a monthly progress gauge, current streak, prayer cards, and logout menu. Its count follows the backend current month independently of the Stats selection.
- Prayer grid screen can only log/unlog Fazr for today; other marking happens through the individual prayer screens.
- Logging and unlogging now invalidate monthly counts, month detail, daily status, and stats. Counts are refetched so duplicate requests cannot inflate the local count.
- `daily_prayer_row.dart` and `prayer_grid_widget.dart` are empty placeholder files.

### Pending

- Full home dashboard with today's prayer state and progress.
- Better empty states for months with no logs.
- Optional: edit or backfill prayers from the month grid.

### Key files

- `backend/app/routers/prayers.py`
- `backend/app/services/prayer_service.py`
- `backend/app/models/prayer_log.py`
- `frontend/lib/features/prayers/`
- `frontend/lib/features/prayers/ui/providers/prayer_provider.dart`

## Prayer Times and Location

### Done

- Prayer times calculated with `adhanpy`.
- Current prayer window calculated from location and timezone.
- Today's status includes the current prayer.
- Users can store latitude, longitude, and timezone.
- App syncs GPS location and timezone after the first frame and after sign-in. Location acquisition is bounded and never delays startup.
- Router can redirect to the current prayer screen once per session.

### Partial

- Location sync is best-effort and silently fails.
- No in-app UI to grant permission, retry, or manually set location.
- No manual timezone fallback.
- Current-prayer redirect only runs for `/home` and only once per app session.

### Pending

- Location permission and error handling UI.
- Manual location/timezone settings.
- Retry control for failed location sync.
- Optional: prayer-time display on the home screen.

### Key files

- `backend/app/services/prayer_times.py`
- `backend/app/routers/users.py`
- `backend/app/schemas/user.py`
- `frontend/lib/core/location/location_service.dart`
- `frontend/lib/main.dart`

## Statistics and Streaks

### Done

- `/api/v1/stats` returns total prayed, current streak, and longest streak.
- Streaks are calculated from completed days.
- Stats screen shows total prayers, a progress bar, and a monthly prayer grid.
- Month detail API feeds the calendar grid.
- `user_stats` table and total-prayed index exist.
- Stats endpoint verified with `200`.

### Partial

- Stats screen displays only total prayers; current and longest streaks are fetched but not shown.
- Stats supports month navigation and a month/year picker.
- Stats offers prayer-grid and level views for the selected month.
- Statistics now invalidate after logging or unlogging.
- Error and loading states are minimal.

### Pending

- Display current and longest streak.
- Add month navigation to the stats screen.
- Add empty, error, and retry states.
- Leaderboard endpoint and UI.
- Tier calculation and display. `TierBadge`, tier names, and thresholds exist but are unused.

### Key files

- `backend/app/routers/stats.py`
- `backend/app/services/prayer_service.py`
- `backend/app/models/user_stats.py`
- `frontend/lib/features/stats/`
- `frontend/lib/shared/widgets/tier_badge.dart`
- `frontend/lib/core/constants/app_constants.dart`

## Profile and Settings

### Status

`TODO`

### Pending

- Profile screen with username and account information.
- Manual location and timezone settings.
- Email management and verification.
- Notification preferences.
- Account deletion.
- App theme and general settings.

## Notifications and Offline Support

### Status

`TODO`

### Pending

- Prayer reminders and local notifications.
- Notification permission flow.
- Offline caching for prayer logs and stats.
- Background sync and conflict handling.
- Redis/Celery is present in backend dependencies, but no background tasks use it yet.

## Infrastructure, Testing, and Developer Setup

### Done

- FastAPI backend with PostgreSQL.
- SQLAlchemy async models and Alembic migrations.
- Flutter app with Riverpod, GoRouter, Dio, and secure storage.
- Android internet, location, and cleartext HTTP permissions.
- Python 3.10 compatibility for prayer enums.
- Backend virtual environment rebuilt under Python 3.11.
- Backend compiles successfully with `python -m compileall`.
- Flutter analyzer passes for the auth and API files changed in the latest work.
- Flutter test suite passes: 4 tests.

### Partial

- API base URL is configured in `frontend/.env` and must match the machine's current LAN IP for physical devices.
- The app does not currently read `--dart-define=BASEURL=...`; it only reads the `.env` asset.
- Backend tests are missing.
- Frontend tests cover only a small part of the app.
- Documentation is partly stale. `FLUTTER_SETUP.md` still describes prayers and stats as stubs.
- CORS allows all origins.
- No CI pipeline.
- No Docker or deployment setup.

### Pending

- Backend unit and integration tests.
- Frontend tests for auth refresh, interceptors, and prayer flows.
- CI for formatting, analysis, tests, and migrations.
- Docker/deployment configuration.
- Stable base URL configuration, such as `adb reverse` or `--dart-define` support.
- Update the README files to reflect the current feature set.
- Optional: environment-specific configuration for CORS and API hosts.

## Recently Completed

- Replaced `enum.StrEnum` with a Python 3.10-compatible `str, Enum`.
- Recreated the backend virtual environment after it was moved from its original path.
- Diagnosed and fixed physical-device API connectivity issues caused by a stale LAN IP.
- Fixed `AuthInterceptor` ordering so refresh runs before error mapping.
- Added single-flight refresh so concurrent requests share one refresh.
- Added retry-once behavior after a successful refresh.
- Added session-expiry handling that clears tokens and redirects to login.
- Fixed `/auth/refresh` so it returns `username` and validates the user.
- Verified backend refresh, stats, and month detail endpoints.
- Verified `flutter analyze` and `flutter test`.

## Prioritized Next Steps

### P0 — Fix critical gaps

1. Verify recovery email delivery with the configured sender.
2. Verify logout on a physical device after rebuilding the app.

### P1 — Complete the core experience

1. Replace the placeholder home screen with a real dashboard.
2. Show current and longest streaks on the stats screen.
3. Add month navigation to the stats screen.
4. Add better loading, empty, error, and retry states.

### P2 — Expand the product

1. Profile and settings screens.
2. Tier calculation and leaderboard.
3. Prayer reminders and notifications.
4. Offline caching and background sync.
5. Backend and frontend test coverage.
6. CI and deployment configuration.

## Verification Commands

```bash
# Backend compile check
cd backend
./venv/bin/python -m compileall -q app

# Frontend analysis
cd frontend
flutter analyze

# Frontend tests
flutter test

# Backend health
curl http://127.0.0.1:8000/health

# Refresh a token (replace TOKEN with a valid refresh token)
curl -X POST http://127.0.0.1:8000/api/v1/auth/refresh \
  -H 'Content-Type: application/json' \
  -d '{"refresh_token":"TOKEN"}'

# Stats with a valid access token
curl http://127.0.0.1:8000/api/v1/stats \
  -H 'Authorization: Bearer ACCESS_TOKEN'
```

## Environment Notes

- Physical Android/iOS devices must be on the same network as the backend machine.
- The backend must bind to `0.0.0.0` for physical devices:
  `uvicorn app.main:app --reload --host 0.0.0.0 --port 8000`.
- `frontend/.env` must contain the current LAN IP, for example:
  `BASEURL='http://192.168.0.111:8000'`.
- For USB-connected Android, `adb reverse tcp:8000 tcp:8000` with
  `BASEURL='http://127.0.0.1:8000'` avoids changing LAN IPs.
- LAN IPs can change when switching networks; re-check with `ip -4 addr`.

## Logout rollout (2026-11-18)

- Migration `a391ef42b780` creates `auth_sessions`; apply it before deploying the updated backend.
- Tokens issued before this change have no session ID and require a fresh login.
- `POST /api/v1/auth/logout` takes `refresh_token` and returns idempotent `204`.
- Logout revokes only the current login; other devices remain signed in.
- Client session writes are serialized and versioned so delayed refresh/login responses cannot restore a logged-out session.
- Offline logout cannot revoke tokens on the server; server sessions remain valid until expiry or later revocation. The app reports this explicitly.
- Rebuild/reinstall the Flutter app to receive the homepage button.

## Review fixes (2026-11-20)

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
