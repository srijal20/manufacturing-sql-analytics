# Findings & Recommendations

Analysis period: Jan 2024 – Jun 2025 (550 days, 4 plants, 12 lines)
Overall yield across the network: **91.57%**

---

## 1. Vadodara-L2 is the single largest recoverable loss

Vadodara-L2 runs at **87.01% yield** against a plant average of **90.23%** — a
3.2-point gap, the widest line-to-plant gap in the network.

At the plant average it would have produced an additional **~2,690 tonnes** over
the period, worth roughly **₹113M** at an assumed ₹42,000/tonne realisation.

This is not sampling noise. Q9 shows the line recorded an **85-consecutive-day**
stretch below 90% yield, plus four further stretches of 45+ days. Sustained
underperformance of that length points to a structural cause — equipment
condition or process configuration — not day-to-day variation.

Vadodara-L2 is also the **most energy-intensive line** in the network
(139.4 kWh/tonne vs a 128–132 typical range), which is consistent with equipment
running outside its efficient operating envelope.

> **Recommendation:** Commission a root-cause investigation on Vadodara-L2.
> The yield gap and the energy penalty pointing the same direction suggests a
> mechanical condition problem rather than an operating-practice one.

---

## 2. Maintenance intervals are too long

Yield falls monotonically with time since last maintenance:

| Days since maintenance | Batches | Yield |
|---|---|---|
| 0–15 | 4,380 | **93.02%** |
| 16–30 | 4,116 | 92.18% |
| 31–45 | 3,880 | 91.42% |
| 46–60 | 2,996 | 90.55% |
| 60+ | 2,338 | **89.65%** |

The spread from freshest to stalest is **3.37 percentage points**, and the decay
is close to linear at roughly 0.055 points per day.

Batches running at 60+ days since maintenance represent 12.3% of all production.

> **Recommendation:** Model the tradeoff between shortened maintenance intervals
> (more planned downtime, higher maintenance spend) and the yield recovered.
> The decay curve is steep enough that the current cadence is likely past optimal
> — but the crossover point needs the maintenance cost per event, which this
> analysis has but has not yet optimised against.

---

## 3. Night shift underperforms on both yield and quality

| Shift | Batches | Yield | Grade-A | Grade-C |
|---|---|---|---|---|
| Morning | 6,600 | 92.04% | 15.3% | 25.6% |
| Evening | 6,232 | 91.95% | 14.9% | 26.0% |
| **Night** | 6,232 | **90.70%** | **4.7%** | **40.1%** |

The yield gap is 1.3 points, but the quality mix gap is far more dramatic:
Grade-A output drops by roughly two-thirds and Grade-C output rises by more than
half. Morning and evening shifts are statistically indistinguishable, which
isolates the effect to the night shift specifically rather than a general
time-of-day trend.

> **Recommendation:** The quality-mix collapse is disproportionate to the yield
> gap, which argues against a pure equipment explanation. Worth investigating
> staffing experience distribution, supervision coverage, and whether QC sampling
> practice differs overnight.

---

## 4. Downtime is concentrated in a few mechanical causes

Excluding planned stoppages, the top causes by total minutes lost:

| Cause | Category | Events | Minutes | Cumulative % |
|---|---|---|---|---|
| Valve jam | Mechanical | 291 | 15,437 | 13.4% |
| Pump seal failure | Mechanical | 304 | 14,655 | 26.1% |
| Conveyor fault | Mechanical | 274 | 12,841 | 37.2% |
| Bearing wear | Mechanical | 279 | 12,784 | **48.2%** |
| Temperature excursion | Process | 260 | 11,977 | 58.6% |
| Feed quality deviation | Process | 237 | 11,502 | 68.6% |
| Off-spec product | Process | 230 | 11,448 | **78.5%** |

Four mechanical causes account for nearly half of all unplanned downtime; seven
causes reach 78%. This is a textbook Pareto distribution and means targeted
intervention is viable.

> **Recommendation:** A condition-monitoring programme scoped to just seals,
> bearings, valves and conveyors addresses ~48% of unplanned downtime.

---

## 5. Maintenance spend is not aligned to failure rate

| Line | Maintenance spend | Unplanned downtime | Downtime quartile |
|---|---|---|---|
| Paradip-L1 | ₹11.72M | 147.7 h | 3rd |
| Panipat-L2 | ₹5.57M | 150.6 h | 3rd |
| **Vadodara-L2** | ₹5.40M | **229.7 h** | **1st (worst)** |

The highest-spend line (Paradip-L1, at more than double the next) sits in the
third downtime quartile, while the worst-downtime line receives less than half
that spend. Spend and failure are close to uncorrelated across the network.

> **Recommendation:** Re-baseline the maintenance budget against actual downtime
> and yield impact rather than historical allocation. Vadodara-L2 is under-served
> relative to its failure rate.

---

## Caveats

- The dataset is synthetically generated; the mechanisms are realistic but the
  absolute figures are not from a real plant.
- The ₹42,000/tonne realisation in the value estimate is an assumption, not
  derived from the data. The tonnage figure is robust; the rupee figure scales
  linearly with that assumption.
- Correlation between maintenance recency and yield does not by itself establish
  causation, though the mechanism is physically plausible and the relationship is
  monotonic across all five buckets.
