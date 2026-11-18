from pydantic import BaseModel


class StatsResponse(BaseModel):
    total_prayed: int
    current_streak: int
    longest_streak: int