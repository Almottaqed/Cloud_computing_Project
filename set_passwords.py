import bcrypt
from sqlalchemy import text
from app.data_base import engine

new_hash = bcrypt.hashpw(b"Test1234", bcrypt.gensalt()).decode()
with engine.begin() as conn:
    for table in ("givers", "households"):
        r = conn.execute(
            text(f"UPDATE {table} SET password_hash = :h WHERE password_hash NOT LIKE '$2%'"),
            {"h": new_hash},
        )
        print(table, r.rowcount, "updated")