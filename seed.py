import random
import datetime as dt
import bcrypt
from sqlalchemy import text
from app.data_base import engine

random.seed(35)  # deterministic seed for reproducibility
today = dt.date.today()
pw = bcrypt.hashpw(b"1234", bcrypt.gensalt()).decode()  # one hash, all test accounts

AREAS = ["Gaza City", "Jabalia", "Deir al-Balah", "Khan Younis", "Rafah"]
AID_TYPES = [("food_pack_1", "Monthly food pack for one person", 30),
             ("clothes", "Clothes, 2-3 pieces", 90),
             ("money", "Cash aid, amount recorded in logs", 30)]
GIVERS = [("main_org", "org", "Main organization", True, True),
          ("org_2", "org", "Normal organization", False, True),
          ("volunteer_1", "volunteer", "Volunteer", False, False),
          ("volunteer_2", "volunteer", "Volunteer", False, False)]
MALE = ["Ahmad", "Mohammed", "Omar", "Khaled", "Yousef", "Ibrahim", "Mahmoud", "Hassan", "Ali", "Samir"]
FEMALE = ["Mariam", "Salma", "Fatima", "Aya", "Noor", "Huda", "Rana", "Lina", "Sara", "Dina"]
FAMILY = ["Test-A", "Test-B", "Test-C", "Test-D", "Test-E", "Test-F"]

def rand_date(y1, y2):
    start, end = dt.date(y1, 1, 1), dt.date(y2, 12, 28)
    return start + dt.timedelta(days=random.randint(0, (end - start).days))

with engine.begin() as conn:
    if conn.execute(text("SELECT COUNT(*) FROM households")).scalar() > 0:
        raise SystemExit("Database already has data. Aborting.")

    area_ids = [conn.execute(text("INSERT INTO areas (name) VALUES (:n) RETURNING id"), {"n": n}).scalar() for n in AREAS]
    type_ids = [conn.execute(text("INSERT INTO aid_types (name, description, min_days_between) VALUES (:n,:d,:m) RETURNING id"),
                             {"n": n, "d": d, "m": m}).scalar() for n, d, m in AID_TYPES]
    giver_ids = [conn.execute(text("INSERT INTO givers (name, username, password_hash, role, description, can_manage_households, can_manage_aid_types) "
                                   "VALUES (:n,:u,:p,:r,:d,:h,:t) RETURNING id"),
                              {"n": u, "u": u, "p": pw, "r": r, "d": d, "h": h, "t": t}).scalar() for u, r, d, h, t in GIVERS]

    member_counter = 0
    for i in range(1, 61):                       # 60 households
        id_number = f"9{i:08d}"
        widow = random.random() < 0.1            # mother-headed household
        head_gender = "female" if widow else "male"
        head_name = f"{random.choice(FEMALE if widow else MALE)} {random.choice(FAMILY)}{i}"
        status = "verified" if random.random() < 0.85 else "pending"
        hid = conn.execute(text("INSERT INTO households (id_number, name, area_id, password_hash, status) "
                                "VALUES (:i,:n,:a,:p,:s) RETURNING id"),
                           {"i": id_number, "n": head_name, "a": random.choice(area_ids), "p": pw, "s": status}).scalar()

        members = [(head_name, rand_date(1960, 1992), head_gender, "head", id_number)]
        if not widow:
            member_counter += 1
            members.append((f"{random.choice(FEMALE)} {head_name.split()[1]}", rand_date(1965, 1995), "female", "spouse", f"8{member_counter:08d}"))
        for _ in range(random.randint(0, 5)):
            member_counter += 1
            g = random.choice(["male", "female"])
            members.append((f"{random.choice(MALE if g == 'male' else FEMALE)} {head_name.split()[1]}", rand_date(2003, 2024), g, "child", f"8{member_counter:08d}"))
        if random.random() < 0.15:
            member_counter += 1
            members.append((f"{random.choice(FEMALE)} {head_name.split()[1]}", rand_date(1940, 1955), "female", "parent", f"8{member_counter:08d}"))
        for name, bd, g, rel, mid in members:
            conn.execute(text("INSERT INTO members (household_id, name, birth_date, gender, relationship, id_number) "
                              "VALUES (:h,:n,:b,:g,:r,:i)"),
                         {"h": hid, "n": name, "b": bd, "g": g, "r": rel, "i": mid})

        if status == "verified":                 # one past record per aid type at most, so no rule is broken
            for t in type_ids:
                if random.random() < 0.6:
                    conn.execute(text("INSERT INTO aid_logs (household_id, aid_type_id, distribution_date, quantity, given_by) "
                                      "VALUES (:h,:t,:d,:q,:g)"),
                                 {"h": hid, "t": t, "d": today - dt.timedelta(days=random.randint(0, 120)),
                                  "q": len(members), "g": random.choice(giver_ids)})
print("Seed complete.")