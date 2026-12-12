import unittest
from datetime import date, datetime, timedelta
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock, patch
from zoneinfo import ZoneInfo

from app.services import prayer_service, prayer_times
from app.services.prayer_service import BACKFILL_DAYS, PrayerLogError, check_log_allowed

TZ = ZoneInfo('Asia/Dhaka')
DAY = date(2026, 12, 12)


def times(lat, lon, day, tz, calculation=None):
    return {p: datetime(day.year, day.month, day.day, hour, tzinfo=TZ)
            for p, hour in zip(prayer_times.PRAYER_ORDER, [5, 12, 15, 18, 19])}


class BackfillRuleTests(unittest.TestCase):
    def test_current_prayer_is_always_on_time(self):
        self.assertFalse(check_log_allowed(DAY, 'asr', True, 'asr', DAY))

    def test_earlier_prayer_today_follows_the_users_choice(self):
        self.assertTrue(check_log_allowed(DAY, 'zuhr', True, 'asr', DAY))
        self.assertFalse(check_log_allowed(DAY, 'zuhr', False, 'asr', DAY))

    def test_prayers_not_yet_due_are_refused(self):
        with self.assertRaises(PrayerLogError):
            check_log_allowed(DAY, 'maghrib', False, 'asr', DAY)
        with self.assertRaises(PrayerLogError):
            check_log_allowed(DAY + timedelta(days=1), 'fazr', False, 'isha', DAY)

    def test_backfill_window_edges(self):
        oldest = DAY - timedelta(days=BACKFILL_DAYS)
        self.assertTrue(check_log_allowed(oldest, 'isha', True, 'asr', DAY))
        self.assertFalse(check_log_allowed(oldest, 'isha', False, 'asr', DAY))
        with self.assertRaises(PrayerLogError):
            check_log_allowed(oldest - timedelta(days=1), 'isha', False, 'asr', DAY)

    def test_without_location_any_prayer_today_is_allowed(self):
        self.assertTrue(check_log_allowed(DAY, 'isha', True, None, DAY))
        with self.assertRaises(PrayerLogError):
            check_log_allowed(DAY + timedelta(days=1), 'fazr', False, None, DAY)

    def test_before_fajr_the_previous_day_is_the_active_one(self):
        # 00:50 on the 13th: Isha of the 12th is current, so the 12th's other
        # prayers are past and the 13th has not started.
        self.assertFalse(check_log_allowed(DAY, 'isha', True, 'isha', DAY))
        self.assertTrue(check_log_allowed(DAY, 'maghrib', True, 'isha', DAY))
        with self.assertRaises(PrayerLogError):
            check_log_allowed(DAY + timedelta(days=1), 'fazr', False, 'isha', DAY)


class KazaStatusTests(unittest.IsolatedAsyncioTestCase):
    async def test_status_reports_kaza_and_the_backfill_start(self):
        user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=23, longitude=90)
        rows = [(DAY, 'fazr', True), (DAY, 'zuhr', False)]
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: rows)))
        with patch.object(prayer_service, 'datetime') as clock, \
                patch.object(prayer_times, 'get_prayer_times', side_effect=times):
            clock.now.return_value = datetime(2026, 12, 12, 16, 0, tzinfo=TZ)
            status = await prayer_service.get_status(user, db)
        self.assertEqual(status['current_prayer'], 'asr')
        self.assertTrue(status['prayers']['fazr'])
        self.assertEqual(status['kaza_prayers'], ['fazr'])
        self.assertEqual(status['backfill_from'], DAY - timedelta(days=BACKFILL_DAYS))

    async def test_month_detail_separates_kaza(self):
        user = SimpleNamespace(id='user')
        rows = [(DAY, 'fazr', True), (DAY, 'zuhr', False)]
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: rows)))
        detail = await prayer_service.get_month_detail(user, '2026-12', db)
        self.assertTrue(detail['days'][DAY]['fazr'])
        self.assertTrue(detail['days'][DAY]['zuhr'])
        self.assertFalse(detail['days'][DAY]['asr'])
        self.assertEqual(detail['kaza'], {DAY: ['fazr']})


if __name__ == '__main__':
    unittest.main()
