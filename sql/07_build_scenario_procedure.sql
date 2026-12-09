/* =====================================================================
   07_build_scenario_procedure.sql
   Purpose : One stored procedure that answers Question 1 under the
             chosen rules OR under any alternative rule, so Claude can
             show live (through the MCP server) how each definitional
             choice changes the answer.
   Default : with no parameters it returns exactly the chosen rules
             (identical to analytics.vw_InjuryRatesByYear).
   Parameters (all default to the chosen rule):
     @StartYear, @EndYear                  : year range (default 2015-2025)
     @IncludeOccupationalIllness           : 1 = all-injury also counts code 07
     @IncludeFirstAidAndOther              : 1 = all-injury also counts code 10
     @DaysAwayIncludesPermanentDisability  : 1 = days away also counts code 02
     @ExcludeTerritories                   : 1 = 50 states and DC only
     @IncludeContractors                   : 1 = ALSO count contractor injuries.
                                             Illustration only: the hours are
                                             operator-only, so this overstates
                                             the rate. Kept to show why the
                                             rule matters.
   Fixed rules (not parameters): metal/nonmetal by Mines.COAL_METAL_IND;
   active mine-year = operator hours > 0; one report = one person.
   Safe to re-run: yes (CREATE OR ALTER)
   ===================================================================== */
USE MSHA_Safety;
GO

CREATE OR ALTER PROCEDURE analytics.usp_GetInjuryRatesByYear
    @StartYear                           INT = 2015,
    @EndYear                             INT = 2025,
    @IncludeOccupationalIllness          BIT = 0,
    @IncludeFirstAidAndOther             BIT = 0,
    @DaysAwayIncludesPermanentDisability BIT = 0,
    @ExcludeTerritories                  BIT = 0,
    @IncludeContractors                  BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF @StartYear > @EndYear
        THROW 50001, 'StartYear must be less than or equal to EndYear.', 1;

    WITH active AS (               -- denominator population
        SELECT y.MINE_ID, y.CAL_YR, y.OPERATOR_HOURS
        FROM analytics.vw_ActiveMetalMineYears AS y
        JOIN analytics.Mines AS m ON m.MINE_ID = y.MINE_ID
        WHERE y.CAL_YR BETWEEN @StartYear AND @EndYear
          AND (@ExcludeTerritories = 0 OR m.STATE NOT IN ('PR','VI','GU','MP','AS'))
    ),
    hours AS (
        SELECT CAL_YR, COUNT(*) AS ACTIVE_MINES, SUM(OPERATOR_HOURS) AS OPERATOR_HOURS
        FROM active
        GROUP BY CAL_YR
    ),
    injuries AS (                  -- numerator, same mine-years as the hours
        SELECT
            a.CAL_YR,
            SUM(CASE WHEN a.DEGREE_INJURY_CD IN ('01','02','03','04','05','06')
                       OR (@IncludeOccupationalIllness = 1 AND a.DEGREE_INJURY_CD = '07')
                       OR (@IncludeFirstAidAndOther    = 1 AND a.DEGREE_INJURY_CD = '10')
                     THEN 1 ELSE 0 END) AS ALL_INJURIES,
            SUM(CASE WHEN a.DEGREE_INJURY_CD IN ('03','04')
                       OR (@DaysAwayIncludesPermanentDisability = 1 AND a.DEGREE_INJURY_CD = '02')
                     THEN 1 ELSE 0 END) AS DAYS_AWAY_INJURIES
        FROM analytics.Accidents AS a
        JOIN active AS act ON act.MINE_ID = a.MINE_ID AND act.CAL_YR = a.CAL_YR
        WHERE @IncludeContractors = 1 OR a.CONTRACTOR_ID IS NULL
        GROUP BY a.CAL_YR
    )
    SELECT
        h.CAL_YR,
        h.ACTIVE_MINES,
        h.OPERATOR_HOURS,
        ISNULL(i.ALL_INJURIES, 0)       AS ALL_INJURIES,
        ISNULL(i.DAYS_AWAY_INJURIES, 0) AS DAYS_AWAY_INJURIES,
        CAST(ISNULL(i.ALL_INJURIES, 0)       * 200000.0 / h.OPERATOR_HOURS AS DECIMAL(6,2)) AS ALL_INJURY_RATE,
        CAST(ISNULL(i.DAYS_AWAY_INJURIES, 0) * 200000.0 / h.OPERATOR_HOURS AS DECIMAL(6,2)) AS DAYS_AWAY_RATE,
        CONCAT(
            'All-injury codes 01-06',
            CASE WHEN @IncludeOccupationalIllness = 1 THEN ' + 07 illness' ELSE '' END,
            CASE WHEN @IncludeFirstAidAndOther    = 1 THEN ' + 10 first aid/other' ELSE '' END,
            '; days-away codes 03-04',
            CASE WHEN @DaysAwayIncludesPermanentDisability = 1 THEN ' + 02' ELSE '' END,
            CASE WHEN @ExcludeTerritories = 1 THEN '; 50 states and DC only' ELSE '; all MSHA jurisdiction' END,
            CASE WHEN @IncludeContractors = 1 THEN '; INCLUDES contractors (overstates rate: hours are operator-only)' ELSE '; operator employees only' END,
            '; active = operator hours > 0; rate per 200,000 hours'
        ) AS RULES_APPLIED
    FROM hours AS h
    LEFT JOIN injuries AS i ON i.CAL_YR = h.CAL_YR
    ORDER BY h.CAL_YR;
