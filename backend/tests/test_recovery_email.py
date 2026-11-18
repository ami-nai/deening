import unittest
from unittest.mock import AsyncMock, patch

from app.core.email import send_recovery_email


class RecoveryEmailTest(unittest.IsolatedAsyncioTestCase):
    async def test_sends_code_to_requested_recipient_with_configured_sender(self):
        with patch('app.core.email.resend.Emails.send_async', new_callable=AsyncMock) as send:
            with patch('app.core.email.settings.EMAIL_FROM', 'Deening <mail@example.com>'):
                await send_recovery_email('recipient@example.com', '123456')
        payload = send.call_args.args[0]
        self.assertEqual(payload['to'], ['recipient@example.com'])
        self.assertEqual(payload['from'], 'Deening <mail@example.com>')
        self.assertIn('123456', payload['html'])
        send.assert_awaited_once()
