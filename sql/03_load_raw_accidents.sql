/* =====================================================================
   03_load_raw_accidents.sql
   Purpose : Load Accidents.txt into raw.Accidents exactly as downloaded,
             INCLUDING the double quotes around text values. Every
             column is text; quote removal and typing happen later in
             the analytics layer.
   Method  : Same proven settings as 02_load_raw_mines.sql (v3):
             plain pipe-delimited load (no FORMAT = 'CSV', because MSHA
             does not escape quotes inside text) and CODEPAGE 1252
             (because the file is not valid UTF-8).
   Note    : 14,535 rows have unescaped quotes, mostly in NARRATIVE.
   Source  : C:\MSHA\raw\Accidents.txt
   Expected: 276,163 data rows (from the Step 5 profile)
   Safe to re-run: yes (drops and recreates raw.Accidents)
   ===================================================================== */
USE MSHA_Safety;
GO

-- 1. Recreate the table (57 columns from the file header, as text)
DROP TABLE IF EXISTS raw.Accidents;
GO
CREATE TABLE raw.Accidents (
    MINE_ID                        VARCHAR(255) NULL,
    CONTROLLER_ID                  VARCHAR(255) NULL,
    CONTROLLER_NAME                VARCHAR(255) NULL,
    OPERATOR_ID                    VARCHAR(255) NULL,
    OPERATOR_NAME                  VARCHAR(255) NULL,
    CONTRACTOR_ID                  VARCHAR(255) NULL,
    DOCUMENT_NO                    VARCHAR(255) NULL,
    SUBUNIT_CD                     VARCHAR(255) NULL,
    SUBUNIT                        VARCHAR(255) NULL,
    ACCIDENT_DT                    VARCHAR(255) NULL,
    CAL_YR                         VARCHAR(255) NULL,
    CAL_QTR                        VARCHAR(255) NULL,
    FISCAL_YR                      VARCHAR(255) NULL,
    FISCAL_QTR                     VARCHAR(255) NULL,
    ACCIDENT_TIME                  VARCHAR(255) NULL,
    DEGREE_INJURY_CD               VARCHAR(255) NULL,
    DEGREE_INJURY                  VARCHAR(255) NULL,
    FIPS_STATE_CD                  VARCHAR(255) NULL,
    UG_LOCATION_CD                 VARCHAR(255) NULL,
    UG_LOCATION                    VARCHAR(255) NULL,
    UG_MINING_METHOD_CD            VARCHAR(255) NULL,
    UG_MINING_METHOD               VARCHAR(255) NULL,
    MINING_EQUIP_CD                VARCHAR(255) NULL,
    MINING_EQUIP                   VARCHAR(255) NULL,
    EQUIP_MFR_CD                   VARCHAR(255) NULL,
    EQUIP_MFR_NAME                 VARCHAR(255) NULL,
    EQUIP_MODEL_NO                 VARCHAR(255) NULL,
    SHIFT_BEGIN_TIME               VARCHAR(255) NULL,
    CLASSIFICATION_CD              VARCHAR(255) NULL,
    CLASSIFICATION                 VARCHAR(255) NULL,
    ACCIDENT_TYPE_CD               VARCHAR(255) NULL,
    ACCIDENT_TYPE                  VARCHAR(255) NULL,
    NO_INJURIES                    VARCHAR(255) NULL,
    TOT_EXPER                      VARCHAR(255) NULL,
    MINE_EXPER                     VARCHAR(255) NULL,
    JOB_EXPER                      VARCHAR(255) NULL,
    OCCUPATION_CD                  VARCHAR(255) NULL,
    OCCUPATION                     VARCHAR(255) NULL,
    ACTIVITY_CD                    VARCHAR(255) NULL,
    ACTIVITY                       VARCHAR(255) NULL,
    INJURY_SOURCE_CD               VARCHAR(255) NULL,
    INJURY_SOURCE                  VARCHAR(255) NULL,
    NATURE_INJURY_CD               VARCHAR(255) NULL,
    NATURE_INJURY                  VARCHAR(255) NULL,
    INJ_BODY_PART_CD               VARCHAR(255) NULL,
    INJ_BODY_PART                  VARCHAR(255) NULL,
    SCHEDULE_CHARGE                VARCHAR(255) NULL,
    DAYS_RESTRICT                  VARCHAR(255) NULL,
    DAYS_LOST                      VARCHAR(255) NULL,
    TRANS_TERM                     VARCHAR(255) NULL,
    RETURN_TO_WORK_DT              VARCHAR(255) NULL,
    IMMED_NOTIFY_CD                VARCHAR(255) NULL,
    IMMED_NOTIFY                   VARCHAR(255) NULL,
    INVEST_BEGIN_DT                VARCHAR(255) NULL,
    NARRATIVE                      VARCHAR(4000) NULL,
    CLOSED_DOC_NO                  VARCHAR(255) NULL,
    COAL_METAL_IND                 VARCHAR(255) NULL
);
GO

-- 2. Bulk load. Rejected rows (if any) go to a timestamped error file.
DECLARE @stamp   VARCHAR(20)  = FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss');
DECLARE @errfile VARCHAR(260) = 'C:\MSHA\errors\accidents_errors_' + @stamp + '.txt';
DECLARE @sql     NVARCHAR(MAX) = N'
BULK INSERT raw.Accidents
FROM ''C:\MSHA\raw\Accidents.txt''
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
    276163                                                    AS rows_expected,
    276163 - COUNT(*)                                         AS rows_missing,
    COUNT(DISTINCT DOCUMENT_NO)                               AS distinct_document_nos,
    276163                                                    AS distinct_expected,
    SUM(CASE WHEN COAL_METAL_IND = '"M"' THEN 1 ELSE 0 END)   AS metal_nonmetal_rows,
    147376                                                    AS metal_nonmetal_expected
FROM raw.Accidents;
GO
