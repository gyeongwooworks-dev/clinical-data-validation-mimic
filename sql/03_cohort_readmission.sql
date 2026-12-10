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