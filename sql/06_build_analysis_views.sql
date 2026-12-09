/* =====================================================================
   06_build_analysis_views.sql
   Purpose : Apply the agreed business rules as three views. These views
             are what the MCP server will later expose to Claude.
   Business rules (decided 2026-12-07, evidence in Build_Log.md Step 10):
     R1 Population   : metal/nonmetal = analytics.Mines.COAL_METAL_IND = 'M'
     R2 Geography    : all MSHA jurisdiction (50 states, DC, territories)
     R3 Active       : a mine is active in a year if its operator hours
                       for that year (all subunits, all quarters) are > 0
     R4 Workers      : operator employees only (CONTRACTOR_ID is empty),
                       because the hours file covers operator employees only
     R5 All injuries : DEGREE_INJURY_CD 01 to 06
     R6 Days away    : DEGREE_INJURY_CD 03 or 04
     R7 Counting     : one report (DOCUMENT_NO) = one injured person.
                       NO_INJURIES is NOT summed: it repeats the event total
                       on every person's report (139 of 161 multi-injury
                       events have exactly that many sibling reports)
     R8 Alignment    : an injury counts only if its mine-year is in the
                       active set, so injuries and hours cover the same
                       mines in the same years
     Rate            : count x 200,000 / operator hours
   Safe to re-run: yes (CREATE OR ALTER)
   ===================================================================== */
USE MSHA_Safety;
GO

-- ---------------------------------------------------------------------
-- View 1: one row per active metal/nonmetal mine per year (R1, R2, R3)
-- ---------------------------------------------------------------------
CREATE OR ALTER VIEW analytics.vw_ActiveMetalMineYears
AS
SELECT
    q.MINE_ID,
    q.CAL_YR,
    SUM(q.HOURS_WORKED) AS OPERATOR_HOURS
FROM analytics.QuarterlyHours AS q
JOIN analytics.Mines          AS m ON m.MINE_ID = q.MINE_ID
WHERE m.COAL_METAL_IND = 'M'
GROUP BY q.MINE_ID, q.CAL_YR
HAVING SUM(q.HOURS_WORKED) > 0;
GO

-- ---------------------------------------------------------------------
-- View 2: one row per qualifying operator-employee injury (R1 to R8),
--         with the descriptive fields needed for follow-up questions
-- ---------------------------------------------------------------------
CREATE OR ALTER VIEW analytics.vw_QualifyingInjuries
AS
SELECT
    a.DOCUMENT_NO,
    a.MINE_ID,
    a.CAL_YR,
    a.CAL_QTR,
    a.ACCIDENT_DT,
    a.SUBUNIT_CD,
    a.SUBUNIT,
    a.DEGREE_INJURY_CD,
    a.DEGREE_INJURY,
    CASE WHEN a.DEGREE_INJURY_CD IN ('03','04') THEN 1 ELSE 0 END AS IS_DAYS_AWAY,
    a.DAYS_LOST,
    a.DAYS_RESTRICT,
    a.CLASSIFICATION,
    a.ACCIDENT_TYPE,
    a.NATURE_INJURY,
    a.INJ_BODY_PART,
    a.INJURY_SOURCE,
    a.OCCUPATION,
    a.ACTIVITY,
    a.TOT_EXPER,
    a.MINE_EXPER,
    a.JOB_EXPER,
    m.STATE,
    m.CURRENT_MINE_TYPE,
    m.PRIMARY_CANVASS,
    m.PRIMARY_SIC_CD,
    m.PRIMARY_SIC
FROM analytics.Accidents              AS a
JOIN analytics.Mines                  AS m ON m.MINE_ID = a.MINE_ID
JOIN analytics.vw_ActiveMetalMineYears AS y ON y.MINE_ID = a.MINE_ID
                                          AND y.CAL_YR  = a.CAL_YR
WHERE m.COAL_METAL_IND = 'M'
  AND a.CONTRACTOR_ID IS NULL
  AND a.DEGREE_INJURY_CD IN ('01','02','03','04','05','06');
GO

-- ---------------------------------------------------------------------
-- View 3: the answer to Question 1, one row per year 2015 to 2025
-- ---------------------------------------------------------------------
CREATE OR ALTER VIEW analytics.vw_InjuryRatesByYear
AS
WITH hours AS (
    SELECT CAL_YR,
           COUNT(*)            AS ACTIVE_MINES,
           SUM(OPERATOR_HOURS) AS OPERATOR_HOURS
    FROM analytics.vw_ActiveMetalMineYears
    WHERE CAL_YR BETWEEN 2015 AND 2025
    GROUP BY CAL_YR
),
injuries AS (
    SELECT CAL_YR,
           COUNT(*)          AS ALL_INJURIES,
           SUM(IS_DAYS_AWAY) AS DAYS_AWAY_INJURIES
    FROM analytics.vw_QualifyingInjuries
    WHERE CAL_YR BETWEEN 2015 AND 2025
    GROUP BY CAL_YR
)
SELECT
    h.CAL_YR,
    h.ACTIVE_MINES,
    h.OPERATOR_HOURS,
    ISNULL(i.ALL_INJURIES, 0)       AS ALL_INJURIES,
    ISNULL(i.DAYS_AWAY_INJURIES, 0) AS DAYS_AWAY_INJURIES,
    CAST(ISNULL(i.ALL_INJURIES, 0)       * 200000.0 / h.OPERATOR_HOURS AS DECIMAL(6,2)) AS ALL_INJURY_RATE,
    CAST(ISNULL(i.DAYS_AWAY_INJURIES, 0) * 200000.0 / h.OPERATOR_HOURS AS DECIMAL(6,2)) AS DAYS_AWAY_RATE
FROM hours AS h
LEFT JOIN injuries AS i ON i.CAL_YR = h.CAL_YR;
GO

-- ---------------------------------------------------------------------
-- Show the Question 1 result
-- ---------------------------------------------------------------------
SELECT * FROM analytics.vw_InjuryRatesByYear ORDER BY CAL_YR;
GO
