import unittest
from datetime import date, datetime, timedelta
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock, patch
from zoneinfo import ZoneInfo

from sqlalchemy.dialects import postgresql

from app.services import prayer_service, prayer_times
from app.models.prayer_log import PrayerType
from app.routers.prayers import log as log_route, unlog as unlog_route
from app.schemas.prayer import PrayerActionRequest, PrayerLogRequest
from app.services.prayer_service import BACKFILL_DAYS, PrayerLogError, check_log_allowed

TZ = ZoneInfo('Asia/Dhaka')
DAY = date(2026, 12, 12)


def times(lat, lon, day, tz, calculation=None):
    # Fazr 5:00, sunrise 6:00, Zuhr 12:00, Asr 15:00, Maghrib 18:00, Isha 19:00.
    names = ['fazr', prayer_times.SUNRISE, 'zuhr', 'asr', 'maghrib', 'isha']
    return {name: datetime(day.year, day.month, day.day, hour, tzinfo=TZ)
            for name, hour in zip(names, [5, 6, 12, 15, 18, 19])}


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

    def test_after_sunrise_fazr_follows_the_users_choice(self):
        # 9:00, between sunrise and Zuhr: nothing is current, Zuhr is next.
        self.assertTrue(check_log_allowed(DAY, 'fazr', True, None, DAY, 'zuhr'))
        self.assertFalse(check_log_allowed(DAY, 'fazr', False, None, DAY, 'zuhr'))
        for later in ['zuhr', 'asr', 'maghrib', 'isha']:
            with self.subTest(prayer=later), self.assertRaises(PrayerLogError):
                check_log_allowed(DAY, later, False, None, DAY, 'zuhr')

    def test_next_fazr_belongs_to_the_next_day(self):
        self.assertTrue(check_log_allowed(DAY, 'isha', True, None, DAY, 'fazr'))
        self.assertFalse(check_log_allowed(DAY, 'isha', True, 'isha', DAY, 'fazr'))

    def test_before_fajr_the_previous_day_is_the_active_one(self):
        # 00:50 on the 13th: Isha of the 12th is current, so the 12th's other
        # prayers are past and the 13th has not started.
        self.assertFalse(check_log_allowed(DAY, 'isha', True, 'isha', DAY))
        self.assertTrue(check_log_allowed(DAY, 'maghrib', True, 'isha', DAY))
        with self.assertRaises(PrayerLogError):
            check_log_allowed(DAY + timedelta(days=1), 'fazr', False, 'isha', DAY)


class WindowEnforcementTests(unittest.IsolatedAsyncioTestCase):
    """Marks and unmarks share one window, so history can't be lost."""

    user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=23, longitude=90)

    async def unlog(self, day):
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: [(False,)])),
                             commit=AsyncMock())
        with patch.object(prayer_service, 'datetime') as clock, \
                patch.object(prayer_times, 'get_day_schedule', side_effect=times), \
                patch.object(prayer_service, '_decrement_total', AsyncMock()):
            clock.now.return_value = datetime(2026, 12, 12, 16, 0, tzinfo=TZ)
            await unlog_route(PrayerActionRequest(date=day, prayer=PrayerType.FAZR),
                              self.user, db)
        return db

    async def test_unmark_inside_the_window_deletes(self):
        db = await self.unlog(DAY - timedelta(days=BACKFILL_DAYS))
        db.commit.assert_awaited_once()

    async def test_unmark_older_than_the_window_is_refused(self):
        from fastapi import HTTPException
        with self.assertRaises(HTTPException) as caught:
            await self.unlog(DAY - timedelta(days=BACKFILL_DAYS + 1))
        self.assertEqual(caught.exception.status_code, 400)
        self.assertIn('today and the 3 days before it', caught.exception.detail)

    async def log_at(self, hour, prayer, kaza):
        stored = SimpleNamespace(id='log', prayer_date=DAY, prayer=prayer.value,
                                 prayed_at=datetime(2026, 12, 12, hour, tzinfo=TZ), is_kaza=False)
        results = [Mock(first=lambda: ('log',)), Mock(scalar_one=lambda: stored)]
        db = SimpleNamespace(execute=AsyncMock(side_effect=results), commit=AsyncMock())
        with patch.object(prayer_service, 'datetime') as clock, \
                patch.object(prayer_times, 'get_day_schedule', side_effect=times), \
                patch.object(prayer_service, '_increment_total', AsyncMock()):
            clock.now.return_value = datetime(2026, 12, 12, hour, 30, tzinfo=TZ)
            await log_route(PrayerLogRequest(date=DAY, prayer=prayer, kaza=kaza), self.user, db)
        # What was stored: the insert's kaza flag.
        insert = db.execute.await_args_list[0].args[0]
        return insert.compile(dialect=postgresql.dialect()).params['is_kaza']

    async def test_fazr_before_sunrise_is_on_time_and_after_is_the_users_choice(self):
        self.assertFalse(await self.log_at(5, PrayerType.FAZR, kaza=True))
        self.assertTrue(await self.log_at(9, PrayerType.FAZR, kaza=True))
        self.assertFalse(await self.log_at(9, PrayerType.FAZR, kaza=False))

    async def test_zuhr_cannot_be_marked_before_it_starts(self):
        from fastapi import HTTPException
        with self.assertRaises(HTTPException) as caught:
            await self.log_at(9, PrayerType.ZUHR, kaza=False)
        self.assertEqual(caught.exception.status_code, 400)

    async def test_marking_a_marked_prayer_reports_the_stored_mark(self):
        stored = SimpleNamespace(id='log', prayer_date=DAY, prayer='zuhr',
                                 prayed_at=datetime(2026, 12, 12, 13, tzinfo=TZ), is_kaza=False)
        results = [Mock(first=lambda: None), Mock(scalar_one=lambda: stored)]
        db = SimpleNamespace(execute=AsyncMock(side_effect=results), commit=AsyncMock())
        with patch.object(prayer_service, 'datetime') as clock, \
                patch.object(prayer_times, 'get_day_schedule', side_effect=times), \
                patch.object(prayer_service, '_increment_total', AsyncMock()) as increment:
            clock.now.return_value = datetime(2026, 12, 12, 16, 0, tzinfo=TZ)
            response = await log_route(
                PrayerLogRequest(date=DAY, prayer=PrayerType.ZUHR, kaza=True), self.user, db)
        self.assertFalse(response.created)
        self.assertFalse(response.kaza)
        increment.assert_not_awaited()


class KazaStatusTests(unittest.IsolatedAsyncioTestCase):
    async def test_status_reports_kaza_and_the_backfill_start(self):
        user = SimpleNamespace(id='user', timezone='Asia/Dhaka', latitude=23, longitude=90)
        rows = [(DAY, 'fazr', True), (DAY, 'zuhr', False)]
        db = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: rows)))
        with patch.object(prayer_service, 'datetime') as clock, \
                patch.object(prayer_times, 'get_day_schedule', side_effect=times):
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
