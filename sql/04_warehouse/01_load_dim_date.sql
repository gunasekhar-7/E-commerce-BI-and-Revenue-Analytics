-- =============================================================================
-- File:      sql/04_warehouse/01_load_dim_date.sql
-- Business:  conformed calendar for both stars (BQ-R-01, BQ-F-01)
-- Grain:     one row per calendar day
-- KPIs:      every time-series KPI
-- Sources:   stg.orders, stg.order_reviews, stg.events
-- Provenance: REAL (calendar arithmetic, no invented dates)
-- Assumes:   A-02 (analysis window), A-12 (no CURRENT_DATE anywhere)
-- Notes:     Bounds are derived from the data, never from today's date, so the
--            dimension is reproducible. It spans both retailers' periods because
--            funnel facts must reference a date key too.
-- =============================================================================

INSERT INTO warehouse.dim_date (
    date_key, full_date, year, quarter, month, month_name, day_of_month,
    day_of_week, day_name, iso_week, is_weekend, year_month, month_start_date,
    is_window_complete, provenance_tag, is_synthetic, load_run_id
)
WITH p AS (
    SELECT max(param_value::date) FILTER (WHERE param_key = 'analysis_start_date') AS d0,
           max(param_value::date) FILTER (WHERE param_key = 'analysis_end_date')   AS d1
    FROM meta.parameters
),
bounds AS (
    SELECT min(d) AS d0, max(d) AS d1
    FROM (
        SELECT purchase_date AS d FROM stg.orders
        UNION ALL SELECT delivered_customer_at::date FROM stg.orders
        UNION ALL SELECT estimated_delivery_at::date FROM stg.orders
        UNION ALL SELECT created_at::date  FROM stg.order_reviews
        UNION ALL SELECT answered_at::date FROM stg.order_reviews
        UNION ALL SELECT event_date        FROM stg.events
    ) all_dates
),
spine AS (
    SELECT g.d::date AS full_date
    FROM bounds b,
         generate_series(b.d0::timestamp, b.d1::timestamp, interval '1 day') AS g(d)
)
SELECT to_char(s.full_date, 'YYYYMMDD')::integer,
       s.full_date,
       extract(year    FROM s.full_date)::integer,
       extract(quarter FROM s.full_date)::integer,
       extract(month   FROM s.full_date)::integer,
       to_char(s.full_date, 'FMMonth'),
       extract(day     FROM s.full_date)::integer,
       extract(isodow  FROM s.full_date)::integer,
       to_char(s.full_date, 'FMDay'),
       extract(week    FROM s.full_date)::integer,
       extract(isodow FROM s.full_date) IN (6, 7),
       to_char(s.full_date, 'YYYY-MM'),
       date_trunc('month', s.full_date)::date,
       (s.full_date BETWEEN p.d0 AND p.d1),
       'REAL',
       false,
       nullif(current_setting('app.run_id', true), '')::uuid
FROM spine s
CROSS JOIN p;
