# Deening architecture

Updated December 4, 2026.

Deening has three main parts: Flutter on the phone, a FastAPI backend, and a PostgreSQL database. The phone displays the interface; the backend calculates prayer status and manages saved data.

```mermaid
flowchart LR
    A[Flutter app] -->|HTTP requests with login token| B[FastAPI backend]
    B --> C[Prayer-time calculations]
    B <-->|SQLAlchemy| D[(PostgreSQL)]
    B -->|JSON responses| A
```

## Opening the app and choosing a screen

1. Flutter loads its API address and checks the login token stored securely on the phone.
2. The splash screen sends the user to sign-in or home.
3. Before automatically opening a prayer screen, the app requests fresh status from `/api/v1/prayers/status`.
4. The backend uses its current time, the user's saved coordinates, and their timezone to calculate the current prayer. It also checks saved prayer logs.
5. If the current prayer is unmarked and the automatic prompt has not already been shown during this app session, the app opens that prayer screen. Otherwise, it stays on home.

An example status response is:

```json
{
  "date": "2026-11-25",
  "current_prayer": "isha",
  "current_prayer_date": "2026-11-25",
  "current_prayer_marked": false,
  "current_prayer_ends_at": "2026-11-25T23:06:00Z",
  "next_prayer": "fazr",
  "next_prayer_at": "2026-11-25T23:06:00Z",
  "prayers": {
    "fazr": true,
    "zuhr": true,
    "asr": true,
    "maghrib": true,
    "isha": false
  },
  "kaza_prayers": ["fazr"],
  "backfill_from": "2026-11-22"
}
```

The screens are built into the Flutter app. The backend returns data such as `"isha"`, and GoRouter chooses the corresponding screen. The app does not download screen layouts from the server.

While the app is active, status refreshes every minute, on returning to the app, and after successful location updates. Automatically opened prayer screens follow refreshed status. Screens the user deliberately opens remain under their control. The automatic-prompt flag prevents the back button from repeatedly sending the user into a prayer screen.

The calendar `date` and `current_prayer_date` are separate. The five `prayers` flags describe the active prayer day, which can be the previous calendar date before Fajr. `kaza_prayers` lists the active day's prayers that were marked as kaza (see below), and `backfill_from` is the earliest prayer day that can still be marked.

### Prayer windows and the countdown

A prayer's time runs from its start until the next prayer starts, with one exception: Fazr ends at sunrise. Between sunrise and Zuhr no prayer is in progress, so `current_prayer` is null while `next_prayer` is `"zuhr"`. Isha runs until the next Fajr. `prayer_times.get_prayer_window` works this out from the day's schedule, sunrise included.

`current_prayer_ends_at` is when the current prayer's time ends, and `next_prayer_at` is when the next prayer starts, both as UTC instants. Home counts down to them inside the sun's path, in whole minutes rounded down: "34m left to pray" for an unmarked prayer, "1h 5m until Maghrib" once it is marked, and "3h 1m until Zuhr" in the morning, over a morning sky with the sun just risen (`countdown.dart`). When a countdown reaches zero, home fetches the status at once rather than waiting for the minute's refresh.

## Marking a prayer

When the user swipes, the app first fetches fresh status to determine the correct prayer date. It then sends a request like:

```http
POST /api/v1/prayers/log
Authorization: Bearer <access token>
Content-Type: application/json
```

```json
{
  "date": "2026-11-25",
  "prayer": "isha",
  "kaza": false
}
```

The backend:

1. Verifies the access token and login session.
2. Identifies the user from the token, rather than accepting a user ID supplied in the request body.
3. Inserts a prayer log and updates the running total in a database transaction.
4. Returns the saved result.

A database uniqueness rule allows only one record per user, prayer date, and prayer. Repeating the same request does not create duplicate marks or increment the total again.

### On time or kaza, and the backfill window

