"""In-memory sliding-window rate limiting for the auth endpoints.

Counts live in this process, which matches the single-process deployment in
the Dockerfile. With several workers or replicas each keeps its own counts, so
the effective limit is multiplied; move this to Redis before scaling out.

Client IPs come from ``request.client``. Behind a reverse proxy, run uvicorn
with ``FORWARDED_ALLOW_IPS`` set to the proxy's address so that address is
replaced by the real client IP; otherwise every user shares the proxy's limit.
"""

import math
import time
from collections import deque
from dataclasses import dataclass

from fastapi import HTTPException, Request, status


@dataclass(frozen=True)
class Limit:
    attempts: int
    window_seconds: int


# Per client IP: generous enough for shared networks (mobile carrier NAT).
LOGIN_PER_IP = Limit(30, 15 * 60)
REGISTER_PER_IP = Limit(10, 60 * 60)
RECOVER_PER_IP = Limit(10, 60 * 60)
RESET_PER_IP = Limit(30, 15 * 60)
# Per account, counted twice: from one address, and from everywhere. The
# first stops a single attacker without locking the owner out on their own
# network; the second, looser, caps guessing spread over many addresses.
# Failed logins:
LOGIN_FAILURES_PER_ACCOUNT_IP = Limit(10, 15 * 60)
LOGIN_FAILURES_PER_ACCOUNT = Limit(50, 15 * 60)
# Recovery emails sent:
RECOVER_PER_EMAIL_IP = Limit(3, 15 * 60)
RECOVER_PER_EMAIL = Limit(10, 60 * 60)
# Wrong recovery codes. 10 guesses per 15 minutes, the life of a code, keeps
# a 6-digit code out of reach.
RESET_FAILURES_PER_EMAIL_IP = Limit(5, 15 * 60)
RESET_FAILURES_PER_EMAIL = Limit(10, 15 * 60)


class RateLimiter:
    _SWEEP_EVERY = 1000

    def __init__(self, clock=time.monotonic):
        self._clock = clock
        self._hits: dict[str, deque[float]] = {}
        self._windows: dict[str, int] = {}
        self._calls = 0

    def _recent(self, key: str, window: int) -> deque[float]:
        hits = self._hits.setdefault(key, deque())
        self._windows[key] = window
        cutoff = self._clock() - window
        while hits and hits[0] <= cutoff:
            hits.popleft()
        return hits

    def check(self, key: str, limit: Limit) -> None:
        """Raise 429 if ``key`` already used up ``limit``; records nothing."""
        hits = self._recent(key, limit.window_seconds)
        if len(hits) >= limit.attempts:
            retry_after = hits[0] + limit.window_seconds - self._clock()
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many attempts. Please try again later.",
                headers={"Retry-After": str(max(1, math.ceil(retry_after)))},
            )

    def record(self, key: str, limit: Limit) -> None:
        self._recent(key, limit.window_seconds).append(self._clock())
        self._calls += 1
        if self._calls % self._SWEEP_EVERY == 0:
            self._sweep()

    def hit(self, key: str, limit: Limit) -> None:
        """Check, then count this attempt."""
        self.check(key, limit)
        self.record(key, limit)

    def check_all(self, limits: list[tuple[str, Limit]]) -> None:
        for key, limit in limits:
            self.check(key, limit)

    def record_all(self, limits: list[tuple[str, Limit]]) -> None:
        for key, limit in limits:
            self.record(key, limit)

    def hit_all(self, limits: list[tuple[str, Limit]]) -> None:
        """Check every limit, then count this attempt against each, so a
        refused attempt counts against none."""
        self.check_all(limits)
        self.record_all(limits)

    def reset(self) -> None:
        self._hits.clear()
        self._windows.clear()

    def _sweep(self) -> None:
        """Drop keys with no attempts inside their window, bounding memory."""
        for key in list(self._hits):
            if not self._recent(key, self._windows[key]):
                del self._hits[key]
                del self._windows[key]


rate_limiter = RateLimiter()


def client_ip(request: Request) -> str:
    return request.client.host if request.client else "unknown"
