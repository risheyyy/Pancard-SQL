
CREATE DATABASE IF NOT EXISTS pan_project;
USE pan_project;

-- CHECKPOINT 0: raw table exists 
SELECT COUNT(*) AS raw_rows FROM raw_pancard_csv;

-- SECTION 1: PROFILE RAW DATA 
USE pan_project;

SELECT COUNT(*) AS total_rows,
       SUM(Pan_Numbers IS NULL
           OR REGEXP_REPLACE(Pan_Numbers, '\\s', '') = '')           AS missing_rows,
       SUM(Pan_Numbers <> TRIM(Pan_Numbers))                         AS rows_with_edge_spaces,
       SUM(REGEXP_LIKE(Pan_Numbers, '[a-z]', 'c'))                   AS rows_with_lowercase,
       COUNT(DISTINCT UPPER(REGEXP_REPLACE(Pan_Numbers, '\\s', ''))) AS distinct_after_cleaning
FROM raw_pancard_csv;

-- CHECKPOINT 1: peek at messy raw values
SELECT Pan_Numbers, CHAR_LENGTH(Pan_Numbers) AS len
FROM raw_pancard_csv
LIMIT 15;

-- SECTION 2: CLEAN
USE pan_project;

DROP TABLE IF EXISTS pan_cleaned;
CREATE TABLE pan_cleaned AS
SELECT DISTINCT UPPER(REGEXP_REPLACE(Pan_Numbers, '\\s', '')) AS pan_number
FROM raw_pancard_csv
WHERE Pan_Numbers IS NOT NULL
  AND REGEXP_REPLACE(Pan_Numbers, '\\s', '') <> '';

-- CHECKPOINT 2: rows after cleaning 
SELECT COUNT(*) AS rows_after_cleaning FROM pan_cleaned;
SELECT * FROM pan_cleaned LIMIT 15;

-- SECTION 3: VALIDATION VIEW 
USE pan_project;

DROP VIEW IF EXISTS vw_pan_status;

CREATE VIEW vw_pan_status AS
SELECT pan_number,
       CASE
         WHEN REGEXP_LIKE(pan_number, '^[A-Z]{5}[0-9]{4}[A-Z]$', 'c')
          AND SUBSTRING(pan_number, 4, 1) IN ('P','C','H','F','A','T','B','L','J','G')
          AND NOT REGEXP_LIKE(LEFT(pan_number, 5), '(.)\\1')
          AND NOT REGEXP_LIKE(SUBSTRING(pan_number, 6, 4), '(.)\\1')
          AND INSTR('ABCDEFGHIJKLMNOPQRSTUVWXYZ', LEFT(pan_number, 5)) = 0
          AND INSTR('0123456789', SUBSTRING(pan_number, 6, 4)) = 0
         THEN 'Valid PAN'
         ELSE 'Invalid PAN'
       END AS status
FROM pan_cleaned;

-- CHECKPOINT 3: view works
SELECT * FROM vw_pan_status LIMIT 15;

-- SECTION 4: SUMMARY REPORT
USE pan_project;

SELECT
    (SELECT COUNT(*) FROM raw_pancard_csv) AS total_processed,
    SUM(status = 'Valid PAN')              AS total_valid,
    SUM(status = 'Invalid PAN')            AS total_invalid,
    (SELECT COUNT(*) FROM raw_pancard_csv
      WHERE Pan_Numbers IS NULL
         OR REGEXP_REPLACE(Pan_Numbers, '\\s', '') = '') AS total_missing
FROM vw_pan_status;

-- SECTION 5: BREAKDOWNS 
USE pan_project;

-- Valid PANs by holder type (4th character)
SELECT SUBSTRING(pan_number, 4, 1) AS holder_type, COUNT(*) AS total
FROM vw_pan_status
WHERE status = 'Valid PAN'
GROUP BY holder_type
ORDER BY total DESC;

-- Why are the invalid ones invalid?
SELECT CASE
         WHEN NOT REGEXP_LIKE(pan_number, '^[A-Z]{5}[0-9]{4}[A-Z]$', 'c') THEN 'Bad format'
         WHEN SUBSTRING(pan_number, 4, 1) NOT IN ('P','C','H','F','A','T','B','L','J','G') THEN 'Bad holder type'
         ELSE 'Repeat/sequence rule'
       END AS reason,
       COUNT(*) AS total
FROM vw_pan_status
WHERE status = 'Invalid PAN'
GROUP BY reason
ORDER BY total DESC;

-- SECTION 6: LOOK AT THE DATA 
USE pan_project;

SELECT * FROM vw_pan_status WHERE status = 'Valid PAN'   LIMIT 20;
SELECT * FROM vw_pan_status WHERE status = 'Invalid PAN' LIMIT 20;


-- SECTION 7: DATA FOR EXPORT 
USE pan_project;

SELECT pan_number, status FROM vw_pan_status;
-- then click the Export icon above the result grid and choose CSV

USE pan_project;
DROP TABLE IF EXISTS pan_final;
CREATE TABLE pan_final AS SELECT pan_number, status FROM vw_pan_status;
SELECT COUNT(*) FROM pan_final;   -- should show ~9,150