A prayer can be marked or unmarked for the active prayer day and the 3 days before it (`BACKFILL_DAYS` in `prayer_service.py`). Older days and prayers whose time hasn't started yet are refused with a 400 and a reason, which the app shows as written. Unmarking is held to the same window, so a mark that can't be added back can't be removed. `POST /prayers/log` never changes an existing mark: it returns the stored one with `created: false`.

- The current prayer, marked while its time is in progress, is always saved as prayed on time; `kaza` is ignored for it.
- An earlier prayer is saved as the user says: the app asks "On time" or "Kaza" before logging it. That includes Fazr after sunrise, since the app can't know whether it was prayed before.
- A prayer of the active day is not yet due if it is the next prayer or after it (a next Fazr belongs to the next day): `has_started` in `prayer_service.py`, `hasStarted` in the app.
- Kaza prayers are stored with `is_kaza = true`. They show as marked, faded, but are left out of every count: monthly totals, complete days, streaks and `total_prayed`.

`PrayerStatusEntity.ruleFor` mirrors the backend's rule in the app, so it can ask the question or say a prayer hasn't started without a round trip. The backend still decides.

After success, Flutter invalidates cached prayer status, monthly data, and statistics so they are fetched again, then returns home. If saving fails, the app shows an error. Unmarking uses `/api/v1/prayers/unlog`; it removes the matching entry and decrements the total only when an entry was actually deleted.

## Database storage

| Table | Purpose |
|---|---|
| `users` | Account details, password hash, coordinates, timezone, and recovery information |
| `auth_sessions` | Login sessions, expiration, and revocation |
| `prayer_logs` | Each marked prayer, its prayer date, its actual marking timestamp, and whether it was prayed as kaza (`is_kaza`) |
| `user_stats` | Running total; streak values returned by the API are recalculated from prayer history |

For example, marking Isha at 12:50 AM on November 26, before Fajr, saves:

| Field | Value |
|---|---|
| Prayer | Isha |
| Prayer date | November 25 |
| Marking timestamp | November 26, 12:50 AM local time, stored as UTC |

Before Fajr, all five home cards belong to the previous prayer day. At Fajr, they switch together. Monthly history groups entries by prayer date, not by the time the user tapped.

Monthly totals are calculated from on-time prayer logs. Current and longest streaks are calculated from dates on which all five prayers were prayed on time. Home's monthly total follows the backend's calendar month independently of the month being browsed in Stats.

`/api/v1/prayers/month/detail` returns every marked prayer per day, plus the kaza ones separately, so Stats can fade them:

```json
{
  "days": {"2026-11-25": {"fazr": true, "zuhr": true, "asr": false, "maghrib": true, "isha": true}},
  "kaza": {"2026-11-25": ["maghrib"]}
}
```

The `is_kaza` column comes from the Alembic migration `c7d2e9a4b1f0`; run `alembic upgrade head` before starting a backend with this code.

## Frontend organization

The prayer feature follows this flow:

```text
Screen → Riverpod provider → Use case → Repository → Data source → Dio HTTP client
```

- Screens display data and collect user actions.
- Riverpod providers manage loading, errors, cached responses, and refreshes.
- Use cases represent actions such as logging a prayer or fetching a month.
- Repositories convert API results into domain entities and failures.
- Data sources make HTTP requests through Dio.
- GoRouter handles screen navigation and authentication redirects.

Features are grouped under `frontend/lib/features`, including authentication, prayers, and statistics. Shared infrastructure is under `frontend/lib/core`, and shared visual components are under `frontend/lib/shared`.

Important entry points:

- `frontend/lib/main.dart`: configuration loading, API initialization, and app startup.
- `frontend/lib/app.dart`: routing, lifecycle refreshes, and automatic prayer-screen handling.
- `frontend/lib/features/prayers/ui/providers/prayer_provider.dart`: prayer state and refresh coordination.
- `frontend/lib/features/prayers/ui/widgets/mark_prayer.dart`: fresh-date lookup and the swipe-to-save flow.

## Backend organization

The backend follows this flow:

