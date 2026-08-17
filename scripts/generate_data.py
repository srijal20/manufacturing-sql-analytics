"""
Generates a realistic synthetic manufacturing-operations dataset.

Deliberate structure (so the SQL has something real to find):
  - Plant 'Vadodara' has a genuine efficiency problem on one line
  - Downtime clusters on night shifts
  - Yield degrades between maintenance events, resets after
  - One product grade has a systematically worse reject rate
  - Energy cost per tonne rises with equipment age
"""

import csv
import os
import random
from datetime import date, datetime, timedelta

random.seed(42)

OUT = os.path.join(os.path.dirname(__file__), "..", "data")
os.makedirs(OUT, exist_ok=True)

START = date(2024, 1, 1)
DAYS = 550  # ~18 months

# ----------------------------------------------------------------- plants
PLANTS = [
    # id, name, region, commissioned, capacity_tpd
    (1, "Vadodara",   "West",  date(2009, 4, 1), 480),
    (2, "Paradip",    "East",  date(2015, 8, 15), 620),
    (3, "Manali",     "South", date(2018, 2, 20), 550),
    (4, "Panipat",    "North", date(2012, 11, 5), 500),
]

PRODUCTS = ["Grade-A", "Grade-B", "Grade-C"]

# lines: id, plant_id, name, product, base_yield, age_factor
LINES = []
_lid = 1
for pid, pname, _, comm, _cap in PLANTS:
    for n in range(1, 4):  # 3 lines per plant
        product = PRODUCTS[(n - 1) % 3]
        base_yield = {"Grade-A": 0.965, "Grade-B": 0.948, "Grade-C": 0.921}[product]
        # Vadodara line 2 is the underperformer we plant on purpose
        if pid == 1 and n == 2:
            base_yield -= 0.055
        age_years = (START - comm).days / 365.25
        LINES.append((_lid, pid, f"{pname}-L{n}", product, base_yield, age_years))
        _lid += 1

