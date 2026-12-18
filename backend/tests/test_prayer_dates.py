import unittest
from datetime import date, datetime, timedelta
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock, patch
from zoneinfo import ZoneInfo
from app.services import prayer_service, prayer_times
from app.schemas.prayer import PrayerStatusResponse

TZ = ZoneInfo('Asia/Dhaka')

def times(lat, lon, day, tz, calculation=None):
    # Fazr 5:00, sunrise 6:00, Zuhr 12:00, Asr 15:00, Maghrib 18:00, Isha 19:00.
    names = ['fazr', prayer_times.SUNRISE, 'zuhr', 'asr', 'maghrib', 'isha']
    return {name: datetime(day.year, day.month, day.day, hour, tzinfo=TZ)
            for name, hour in zip(names, [5, 6, 12, 15, 18, 19])}

class PrayerDateTests(unittest.IsolatedAsyncioTestCase):
    def test_midnight_fajr_and_calendar_boundaries(self):
        with patch.object(prayer_times, 'get_day_schedule', side_effect=times):
            for day in [date(2026, 11, 21), date(2026, 12, 1), date(2027, 1, 1)]:
                for hour, minute, prayer, expected in [
                    (0, 50, 'isha', day - timedelta(days=1)),
                    (4, 59, 'isha', day - timedelta(days=1)),
                    (5, 0, 'fazr', day), (5, 59, 'fazr', day),
                    # Fazr's time ends at sunrise; nothing is due until Zuhr.
                    (6, 0, None, day), (11, 59, None, day), (12, 0, 'zuhr', day),
                    (19, 0, 'isha', day), (23, 59, 'isha', day),
                ]:
                    with self.subTest(day=day, hour=hour):
                        now = datetime(day.year, day.month, day.day, hour, minute, tzinfo=TZ)
                        self.assertEqual(prayer_times.get_current_prayer_context(23, 90, now, 'Asia/Dhaka'), (prayer, expected))

    def test_window_ends_and_next_prayer(self):
        day = date(2026, 12, 12)
        at = lambda d, hour: datetime(d.year, d.month, d.day, hour, tzinfo=TZ)
        nxt = day + timedelta(days=1)
        with patch.object(prayer_times, 'get_day_schedule', side_effect=times):
            for now, prayer, ends, next_prayer, next_at in [
                (at(day, 5), 'fazr', at(day, 6), 'zuhr', at(day, 12)),
                (at(day, 9), None, None, 'zuhr', at(day, 12)),
                (at(day, 16), 'asr', at(day, 18), 'maghrib', at(day, 18)),
                (at(day, 20), 'isha', at(nxt, 5), 'fazr', at(nxt, 5)),
                (datetime(2026, 12, 13, 1, tzinfo=TZ), 'isha', at(nxt, 5), 'fazr', at(nxt, 5)),
            ]:
                with self.subTest(now=now):
                    window = prayer_times.get_prayer_window(23, 90, now, 'Asia/Dhaka')
                    self.assertEqual(window.prayer, prayer)
                    self.assertEqual(window.ends_at, ends)
                    self.assertEqual(window.next_prayer, next_prayer)
                    self.assertEqual(window.next_at, next_at)
                    if ends is not None:
                        self.assertEqual(window.ends_at.utcoffset(), timedelta(0))

    async def test_status_carries_the_countdown(self):
        user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=23, longitude=90)
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: [])))
        for hour, current, ends, next_prayer, next_at in [
            (5, 'fazr', 6, 'zuhr', 12),
            (9, None, None, 'zuhr', 12),
            (16, 'asr', 18, 'maghrib', 18),
        ]:
            with self.subTest(hour=hour), patch.object(prayer_service, 'datetime') as clock, \
                    patch.object(prayer_times, 'get_day_schedule', side_effect=times):
                clock.now.return_value = datetime(2026, 12, 12, hour, 30, tzinfo=TZ)
                status = PrayerStatusResponse(**await prayer_service.get_status(user, db))
                self.assertEqual(status.current_prayer, current)
                self.assertEqual(status.current_prayer_date, date(2026, 12, 12))
                self.assertEqual(status.next_prayer, next_prayer)
                self.assertEqual(status.next_prayer_at, datetime(2026, 12, 12, next_at, tzinfo=TZ))
                if ends is None:
                    self.assertIsNone(status.current_prayer_ends_at)
                else:
                    self.assertEqual(status.current_prayer_ends_at, datetime(2026, 12, 12, ends, tzinfo=TZ))
                # Sent as UTC instants, which the app parses directly.
                body = status.model_dump(mode='json')
                self.assertTrue(body['next_prayer_at'].endswith('Z'))

    async def test_status_separates_today_from_previous_isha(self):
        now = datetime(2026, 11, 21, 0, 50, tzinfo=TZ)
        user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=23, longitude=90)
        for marked_day, expected in [(date(2026, 11, 20), True), (date(2026, 11, 21), False)]:
            db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: [(marked_day, 'isha', False)])) )
            with patch.object(prayer_service, 'datetime') as clock, patch.object(prayer_times, 'get_day_schedule', side_effect=times):
                clock.now.return_value = now
                status = PrayerStatusResponse(**await prayer_service.get_status(user, db))
            self.assertEqual(status.date, date(2026, 11, 21))
            self.assertEqual(status.current_prayer_date, date(2026, 11, 20))
            self.assertEqual(status.current_prayer_marked, expected)
            self.assertEqual(status.prayers['isha'], expected)

    async def test_missing_location_has_no_invented_prayer_date(self):
        user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=None, longitude=None)
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: [])))
        status = await prayer_service.get_status(user, db)
        self.assertIsNone(status['current_prayer_date'])
        self.assertIsNone(status['current_prayer'])

    async def test_all_five_cards_roll_over_together_at_fajr(self):
        user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=23, longitude=90)
        for day in [date(2026, 11, 21), date(2026, 12, 1), date(2027, 1, 1)]:
            previous = day - timedelta(days=1)
            rows = [(previous, p, False) for p in prayer_times.PRAYER_ORDER]
            for hour, expected in [(0, True), (5, False)]:
                now = datetime(day.year, day.month, day.day, hour, 0, tzinfo=TZ)
                db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: rows)))
                with patch.object(prayer_service, 'datetime') as clock, patch.object(prayer_times, 'get_day_schedule', side_effect=times):
                    clock.now.return_value = now
                    status = await prayer_service.get_status(user, db)
                self.assertEqual(status['date'], day)
                self.assertEqual(status['current_prayer_date'], previous if expected else day)
                self.assertEqual(status['prayers'], {p: expected for p in prayer_times.PRAYER_ORDER})

    def test_real_schedules_across_regions_and_dst(self):
        regions = [(23.81, 90.41, 'Asia/Dhaka'), (40.71, -74, 'America/New_York'),
                   (51.5, -0.12, 'Europe/London'), (-33.87, 151.21, 'Australia/Sydney'),
                   (27.7, 85.3, 'Asia/Kathmandu'), (1.87, -157.4, 'Pacific/Kiritimati'),
                   (-13.83, -171.75, 'Pacific/Apia')]
        for lat, lon, tz in regions:
            for day in [date(2026, 11, 25), date(2026, 3, 8), date(2026, 11, 1), date(2027, 1, 1)]:
                with self.subTest(tz=tz, day=day):
                    schedule = prayer_times.get_prayer_times(lat, lon, day, tz)
                    self.assertEqual(schedule['zuhr'].date(), day)
                    for prayer, start in schedule.items():
                        self.assertEqual(prayer_times.get_current_prayer_context(lat, lon, start, tz), (prayer, day))
                    sunrise = prayer_times.get_day_schedule(lat, lon, day, tz)[prayer_times.SUNRISE]
                    self.assertTrue(schedule['fazr'] < sunrise < schedule['zuhr'])
                    fazr = prayer_times.get_prayer_window(lat, lon, schedule['fazr'], tz)
                    self.assertEqual(fazr.ends_at, sunrise)
                    self.assertEqual((fazr.next_prayer, fazr.next_at), ('zuhr', schedule['zuhr']))
                    self.assertEqual(prayer_times.get_current_prayer_context(lat, lon, sunrise, tz), (None, day))
                    self.assertEqual(prayer_times.get_current_prayer_context(lat, lon, schedule['fazr'] - timedelta(seconds=1), tz), ('isha', day - timedelta(days=1)))

    async def test_polar_night_does_not_guess_or_break_history(self):
        user = SimpleNamespace(id='user', timezone='Europe/Oslo', latitude=69.65, longitude=18.95)
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: [])))
        with patch.object(prayer_service, 'datetime') as clock:
            clock.now.return_value = datetime(2026, 12, 21, 12, tzinfo=ZoneInfo('Europe/Oslo'))
            result = await prayer_service.get_status(user, db)
        self.assertIsNone(result['current_prayer'])
        self.assertEqual(len(result['prayers']), 5)
