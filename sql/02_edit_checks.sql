-- 02_edit_checks.sql : Data validation checks on MIMIC-IV demo
-- Each check returns the number of records violating the rule (0 = pass).

-- UNI-01. hadm_id must be unique in admissions  [ALCOA+: Consistent]

SELECT COUNT(*)                     AS n_rows,
       COUNT(DISTINCT hadm_id)     AS n_unique_hadm,
       COUNT(*) - COUNT(DISTINCT hadm_id)          AS n_duplicates
FROM admissions;
-- Result: 275 rows, 275 unique hadm_id, 0 duplicates -> PASS



-- UNI-02. stay_id must be unique in icustays  [ALCOA+: Consistent]
SELECT COUNT(*)                     AS n_rows,
       COUNT(DISTINCT stay_id)     AS n_unique_stay,
       COUNT(*) - COUNT(DISTINCT stay_id)          AS n_duplicates
FROM icustays;
-- Result: 140 rows, 140 unique stay_id, 0 duplicates -> PASS


-- TMP-01. dischtime must not precede admittime  [ALCOA+: Contemporaneous]
SELECT COUNT(*) AS n_violations
FROM admissions
WHERE dischtime < admittime ;
-- Result: 0 violations -> PASS (rows with NULL dischtime are not evaluated here; see CMP-01)


-- TMP-02. ICU outtime must not precede intime  [ALCOA+: Contemporaneous]
SELECT COUNT(*) AS n_violations
FROM icustays
WHERE outtime < intime ;
-- Result: 0 violations -> PASS (rows with NULL outtime are not evaluated here; see CMP-01)


-- REF-01. Every admission must belong to a patient in patients  [ALCOA+: Attributable]
SELECT COUNT(*) AS n_violations
FROM admissions AS a
LEFT JOIN patients AS p
ON a.subject_id = p.subject_id
WHERE p.subject_id IS NULL;
-- Result: 0 violations -> PASS (all 275 admissions link to a patient)


-- REF-02. Every ICU stay must belong to an admission in admissions  [ALCOA+: Attributable]
SELECT COUNT(*) AS n_violations
FROM icustays AS i
LEFT JOIN admissions AS a
ON i.hadm_id = a.hadm_id
WHERE a.hadm_id IS NULL;
-- Result: 0 violations -> PASS (all 140 ICU stays link to an admission)




















