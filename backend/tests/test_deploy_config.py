import unittest

from sqlalchemy.dialects.postgresql.asyncpg import PGDialect_asyncpg
from sqlalchemy.dialects.postgresql.psycopg2 import PGDialect_psycopg2

from app.core.config import database_urls

NEON = ('postgresql://deening_owner:p%40ss@ep-cool-1.ap-southeast-1.aws.neon.tech/neondb'
        '?sslmode=require&channel_binding=require')


class DatabaseUrlTests(unittest.TestCase):
    def test_a_url_copied_from_neon_works_for_both_drivers(self):
        app_url, migration_url = database_urls(NEON)
        self.assertEqual(app_url.drivername, 'postgresql+asyncpg')
        self.assertEqual(migration_url.drivername, 'postgresql+psycopg2')
        for url in (app_url, migration_url):
            self.assertEqual(url.password, 'p@ss')
            self.assertEqual(url.host, 'ep-cool-1.ap-southeast-1.aws.neon.tech')
            self.assertEqual(url.database, 'neondb')
        _, app_kwargs = PGDialect_asyncpg().create_connect_args(app_url)
        self.assertEqual(app_kwargs['ssl'], 'require')
        self.assertNotIn('sslmode', app_kwargs)
        self.assertNotIn('channel_binding', app_kwargs)
        _, migration_kwargs = PGDialect_psycopg2().create_connect_args(migration_url)
        self.assertEqual(migration_kwargs['sslmode'], 'require')
        self.assertNotIn('ssl', migration_kwargs)

    def test_postgres_scheme_and_asyncpg_ssl_spelling_are_accepted(self):
        app_url, migration_url = database_urls('postgres://u:p@host:5432/db?ssl=require')
        self.assertEqual(app_url.drivername, 'postgresql+asyncpg')
        self.assertEqual(app_url.query, {'ssl': 'require'})
        self.assertEqual(migration_url.query, {'sslmode': 'require'})

    def test_a_local_url_stays_without_tls(self):
        app_url, migration_url = database_urls('postgresql+asyncpg://u:p@localhost:5432/deening')
        self.assertEqual(app_url.query, {})
        self.assertEqual(migration_url.query, {})
        self.assertEqual(app_url.port, 5432)
