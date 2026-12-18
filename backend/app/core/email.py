import resend
from app.core.config import settings
if settings.RESEND_API_KEY:
    resend.api_key = settings.RESEND_API_KEY

async def send_recovery_email(to_email: str, code: str) -> None:
    
    await resend.Emails.send_async({
        "from": settings.EMAIL_FROM,
        "to": [to_email],
        "subject": "Your Recovery Code - Deening",
        "html": f"""
                <p>
                {code}
                </p>
                """,
    })

