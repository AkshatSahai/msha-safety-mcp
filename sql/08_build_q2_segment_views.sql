/* =====================================================================
   08_build_q2_segment_views.sql
   Purpose : Segment-level data for Question 2 ("What would you
             investigate next?"), told as one story:
               Part A  Where do gold and silver mines stand versus other
                       metal/nonmetal mines, by operating area?
               Part B  What drives their days-away injuries?
   Same rules as Question 1 (R1 to R8). Nothing below single-segment
   level is exposed: no mine IDs, names, document numbers or narratives.
   Commodity group (from analytics.Mines, today's classification):
     Gold            PRIMARY_SIC_CD 104100 (Gold Ore)
     Silver          PRIMARY_SIC_CD 104400 (Silver Ore)
     Other metal     other PRIMARY_CANVASS = Metal (incl. 11 platinum-group mines)
     Nonmetal, Stone, Sand and gravel : PRIMARY_CANVASS
     Unknown         PRIMARY_CANVASS empty
   Operating area: SUBUNIT_CD, named from the Definition Files.
   IMPORTANT for anyone combining rows: never average the rates.
   Sum the counts and the hours, then compute count x 200,000 / hours.
   Safe to re-run: yes (CREATE OR ALTER)
   ===================================================================== */
USE MSHA_Safety;
GO

-- Helper view: commodity group per metal/nonmetal mine
CREATE OR ALTER VIEW analytics.vw_MineCommodityGroup
AS
SELECT
    MINE_ID,
    CASE
        WHEN PRIMARY_SIC_CD = '104100'         THEN 'Gold'
        WHEN PRIMARY_SIC_CD = '104400'         THEN 'Silver'
        WHEN PRIMARY_CANVASS = 'Metal'         THEN 'Other metal'
        WHEN PRIMARY_CANVASS = 'Nonmetal'      THEN 'Nonmetal'
        WHEN PRIMARY_CANVASS = 'Stone'         THEN 'Stone'
        WHEN PRIMARY_CANVASS = 'SandAndGravel' THEN 'Sand and gravel'
        ELSE 'Unknown'
    END AS COMMODITY_GROUP
FROM analytics.Mines
WHERE COAL_METAL_IND = 'M';
GO

-- Helper view: readable operating-area names (Definition Files)
CREATE OR ALTER VIEW analytics.vw_SubunitNames
AS
SELECT SUBUNIT_CD, SUBUNIT_NAME
FROM (VALUES
    ('01', 'Underground'),
    ('02', 'Surface at underground mine'),
    ('03', 'Strip, quarry, open pit'),
    ('04', 'Auger'),
    ('05', 'Culm bank or refuse pile'),
    ('06', 'Dredge'),
    ('12', 'Other surface mining'),
    ('17', 'Independent shops or yards'),
    ('30', 'Mill or preparation plant'),
    ('99', 'Office workers at mine site')
) AS s (SUBUNIT_CD, SUBUNIT_NAME);
GO

