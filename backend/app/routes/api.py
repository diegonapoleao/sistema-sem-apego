from datetime import date

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, selectinload

from app.database import get_db
from app.dependencies import current_member, get_current_user, require_roles
from app.models import Attendance, Event, Member, User
from app.schemas import ApprovalIn, AttendanceIn, AttendanceOut, AuthOut, DashboardOut, EventIn, EventOut, LoginIn, MemberUpdateIn, RegisterIn, UserOut
from app.security import create_access_token, hash_password, verify_password

router = APIRouter()


def user_out(user: User) -> UserOut:
    return UserOut(id=user.id, username=user.username, full_name=user.full_name, phone=user.phone, instrument=user.instrument, status=user.status, role=user.role, member_id=user.member.id if user.member else None)


def event_or_404(db: Session, event_id: int) -> Event:
    event = db.get(Event, event_id)
    if event is None:
        raise HTTPException(status_code=404, detail="Evento não encontrado")
    return event


@router.post("/auth/register", status_code=201)
def register(data: RegisterIn, db: Session = Depends(get_db)):
    user = User(username=data.username, password_hash=hash_password(data.password), full_name=data.full_name.strip(), phone=data.phone.strip(), instrument=(data.instrument or "").strip() or None, status="pending")
    db.add(user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Este usuário já está cadastrado")
    return {"message": "Cadastro enviado. Aguarde a aprovação do produtor."}


@router.post("/auth/login", response_model=AuthOut)
def login(data: LoginIn, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.username == data.username))
    if user is None or not verify_password(data.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Usuário ou senha incorretos")
    if user.status == "pending":
        raise HTTPException(status_code=403, detail="Seu cadastro aguarda aprovação do produtor")
    if user.status != "approved":
        raise HTTPException(status_code=403, detail="Esta conta não está ativa")
    return AuthOut(access_token=create_access_token(user.id), user=user_out(user))


@router.get("/auth/me", response_model=UserOut)
def me(user: User = Depends(get_current_user)):
    return user_out(user)


@router.get("/admin/pending", response_model=list[UserOut])
def pending_users(db: Session = Depends(get_db), _: User = Depends(require_roles("producer"))):
    users = db.scalars(select(User).where(User.status == "pending").order_by(User.created_at)).all()
    return [user_out(user) for user in users]


@router.patch("/admin/users/{user_id}/approve", response_model=UserOut)
def approve_user(user_id: int, data: ApprovalIn, db: Session = Depends(get_db), _: User = Depends(require_roles("producer"))):
    user = db.get(User, user_id)
    if user is None or user.status != "pending":
        raise HTTPException(status_code=404, detail="Cadastro pendente não encontrado")
    user.role = data.role
    user.status = "approved"
    user.member = Member(full_name=user.full_name, phone=user.phone, instrument=user.instrument, role=data.role)
    db.commit()
    db.refresh(user)
    return user_out(user)


@router.patch("/admin/users/{user_id}/reject")
def reject_user(user_id: int, db: Session = Depends(get_db), _: User = Depends(require_roles("producer"))):
    user = db.get(User, user_id)
    if user is None or user.status != "pending":
        raise HTTPException(status_code=404, detail="Cadastro pendente não encontrado")
    user.status = "rejected"
    db.commit()
    return {"message": "Cadastro recusado"}


@router.get("/members", response_model=list[UserOut])
def members(db: Session = Depends(get_db), _: User = Depends(get_current_user)):
    users = db.scalars(select(User).options(selectinload(User.member)).where(User.status == "approved", User.role.in_(["artist", "musician"])).order_by(User.full_name)).all()
    return [user_out(user) for user in users if user.member and user.member.active]


@router.patch("/admin/members/{member_id}", response_model=UserOut)
def update_member(member_id: int, data: MemberUpdateIn, db: Session = Depends(get_db), _: User = Depends(require_roles("producer"))):
    member = db.get(Member, member_id)
    if member is None or not member.active:
        raise HTTPException(status_code=404, detail="Integrante não encontrado")
    member.full_name = data.full_name.strip()
    member.phone = data.phone.strip()
    member.instrument = (data.instrument or "").strip() or None
    member.role = data.role
    member.user.full_name = member.full_name
    member.user.phone = member.phone
    member.user.instrument = member.instrument
    member.user.role = data.role
    db.commit()
    db.refresh(member.user)
    return user_out(member.user)


@router.delete("/admin/members/{member_id}", status_code=204)
def deactivate_member(member_id: int, db: Session = Depends(get_db), _: User = Depends(require_roles("producer"))):
    member = db.get(Member, member_id)
    if member is None or not member.active:
        raise HTTPException(status_code=404, detail="Integrante não encontrado")
    member.active = False
    member.user.status = "inactive"
    db.commit()


@router.get("/events", response_model=list[EventOut])
def events(db: Session = Depends(get_db), _: User = Depends(get_current_user)):
    return db.scalars(select(Event).order_by(Event.event_date, Event.start_time, Event.id)).all()


@router.post("/events", response_model=EventOut, status_code=201)
def create_event(data: EventIn, db: Session = Depends(get_db), user: User = Depends(require_roles("producer", "artist"))):
    event = Event(**data.model_dump(), created_by=user.id)
    db.add(event)
    db.commit()
    db.refresh(event)
    return event


@router.get("/events/{event_id}", response_model=EventOut)
def get_event(event_id: int, db: Session = Depends(get_db), _: User = Depends(get_current_user)):
    return event_or_404(db, event_id)


@router.patch("/events/{event_id}", response_model=EventOut)
def update_event(event_id: int, data: EventIn, db: Session = Depends(get_db), _: User = Depends(require_roles("producer", "artist"))):
    event = event_or_404(db, event_id)
    for key, value in data.model_dump().items():
        setattr(event, key, value)
    db.commit()
    db.refresh(event)
    return event


@router.delete("/events/{event_id}", status_code=204)
def delete_event(event_id: int, db: Session = Depends(get_db), _: User = Depends(require_roles("producer", "artist"))):
    db.delete(event_or_404(db, event_id))
    db.commit()


@router.get("/events/{event_id}/attendance", response_model=list[AttendanceOut])
def event_attendance(event_id: int, db: Session = Depends(get_db), _: User = Depends(require_roles("producer", "artist"))):
    event_or_404(db, event_id)
    members = db.scalars(select(Member).where(Member.active.is_(True)).order_by(Member.full_name)).all()
    attendance = {row.member_id: row.status for row in db.scalars(select(Attendance).where(Attendance.event_id == event_id)).all()}
    return [AttendanceOut(member_id=m.id, full_name=m.full_name, instrument=m.instrument, role=m.role, status=attendance.get(m.id, "pending")) for m in members]


@router.put("/events/{event_id}/attendance/me")
def set_my_attendance(event_id: int, data: AttendanceIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    event_or_404(db, event_id)
    member_id = current_member(user)
    row = db.scalar(select(Attendance).where(Attendance.event_id == event_id, Attendance.member_id == member_id))
    if row is None:
        row = Attendance(event_id=event_id, member_id=member_id, status=data.status)
        db.add(row)
    else:
        row.status = data.status
    db.commit()
    return {"event_id": event_id, "member_id": member_id, "status": data.status}


@router.get("/events/{event_id}/attendance/me")
def my_attendance(event_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    event_or_404(db, event_id)
    member_id = current_member(user)
    row = db.scalar(select(Attendance).where(Attendance.event_id == event_id, Attendance.member_id == member_id))
    return {"event_id": event_id, "member_id": member_id, "status": row.status if row else "pending"}


@router.get("/dashboard", response_model=DashboardOut)
def dashboard(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    member_count = db.scalar(select(func.count(Member.id)).where(Member.active.is_(True))) or 0
    next_event = db.scalar(select(Event).where(Event.event_date >= date.today()).order_by(Event.event_date, Event.start_time).limit(1))
    counts = {"going": 0, "unavailable": 0, "pending": 0}
    my_status = None
    if next_event:
        rows = db.scalars(select(Attendance).where(Attendance.event_id == next_event.id)).all()
        counts["going"] = sum(row.status == "going" for row in rows)
        counts["unavailable"] = sum(row.status == "unavailable" for row in rows)
        counts["pending"] = max(member_count - counts["going"] - counts["unavailable"], 0)
        if user.member:
            my_status = next((row.status for row in rows if row.member_id == user.member.id), "pending")
    return DashboardOut(member_count=member_count, next_event=next_event, confirmations=counts, my_status=my_status)
