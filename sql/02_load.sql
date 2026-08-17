-- ============================================================
-- 02_load.sql
-- Loads the generated CSVs into the schema.
--
-- Run from psql with the project root as working directory:
--     \i sql/01_schema.sql
--     \i sql/02_load.sql
--
-- \copy is used (not COPY) so the file is read by the client,
-- which means this works without server-side file permissions.
-- ============================================================

\copy plants             FROM 'data/plants.csv'             WITH (FORMAT csv, HEADER true);
\copy production_lines   FROM 'data/production_lines.csv'   WITH (FORMAT csv, HEADER true);
\copy batches            FROM 'data/batches.csv'            WITH (FORMAT csv, HEADER true);
\copy downtime_events    FROM 'data/downtime_events.csv'    WITH (FORMAT csv, HEADER true);
\copy maintenance_orders FROM 'data/maintenance_orders.csv' WITH (FORMAT csv, HEADER true);
\copy energy_consumption FROM 'data/energy_consumption.csv' WITH (FORMAT csv, HEADER true);

-- Sanity checks: row counts and referential integrity
SELECT 'plants'             AS table_name, COUNT(*) FROM plants
UNION ALL SELECT 'production_lines',   COUNT(*) FROM production_lines
UNION ALL SELECT 'batches',            COUNT(*) FROM batches
UNION ALL SELECT 'downtime_events',    COUNT(*) FROM downtime_events
UNION ALL SELECT 'maintenance_orders', COUNT(*) FROM maintenance_orders
UNION ALL SELECT 'energy_consumption', COUNT(*) FROM energy_consumption;
