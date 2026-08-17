-- ============================================================
-- 03_analysis.sql
-- Manufacturing Operations Analytics - business questions
--
-- Each query states the question, the technique, and the finding.
-- Findings are recorded in FINDINGS.md.
-- ============================================================


-- ------------------------------------------------------------
-- Q1. Which plants convert planned capacity into actual output
--     most effectively?
-- Technique: JOIN + aggregation + ratio metric
-- ------------------------------------------------------------
SELECT
    p.plant_name,
    p.region,
    COUNT(*)                                       AS batch_count,
    ROUND(SUM(b.planned_qty_t), 0)                 AS planned_t,
    ROUND(SUM(b.actual_qty_t), 0)                  AS actual_t,
    ROUND(100.0 * SUM(b.actual_qty_t)
                / SUM(b.planned_qty_t), 2)         AS yield_pct
FROM batches b
JOIN production_lines l ON l.line_id  = b.line_id
JOIN plants           p ON p.plant_id = l.plant_id
GROUP BY p.plant_name, p.region
ORDER BY yield_pct DESC;


-- ------------------------------------------------------------
-- Q2. Rank lines within each plant by yield, and flag any line
--     performing materially below its own plant's average.
-- Technique: window functions (RANK, AVG OVER), derived flag
-- ------------------------------------------------------------
WITH line_yield AS (
    SELECT
        p.plant_name,
        l.line_name,
        l.product_grade,
        ROUND(100.0 * SUM(b.actual_qty_t)
                    / SUM(b.planned_qty_t), 2) AS yield_pct
    FROM batches b
    JOIN production_lines l ON l.line_id  = b.line_id
    JOIN plants           p ON p.plant_id = l.plant_id
    GROUP BY p.plant_name, l.line_name, l.product_grade
)
SELECT
    plant_name,
    line_name,
    product_grade,
    yield_pct,
    RANK() OVER (PARTITION BY plant_name ORDER BY yield_pct DESC) AS rank_in_plant,
    ROUND(AVG(yield_pct) OVER (PARTITION BY plant_name), 2)       AS plant_avg_yield,
    ROUND(yield_pct
        - AVG(yield_pct) OVER (PARTITION BY plant_name), 2)       AS gap_vs_plant,
    CASE
        WHEN yield_pct < AVG(yield_pct) OVER (PARTITION BY plant_name) - 3
        THEN 'UNDERPERFORMING'
        ELSE 'OK'
    END                                                           AS status
FROM line_yield
ORDER BY plant_name, rank_in_plant;


-- ------------------------------------------------------------
-- Q3. Does shift timing affect output quality?
-- Technique: conditional aggregation (pivot without PIVOT)
-- ------------------------------------------------------------
SELECT
    shift,
    COUNT(*)                                                  AS batches,
    ROUND(100.0 * SUM(actual_qty_t) / SUM(planned_qty_t), 2)  AS yield_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE quality_grade = 'A')
                / COUNT(*), 1)                                AS grade_a_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE quality_grade = 'C')
                / COUNT(*), 1)                                AS grade_c_pct
FROM batches
GROUP BY shift
ORDER BY yield_pct DESC;


-- ------------------------------------------------------------
-- Q4. What drives downtime, and which causes dominate?
-- Technique: aggregation + window for share-of-total (Pareto)
-- ------------------------------------------------------------
WITH cause_totals AS (
    SELECT
        category,
        root_cause,
        COUNT(*)          AS events,
        SUM(duration_min) AS total_min
    FROM downtime_events
    WHERE category <> 'Planned'
    GROUP BY category, root_cause
)
SELECT
    category,
    root_cause,
    events,
    total_min,
    ROUND(100.0 * total_min / SUM(total_min) OVER (), 2)      AS pct_of_downtime,
    ROUND(100.0 * SUM(total_min) OVER (ORDER BY total_min DESC
                                       ROWS UNBOUNDED PRECEDING)
                / SUM(total_min) OVER (), 2)                  AS cumulative_pct
FROM cause_totals
ORDER BY total_min DESC;


