# Clinical Data Validation & 30-Day Readmission Cohort (MIMIC-IV Demo)

A SQL project on real, de-identified hospital data. I first **validate the data** with 10 rule-based edit checks mapped to **ALCOA+ data-integrity principles**, then **build a 30-day readmission cohort** and test how sensitive the result is to the cohort definition.

**Key result:** 30-day all-cause readmission rate of **20.4%** (53 of 260 admissions discharged alive), or **19.2%** when same-day readmissions that may be transfers are excluded.

---

## Why this project

Before moving into health data, I spent five years in GLP non-clinical studies as a Study Director and in Quality Assurance, where every result had to be traceable, complete and checked against raw data. This project applies the same habit to clinical data: **check the data before you analyse it, record what you find, and never delete records you cannot explain.**

## Data

| Item | Detail |
|---|---|
| Source | [MIMIC-IV Clinical Database Demo v2.2](https://physionet.org/content/mimic-iv-demo/2.2/) (PhysioNet), Beth Israel Deaconess Medical Center, Boston |
| Access | Open access, Open Data Commons Open Database License v1.0 |
| Size | 100 patients, 275 hospital admissions, 140 ICU stays, 4,506 diagnosis codes, 107,727 lab results |
| De-identification | Dates are shifted per patient (observed range 2110–2201), so only **within-patient time intervals** are analysed |

Raw data files are not committed to this repository. See [How to run](#how-to-run).

## Tools

SQL (DuckDB) · DBeaver · Git/GitHub

Most queries use standard SQL (joins, CTEs, window functions, CASE). Date arithmetic uses DuckDB's `date_diff`, which needs a small change on other databases (e.g. `DATEDIFF` in SQL Server).

## Repository structure

```
sql/
├── 00_load.sql               # Load 7 core tables into DuckDB
├── 01_profile.sql            # Table sizes, date range, admissions per patient
├── 02_edit_checks.sql        # 10 data-validation checks mapped to ALCOA+
└── 03_cohort_readmission.sql # 30-day readmission cohort and sensitivity analysis
reports/
├── admissions_per_patient.csv        # Output of 01_profile.sql Q3
├── edit_check_drilldown_tmp03.csv    # 24 ICU stays flagged by TMP-03
└── readmission_summary.csv           # Output of C-05 (primary and sensitivity rates)
```

---

## 1. Data profiling (`01_profile.sql`)

- **All 100 demo patients had at least one ICU stay**, so the sample over-represents critically ill patients.
- **Admissions are highly skewed:** 52 patients had a single admission, while 15 patients (6 or more admissions each) account for 138 of 275 admissions (50%).
- Per-patient lab counts sum exactly to the table total (107,727), confirming no rows were lost in aggregation.

## 2. Data validation (`02_edit_checks.sql`)

Each check returns the number of records that break the rule (0 = pass). For selected checks (CMP-01, CON-01, ACC-01), a drill-down query confirms that a zero result is not an artefact of the query itself.

| ID | Rule | ALCOA+ | Result |
|---|---|---|---|
| UNI-01 | `hadm_id` is unique in admissions | Consistent | ✅ 0 duplicates / 275 |
| UNI-02 | `stay_id` is unique in ICU stays | Consistent | ✅ 0 duplicates / 140 |
| TMP-01 | Discharge does not precede admission | Contemporaneous | ✅ 0 |
| TMP-02 | ICU discharge does not precede ICU admission | Contemporaneous | ✅ 0 |
| TMP-03 | ICU stay falls within its hospital admission | Consistent | ⚠️ **24 flagged** |
| REF-01 | Every admission links to a patient | Attributable | ✅ 0 orphans |
| REF-02 | Every ICU stay links to an admission | Attributable | ✅ 0 orphans |
| CON-01 | In-hospital death flag agrees with death time | Consistent | ✅ 0 (15 deaths, all with a death time) |
| CMP-01 | Key timestamps and demographics are not missing | Complete | ✅ 0 missing |
| ACC-01 | Blood potassium (itemid 50971) is within 1.0–10.0 mmol/L | Accurate | ✅ 0 (n = 3,022; range 2.3–8.8) |

### Investigating TMP-03

24 ICU stays fell outside their hospital admission window: 2 started before the hospital admission and 22 ended after the hospital discharge.

- **Most gaps were minutes to a few hours**, consistent with the hospital discharge time coming from an administrative (ADT) system and the ICU discharge time coming from bedside records.
- **3 gaps were longer than 24 hours**; in 2 of these the discharge time was recorded as exactly 00:00, which suggests a date without a time.

**Decision:** the records were **flagged, not deleted**. They are genuine ICU stays, and they do not affect the readmission analysis, which uses hospital admission and discharge times only.

---

## 3. 30-day readmission cohort (`03_cohort_readmission.sql`)

| Step | Method |
|---|---|
| C-01 | Attach each patient's next admission time with `LEAD() OVER (PARTITION BY subject_id ORDER BY admittime)` |
| C-02 | Days from discharge to the next admission with `date_diff` |
| C-03 | Exclude 15 in-hospital deaths (they cannot be readmitted), leaving **260 index admissions** |
| C-04 | Flag readmission within 30 days with `CASE WHEN` and compute the rate |
| C-05 | Sensitivity analysis: exclude same-day readmissions (possible transfers) |

**Checks along the way:** C-01 returned 275 rows with 100 missing next admissions (one last admission per patient), and C-02 matched a manual calculation for a sample patient.

### Results

| Definition | Readmissions | Rate |
|---|---|---|
| Next admission within 0–30 days (primary) | 53 / 260 | **20.4%** |
| Next admission within 1–30 days (same-day excluded) | 50 / 260 | **19.2%** |

Excluding the 3 same-day readmissions changes the rate by 1.2 percentage points, so **the estimate is robust to this definitional choice.**

---

## Limitations

- **Small, ICU-only sample:** 100 patients who all had an ICU stay. The rate should not be generalised to a whole hospital population.
- **Clustered admissions:** a few patients account for half of all admissions, so a small number of people can drive the readmission rate. Admissions are not independent observations.
- **Same-hospital only:** readmissions to other hospitals are not captured.
- **All-cause readmission:** planned readmissions (e.g. scheduled procedures) are not separated from unplanned ones.

## Possible next steps

- Run the same pipeline on the full MIMIC-IV database (requires credentialed access).
- Separate planned from unplanned readmissions using diagnosis or admission-type information.
- Compare readmission rates by patient characteristics (age group, admission type).

---

## How to run

```bash
# 1. Install DuckDB (macOS)
brew install duckdb

# 2. Download the demo data into data/
wget -r -N -c -np -nH --cut-dirs=3 -P data/ https://physionet.org/files/mimic-iv-demo/2.2/

# 3. Load the tables
duckdb mimic.duckdb < sql/00_load.sql

# 4. Open mimic.duckdb in DuckDB or DBeaver and run the files in order (01 → 02 → 03)
```

## Data citation

Please cite the MIMIC-IV Clinical Database Demo and PhysioNet as listed on the [dataset page](https://physionet.org/content/mimic-iv-demo/2.2/).

## Author

**Gyeongwoo Lee** — GLP toxicology (Study Director & QA) moving into health data analysis
[LinkedIn](https://linkedin.com/in/gyeongwoo-lee-dev) · [GitHub](https://github.com/gyeongwooworks-dev)
