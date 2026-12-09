/* =====================================================================
   02_load_raw_mines.sql
   Purpose : Load Mines.txt (MSHA dataset 13) into raw.Mines exactly as
             downloaded, INCLUDING the double quotes around text values.
             Every column is text; quote removal and typing happen later
             in the analytics layer so the load never fails on a bad
             value.
   Version : v2. v1 used FORMAT = 'CSV' and failed at file row 2265
             because 522 rows have unescaped double quotes inside text
             (e.g. At the 1st "Y" go right). Every line has exactly 59
             fields when split on the pipe, and no value contains a
             pipe, so a plain pipe-delimited load is safe.
             v3. v2 used CODEPAGE 65001 (UTF-8) and rejected 2 rows
             (truncation error at row 91868, NEAREST_TOWN). The file is
             NOT valid UTF-8: it mixes UTF-8 accents with single-byte
             Windows/Latin-1 accents. CODEPAGE 1252 reads every byte as
             exactly one character, so no byte can break a row.
   Source  : C:\MSHA\raw\Mines.txt  (pipe delimited, quoted text, CRLF)
   Expected: 92,144 data rows (from the Step 5 profile)
   Safe to re-run: yes (drops and recreates raw.Mines)
   ===================================================================== */
USE MSHA_Safety;
GO

-- 1. Recreate the table (all 59 columns from the file header, as text)
DROP TABLE IF EXISTS raw.Mines;
GO
CREATE TABLE raw.Mines (
    MINE_ID                        VARCHAR(255) NULL,
    CURRENT_MINE_NAME              VARCHAR(255) NULL,
    COAL_METAL_IND                 VARCHAR(255) NULL,
    CURRENT_MINE_TYPE              VARCHAR(255) NULL,
    CURRENT_MINE_STATUS            VARCHAR(255) NULL,
    CURRENT_STATUS_DT              VARCHAR(255) NULL,
    CURRENT_CONTROLLER_ID          VARCHAR(255) NULL,
    CURRENT_CONTROLLER_NAME        VARCHAR(255) NULL,
    CURRENT_OPERATOR_ID            VARCHAR(255) NULL,
    CURRENT_OPERATOR_NAME          VARCHAR(255) NULL,
    STATE                          VARCHAR(255) NULL,
    BOM_STATE_CD                   VARCHAR(255) NULL,
    FIPS_CNTY_CD                   VARCHAR(255) NULL,
    FIPS_CNTY_NM                   VARCHAR(255) NULL,
    CONG_DIST_CD                   VARCHAR(255) NULL,
    COMPANY_TYPE                   VARCHAR(255) NULL,
    CURRENT_CONTROLLER_BEGIN_DT    VARCHAR(255) NULL,
    DISTRICT                       VARCHAR(255) NULL,
    OFFICE_CD                      VARCHAR(255) NULL,
    OFFICE_NAME                    VARCHAR(255) NULL,
    ASSESS_CTRL_NO                 VARCHAR(255) NULL,
    PRIMARY_SIC_CD                 VARCHAR(255) NULL,
    PRIMARY_SIC                    VARCHAR(255) NULL,
    PRIMARY_SIC_CD_1               VARCHAR(255) NULL,
    PRIMARY_SIC_CD_SFX             VARCHAR(255) NULL,
    SECONDARY_SIC_CD               VARCHAR(255) NULL,
    SECONDARY_SIC                  VARCHAR(255) NULL,
    SECONDARY_SIC_CD_1             VARCHAR(255) NULL,
    SECONDARY_SIC_CD_SFX           VARCHAR(255) NULL,
    PRIMARY_CANVASS_CD             VARCHAR(255) NULL,
    PRIMARY_CANVASS                VARCHAR(255) NULL,
    SECONDARY_CANVASS_CD           VARCHAR(255) NULL,
    SECONDARY_CANVASS              VARCHAR(255) NULL,
    CURRENT_103I                   VARCHAR(255) NULL,
    CURRENT_103I_DT                VARCHAR(255) NULL,
    PORTABLE_OPERATION             VARCHAR(255) NULL,
    PORTABLE_FIPS_ST_CD            VARCHAR(255) NULL,
    DAYS_PER_WEEK                  VARCHAR(255) NULL,
    HOURS_PER_SHIFT                VARCHAR(255) NULL,
    PROD_SHIFTS_PER_DAY            VARCHAR(255) NULL,
    MAINT_SHIFTS_PER_DAY           VARCHAR(255) NULL,
    NO_EMPLOYEES                   VARCHAR(255) NULL,
    PART48_TRAINING                VARCHAR(255) NULL,
    LONGITUDE                      VARCHAR(255) NULL,
    LATITUDE                       VARCHAR(255) NULL,
    AVG_MINE_HEIGHT                VARCHAR(255) NULL,
    MINE_GAS_CATEGORY_CD           VARCHAR(255) NULL,
    METHANE_LIBERATION             VARCHAR(255) NULL,
    NO_PRODUCING_PITS              VARCHAR(255) NULL,
    NO_NONPRODUCING_PITS           VARCHAR(255) NULL,
    NO_TAILING_PONDS               VARCHAR(255) NULL,
    PILLAR_RECOVERY_USED           VARCHAR(255) NULL,
    HIGHWALL_MINER_USED            VARCHAR(255) NULL,
    MULTIPLE_PITS                  VARCHAR(255) NULL,
    MINERS_REP_IND                 VARCHAR(255) NULL,
    SAFETY_COMMITTEE_IND           VARCHAR(255) NULL,
    MILES_FROM_OFFICE              VARCHAR(255) NULL,
    DIRECTIONS_TO_MINE             VARCHAR(4000) NULL,
    NEAREST_TOWN                   VARCHAR(255) NULL
);
GO

-- 2. Bulk load the file as plain pipe-delimited text.
--    FIELDTERMINATOR  : the pipe character separates columns
--    ROWTERMINATOR    : 0x0d0a = carriage return + line feed (Windows)
--    FIRSTROW = 2     : skip the header row
--    MAXERRORS = 10   : do not stop on a bad row; skip it instead
--    ERRORFILE        : write any skipped rows to a file so nothing is
--                       lost silently. The file name gets a timestamp
--                       because BULK INSERT refuses to overwrite one.
DECLARE @stamp   VARCHAR(20)  = FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss');
DECLARE @errfile VARCHAR(260) = 'C:\MSHA\errors\mines_errors_' + @stamp + '.txt';
DECLARE @sql     NVARCHAR(MAX) = N'
BULK INSERT raw.Mines
FROM ''C:\MSHA\raw\Mines.txt''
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

-- 3. Check the result against the profile
SELECT
    COUNT(*)                                            AS rows_loaded,
    92144                                               AS rows_expected,
    92144 - COUNT(*)                                    AS rows_missing,
    COUNT(DISTINCT MINE_ID)                             AS distinct_mine_ids,
    SUM(CASE WHEN MINE_ID = '"0203413"' THEN 1 ELSE 0 END) AS edge_case_row_present,
    SUM(CASE WHEN MINE_ID = '"0100003"' THEN 1 ELSE 0 END) AS first_mine_present
FROM raw.Mines;
GO
