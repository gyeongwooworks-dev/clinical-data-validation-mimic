-- 02_edit_checks.sql : Data validation checks on MIMIC-IV demo
-- Each check returns the number of records violating the rule (0 = pass).

-- UNI-01. hadm_id must be unique in admissions  [ALCOA+: Consistent]

SELECT COUNT(*)                     AS n_rows,
       COUNT(DISTINCT hadm_id)     AS n_unique_hadm,
       COUNT(*) - COUNT(DISTINCT hadm_id)          AS n_duplicates
FROM admissions;
-- Result: 275 rows, 275 unique hadm_id, 0 duplicates -> PASS
