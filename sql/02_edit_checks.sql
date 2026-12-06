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

-- TMP-03. ICU stay must fall within its hospital admission  [ALCOA+: Consistent]
SELECT COUNT(*) AS n_violations
FROM icustays AS i
LEFT JOIN admissions AS a
       ON i.hadm_id = a.hadm_id
WHERE i.intime < a.admittime
   OR i.outtime > a.dischtime;
-- Result: 24 violations (2 ICU admissions before hospital admission, 22 ICU discharges after hospital discharge)
-- Most differences are minutes to a few hours, consistent with ADT vs bedside recording differences.
-- 3 records exceed 24 hours (2 with discharge time recorded as 00:00) -> flagged for review, not deleted.

-- TMP-03 drill-down: list violating ICU stays with the size of each gap
SELECT i.subject_id, i.hadm_id, i.stay_id,
       a.admittime, i.intime, i.outtime, a.dischtime,
       a.admittime - i.intime  AS gap_before_admit,
       i.outtime   - a.dischtime AS gap_after_disch
FROM icustays AS i
LEFT JOIN admissions AS a
       ON i.hadm_id = a.hadm_id
WHERE i.intime < a.admittime
   OR i.outtime > a.dischtime
ORDER BY gap_after_disch DESC;


-- CON-01. hospital_expire_flag must agree with deathtime  [ALCOA+: Consistent]
SELECT COUNT(*) AS n_violations
FROM admissions
WHERE ( hospital_expire_flag = 1 AND deathtime IS NULL)
   OR ( hospital_expire_flag = 0 AND deathtime IS NOT NULL);
-- Result: 0 violations -> PASS (15 in-hospital deaths all have deathtime; 260 survivors have none)
-- Note: these 15 admissions must be excluded from the 30-day readmission cohort.

-- CON-01 drill-down: cross-tabulation of flag vs deathtime presence
SELECT hospital_expire_flag,
       deathtime IS NULL AS deathtime_missing,
       COUNT(*) AS n
FROM admissions
GROUP BY hospital_expire_flag, deathtime_missing;




