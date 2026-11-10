-- =============================================================================
-- File:        sql/03_tests/00_create_qa_helpers.sql
-- Purpose:     Assertion recorder used by every data-quality script
-- Idempotent:  yes (CREATE OR REPLACE)
-- Notes:       One helper keeps the 49 assertions declarative: each test computes
--              its metric once in a CTE and calls qa.record with the verdict.
--              run_id comes from the transaction-local setting app.run_id.
-- =============================================================================

CREATE OR REPLACE FUNCTION qa.record(
    p_check_id TEXT,
    p_table    TEXT,
    p_rule     TEXT,
    p_severity TEXT,
    p_expected TEXT,
    p_actual   TEXT,
    p_ok       BOOLEAN
) RETURNS TEXT
LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO qa.check_results
        (check_id, table_name, rule_type, severity, expected, actual, status, run_id)
    VALUES
        (p_check_id, p_table, p_rule, p_severity, p_expected, p_actual,
         CASE WHEN p_ok IS TRUE THEN 'PASS' ELSE 'FAIL' END,
         nullif(current_setting('app.run_id', true), '')::uuid);
    RETURN p_check_id;
END;
$$;

COMMENT ON FUNCTION qa.record IS 'Record one assertion verdict into qa.check_results.';
