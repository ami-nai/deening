import unittest
from datetime import date
from types import SimpleNamespace
from unittest.mock import AsyncMock

from pydantic import ValidationError

from app.routers.users import get_location, update_calculation
from app.schemas.user import CalculationRequest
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
