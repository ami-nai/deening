import unittest
from datetime import date, datetime, timedelta, timezone
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock
from zoneinfo import ZoneInfo

from fastapi import HTTPException
from pydantic import ValidationError

from app.routers.users import complete_setup, get_location, update_calculation
from app.schemas.user import CalculationRequest, SetupRequest
from app.services import prayer_service
from app.services import prayer_times
from app.services.prayer_times import Calculation, calculation_for, regional_calculation

DHAKA = (23.81, 90.41, 'Asia/Dhaka')
DAY = date(2026, 12, 12)


def times(calculation):
    lat, lon, tz = DHAKA
    return prayer_times.get_prayer_times(lat, lon, DAY, tz, calculation)


class CalculationTests(unittest.IsolatedAsyncioTestCase):
    def test_region_sets_the_default(self):
        self.assertEqual(regional_calculation('Asia/Dhaka'), Calculation('karachi', 'hanafi'))
        self.assertEqual(regional_calculation('Asia/Riyadh'), Calculation('umm_al_qura', 'shafi'))
        self.assertEqual(regional_calculation('America/Chicago'), Calculation('north_america', 'shafi'))
        self.assertEqual(regional_calculation('Europe/London'), Calculation())
        self.assertEqual(regional_calculation(None), Calculation())

    def test_a_users_choice_overrides_the_region(self):
        user = SimpleNamespace(timezone='Asia/Dhaka', calc_method='egyptian', madhab=None)
        self.assertEqual(calculation_for(user), Calculation('egyptian', 'hanafi'))
        # An unknown stored value falls back to the region, never fails.
        user = SimpleNamespace(timezone='Asia/Dhaka', calc_method='gone', madhab='shafi')
        self.assertEqual(calculation_for(user), Calculation('karachi', 'shafi'))

    def test_hanafi_asr_is_later_and_only_asr_moves(self):
        standard = times(Calculation('karachi', 'shafi'))
        hanafi = times(Calculation('karachi', 'hanafi'))
        self.assertGreater(hanafi['asr'], standard['asr'])
        for prayer in ('fazr', 'zuhr', 'maghrib', 'isha'):
            self.assertEqual(hanafi[prayer], standard[prayer])

    def test_methods_differ_in_fajr_and_isha(self):
        mwl = times(Calculation('muslim_world_league', 'shafi'))
        karachi = times(Calculation('karachi', 'shafi'))
        umm_al_qura = times(Calculation('umm_al_qura', 'shafi'))
        # Karachi's Isha angle is 18 degrees, MWL's 17: later Isha.
        self.assertGreater(karachi['isha'], mwl['isha'])
        # Umm al-Qura's Isha is a fixed 90 minutes after Maghrib.
        self.assertEqual((umm_al_qura['isha'] - umm_al_qura['maghrib']).total_seconds(), 90 * 60)

    def test_far_north_summer_uses_the_twilight_angle_rule(self):
        # London, 21 June: the sky never gets dark enough for 18 degrees.
        # Aladhan (twilight-angle rule) gives Fajr 02:31 and Isha 23:27.
        # The library's default rule put both at 01:02, the middle of the night.
        lat, lon, tz = 51.51, -0.13, 'Europe/London'
        day = date(2026, 6, 21)
        schedule = prayer_times.get_day_schedule(lat, lon, day, tz)
        self.assertEqual(schedule['fazr'].strftime('%H:%M'), '02:31')
        self.assertEqual(schedule['isha'].strftime('%H:%M'), '23:27')
        isha = prayer_times.get_prayer_window(lat, lon, schedule['isha'], tz)
        next_fazr = prayer_times.get_day_schedule(lat, lon, date(2026, 6, 22), tz)['fazr']
        self.assertEqual(isha.ends_at, next_fazr)
        self.assertGreater(isha.ends_at - schedule['isha'], timedelta(hours=3))

    def test_isha_after_the_next_fajr_gives_no_window(self):
        # Oulu, Finland, in June: Umm al-Qura's Isha (Maghrib + 90 minutes)
        # comes after the next Fajr, so no prayer is treated as in progress.
        lat, lon, tz = 65.01, 25.47, 'Europe/Helsinki'
        now = datetime(2026, 6, 21, 15, tzinfo=ZoneInfo(tz))
        umm_al_qura = Calculation('umm_al_qura', 'shafi')
        today = prayer_times.get_day_schedule(lat, lon, date(2026, 6, 21), tz, umm_al_qura)
        tomorrow = prayer_times.get_day_schedule(lat, lon, date(2026, 6, 22), tz, umm_al_qura)
        self.assertGreater(today['isha'], tomorrow['fazr'])
        with self.assertRaises(ValueError):
            prayer_times.get_prayer_window(lat, lon, now, tz, umm_al_qura)
        # The twilight-angle methods keep the order there.
        window = prayer_times.get_prayer_window(lat, lon, now, tz, Calculation())
        self.assertEqual(window.prayer, 'zuhr')

    def test_far_north_rule_does_not_move_times_in_bangladesh(self):
        # Every day of a year, from Teknaf in the south to Panchagarh in the
        # north: the same times as with no far-north rule at all.
        from adhanpy.PrayerTimes import PrayerTimes
        from adhanpy.calculation.CalculationParameters import CalculationParameters
        from adhanpy.data.NightPortions import NightPortions

        tz = ZoneInfo('Asia/Dhaka')
        for lat, lon in [(20.86, 92.3), (23.81, 90.41), (26.34, 88.55)]:
            for offset in range(365):
                day = date(2026, 1, 1) + timedelta(days=offset)
                ours = prayer_times.get_day_schedule(lat, lon, day, 'Asia/Dhaka', Calculation('karachi', 'hanafi'))
                parameters = CalculationParameters(method=prayer_times.METHODS['karachi'])
                parameters.night_portions = lambda: NightPortions(1.0, 1.0)
                plain = PrayerTimes((lat, lon), datetime(day.year, day.month, day.day),
                                    calculation_parameters=parameters, time_zone=tz)
                with self.subTest(lat=lat, day=day):
                    self.assertEqual((ours['fazr'], ours['isha']), (plain.fajr, plain.isha))

    def test_request_accepts_known_values_and_null(self):
        CalculationRequest(method='karachi', madhab='hanafi')
        CalculationRequest(method=None, madhab=None)
        for data in [dict(method='made_up'), dict(madhab='zahiri')]:
            with self.assertRaises(ValidationError):
                CalculationRequest(**data)

    async def test_location_reports_the_calculation_in_use(self):
        user = SimpleNamespace(latitude=23.81, longitude=90.41, timezone='Asia/Dhaka',
                               calc_method=None, madhab='shafi')
        result = await get_location(user)
        self.assertEqual((result.method, result.madhab), ('karachi', 'shafi'))
        self.assertTrue(result.method_is_auto)
        self.assertFalse(result.madhab_is_auto)
        self.assertEqual((result.region_method, result.region_madhab), ('karachi', 'hanafi'))

    async def test_update_saves_the_choice(self):
        user = SimpleNamespace(calc_method=None, madhab=None)
        db = SimpleNamespace(commit=AsyncMock())
        await update_calculation(CalculationRequest(method='dubai', madhab=None), user, db)
        self.assertEqual((user.calc_method, user.madhab), ('dubai', None))
        db.commit.assert_awaited_once()