END;
GO

/* ---------------------------------------------------------------------
   Test 1: default call must equal the view exactly (expect 0 and 11)
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #r;
CREATE TABLE #r (CAL_YR INT, ACTIVE_MINES INT, OPERATOR_HOURS BIGINT, ALL_INJURIES INT,
                 DAYS_AWAY_INJURIES INT, ALL_INJURY_RATE DECIMAL(6,2), DAYS_AWAY_RATE DECIMAL(6,2),
                 RULES_APPLIED VARCHAR(400));
INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear;

SELECT
    (SELECT COUNT(*) FROM (
        SELECT CAL_YR, ACTIVE_MINES, OPERATOR_HOURS, ALL_INJURIES, DAYS_AWAY_INJURIES, ALL_INJURY_RATE, DAYS_AWAY_RATE FROM #r
        EXCEPT
        SELECT CAL_YR, ACTIVE_MINES, OPERATOR_HOURS, ALL_INJURIES, DAYS_AWAY_INJURIES, ALL_INJURY_RATE, DAYS_AWAY_RATE FROM analytics.vw_InjuryRatesByYear
     ) AS d)                AS rows_different_from_view,
    (SELECT COUNT(*) FROM #r) AS rows_returned;

/* ---------------------------------------------------------------------
   Test 2: every scenario, 2015 vs 2025. Must match
   Documentation/Sensitivity_Analysis.md (computed independently)
   --------------------------------------------------------------------- */
DROP TABLE IF EXISTS #s;
CREATE TABLE #s (SCENARIO VARCHAR(60), CAL_YR INT, ACTIVE_MINES INT, OPERATOR_HOURS BIGINT, ALL_INJURIES INT,
                 DAYS_AWAY_INJURIES INT, ALL_INJURY_RATE DECIMAL(6,2), DAYS_AWAY_RATE DECIMAL(6,2),
                 RULES_APPLIED VARCHAR(400));

TRUNCATE TABLE #r; INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear;
INSERT INTO #s SELECT 'A Chosen rules', * FROM #r;
TRUNCATE TABLE #r; INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear @IncludeOccupationalIllness = 1;
INSERT INTO #s SELECT 'Q1-B + occupational illness', * FROM #r;
TRUNCATE TABLE #r; INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear @IncludeFirstAidAndOther = 1;
INSERT INTO #s SELECT 'Q1-C + first aid/other', * FROM #r;
TRUNCATE TABLE #r; INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear @DaysAwayIncludesPermanentDisability = 1;
INSERT INTO #s SELECT 'Q2-B days away + permanent disability', * FROM #r;
TRUNCATE TABLE #r; INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear @ExcludeTerritories = 1;
INSERT INTO #s SELECT 'Q3-B 50 states and DC only', * FROM #r;
TRUNCATE TABLE #r; INSERT INTO #r EXEC analytics.usp_GetInjuryRatesByYear @IncludeContractors = 1;
INSERT INTO #s SELECT 'Mistake 1 + contractors', * FROM #r;

SELECT
    s15.SCENARIO,
    s15.ALL_INJURY_RATE  AS ALL_RATE_2015,
    s25.ALL_INJURY_RATE  AS ALL_RATE_2025,
    s15.DAYS_AWAY_RATE   AS DAYS_AWAY_RATE_2015,
    s25.DAYS_AWAY_RATE   AS DAYS_AWAY_RATE_2025,
    (SELECT SUM(ALL_INJURIES)       FROM #s x WHERE x.SCENARIO = s15.SCENARIO) AS ALL_INJURIES_2015_2025,
    (SELECT SUM(DAYS_AWAY_INJURIES) FROM #s x WHERE x.SCENARIO = s15.SCENARIO) AS DAYS_AWAY_2015_2025
FROM #s AS s15
JOIN #s AS s25 ON s25.SCENARIO = s15.SCENARIO AND s25.CAL_YR = 2025
WHERE s15.CAL_YR = 2015
ORDER BY s15.SCENARIO;
GO
