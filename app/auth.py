import os
import datetime as dt
import bcrypt
import jwt
from fastapi import APIRouter, Depends, HTTPException
from fastapi.security import HTTPBearer
from pydantic import BaseModel
from sqlalchemy import text
from .data_base import engine

JWT_SECRET = os.getenv("JWT_SECRET")
if not JWT_SECRET:
    raise RuntimeError("JWT_SECRET is not set. Add it to .env")
ALGO = "HS256"
bearer = HTTPBearer()
router = APIRouter()
DUMMY_HASH = bcrypt.hashpw(b"dummy", bcrypt.gensalt()).decode()

class LoginIn(BaseModel):
    username: str
    password: str

def make_token(kind: str, user_id: int, role: str) -> str:
    payload = {
        "kind": kind, "sub": str(user_id), "role": role,
        "exp": dt.datetime.now(dt.timezone.utc) + dt.timedelta(hours=12),
    }
    return jwt.encode(payload, JWT_SECRET, algorithm=ALGO)

def _login(sql: str, kind: str, body: LoginIn, role_of):
    with engine.connect() as conn:
        row = conn.execute(text(sql), {"u": body.username}).mappings().first()
    stored = row["password_hash"] if row else DUMMY_HASH   # same work if user is unknown
    ok = bcrypt.checkpw(body.password.encode(), stored.encode())
    if not row or not ok:
        raise HTTPException(401, "Wrong username or password")
    role = role_of(row)
    return {"access_token": make_token(kind, row["id"], role), "token_type": "bearer", "role": role}

@router.post("/login/giver")
def login_giver(body: LoginIn):
    return _login("SELECT id, role, password_hash FROM givers WHERE username = :u",
                  "giver", body, lambda r: r["role"])

@router.post("/login/household")
def login_household(body: LoginIn):
    return _login("SELECT id, password_hash FROM households WHERE id_number = :u",
                  "household", body, lambda r: "recipient")

def current_user(creds=Depends(bearer)):
    try:
        data = jwt.decode(creds.credentials, JWT_SECRET, algorithms=[ALGO])
    except jwt.PyJWTError:
        raise HTTPException(401, "Invalid or expired token")
    return {"kind": data["kind"], "id": int(data["sub"]), "role": data["role"]}

def require_giver(user=Depends(current_user)):
    if user["kind"] != "giver":
        raise HTTPException(403, "Not allowed")
    return user

def require_household_manager(user=Depends(require_giver)):
    # checked in the database on every call, so removing a permission works immediately
    with engine.connect() as conn:
        ok = conn.execute(text("SELECT can_manage_households FROM givers WHERE id = :id"),
                          {"id": user["id"]}).scalar()
    if not ok:
        raise HTTPException(403, "You may not manage households")
    return user

def require_own_or_giver(household_id: int, user=Depends(current_user)):
    if user["kind"] == "giver" or user["id"] == household_id:
        return user
    raise HTTPException(403, "You can only see your own household")

def require_own_or_manager(household_id: int, user=Depends(current_user)):
    if user["kind"] == "household" and user["id"] == household_id:
        return user
    if user["kind"] == "giver":
        with engine.connect() as conn:
            ok = conn.execute(text("SELECT can_manage_households FROM givers WHERE id = :id"),
                              {"id": user["id"]}).scalar()
        if ok:
            return user
    raise HTTPException(403, "Not allowed to see members")