class SetupTests(unittest.IsolatedAsyncioTestCase):
    def user(self, **values):
        return SimpleNamespace(**{
            'id': 'user', 'latitude': 23.81, 'longitude': 90.41, 'timezone': 'Asia/Dhaka',
            'calc_method': None, 'madhab': None, 'setup_completed_at': None, **values})

    def test_setup_needs_a_madhab_and_allows_the_regional_method(self):
        SetupRequest(method=None, madhab='shafi')
        SetupRequest(method='egyptian', madhab='hanafi')
        for data in [dict(method='karachi'), dict(madhab=None), dict(madhab='zahiri'),
                     dict(method='made_up', madhab='shafi')]:
            with self.assertRaises(ValidationError):
                SetupRequest(**data)

    async def test_setup_needs_a_location_first(self):
        db = SimpleNamespace(commit=AsyncMock())
        with self.assertRaises(HTTPException) as caught:
            await complete_setup(SetupRequest(madhab='shafi'),
                                 self.user(latitude=None, longitude=None), db)
        self.assertEqual(caught.exception.status_code, 400)
        db.commit.assert_not_awaited()

    async def test_setup_saves_the_choice_and_is_done_once(self):
        user = self.user()
        db = SimpleNamespace(commit=AsyncMock())
        await complete_setup(SetupRequest(method=None, madhab='shafi'), user, db)
        self.assertEqual((user.calc_method, user.madhab), (None, 'shafi'))
        finished = user.setup_completed_at
        self.assertIsNotNone(finished)
        await complete_setup(SetupRequest(method='karachi', madhab='hanafi'), user, db)
        self.assertEqual(user.setup_completed_at, finished)
        self.assertEqual(user.calc_method, 'karachi')

    async def test_location_and_status_report_whether_setup_is_done(self):
        empty = SimpleNamespace(execute=AsyncMock(return_value=Mock(all=lambda: [])))
        for finished, expected in [(None, False), (datetime.now(timezone.utc), True)]:
            user = self.user(setup_completed_at=finished)
            self.assertEqual((await get_location(user)).setup_complete, expected)
            status = await prayer_service.get_status(user, empty)
            self.assertEqual(status['setup_complete'], expected)