-- ---------------------------------------------------------------------
-- Part A: rates by year, commodity group and operating area
-- ---------------------------------------------------------------------
CREATE OR ALTER VIEW analytics.vw_SegmentInjuryRates
AS
WITH hrs AS (
    SELECT q.CAL_YR, g.COMMODITY_GROUP, q.SUBUNIT_CD, SUM(q.HOURS_WORKED) AS OPERATOR_HOURS
    FROM analytics.QuarterlyHours AS q
    JOIN analytics.vw_ActiveMetalMineYears AS y ON y.MINE_ID = q.MINE_ID AND y.CAL_YR = q.CAL_YR
    JOIN analytics.vw_MineCommodityGroup   AS g ON g.MINE_ID = q.MINE_ID
    WHERE q.CAL_YR BETWEEN 2015 AND 2025
    GROUP BY q.CAL_YR, g.COMMODITY_GROUP, q.SUBUNIT_CD
),
inj AS (
    SELECT i.CAL_YR, g.COMMODITY_GROUP, i.SUBUNIT_CD,
           COUNT(*)          AS ALL_INJURIES,
           SUM(i.IS_DAYS_AWAY) AS DAYS_AWAY_INJURIES,
           SUM(CASE WHEN i.IS_DAYS_AWAY = 1 THEN ISNULL(i.DAYS_LOST, 0) ELSE 0 END) AS DAYS_LOST_DAYS_AWAY_CASES
    FROM analytics.vw_QualifyingInjuries AS i
    JOIN analytics.vw_MineCommodityGroup AS g ON g.MINE_ID = i.MINE_ID
    WHERE i.CAL_YR BETWEEN 2015 AND 2025
    GROUP BY i.CAL_YR, g.COMMODITY_GROUP, i.SUBUNIT_CD
),
k AS (   -- every segment that has hours OR injuries (full outer join keeps both)
    SELECT COALESCE(h.CAL_YR, i.CAL_YR) AS CAL_YR,
           COALESCE(h.COMMODITY_GROUP, i.COMMODITY_GROUP) AS COMMODITY_GROUP,
           COALESCE(h.SUBUNIT_CD, i.SUBUNIT_CD) AS SUBUNIT_CD,
           ISNULL(h.OPERATOR_HOURS, 0) AS OPERATOR_HOURS,
           ISNULL(i.ALL_INJURIES, 0) AS ALL_INJURIES,
           ISNULL(i.DAYS_AWAY_INJURIES, 0) AS DAYS_AWAY_INJURIES,
           ISNULL(i.DAYS_LOST_DAYS_AWAY_CASES, 0) AS DAYS_LOST_DAYS_AWAY_CASES
    FROM hrs AS h
    FULL OUTER JOIN inj AS i
      ON i.CAL_YR = h.CAL_YR AND i.COMMODITY_GROUP = h.COMMODITY_GROUP AND i.SUBUNIT_CD = h.SUBUNIT_CD
)
SELECT
    k.CAL_YR,
    k.COMMODITY_GROUP,
    CASE WHEN k.COMMODITY_GROUP IN ('Gold','Silver') THEN 'Gold and silver' ELSE 'Other metal/nonmetal' END AS PEER_GROUP,
    k.SUBUNIT_CD,
    ISNULL(s.SUBUNIT_NAME, 'Code ' + k.SUBUNIT_CD) AS SUBUNIT_NAME,
    k.OPERATOR_HOURS,
    k.ALL_INJURIES,
    k.DAYS_AWAY_INJURIES,
    k.DAYS_LOST_DAYS_AWAY_CASES,
    CAST(k.ALL_INJURIES       * 200000.0 / NULLIF(k.OPERATOR_HOURS, 0) AS DECIMAL(9,2)) AS ALL_INJURY_RATE,
    CAST(k.DAYS_AWAY_INJURIES * 200000.0 / NULLIF(k.OPERATOR_HOURS, 0) AS DECIMAL(9,2)) AS DAYS_AWAY_RATE
FROM k
LEFT JOIN analytics.vw_SubunitNames AS s ON s.SUBUNIT_CD = k.SUBUNIT_CD;
GO

-- ---------------------------------------------------------------------
-- Part B: what drives injuries, by year, commodity group, operating
--         area, accident type, body part and days-away flag
-- ---------------------------------------------------------------------
CREATE OR ALTER VIEW analytics.vw_InjuryDriversBySegment
AS
SELECT
    i.CAL_YR,
    g.COMMODITY_GROUP,
    CASE WHEN g.COMMODITY_GROUP IN ('Gold','Silver') THEN 'Gold and silver' ELSE 'Other metal/nonmetal' END AS PEER_GROUP,
    i.SUBUNIT_CD,
    ISNULL(s.SUBUNIT_NAME, 'Code ' + i.SUBUNIT_CD) AS SUBUNIT_NAME,
    ISNULL(i.ACCIDENT_TYPE, 'Not recorded') AS ACCIDENT_TYPE,
    ISNULL(i.INJ_BODY_PART, 'Not recorded') AS INJ_BODY_PART,
    i.IS_DAYS_AWAY,
    COUNT(*) AS INJURY_COUNT,
    SUM(CASE WHEN i.IS_DAYS_AWAY = 1 THEN ISNULL(i.DAYS_LOST, 0) ELSE 0 END) AS DAYS_LOST
