/* =====================================================================
   04_load_raw_quarterly.sql
   Purpose : Load MinesProdQuarterly.txt into raw.MinesProdQuarterly exactly as downloaded,
             INCLUDING the double quotes around text values. Every
             column is text; quote removal and typing happen later in
             the analytics layer.
   Method  : Same proven settings as 02_load_raw_mines.sql (v3):
             plain pipe-delimited load (no FORMAT = 'CSV', because MSHA
             does not escape quotes inside text) and CODEPAGE 1252
             (because the file is not valid UTF-8).
   Note    : largest file (2.8 million rows); expect 30 to 90 seconds.
   Source  : C:\MSHA\raw\MinesProdQuarterly.txt
   Expected: 2,784,650 data rows (from the Step 5 profile)
   Safe to re-run: yes (drops and recreates raw.MinesProdQuarterly)
   ===================================================================== */
USE MSHA_Safety;
GO

-- 1. Recreate the table (13 columns from the file header, as text)
DROP TABLE IF EXISTS raw.MinesProdQuarterly;
GO
CREATE TABLE raw.MinesProdQuarterly (
    MINE_ID                        VARCHAR(255) NULL,
    CURR_MINE_NM                   VARCHAR(255) NULL,
    STATE                          VARCHAR(255) NULL,
    SUBUNIT_CD                     VARCHAR(255) NULL,
    SUBUNIT                        VARCHAR(255) NULL,
    CAL_YR                         VARCHAR(255) NULL,
    CAL_QTR                        VARCHAR(255) NULL,
    FISCAL_YR                      VARCHAR(255) NULL,
    FISCAL_QTR                     VARCHAR(255) NULL,
    AVG_EMPLOYEE_CNT               VARCHAR(255) NULL,
    HOURS_WORKED                   VARCHAR(255) NULL,
    COAL_PRODUCTION                VARCHAR(255) NULL,
    COAL_METAL_IND                 VARCHAR(255) NULL
);
GO

-- 2. Bulk load. Rejected rows (if any) go to a timestamped error file.
DECLARE @stamp   VARCHAR(20)  = FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss');
DECLARE @errfile VARCHAR(260) = 'C:\MSHA\errors\minesprodquarterly_errors_' + @stamp + '.txt';
DECLARE @sql     NVARCHAR(MAX) = N'
BULK INSERT raw.MinesProdQuarterly
FROM ''C:\MSHA\raw\MinesProdQuarterly.txt''
WITH (
    FIELDTERMINATOR = ''|'',
    ROWTERMINATOR   = ''0x0d0a'',
    FIRSTROW        = 2,
    CODEPAGE        = ''1252'',
    MAXERRORS       = 10,
    ERRORFILE       = ''' + @errfile + N''',
    TABLOCK
);';
EXEC (@sql);
PRINT 'Error file (only created if rows were skipped): ' + @errfile;
GO

-- 3. Check the result against totals computed independently from the file
SELECT
    COUNT(*)                                                  AS rows_loaded,
    2784650                                                   AS rows_expected,
    2784650 - COUNT(*)                                        AS rows_missing,
    SUM(CAST(NULLIF(HOURS_WORKED, '') AS BIGINT))             AS total_hours_loaded,
    13024995944                                               AS total_hours_expected,
    SUM(CASE WHEN COAL_METAL_IND = '"M"' THEN 1 ELSE 0 END)   AS metal_nonmetal_rows,
    2438649                                                   AS metal_nonmetal_expected
FROM raw.MinesProdQuarterly;
GO
