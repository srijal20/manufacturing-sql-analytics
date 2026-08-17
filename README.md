# Manufacturing Operations Analytics — SQL

Analysis of 18 months of production data across 4 plants and 12 production lines,
built to answer operational questions a plant manager would actually ask:
where output is being lost, what causes it, and what fixing it is worth.

**~19,000 batch records · ~3,000 downtime events · 6,600 daily energy readings**

---

## Headline findings

| # | Finding | Evidence |
|---|---------|----------|
| 1 | **One line accounts for the largest single output loss.** Vadodara-L2 runs at 87.0% yield against a plant average of 90.2%, costing ~2,690 tonnes of foregone output over 18 months. | Q2, Q10 |
| 2 | **Yield decays measurably between maintenance events** — 93.0% in the first 15 days after service, falling to 89.7% beyond 60 days. A 3.4-point spread. | Q5 |
| 3 | **Night shift underperforms materially.** 90.7% yield vs 92.0% on morning shift, and Grade-C output triples (40.1% vs 25.6%). | Q3 |
| 4 | **Downtime is concentrated, not diffuse.** Four mechanical causes drive 48% of all unplanned downtime; the top seven reach 78%. | Q4 |
| 5 | **Maintenance spend is not aligned to failure.** The line with the highest maintenance spend sits in the *lowest* downtime quartile, while the worst-downtime line receives mid-range spend. | Q8 |
| 6 | **Underperformance is sustained, not episodic.** Vadodara-L2 recorded an 85-consecutive-day stretch below 90% yield — a structural issue, not bad luck. | Q9 |

Full numbers and recommendations: [`FINDINGS.md`](FINDINGS.md)

---

## Schema

```
plants ──< production_lines ──< batches
                            ├──< downtime_events
                            ├──< maintenance_orders
                            └──< energy_consumption
```

| Table | Rows | Grain |
|---|---|---|
| `plants` | 4 | one row per plant |
| `production_lines` | 12 | one row per line |
| `batches` | 19,064 | one row per line per shift per day |
| `downtime_events` | 2,998 | one row per stoppage |
| `maintenance_orders` | 96 | one row per work order |
| `energy_consumption` | 6,600 | one row per line per day |

---

## SQL techniques used

| Technique | Where |
|---|---|
| Multi-table joins with aggregation | Q1, Q7 |
| `RANK()`, `AVG() OVER (PARTITION BY …)` | Q2 |
| Conditional aggregation (`FILTER`) as a pivot | Q3 |
| Pareto analysis with a running-total window | Q4 |
| Correlated subquery for "most recent prior event" | Q5 |
| `LAG()` and moving-average window frames | Q6 |
| Date-grain joins with `NULLIF` division guards | Q7 |
| `NTILE()` quartile bucketing | Q8 |
| **Gaps-and-islands** streak detection | Q9 |
| CTE chaining to a costed business recommendation | Q10 |

---

## Running it

**Option A — no database server (DuckDB):**

```bash
pip install duckdb pandas
python scripts/generate_data.py
python scripts/run_analysis.py
```

**Option B — PostgreSQL:**

```bash
python scripts/generate_data.py
createdb manufacturing_analytics
psql -d manufacturing_analytics -f sql/01_schema.sql
psql -d manufacturing_analytics -f sql/02_load.sql
psql -d manufacturing_analytics -f sql/03_analysis.sql
```

All SQL is ANSI-standard and runs unchanged on both engines.

---

## A note on the data

The dataset is **synthetically generated** (`scripts/generate_data.py`) rather than
scraped from a real plant, since plant operating data is rarely public. The
generator encodes realistic mechanisms — yield decay between maintenance cycles,
night-shift effects, age-driven energy consumption, lognormal downtime durations —
so the relationships the SQL uncovers are genuine consequences of the process
model, not values hardcoded to be found.

The generator is seeded (`random.seed(42)`), so results are fully reproducible.
