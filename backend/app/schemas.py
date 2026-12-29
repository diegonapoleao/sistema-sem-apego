from datetime import date, time
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator


class RegisterIn(BaseModel):
    username: str = Field(min_length=3, max_length=80, pattern=r"^[a-zA-Z0-9_.-]+$")
    password: str = Field(min_length=10, max_length=128)
    full_name: str = Field(min_length=2, max_length=160)
    phone: str = Field(min_length=8, max_length=40)
    instrument: str | None = Field(default=None, max_length=120)


class LoginIn(BaseModel):
    username: str
    password: str


class ApprovalIn(BaseModel):
    role: Literal["artist", "musician"]


class MemberUpdateIn(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    phone: str = Field(min_length=8, max_length=40)
    instrument: str | None = Field(default=None, max_length=120)
    role: Literal["artist", "musician"]


class UserOut(BaseModel):
    id: int
    username: str
    full_name: str
    phone: str
    instrument: str | None
    status: str
    role: str | None
    member_id: int | None = None


class AuthOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class EventIn(BaseModel):
    title: str = Field(min_length=2, max_length=180)
    event_type: Literal["show", "rehearsal"]
    event_date: date
    start_time: time
    soundcheck_time: time | None = None
    location: str = Field(min_length=2, max_length=240)
    notes: str | None = None

    @model_validator(mode="after")
    def soundcheck_only_on_show(self):
        if self.event_type == "rehearsal" and self.soundcheck_time is not None:
            raise ValueError("Ensaios não usam horário de passagem de som")
        if self.event_type == "show" and self.soundcheck_time is None:
            raise ValueError("Informe o horário da passagem de som para o show")
        return self


class EventOut(EventIn):
    id: int
    created_by: int
    model_config = ConfigDict(from_attributes=True)


class AttendanceIn(BaseModel):
    status: Literal["going", "unavailable"]


class AttendanceOut(BaseModel):
    member_id: int
    full_name: str
    instrument: str | None
    role: str
    status: str


class DashboardOut(BaseModel):
    member_count: int
    next_event: EventOut | None
    confirmations: dict[str, int]
    my_status: str | None
