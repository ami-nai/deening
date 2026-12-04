import unittest
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch
import httpx
from fastapi import HTTPException
from pydantic import ValidationError
from app.schemas.user import LocationUpdateRequest
from app.routers.users import search_locations, get_location

class LocationTests(unittest.IsolatedAsyncioTestCase):
    def test_rejects_invalid_coordinates_and_timezones(self):
        for data in [dict(latitude=91, longitude=0), dict(latitude=0, longitude=181),
                     dict(latitude=0, longitude=0, timezone='Not/AZone')]:
            with self.assertRaises(ValidationError):
                LocationUpdateRequest(**data)
        self.assertEqual(LocationUpdateRequest(latitude=23, longitude=90, timezone=' Asia/Dhaka ').timezone, 'Asia/Dhaka')

    async def test_returns_saved_location(self):
        result = await get_location(SimpleNamespace(latitude=23, longitude=90, timezone='Asia/Dhaka'))
        self.assertEqual(result.timezone, 'Asia/Dhaka')

    async def test_city_search_filters_invalid_results_and_includes_timezone(self):
        response = httpx.Response(200, request=httpx.Request('GET', 'https://example.test'), json={'results': [
            {'name': 'Dhaka', 'country': 'Bangladesh', 'latitude': 23.8, 'longitude': 90.4, 'timezone': 'Asia/Dhaka'},
            {'name': 'Invalid', 'latitude': 500, 'longitude': 90, 'timezone': 'UTC'},
        ]})
        with patch('app.routers.users.httpx.AsyncClient') as factory:
            factory.return_value.__aenter__.return_value.get = AsyncMock(return_value=response)
            results = await search_locations('Dhaka', SimpleNamespace())
        self.assertEqual(len(results), 1)
        self.assertEqual(results[0]['name'], 'Dhaka, Bangladesh')
        self.assertEqual(results[0]['timezone'], 'Asia/Dhaka')

    async def test_search_failure_is_retryable(self):
        with patch('app.routers.users.httpx.AsyncClient') as factory:
            factory.return_value.__aenter__.return_value.get = AsyncMock(side_effect=httpx.ConnectError('offline'))
            with self.assertRaises(HTTPException) as error:
                await search_locations('Dhaka', SimpleNamespace())
        self.assertEqual(error.exception.status_code, 503)
