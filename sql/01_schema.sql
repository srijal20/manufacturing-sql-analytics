-- ============================================================
-- 01_schema.sql
-- Manufacturing Operations Analytics - schema definition
-- Target: PostgreSQL 14+ (also runs on DuckDB)
-- ============================================================

DROP TABLE IF EXISTS energy_consumption;
DROP TABLE IF EXISTS downtime_events;
DROP TABLE IF EXISTS maintenance_orders;
DROP TABLE IF EXISTS batches;
DROP TABLE IF EXISTS production_lines;
DROP TABLE IF EXISTS plants;

CREATE TABLE plants (
    plant_id          INTEGER PRIMARY KEY,
    plant_name        VARCHAR(50)  NOT NULL,
    region            VARCHAR(20)  NOT NULL,
    commissioned_date DATE         NOT NULL,
    capacity_tpd      INTEGER      NOT NULL CHECK (capacity_tpd > 0)
);

CREATE TABLE production_lines (
    line_id       INTEGER PRIMARY KEY,
    plant_id      INTEGER      NOT NULL REFERENCES plants(plant_id),
    line_name     VARCHAR(50)  NOT NULL,
    product_grade VARCHAR(20)  NOT NULL
);

CREATE TABLE batches (
    batch_id      INTEGER PRIMARY KEY,
    line_id       INTEGER      NOT NULL REFERENCES production_lines(line_id),
    start_time    TIMESTAMP    NOT NULL,
    end_time      TIMESTAMP    NOT NULL,
    shift         VARCHAR(10)  NOT NULL CHECK (shift IN ('Morning','Evening','Night')),
    planned_qty_t NUMERIC(10,2) NOT NULL,
    actual_qty_t  NUMERIC(10,2) NOT NULL,
    quality_grade CHAR(1)      NOT NULL CHECK (quality_grade IN ('A','B','C'))
);

CREATE TABLE downtime_events (
    event_id     INTEGER PRIMARY KEY,
    line_id      INTEGER      NOT NULL REFERENCES production_lines(line_id),
    start_time   TIMESTAMP    NOT NULL,
    end_time     TIMESTAMP    NOT NULL,
    category     VARCHAR(20)  NOT NULL,
    root_cause   VARCHAR(60)  NOT NULL,
    duration_min INTEGER      NOT NULL CHECK (duration_min > 0)
);

CREATE TABLE maintenance_orders (
    order_id         INTEGER PRIMARY KEY,
    line_id          INTEGER     NOT NULL REFERENCES production_lines(line_id),
    opened_date      DATE        NOT NULL,
    closed_date      DATE        NOT NULL,
    maintenance_type VARCHAR(20) NOT NULL,
    cost_inr         NUMERIC(12,2) NOT NULL
);

CREATE TABLE energy_consumption (
    line_id      INTEGER       NOT NULL REFERENCES production_lines(line_id),
    reading_date DATE          NOT NULL,
    kwh          NUMERIC(12,1) NOT NULL,
    cost_inr     NUMERIC(12,2) NOT NULL,
    PRIMARY KEY (line_id, reading_date)
);

-- Indexes on the columns the analytical queries filter and join on
CREATE INDEX idx_batches_line_start    ON batches(line_id, start_time);
CREATE INDEX idx_downtime_line_start   ON downtime_events(line_id, start_time);
CREATE INDEX idx_maint_line_opened     ON maintenance_orders(line_id, opened_date);
CREATE INDEX idx_energy_date           ON energy_consumption(reading_date);