```text
API route → Authentication and validation → Service → SQLAlchemy → PostgreSQL
```

Routes receive requests, Pydantic schemas validate their shape, services implement business rules, and SQLAlchemy reads or writes database records. Alembic manages database schema migrations.

Important entry points:

- `backend/app/routers/prayers.py`: prayer status, log/unlog, and monthly endpoints.
- `backend/app/core/dependencies.py`: authenticated-user lookup and database-session dependencies.
- `backend/app/services/prayer_service.py`: prayer persistence, status, totals, and streak calculations.
- `backend/app/services/prayer_times.py`: location/timezone-based schedules and active prayer selection.
- `backend/app/models`: database table definitions.

Prayer schedules use the installed `adhanpy` library. Solar schedules are aligned to the requested local date, including international date-line regions. The active prayer is selected using absolute timestamps across adjacent days to handle midnight and daylight-saving transitions.

## Authentication and local storage

Secure storage on the phone holds login tokens and account-specific location preferences. Authenticated API requests carry an access token; the backend checks both the token and its associated database session. Access tokens last 60 minutes; token refresh is handled by the HTTP authentication interceptor. Login, registration, recovery and reset are rate-limited in memory (`backend/app/core/rate_limit.py`). Logout clears the local session and attempts to revoke the corresponding server session.

Riverpod keeps temporary UI data in memory. Permanent prayer history lives in PostgreSQL.

## First-run setup

New accounts finish setup before anything else: a location, a calculation method and an Asr madhab (`frontend/lib/core/location/setup_screen.dart`). `users.setup_completed_at` records it (migration `f2a6c9d1e7b3`), set by `POST /users/setup`, which requires a saved location and a madhab. The prayer status carries `setup_complete`, so the router needs no extra request: a settled status without it sends the user to `/setup`, from the launch redirect or later from the status listener. Background location checks wait until setup is done, so the GPS permission prompt only comes from the setup screen.

## Location handling

The app uses the saved backend location immediately. Automatic location checks run on launch, sign-in, and resume when the last successful check is at least six hours old, or when the device timezone changes. Movement of at least five kilometres, a timezone change, or an explicit refresh triggers a backend update.

Failed checks retain saved settings and apply a retry delay. Coordinates and timezone are saved together. Home menu → Location provides manual refresh and city search through Open-Meteo/GeoNames. Selecting a city pauses automatic location updates for that account on the device until the user switches back to automatic mode.

Location preferences and freshness are stored per account on each device; the account's server coordinates are shared across devices.

Prayer times use the user's calculation method and madhab (`users.calc_method`, `users.madhab`, set with `PUT /users/calculation`). A null or unknown value follows the region, picked from the user's timezone (`regional_calculation` in `prayer_times.py`); Muslim World League with Standard Asr is the fallback. The columns come from migration `e4b8a1c3d2f5`; run `alembic upgrade head` before starting a backend with this code.

Where the sky never gets dark enough for the method's Fajr or Isha angle (far from the equator in summer), `_parameters` uses adhanpy's twilight-angle rule instead of its middle-of-the-night default, which had put Fajr and Isha both at the middle of the night. It changes nothing below about 45 degrees. If the day's times still come out of order (a fixed-interval Isha after the next Fajr, near the Arctic Circle in June), `get_prayer_window` raises, so the status has no current prayer, as in polar day.

## Current limitations

- There is no offline prayer-write queue. Marking a prayer requires reaching the backend.
- Unsupported polar calculations, and days whose times come out of order, return no automatic prayer rather than guessing. The far-north rule (twilight angle) and the polar handling are not yet configurable.
- The on-time window is the prayer's whole time, so Asr counts as on time until Maghrib and Isha until Fajr. Disliked (makruh) times, such as Asr after the sun yellows, are not distinguished.
- Auth rate limits are kept in memory per backend process, so they assume a single process.
- Updating Flutter source requires rebuilding and installing the app. Restarting the backend alone does not update an installed app's screens or routing logic.
