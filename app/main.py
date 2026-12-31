from fastapi import FastAPI, HTTPException
from sqlalchemy import text
from .data_base import engine
from datetime import date
import bcrypt
from pydantic import BaseModel, Field
from sqlalchemy.exc import IntegrityError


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