FROM analytics.vw_QualifyingInjuries AS i
JOIN analytics.vw_MineCommodityGroup AS g ON g.MINE_ID = i.MINE_ID
LEFT JOIN analytics.vw_SubunitNames  AS s ON s.SUBUNIT_CD = i.SUBUNIT_CD
WHERE i.CAL_YR BETWEEN 2015 AND 2025
GROUP BY i.CAL_YR, g.COMMODITY_GROUP, i.SUBUNIT_CD, s.SUBUNIT_NAME,
         ISNULL(i.ACCIDENT_TYPE, 'Not recorded'), ISNULL(i.INJ_BODY_PART, 'Not recorded'), i.IS_DAYS_AWAY;
GO

/* ---------------------------------------------------------------------
   Check 1: segment view adds back up to the Question 1 view, every year
            (expect 0 rows with a difference)
   --------------------------------------------------------------------- */
SELECT q.CAL_YR,
       q.OPERATOR_HOURS, s.HOURS AS SEGMENT_HOURS,
       q.ALL_INJURIES,   s.INJ   AS SEGMENT_INJURIES,
       q.DAYS_AWAY_INJURIES, s.DA AS SEGMENT_DAYS_AWAY
FROM analytics.vw_InjuryRatesByYear AS q
JOIN (SELECT CAL_YR, SUM(OPERATOR_HOURS) AS HOURS, SUM(ALL_INJURIES) AS INJ, SUM(DAYS_AWAY_INJURIES) AS DA
      FROM analytics.vw_SegmentInjuryRates GROUP BY CAL_YR) AS s ON s.CAL_YR = q.CAL_YR
WHERE q.OPERATOR_HOURS <> s.HOURS OR q.ALL_INJURIES <> s.INJ OR q.DAYS_AWAY_INJURIES <> s.DA;

/* Check 2: drivers view adds back up to the segment view (expect two equal pairs) */
SELECT (SELECT SUM(INJURY_COUNT) FROM analytics.vw_InjuryDriversBySegment)                     AS drivers_injuries,
       (SELECT SUM(ALL_INJURIES) FROM analytics.vw_SegmentInjuryRates)                         AS segment_injuries,
       (SELECT SUM(INJURY_COUNT) FROM analytics.vw_InjuryDriversBySegment WHERE IS_DAYS_AWAY=1) AS drivers_days_away,
       (SELECT SUM(DAYS_AWAY_INJURIES) FROM analytics.vw_SegmentInjuryRates)                   AS segment_days_away;

/* Check 3: Part A headline, 2021-2025, gold and silver vs others by operating area
            (rates computed from summed counts and hours, never averaged) */
SELECT PEER_GROUP, SUBUNIT_NAME,
       SUM(OPERATOR_HOURS) AS OPERATOR_HOURS,
       SUM(ALL_INJURIES) AS ALL_INJURIES,
       SUM(DAYS_AWAY_INJURIES) AS DAYS_AWAY_INJURIES,
       CAST(SUM(ALL_INJURIES) * 200000.0 / NULLIF(SUM(OPERATOR_HOURS),0) AS DECIMAL(9,2)) AS ALL_INJURY_RATE,
       CAST(SUM(DAYS_AWAY_INJURIES) * 200000.0 / NULLIF(SUM(OPERATOR_HOURS),0) AS DECIMAL(9,2)) AS DAYS_AWAY_RATE
FROM analytics.vw_SegmentInjuryRates
WHERE CAL_YR BETWEEN 2021 AND 2025 AND SUBUNIT_CD IN ('01','02','03','30')
GROUP BY PEER_GROUP, SUBUNIT_NAME
ORDER BY SUBUNIT_NAME, PEER_GROUP;
GO
