# PAN Number Validation Project (SQL)

![MySQL](https://img.shields.io/badge/MySQL-8.0%2B-4479A1?logo=mysql&logoColor=white)
![MySQL Workbench](https://img.shields.io/badge/MySQL%20Workbench-26.10-00758F?logo=mysql&logoColor=white)
![DBeaver](https://img.shields.io/badge/DBeaver-Import%2FExport-372923?logo=dbeaver&logoColor=white)
![SQL](https://img.shields.io/badge/Language-SQL-orange)
![Regex](https://img.shields.io/badge/Technique-Regex%20Validation-blueviolet)
![CSV](https://img.shields.io/badge/Data-CSV-success)
![GitHub](https://img.shields.io/badge/Docs-GitHub%20Markdown-181717?logo=github&logoColor=white)

Cleaning and validating a dataset of Indian Permanent Account Numbers (PAN) using **MySQL**, with step-by-step instructions for **MySQL Workbench**, **DBeaver** and the **mysql command line**.

> **Why three tools?** Recent MySQL Workbench releases (26.x) no longer ship the old Table Data Import/Export wizards. This guide shows how to import and export your data with plain SQL in Workbench, with DBeaver's built-in wizards, or with the `mysql` CLI.

---

## Table of Contents
1. [Objective](#objective)
2. [Dataset](#dataset)
3. [Validation Rules](#validation-rules)
4. [Tools Used](#tools-used)
5. [Step 1: Import the CSV](#step-1-import-the-csv)
6. [Step 2: Profile the Raw Data](#step-2-profile-the-raw-data)
7. [Step 3: Clean the Data](#step-3-clean-the-data)
8. [Step 4: Validate (Valid / Invalid)](#step-4-validate-valid--invalid)
9. [Step 5: Summary Report](#step-5-summary-report)
10. [Step 6: Export the Results](#step-6-export-the-results)
11. [Results](#results)
12. [Troubleshooting](#troubleshooting)
13. [Repository Structure](#repository-structure)

---

## Objective
Clean a PAN dataset and classify every record as **Valid PAN** or **Invalid PAN**, then produce a summary report with:
- Total records processed
- Total valid PANs
- Total invalid PANs
- Total missing or incomplete PANs

## Dataset
- File: `raw_pancard.csv`
- One column: `Pan_Numbers`
- 10,000 data rows

The data is deliberately messy:
- Blank rows and whitespace-only rows
- Leading and trailing spaces, and tabs
- Lowercase letters (`jolbg7887a`)
- Duplicates
- Wrong lengths
- Special characters and placeholders (`N/A`, `VCFPY4961@`, `YCYTU7302Q.`)
- Letter/digit mix-ups (`QMFAV3O26N`, letter O instead of zero)

## Validation Rules
A valid PAN follows the format `AAAAA1234A`:

| Part | Rule |
|---|---|
| Length | Exactly 10 characters |
| Characters 1-5 | Uppercase letters; no two adjacent characters the same (`AABCD` invalid); not a straight sequence (`ABCDE` invalid) |
| Characters 6-9 | Digits; no two adjacent digits the same (`1123` invalid); not a straight sequence (`1234` invalid) |
| Character 10 | Uppercase letter |

Anything incomplete, mis-formatted, or containing non-alphanumeric characters is **Invalid**.

## Tools Used

| Tool | Version | Used for |
|---|---|---|
| ![MySQL](https://img.shields.io/badge/-MySQL-4479A1?logo=mysql&logoColor=white) | Community Server 8.0+ | Database engine: storing, cleaning and validating the data |
| ![MySQL Workbench](https://img.shields.io/badge/-MySQL%20Workbench-00758F?logo=mysql&logoColor=white) | 26.10 | Writing and running the SQL, viewing results, exporting result sets |
| ![DBeaver](https://img.shields.io/badge/-DBeaver-372923?logo=dbeaver&logoColor=white) | Any recent | Import and export wizards (alternative to Workbench) |
| ![Terminal](https://img.shields.io/badge/-mysql%20CLI-black?logo=gnubash&logoColor=white) | Bundled with MySQL | `LOAD DATA LOCAL INFILE` import and command-line export |
| ![SQL](https://img.shields.io/badge/-SQL-orange) | MySQL dialect | `CREATE TABLE AS`, views, `CASE`, aggregates |
| ![Regex](https://img.shields.io/badge/-Regex-blueviolet) | MySQL 8 (ICU) | `REGEXP_REPLACE` for cleaning and `REGEXP_LIKE` for format validation |
| ![CSV](https://img.shields.io/badge/-CSV-success) | Plain text | Input dataset and cleaned output |
| ![GitHub](https://img.shields.io/badge/-GitHub-181717?logo=github&logoColor=white) | n/a | Hosting the project and this README |

**SQL features used:** `DISTINCT`, `REGEXP_REPLACE`, `REGEXP_LIKE`, `UPPER`, `SUBSTRING`, `LEFT`, `INSTR`, `CASE WHEN`, `SUM`/`COUNT`, subqueries, views, `GROUP BY`.

**Requirement:** MySQL **8.0 or later** (the regex functions do not exist in 5.7).

---

## Step 1: Import the CSV

First create the database and an empty table. Every method below needs this (run it in any tool):

```sql
CREATE DATABASE IF NOT EXISTS pan_project;
USE pan_project;

DROP TABLE IF EXISTS raw_pancard_csv;
CREATE TABLE raw_pancard_csv (
    Pan_Numbers VARCHAR(100)
);
```

Use `VARCHAR`, not a numeric type, so nothing gets mangled on import.

### Option A: MySQL Workbench (SQL only, no wizard needed)
1. Open **Database > Manage Connections**, select your connection, go to the **Advanced** tab and add this to the **Others** box:
   ```
   OPT_LOCAL_INFILE=1
   ```
2. Save, then **disconnect and reconnect**.
3. Confirm the server allows it:
   ```sql
   SHOW GLOBAL VARIABLES LIKE 'local_infile';   -- should be ON
   ```
   If it is OFF, run `SET GLOBAL local_infile = 1;` as an admin.
4. Load the file (use forward slashes, even on Windows):
   ```sql
   LOAD DATA LOCAL INFILE 'C:/path/to/raw_pancard.csv'
   INTO TABLE raw_pancard_csv
   FIELDS TERMINATED BY ','
   OPTIONALLY ENCLOSED BY '"'
   LINES TERMINATED BY '\n'      -- use '\r\n' if the file has Windows line endings
   IGNORE 1 LINES                -- skip the header row
   (Pan_Numbers);
   ```

### Option B: DBeaver (wizard)
1. Connect to your MySQL server and open the `pan_project` database.
2. Expand **Tables**, right-click `raw_pancard_csv` and choose **Import Data**.
3. Select **CSV**, pick the file, and check these settings: header row on, delimiter `,`.
4. Map the single column to `Pan_Numbers` and finish.

> If DBeaver complains about `allowLoadLocalInfile`, edit the connection, open **Driver properties** and set `allowLoadLocalInfile=true`.

### Option C: MySQL command line
```bash
mysql --local-infile=1 -u root -p pan_project
```
Then run the same `LOAD DATA LOCAL INFILE ...` statement from Option A.

### Verify the import
```sql
SELECT COUNT(*) AS raw_rows FROM raw_pancard_csv;   -- ~10,000
SELECT * FROM raw_pancard_csv LIMIT 10;
```

---

## Step 2: Profile the Raw Data
```sql
USE pan_project;

SELECT COUNT(*) AS total_rows,
       SUM(Pan_Numbers IS NULL
           OR REGEXP_REPLACE(Pan_Numbers, '\\s', '') = '')           AS missing_rows,
       SUM(Pan_Numbers <> TRIM(Pan_Numbers))                         AS rows_with_edge_spaces,
       SUM(REGEXP_LIKE(Pan_Numbers, '[a-z]', 'c'))                   AS rows_with_lowercase,
       COUNT(DISTINCT UPPER(REGEXP_REPLACE(Pan_Numbers, '\\s', ''))) AS distinct_after_cleaning
FROM raw_pancard_csv;
```

## Step 3: Clean the Data
Remove missing values, strip **all** whitespace (spaces, tabs, `\r`), convert to uppercase and drop duplicates.

> `TRIM()` in MySQL only removes spaces, not tabs, so `REGEXP_REPLACE(..., '\\s', '')` is used instead.

Punctuation (`.`, `,`, `@`, `*`, and so on) is **not** stripped. The project rules say any PAN with non-alphanumeric characters is Invalid, so those rows stay in the data and are classified as Invalid.

```sql
USE pan_project;

DROP TABLE IF EXISTS pan_cleaned;
CREATE TABLE pan_cleaned AS
SELECT DISTINCT UPPER(REGEXP_REPLACE(Pan_Numbers, '\\s', '')) AS pan_number
FROM raw_pancard_csv
WHERE Pan_Numbers IS NOT NULL
  AND REGEXP_REPLACE(Pan_Numbers, '\\s', '') <> '';

SELECT COUNT(*) AS rows_after_cleaning FROM pan_cleaned;
```

## Step 4: Validate (Valid / Invalid)
A single view does all the checks, with no stored functions or `DELIMITER` needed:

```sql
USE pan_project;

DROP VIEW IF EXISTS vw_pan_status;
CREATE VIEW vw_pan_status AS
SELECT pan_number,
       CASE
         -- 5 letters + 4 digits + 1 letter, exactly 10 characters
         WHEN REGEXP_LIKE(pan_number, '^[A-Z]{5}[0-9]{4}[A-Z]$', 'c')
          -- no two neighbouring letters / digits the same
          AND NOT REGEXP_LIKE(LEFT(pan_number, 5), '(.)\\1')
          AND NOT REGEXP_LIKE(SUBSTRING(pan_number, 6, 4), '(.)\\1')
          -- not a straight run such as ABCDE or 1234
          AND INSTR('ABCDEFGHIJKLMNOPQRSTUVWXYZ', LEFT(pan_number, 5)) = 0
          AND INSTR('0123456789', SUBSTRING(pan_number, 6, 4)) = 0
         THEN 'Valid PAN'
         ELSE 'Invalid PAN'
       END AS status
FROM pan_cleaned;

SELECT * FROM vw_pan_status LIMIT 15;
```

**How the checks work**
- `REGEXP_LIKE(..., 'c')` is a case-sensitive pattern match for the `AAAAA9999A` shape.
- `(.)\\1` finds any character immediately followed by itself.
- `INSTR('ABCDE...Z', 'ABCDE')` is non-zero only when the five letters appear consecutively in the alphabet, which detects sequences. The same trick works with `0123456789` for digits.

## Step 5: Summary Report
```sql
USE pan_project;

SELECT
    (SELECT COUNT(*) FROM raw_pancard_csv) AS total_processed,
    SUM(status = 'Valid PAN')              AS total_valid,
    SUM(status = 'Invalid PAN')            AS total_invalid,
    (SELECT COUNT(*) FROM raw_pancard_csv
      WHERE Pan_Numbers IS NULL
         OR REGEXP_REPLACE(Pan_Numbers, '\\s', '') = '') AS total_missing
FROM vw_pan_status;
```

Why are the invalid ones invalid?
```sql
SELECT CASE
         WHEN NOT REGEXP_LIKE(pan_number, '^[A-Z]{5}[0-9]{4}[A-Z]$', 'c') THEN 'Bad format / length / characters'
         ELSE 'Repeat or sequence rule'
       END AS reason,
       COUNT(*) AS total
FROM vw_pan_status
WHERE status = 'Invalid PAN'
GROUP BY reason
ORDER BY total DESC;
```

## Step 6: Export the Results
Create real tables first. Views can't always be exported directly, and this also avoids Workbench's 1000-row result limit.

```sql
USE pan_project;

DROP TABLE IF EXISTS pan_final;
CREATE TABLE pan_final AS
SELECT pan_number, status FROM vw_pan_status;

DROP TABLE IF EXISTS pan_valid;
CREATE TABLE pan_valid AS
SELECT pan_number FROM vw_pan_status WHERE status = 'Valid PAN';

SELECT COUNT(*) FROM pan_final;   -- all cleaned rows with status
SELECT COUNT(*) FROM pan_valid;   -- valid PANs only
```

### Option A: MySQL Workbench
Newer versions have no Table Data Export Wizard. Use the result grid instead:
1. Run `SELECT * FROM pan_final;`
2. Set the row limit to **Don't Limit** (otherwise only 1000 rows are returned and exported).
3. Click the **three-dot menu** at the bottom right of the result panel and choose **Export Result Set**.
4. Pick **CSV** and save.

Open the file and check the row count. If you see exactly 1000 rows, the limit was still on.

### Option B: DBeaver
1. Right-click `pan_final` (or `pan_valid`) under **Tables** and choose **Export Data**.
2. Select **CSV**, keep the default settings and choose an output folder.
3. Finish. The file is written to that folder.

### Option C: mysql command line
Server-side export (the file is written on the server, only inside the folder reported by `secure_file_priv`):
```sql
SHOW VARIABLES LIKE 'secure_file_priv';

SELECT pan_number, status
INTO OUTFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/pan_final.csv'
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
FROM pan_final;
```

Client-side export from a terminal, with no server permissions needed:
```bash
mysql -u root -p -B -e "SELECT pan_number, status FROM pan_project.pan_final" \
  | sed 's/\t/,/g' > pan_final.csv
```

---

## Results

| Metric | Count |
|---|---|
| Total records processed | 10,000 |
| Missing / blank records | 160 |
| Duplicates removed | 688 |
| Unique PANs after cleaning | 9,152 |
| **Valid PANs** | **5,626** |
| **Invalid PANs** | **3,526** |

`10,000 - 160 missing - 688 duplicates = 9,152`, and `Valid + Invalid = 5,626 + 3,526 = 9,152`.

Example classification:

| pan_number | status | Why |
|---|---|---|
| `NCIPK6135Y` | Valid PAN | Correct format |
| `JOLBG7887A` | Invalid PAN | Digits `88` repeat |
| `QMFAV3O26N` | Invalid PAN | Letter O where a digit belongs |
| `YCYTU7302Q.` | Invalid PAN | Trailing special character |
| `N/A` | Invalid PAN | Placeholder, wrong length |


## Troubleshooting

| Problem | Fix |
|---|---|
| `ERROR 3948` / `2068` "Loading local data is disabled" | Add `OPT_LOCAL_INFILE=1` to the connection, save, reconnect, and make sure `local_infile` is ON on the server |
| `ERROR 1290` / `secure_file_priv` | Use `LOAD DATA LOCAL` for imports; for exports, write to the folder shown by `SHOW VARIABLES LIKE 'secure_file_priv'` or use DBeaver |
| `ERROR 1064` syntax error | Paste only the SQL, not the Markdown code fences, and run one statement block at a time |
| `ERROR 1305` function does not exist | You are using an old view that calls custom functions. Recreate the view from Step 4, which needs no functions |
| `ERROR 3995` with `REGEXP BINARY` | Use `REGEXP_LIKE(col, pattern, 'c')` instead of `REGEXP BINARY` |
| Export has only 1000 rows | Set Workbench's row limit to **Don't Limit**, or export a table via DBeaver |
| `REGEXP_LIKE` / `REGEXP_REPLACE` unknown | MySQL 8.0 or later is required |
| Table is in the wrong schema | `RENAME TABLE old_schema.raw_pancard_csv TO pan_project.raw_pancard_csv;` |

## Repository Structure
All files sit together in the repository root:

```
.
├── README.md                # this file
├── raw_pancard.csv          # original messy dataset (input)
├── pan_validation.sql       # full SQL script (import, clean, validate, report)
├── pancard_cleaned.csv      # cleaned output: pan_number, status (Valid PAN / Invalid PAN)
├── sql_outputs.pdf          # screenshots of query results and summary report
└── problem_statement.pdf    # project task description
```

| File | Purpose |
|---|---|
| `raw_pancard.csv` | Input data with 10,000 messy rows (one column: `Pan_Numbers`) |
| `pan_validation.sql` | All the SQL from Steps 1-6 in one runnable script |
| `pancard_cleaned.csv` | Cleaned, de-duplicated PANs with two columns: `pan_number` and `status` |
| `sql_outputs.pdf` | Workflow and screenshots of every step: counts, samples, summary report |
| `problem_statement.pdf` | The original task and validation rules |

## Key Learnings
- `TRIM()` doesn't remove tabs. Use a regex when cleaning.
- A single view with `REGEXP_LIKE` and `INSTR` replaces stored functions and avoids `DELIMITER` problems in GUI clients.
- Import and export don't need a GUI wizard. SQL, DBeaver or the CLI all work.
- Always reconcile counts: `valid + invalid` must equal the rows left after cleaning.