-- ------------------------------------------------------------
-- Q5. Does yield decay as time since last maintenance grows?
--     (The core question: is maintenance cadence right?)
-- Technique: correlated subquery for "last event before",
--            bucketing, then aggregation
-- ------------------------------------------------------------
WITH batch_maint AS (
    SELECT
        b.batch_id,
        b.line_id,
        b.planned_qty_t,
        b.actual_qty_t,
        CAST(b.start_time AS DATE) AS batch_date,
        (
            SELECT MAX(m.closed_date)
            FROM maintenance_orders m
            WHERE m.line_id = b.line_id
              AND m.closed_date <= CAST(b.start_time AS DATE)
        ) AS last_maint_date
    FROM batches b
),
bucketed AS (
    SELECT
        CASE
            WHEN batch_date - last_maint_date <= 15 THEN '00-15 days'
            WHEN batch_date - last_maint_date <= 30 THEN '16-30 days'
            WHEN batch_date - last_maint_date <= 45 THEN '31-45 days'
            WHEN batch_date - last_maint_date <= 60 THEN '46-60 days'
            ELSE '60+ days'
        END AS days_since_maintenance,
        planned_qty_t,
        actual_qty_t
    FROM batch_maint
    WHERE last_maint_date IS NOT NULL
)
SELECT
    days_since_maintenance,
    COUNT(*)                                                 AS batches,
    ROUND(100.0 * SUM(actual_qty_t) / SUM(planned_qty_t), 2) AS yield_pct
FROM bucketed
GROUP BY days_since_maintenance
ORDER BY days_since_maintenance;


-- ------------------------------------------------------------
-- Q6. Monthly yield trend per plant, with month-over-month
--     change and a 3-month moving average.
-- Technique: LAG, moving-window AVG, date truncation
-- ------------------------------------------------------------
WITH monthly AS (
    SELECT
        p.plant_name,
        DATE_TRUNC('month', b.start_time)                        AS month,
        ROUND(100.0 * SUM(b.actual_qty_t)
                    / SUM(b.planned_qty_t), 2)                   AS yield_pct
    FROM batches b
    JOIN production_lines l ON l.line_id  = b.line_id
    JOIN plants           p ON p.plant_id = l.plant_id
    GROUP BY p.plant_name, DATE_TRUNC('month', b.start_time)
)
SELECT
    plant_name,
    CAST(month AS DATE)                                          AS month,
    yield_pct,
    ROUND(yield_pct - LAG(yield_pct) OVER (PARTITION BY plant_name
                                           ORDER BY month), 2)   AS mom_change,
    ROUND(AVG(yield_pct) OVER (PARTITION BY plant_name
                               ORDER BY month
                               ROWS BETWEEN 2 PRECEDING
                                        AND CURRENT ROW), 2)     AS moving_avg_3m
FROM monthly
ORDER BY plant_name, month;


-- ------------------------------------------------------------
-- Q7. Energy cost per tonne by line - who is least efficient?
-- Technique: multi-table join on date grain + NULLIF guard
-- ------------------------------------------------------------
WITH daily_output AS (
    SELECT
        line_id,
        CAST(start_time AS DATE) AS prod_date,
        SUM(actual_qty_t)        AS output_t
    FROM batches
    GROUP BY line_id, CAST(start_time AS DATE)
)
SELECT
    p.plant_name,
    l.line_name,
    ROUND(SUM(e.kwh)      / NULLIF(SUM(d.output_t), 0), 1) AS kwh_per_tonne,
    ROUND(SUM(e.cost_inr) / NULLIF(SUM(d.output_t), 0), 2) AS energy_cost_per_tonne,
    ROUND(SUM(e.cost_inr) / 1e6, 2)                        AS total_energy_cost_mn
FROM energy_consumption e
JOIN daily_output     d ON d.line_id = e.line_id
                       AND d.prod_date = e.reading_date
JOIN production_lines l ON l.line_id  = e.line_id
JOIN plants           p ON p.plant_id = l.plant_id
GROUP BY p.plant_name, l.line_name
ORDER BY kwh_per_tonne DESC;