with open(f"{OUT}/plants.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["plant_id", "plant_name", "region", "commissioned_date", "capacity_tpd"])
    for pid, name, region, comm, cap in PLANTS:
        w.writerow([pid, name, region, comm.isoformat(), cap])

with open(f"{OUT}/production_lines.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["line_id", "plant_id", "line_name", "product_grade"])
    for lid, pid, name, product, _by, _af in LINES:
        w.writerow([lid, pid, name, product])

# ------------------------------------------------------- maintenance orders
maint = []
_mid = 1
maint_dates = {}  # line_id -> sorted list of maintenance dates
for lid, pid, name, product, base_yield, age_years in LINES:
    d = START + timedelta(days=random.randint(10, 60))
    dates = []
    while d < START + timedelta(days=DAYS):
        mtype = random.choices(
            ["Preventive", "Corrective", "Overhaul"], weights=[0.6, 0.33, 0.07]
        )[0]
        dur = {"Preventive": 1, "Corrective": 2, "Overhaul": 5}[mtype]
        dur += random.randint(0, 2)
        cost = {
            "Preventive": random.randint(40_000, 120_000),
            "Corrective": random.randint(150_000, 600_000),
            "Overhaul": random.randint(900_000, 2_400_000),
        }[mtype]
        # older equipment costs more
        cost = int(cost * (1 + age_years * 0.035))
        maint.append(
            (_mid, lid, d.isoformat(), (d + timedelta(days=dur)).isoformat(), mtype, cost)
        )
        dates.append(d)
        _mid += 1
        d += timedelta(days=random.randint(45, 95))
    maint_dates[lid] = dates

with open(f"{OUT}/maintenance_orders.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["order_id", "line_id", "opened_date", "closed_date",
                "maintenance_type", "cost_inr"])
    w.writerows(maint)


def days_since_maintenance(lid, d):
    prev = [x for x in maint_dates[lid] if x <= d]
    if not prev:
        return 40
    return (d - max(prev)).days


# ------------------------------------------------------------------ batches
SHIFTS = ["Morning", "Evening", "Night"]
batches = []
downtime = []
energy = []
_bid = 1
_eid = 1

DOWNTIME_CAUSES = {
    "Mechanical": ["Pump seal failure", "Bearing wear", "Valve jam", "Conveyor fault"],
    "Electrical": ["Motor trip", "Power dip", "Instrument fault"],
    "Process":    ["Feed quality deviation", "Off-spec product", "Temperature excursion"],
    "Planned":    ["Scheduled maintenance", "Grade changeover", "Cleaning"],
}

for day_offset in range(DAYS):
    d = START + timedelta(days=day_offset)
    for lid, pid, name, product, base_yield, age_years in LINES:
        plant_cap = dict((p[0], p[4]) for p in PLANTS)[pid]
        line_cap = plant_cap / 3.0

        # skip production during overhaul windows
        in_maint = any(
            datetime.fromisoformat(m[2]).date() <= d <= datetime.fromisoformat(m[3]).date()
            for m in maint if m[1] == lid
        )

        daily_kwh = 0.0
        for shift in SHIFTS:
            if in_maint and shift != "Morning":
                continue

            planned = round(line_cap / 3.0 * random.uniform(0.92, 1.05), 2)

            # yield decays as time since maintenance grows
            dsm = days_since_maintenance(lid, d)
            decay = min(dsm * 0.00055, 0.045)
            y = base_yield - decay

            # night shift penalty
            if shift == "Night":
                y -= 0.012
            # seasonal dip in monsoon months
            if d.month in (7, 8):
                y -= 0.008

            y += random.gauss(0, 0.012)
            y = max(0.62, min(0.995, y))

            actual = round(planned * y, 2)

            if y >= 0.95:
                grade = "A"
            elif y >= 0.90:
                grade = "B"
            else:
                grade = "C"

            start_h = {"Morning": 6, "Evening": 14, "Night": 22}[shift]
            st = datetime.combine(d, datetime.min.time()) + timedelta(hours=start_h)
            et = st + timedelta(hours=8)

            batches.append((_bid, lid, st.isoformat(sep=" "), et.isoformat(sep=" "),
                            shift, planned, actual, grade))

            # energy: worse lines & older equipment burn more per tonne
            kwh_per_t = 118 * (1 + age_years * 0.006) * (1 + (0.965 - y) * 0.9)
            daily_kwh += actual * kwh_per_t * random.uniform(0.97, 1.03)

            # downtime events
            p_down = 0.11
            if shift == "Night":
                p_down += 0.06
            if dsm > 70:
                p_down += 0.05
            if lid == 2:  # the planted problem line
                p_down += 0.07
            if in_maint:
                p_down = 0.9

            if random.random() < p_down:
                if in_maint:
                    cat = "Planned"
                else:
                    cat = random.choices(
                        ["Mechanical", "Electrical", "Process", "Planned"],
                        weights=[0.42, 0.21, 0.28, 0.09],
                    )[0]
                cause = random.choice(DOWNTIME_CAUSES[cat])
                dur_min = int(random.lognormvariate(3.6, 0.75))
                dur_min = max(8, min(dur_min, 460))
                ds = st + timedelta(minutes=random.randint(0, 400))
                downtime.append((_eid, lid, ds.isoformat(sep=" "),
                                 (ds + timedelta(minutes=dur_min)).isoformat(sep=" "),
                                 cat, cause, dur_min))
                _eid += 1

            _bid += 1

        if daily_kwh > 0:
            energy.append((lid, d.isoformat(), round(daily_kwh, 1),
                           round(daily_kwh * random.uniform(7.1, 8.4), 2)))

with open(f"{OUT}/batches.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["batch_id", "line_id", "start_time", "end_time", "shift",
                "planned_qty_t", "actual_qty_t", "quality_grade"])
    w.writerows(batches)

with open(f"{OUT}/downtime_events.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["event_id", "line_id", "start_time", "end_time",
                "category", "root_cause", "duration_min"])
    w.writerows(downtime)

with open(f"{OUT}/energy_consumption.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["line_id", "reading_date", "kwh", "cost_inr"])
    w.writerows(energy)

print(f"plants                {len(PLANTS):>7,}")
print(f"production_lines      {len(LINES):>7,}")
print(f"batches               {len(batches):>7,}")
print(f"downtime_events       {len(downtime):>7,}")
print(f"maintenance_orders    {len(maint):>7,}")
print(f"energy_consumption    {len(energy):>7,}")
