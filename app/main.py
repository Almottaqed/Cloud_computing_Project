from fastapi import FastAPI, HTTPException
from sqlalchemy import text
from .data_base import engine
from datetime import date
import bcrypt
from pydantic import BaseModel, Field
from sqlalchemy.exc import IntegrityError
from datetime import timedelta


app = FastAPI()


class HouseholdIn(BaseModel):
    id_number: str = Field(min_length=9, max_length=20)
    name: str = Field(min_length=1, max_length=100)
    area_id: int
    password: str = Field(min_length=6)
    head_birth_date: date
    head_gender: str = Field(pattern="^(male|female)$")

class HouseholdUpdate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    area_id: int


class AidIn(BaseModel):
    household_id: int
    aid_type_id: int
    quantity: int = Field(gt=0)
    given_by: int                      # TEMPORARY: will come from the login token
    override_reason: str | None = None

@app.post("/aid", status_code=201)
def record_aid(a: AidIn):
    reason = (a.override_reason or "").strip() or None
    try:
        with engine.begin() as conn:
            # Lock this household's row so two simultaneous requests can't both pass the check
            hh = conn.execute(
                text("SELECT status FROM households WHERE id = :id FOR UPDATE"),
                {"id": a.household_id},
            ).first()
            if hh is None:
                raise HTTPException(404, "Household not found")
            if hh.status != "verified":
                raise HTTPException(403, "Household is not verified yet")

            at = conn.execute(
                text("SELECT min_days_between FROM aid_types WHERE id = :id"),
                {"id": a.aid_type_id},
            ).first()
            if at is None:
                raise HTTPException(404, "Aid type not found")

            giver = conn.execute(
                text("SELECT id FROM givers WHERE id = :id"), {"id": a.given_by}
            ).first()
            if giver is None:
                raise HTTPException(404, "Giver not found")

            last = conn.execute(
                text("SELECT MAX(distribution_date) FROM aid_logs "
                     "WHERE household_id = :h AND aid_type_id = :t "
                     "AND distribution_date > CURRENT_DATE - :d"),
                {"h": a.household_id, "t": a.aid_type_id, "d": at.min_days_between},
            ).scalar()

            if last is not None and reason is None:
                eligible = last + timedelta(days=at.min_days_between)
                raise HTTPException(
                    409,
                    f"Duplicate: this household received this aid on {last}. "
                    f"Eligible again on {eligible}. Provide override_reason to override.",
                )

            new_id = conn.execute(
                text("INSERT INTO aid_logs (household_id, aid_type_id, quantity, given_by, override_reason) "
                     "VALUES (:h, :t, :q, :g, :r) RETURNING id"),
                {"h": a.household_id, "t": a.aid_type_id, "q": a.quantity,
                 "g": a.given_by, "r": reason if last is not None else None},
            ).scalar()
    except IntegrityError:
        raise HTTPException(409, "Aid of this type was already recorded for this household today")
    return {"id": new_id, "overridden": last is not None}

@app.get("/households/{household_id}/aid")
def get_aid_history(household_id: int):
    with engine.connect() as conn:
        rows = conn.execute(
            text("SELECT l.id, t.name AS aid_type, l.distribution_date, l.quantity, "
                 "l.override_reason, l.objected_by_household "
                 "FROM aid_logs l JOIN aid_types t ON t.id = l.aid_type_id "
                 "WHERE l.household_id = :id ORDER BY l.distribution_date DESC"),
            {"id": household_id},
        ).mappings().all()
    return [dict(r) for r in rows]


@app.post("/households", status_code=201)
def create_household(h: HouseholdIn):
    pw_hash = bcrypt.hashpw(h.password.encode(), bcrypt.gensalt()).decode()
    try:
        with engine.begin() as conn:   # one transaction: both inserts or neither
            new_id = conn.execute(
                text("INSERT INTO households (id_number, name, area_id, password_hash) "
                     "VALUES (:idn, :name, :area, :pw) RETURNING id"),
                {"idn": h.id_number, "name": h.name, "area": h.area_id, "pw": pw_hash},
            ).scalar()
            conn.execute(
                text("INSERT INTO members (household_id, name, birth_date, gender, relationship, id_number) "
                     "VALUES (:hid, :name, :bd, :g, 'head', :idn)"),
                {"hid": new_id, "name": h.name, "bd": h.head_birth_date,
                 "g": h.head_gender, "idn": h.id_number},
            )
    except IntegrityError:
        raise HTTPException(status_code=409, detail="ID number already registered, or area does not exist")
    return {"id": new_id, "status": "pending"}

@app.put("/households/{household_id}")
def update_household(household_id: int, h: HouseholdUpdate):
    try:
        with engine.begin() as conn:
            result = conn.execute(
                text("UPDATE households SET name = :name, area_id = :area WHERE id = :id"),
                {"name": h.name, "area": h.area_id, "id": household_id},
                )
            conn.execute(
                text("UPDATE members SET name = :name "
                "WHERE household_id = :id AND relationship = 'head'"),
                {"name": h.name, "id": household_id},
                )
    except IntegrityError:
        raise HTTPException(status_code=409, detail="Area does not exist")
    if result.rowcount == 0:
        raise HTTPException(status_code=404, detail="Household not found")
    return {"id": household_id, "updated": True}

@app.delete("/households/{household_id}", status_code=204)
def delete_household(household_id: int):
    with engine.begin() as conn:
        result = conn.execute(text("DELETE FROM households WHERE id = :id"), {"id": household_id})
    if result.rowcount == 0:
        raise HTTPException(status_code=404, detail="Household not found")




@app.get("/households/{household_id}")
def get_household(household_id: int):
    with engine.connect() as conn:
        row = conn.execute(
            text("SELECT id, id_number, name, area_id, member_count, status "
                 "FROM households WHERE id = :id"),
            {"id": household_id},
        ).mappings().first()
    if row is None:
        raise HTTPException(status_code=404, detail="Household not found")
    return dict(row)

@app.get("/households/{household_id}/members")
def get_members(household_id: int):
    with engine.connect() as conn:
        rows = conn.execute(
            text("SELECT id, name, birth_date, gender, relationship "
                 "FROM members WHERE household_id = :id ORDER BY id"),
            {"id": household_id},
        ).mappings().all()
    return [dict(r) for r in rows]