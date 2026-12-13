-- 03_cohort_readmission.sql : 30-day readmission cohort on MIMIC-IV demo
-- Unit of analysis: one row per hospital admission

-- C-01. Attach each patient's next admission time to every admission
SELECT subject_id, hadm_id, admittime, dischtime,
       LEAD(admittime) OVER (PARTITION BY subject_id ORDER BY admittime) AS next_admittime
FROM admissions
ORDER BY subject_id, admittime;

-- C-01 check: expect 275 rows and 100 NULLs (one last admission per patient)
WITH adm_next AS (
    SELECT subject_id, hadm_id, admittime, dischtime,
       LEAD(admittime) OVER (PARTITION BY subject_id ORDER BY admittime) AS next_admittime
	FROM admissions
)
SELECT COUNT(*)                          AS n_rows,
       COUNT(*) - COUNT(next_admittime)  AS n_last_admissions
FROM adm_next;
-- Result: 275 rows, 100 NULL next_admittime (= 100 patients' last admissions) -> PASS
-- 175 admissions have a subsequent admission and are candidates for readmission.

-- C-02. Days from discharge to next admission
WITH adm_next AS (
    SELECT subject_id, hadm_id, admittime, dischtime,
       LEAD(admittime) OVER (PARTITION BY subject_id ORDER BY admittime) AS next_admittime
	FROM admissions
)
SELECT subject_id, hadm_id, dischtime, next_admittime,
       date_diff('day', dischtime, next_admittime) AS days_to_next
FROM adm_next
ORDER BY subject_id, dischtime;
-- Result: e.g. patient 10000032 -> 50, 26, 11 days, NULL (matches manual check)
-- Note: some next admissions start 0 days after discharge (same minute) -> likely transfers, review in C-04.

-- C-03. Exclude in-hospital deaths (they cannot be readmitted)
WITH adm_next AS (
    SELECT subject_id, hadm_id, admittime, dischtime, hospital_expire_flag,
           LEAD(admittime) OVER (PARTITION BY subject_id ORDER BY admittime) AS next_admittime
    FROM admissions
)
SELECT subject_id, hadm_id, dischtime, next_admittime,
       date_diff('day', dischtime, next_admittime) AS days_to_next
FROM adm_next
WHERE hospital_expire_flag = 0
ORDER BY subject_id, dischtime;
-- Result: 260 admissions (275 total - 15 in-hospital deaths) -> analysis cohort

-- C-04. 30-day readmission rate among admissions discharged alive
WITH adm_next AS (
    SELECT subject_id, hadm_id, admittime, dischtime, hospital_expire_flag,
           LEAD(admittime) OVER (PARTITION BY subject_id ORDER BY admittime) AS next_admittime
    FROM admissions
),
cohort AS (
    SELECT subject_id, hadm_id, dischtime, next_admittime,
       date_diff('day', dischtime, next_admittime) AS days_to_next,
       CASE WHEN date_diff('day', dischtime, next_admittime) <= 30 THEN 1 ELSE 0 END AS readmit_30d
FROM adm_next
WHERE hospital_expire_flag = 0
)
SELECT COUNT(*)          AS n_index_admissions,
       SUM(readmit_30d)  AS n_readmitted_30d,
       AVG(readmit_30d)  AS readmission_rate
FROM cohort;
-- Result: 260 index admissions, 53 readmitted within 30 days -> 30-day readmission rate 20.4%
-- Caveats: ICU-only demo sample (100 patients); admissions concentrated in a few patients;
--          includes 0-day "readmissions" that may be transfers (see C-05 sensitivity analysis).


-- C-05. Sensitivity analysis: exclude 0-day "readmissions" (possible transfers)
WITH adm_next AS (
    SELECT subject_id, hadm_id, admittime, dischtime, hospital_expire_flag,
           LEAD(admittime) OVER (PARTITION BY subject_id ORDER BY admittime) AS next_admittime
    FROM admissions
),
cohort AS (
    SELECT subject_id, hadm_id, dischtime, next_admittime,
           date_diff('day', dischtime, next_admittime) AS days_to_next,
           CASE WHEN date_diff('day', dischtime, next_admittime) <= 30 THEN 1 ELSE 0 END AS readmit_30d,
           CASE WHEN date_diff('day', dischtime, next_admittime) BETWEEN 1 AND 30 THEN 1 ELSE 0 END AS readmit_30d_excl_0
    FROM adm_next
    WHERE hospital_expire_flag = 0
)
SELECT COUNT(*)                                AS n_index_admissions,
       SUM(readmit_30d)                        AS n_readmit_30d,
       SUM(readmit_30d_excl_0)                 AS n_readmit_30d_excl_0,
       ROUND(100 * AVG(readmit_30d), 1)        AS pct_readmit_30d,
       ROUND(100 * AVG(readmit_30d_excl_0), 1) AS pct_readmit_30d_excl_0
FROM cohort;
-- Result: 53 -> 50 readmissions (3 same-day); 20.4% -> 19.2%
-- Interpretation: the rate is robust to excluding possible same-day transfers (1.2 percentage-point change).




















