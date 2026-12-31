import bcrypt
from sqlalchemy import text
from app.data_base import engine

with engine.connect() as conn:
    row = conn.execute(
        text("SELECT id, id_number, password_hash FROM households WHERE id_number = :u"),
        {"u": "123456789"},
    ).first()

print("row found:", row is not None)
if row:
    print("password ok:", bcrypt.checkpw(b"Test1234", row[2].encode()))