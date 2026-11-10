-- =============================================================================
-- File:        sql/02_staging/02_stg_customers.sql
-- Grain:       one row per order-scoped customer_id
-- Provenance:  REAL
-- Assumes:     A-05 (customer_unique_id is the person), A-27 (marketplace view)
-- Notes:       zip prefixes keep TEXT because Brazilian prefixes carry leading zeros.
--              City is lowercased and trimmed for join stability; state uppercased.
-- =============================================================================

TRUNCATE stg.customers;

WITH typed AS (
    SELECT DISTINCT ON (customer_id)
           trim(customer_id)                            AS customer_id,
           trim(customer_unique_id)                     AS customer_unique_id,
           lpad(trim(customer_zip_code_prefix), 5, '0') AS zip_code_prefix,
           lower(trim(customer_city))                   AS city,
           upper(trim(customer_state))                  AS state,
           CASE
               WHEN customer_id IS NULL OR trim(customer_id) = '' THEN 'null customer_id'
               WHEN customer_unique_id IS NULL OR trim(customer_unique_id) = '' THEN 'null customer_unique_id'
               WHEN length(lpad(trim(customer_zip_code_prefix), 5, '0')) <> 5 THEN 'zip prefix not 5 chars'
           END AS reject_reason
    FROM raw.olist_customers
    ORDER BY customer_id
),
rejected AS (
    INSERT INTO qa.rejected_rows (source_table, source_file, reason, row_data, run_id)
    SELECT 'stg.customers', 'olist_customers_dataset.csv', reject_reason, to_jsonb(t), nullif(current_setting('app.run_id', true), '')::uuid
    FROM typed t
    WHERE reject_reason IS NOT NULL
    RETURNING 1
)
INSERT INTO stg.customers (customer_id, customer_unique_id, zip_code_prefix, city, state)
SELECT customer_id, customer_unique_id, zip_code_prefix, city, state
FROM typed
WHERE reject_reason IS NULL;