-- ------------------------------------------------------------
-- Q8. Maintenance spend vs downtime avoided - are the lines we
--     spend most on actually the ones breaking down?
-- Technique: two independent aggregations joined, NTILE bucketing
-- ------------------------------------------------------------
WITH maint AS (
    SELECT line_id,
           SUM(cost_inr) AS maint_cost,
           COUNT(*)      AS maint_events
    FROM maintenance_orders
    GROUP BY line_id
),
down AS (
    SELECT line_id,
           SUM(duration_min) AS unplanned_min
    FROM downtime_events
    WHERE category <> 'Planned'
    GROUP BY line_id
)
SELECT
    p.plant_name,
    l.line_name,
    ROUND(m.maint_cost / 1e6, 2)                          AS maint_cost_mn,
    m.maint_events,
    d.unplanned_min,
    ROUND(d.unplanned_min / 60.0, 1)                      AS unplanned_hours,
    NTILE(4) OVER (ORDER BY d.unplanned_min DESC)         AS downtime_quartile
FROM maint m
JOIN down             d ON d.line_id  = m.line_id
JOIN production_lines l ON l.line_id  = m.line_id
JOIN plants           p ON p.plant_id = l.plant_id
ORDER BY d.unplanned_min DESC;


-- ------------------------------------------------------------
-- Q9. Consecutive-day underperformance streaks per line.
--     Which lines had sustained problems, not just bad days?
-- Technique: gaps-and-islands (ROW_NUMBER difference trick)
-- ------------------------------------------------------------
WITH daily AS (
    SELECT
        line_id,
        CAST(start_time AS DATE)                          AS prod_date,
        100.0 * SUM(actual_qty_t) / SUM(planned_qty_t)    AS yield_pct
    FROM batches
    GROUP BY line_id, CAST(start_time AS DATE)
),
flagged AS (
    SELECT
        line_id,
        prod_date,
        yield_pct,
        ROW_NUMBER() OVER (PARTITION BY line_id ORDER BY prod_date) -
        ROW_NUMBER() OVER (PARTITION BY line_id,
                                        CASE WHEN yield_pct < 90 THEN 1 ELSE 0 END
                           ORDER BY prod_date)            AS grp
    FROM daily
),
streaks AS (
    SELECT
        line_id,
        grp,
        MIN(prod_date)  AS streak_start,
        MAX(prod_date)  AS streak_end,
        COUNT(*)        AS streak_days,
        ROUND(AVG(yield_pct), 2) AS avg_yield
    FROM flagged
    WHERE yield_pct < 90
    GROUP BY line_id, grp
)
SELECT
    p.plant_name,
    l.line_name,
    s.streak_start,
    s.streak_end,
    s.streak_days,
    s.avg_yield
FROM streaks s
JOIN production_lines l ON l.line_id  = s.line_id
JOIN plants           p ON p.plant_id = l.plant_id
WHERE s.streak_days >= 3
ORDER BY s.streak_days DESC, s.streak_start
LIMIT 20;


-- ------------------------------------------------------------
-- Q10. Quantify the cost of the worst line: if it performed at
--      its plant's average, how much extra output would we get?
-- Technique: CTE chaining, scalar comparison, business framing
-- ------------------------------------------------------------
WITH line_perf AS (
    SELECT
        l.line_id,
        p.plant_name,
        l.line_name,
        SUM(b.planned_qty_t)                              AS planned_t,
        SUM(b.actual_qty_t)                               AS actual_t,
        100.0 * SUM(b.actual_qty_t) / SUM(b.planned_qty_t) AS yield_pct
    FROM batches b
    JOIN production_lines l ON l.line_id  = b.line_id
    JOIN plants           p ON p.plant_id = l.plant_id
    GROUP BY l.line_id, p.plant_name, l.line_name
),
peer AS (
    SELECT
        lp.*,
        AVG(yield_pct) OVER (PARTITION BY plant_name) AS plant_avg_yield
    FROM line_perf lp
)
SELECT
    plant_name,
    line_name,
    ROUND(yield_pct, 2)                                        AS yield_pct,
    ROUND(plant_avg_yield, 2)                                  AS plant_avg_yield,
    ROUND(planned_t * (plant_avg_yield - yield_pct) / 100, 0)  AS foregone_tonnes,
    ROUND(planned_t * (plant_avg_yield - yield_pct) / 100
          * 42000 / 1e6, 1)                                    AS foregone_value_mn_inr
FROM peer
WHERE yield_pct < plant_avg_yield
ORDER BY foregone_tonnes DESC;
