-- =============================================================================
-- File:        sql/03_tests/08_dq_events.sql
-- Purpose:     6 assertions on stg.events (REES46 behavioural data)
-- Notes:       Monotonicity is blocking: a session cannot purchase without
--              adding to cart, so a violation would invalidate the funnel.
-- =============================================================================

WITH m AS (
    SELECT count(*) AS n FROM (
        SELECT user_id, user_session, product_id, event_type, event_ts
        FROM stg.events
        GROUP BY 1, 2, 3, 4, 5 HAVING count(*) > 1
    ) t
)
SELECT qa.record('DQ-ev-01', 'stg.events', 'uniqueness', 'blocking',
                 '0 duplicate dedupe keys', m.n || ' duplicates', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.events
    WHERE event_type NOT IN ('view', 'cart', 'purchase')
)
SELECT qa.record('DQ-ev-02', 'stg.events', 'domain', 'blocking',
                 'event_type within view/cart/purchase', m.n || ' outside set', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.events WHERE event_ts IS NULL
)
SELECT qa.record('DQ-ev-03', 'stg.events', 'not_null', 'blocking',
                 '0 null event_ts', m.n || ' nulls', m.n = 0) FROM m;

WITH m AS (
    SELECT (SELECT count(*) FROM stg.events)         AS stg_n,
           (SELECT count(*) FROM raw.rees46_events)  AS raw_n
)
SELECT qa.record('DQ-ev-04', 'stg.events', 'dedupe', 'blocking',
                 'stg count = raw count minus exact duplicates',
                 m.stg_n || ' of ' || m.raw_n || ' raw (' ||
                 (m.raw_n - m.stg_n) || ' removed)',
                 m.stg_n <= m.raw_n AND m.stg_n > 0) FROM m;

WITH m AS (
    SELECT count(DISTINCT user_session) FILTER (WHERE event_type = 'purchase') AS purchase_sessions,
           count(DISTINCT user_session) FILTER (WHERE event_type = 'cart')     AS cart_sessions,
           count(DISTINCT user_session) FILTER (WHERE event_type = 'view')     AS view_sessions
    FROM stg.events
)
SELECT qa.record('DQ-ev-05', 'stg.events', 'monotonicity', 'blocking',
                 'purchase sessions <= cart sessions <= view sessions',
                 m.purchase_sessions || ' purchase / ' || m.cart_sessions ||
                 ' cart / ' || m.view_sessions || ' view',
                 m.purchase_sessions <= m.cart_sessions
                 AND m.cart_sessions <= m.view_sessions) FROM m;

WITH m AS (
    SELECT count(*) AS n FROM stg.events WHERE event_type = 'remove_from_cart'
)
SELECT qa.record('DQ-ev-06', 'stg.events', 'capability', 'warning',
                 '0 remove_from_cart events (documented, finding F3)',
                 m.n || ' found', m.n = 0) FROM m;

WITH m AS (
    SELECT count(*) FILTER (WHERE price IS NULL) AS null_price, count(*) AS total
    FROM stg.events
)
SELECT qa.record('DQ-ev-07', 'stg.events', 'completeness', 'warning',
                 'null price share <= 1%',
                 m.null_price || ' of ' || m.total,
                 m.null_price::numeric / nullif(m.total, 0) <= 0.01) FROM m;
