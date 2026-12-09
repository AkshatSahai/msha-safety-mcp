# Findings

Data snapshot: MSHA Open Government Data, entries 13 (Mines), 1 (Accident Injuries) and 10 (Quarterly Employment/Production), downloaded 2026-12-07 about 9:45 pm CST.
Population: active U.S. metal/nonmetal mines (all MSHA jurisdiction), operator employees only.
Rates: qualifying count x 200,000 / operator employee hours.
Source of every number below: `analytics.vw_InjuryRatesByYear`, read by Claude through the msha-safety MCP server (`read_records`), and reproduced independently from the raw files by `verification/independent_q1_check.py` (exact match, all 11 years).

## Question 1: What changed over time?

### The answer table

| Year | Active mines | Operator hours | All injuries | Days-away injuries | All-injury rate | Days-away rate | Days-away share of injuries |
|---|---|---|---|---|---|---|---|
| 2015 | 11,869 | 327,637,658 | 3,528 | 1,298 | 2.15 | 0.79 | 36.8% |
| 2016 | 11,825 | 320,575,699 | 3,298 | 1,234 | 2.06 | 0.77 | 37.4% |
| 2017 | 11,902 | 326,072,345 | 3,088 | 1,190 | 1.89 | 0.73 | 38.5% |
| 2018 | 11,891 | 338,114,495 | 3,176 | 1,179 | 1.88 | 0.70 | 37.1% |
| 2019 | 11,862 | 341,579,214 | 3,169 | 1,195 | 1.86 | 0.70 | 37.7% |
| 2020 | 11,741 | 321,359,884 | 2,726 | 1,013 | 1.70 | 0.63 | 37.2% |
| 2021 | 11,639 | 325,498,687 | 2,915 | 1,150 | 1.79 | 0.71 | 39.5% |
| 2022 | 11,616 | 337,747,492 | 2,869 | 1,088 | 1.70 | 0.64 | 37.9% |
| 2023 | 11,658 | 347,575,314 | 2,936 | 1,137 | 1.69 | 0.65 | 38.7% |
| 2024 | 11,774 | 352,425,206 | 2,992 | 1,174 | 1.70 | 0.67 | 39.2% |
| 2025 | 11,749 | 351,367,814 | 2,774 | 1,078 | 1.58 | 0.61 | 38.9% |

(Days-away share = days-away injuries / all injuries; derived from the same rows.)

### What changed, 2015 to 2025
- Work went UP: operator hours +7.2% (327.6 to 351.4 million); active mines about flat (11,869 to 11,749)
- Injuries went DOWN: all injuries -21.4% (3,528 to 2,774); days-away injuries -17.0% (1,298 to 1,078)
- So rates fell: all-injury rate -26.7% (2.15 to 1.58); days-away rate -22.6% (0.79 to 0.61)
- The improvement is not explained by less work: more hours were worked with fewer injuries

### The shape of the trend
1. 2015 to 2020: steady decline (all-injury 2.15 to 1.70; days-away 0.79 to 0.63)
2. 2020 is unusual (pandemic year: hours dipped to 321 million); 2021 rebounded (1.79 / 0.71)
3. 2020 to 2024: plateau (all-injury 1.69 to 1.79; days-away 0.63 to 0.71)
4. 2025: new low on both rates (1.58 / 0.61). One year does not make a trend, so treat it as encouraging, not proven

### What an operations leader should take away
1. **The industry has made real progress, but most of it happened before 2020.** After 2020 the all-injury rate stalled around 1.7 for four years before 2025's drop. Whatever drove the early gains has largely been used up; the next step needs new levers.
2. **Severity is improving more slowly than frequency.** The days-away rate fell less (-23%) than the all-injury rate (-27%), and the share of injuries serious enough to cause days away from work rose from about 37% to about 38-39% since 2021. From 2022 to 2024 the days-away rate actually rose (0.64 to 0.67) while the all-injury rate held flat (1.70, 1.69, 1.70), so minor cases are falling faster than serious ones (observation surfaced by Claude in exchange 02). Fewer people are getting hurt, but when they do, it is slightly more often serious. Programs should target the injuries that take people off the job, not only the total count.
3. **Use 2025 as the benchmark, with the definition attached.** An operator comparing itself with the industry should use about 1.6 all-injury and 0.6 days-away per 200,000 hours, and must use the same definition (operator employees only, degree codes 01-06 and 03-04). Including contractors would inflate the rate about 16% (see Sensitivity_Analysis.md).

### How sure are we (choices and checks)
- Reproduced independently from the raw files: exact match on counts, hours and rates for all 11 years
- Trend survives every alternative definition tested (Sensitivity_Analysis.md): all-injury -26% to -27%, days-away -23% to -24%
- Caveats: MSHA data are operator self-reported; 2020 is distorted by the pandemic; the latest year can still receive late filings and amendments, so 2025 may move slightly in later snapshots; classification and status fields are current-day values (handled by defining activity from reported hours)

## Question 2: What would you investigate next?

**Question chosen:** For a precious-metals operations or safety leader: (A) where do gold and silver mines stand versus other U.S. metal/nonmetal mines, by operating area, and (B) what drives their days-away injuries? Period 2021-2025 (the five most recent years, after the 2020 break in the trend). Segment level only.
Source: `SegmentInjuryRates` and `InjuryDrivers` through the msha-safety MCP server (Claude exchange 03), reproduced independently by `verification/independent_q2_check.py` (exact match).

### Part A: rates by operating area, 2021-2025 (per 200,000 operator hours, all-injury / days-away)
| Operating area | Gold and silver | Hours | Other metal/nonmetal | Hours |
|---|---|---|---|---|
| Underground | 1.60 / 0.60 | 37.5 M | 2.40 / 1.06 | 69.3 M |
| Surface at underground mine | 1.98 / 0.92 | 11.9 M | 4.01 / 1.56 | 16.7 M |
| Strip, quarry, open pit | 1.36 / 0.62 | 55.2 M | 1.85 / 0.75 | 725.0 M |
| Mill or preparation plant | 1.18 / 0.41 | 33.6 M | 2.04 / 0.72 | 504.7 M |

- Gold and silver mines, taken together, are lower than other metal/nonmetal mines in every area
- Within gold and silver, surface areas at underground mines carry the highest rates (1.98 / 0.92), about 50% above their own underground and open-pit days-away rates
- **But the combined group hides a split:** underground silver mines run 2.94 all-injury (7.5 M hours, 110 injuries), above other metal mines underground (2.72) and more than double underground gold (1.27). Gold drives the favorable result
- Fairer peer: "Other metal" (excluding stone, sand and gravel, nonmetal). Versus other metal mines, gold is lower in every area: underground 1.27 vs 2.72; open pit 1.35 vs 2.28; mill 1.21 vs 2.08

### Part B: what drives days-away cases at gold and silver mines, 2021-2025 (419 cases)
| Accident type | Cases | Share | Days lost |
|---|---|---|---|
| Over-exertion (not elsewhere classified) | 78 | 18.6% | 4,696 |
| Over-exertion in lifting objects | 50 | 11.9% | 3,737 |
| Fall to walkway or working surface | 44 | 10.5% | 2,590 |
| Struck against a moving object | 39 | 9.3% | 2,914 |
| Struck by falling object | 34 | 8.1% | 2,250 |
| Caught in/under/between moving and stationary objects | 25 | 6.0% | 1,422 |

| Body part | Cases | Share |
|---|---|---|
| Knee | 62 | 14.8% |
| Back | 59 | 14.1% |
| Shoulders | 50 | 11.9% |
| Ankle | 29 | 6.9% |
| Fingers/thumb | 28 | 6.7% |

- Over-exertion of all kinds (including pulling/pushing, 19) is 147 cases, 35% of days-away cases, and the two largest over-exertion types alone account for 8,433 days lost
- Knee, back and shoulder injuries are 41% of days-away cases
- Over-exertion plus falls to walkways = 191 cases, nearly half (46%)

### What decision this could inform
1. **Where to focus:** prioritize underground silver operations and the surface areas of underground mines, the two segments where precious-metals rates are highest (choose by rate for risk per hour, by counts for total harm: open pit and underground have the most injuries)
2. **What to fund:** an ergonomics and manual-handling program (lifting aids, task redesign, knee/back/shoulder strain) plus walkway and housekeeping fixes, which together address nearly half of the serious cases. This also targets the Q1 finding that severity is improving more slowly than frequency
3. **How to benchmark:** compare each site with other metal mines in the same operating area, not with an all-mine average, and keep gold and silver separate

### Caveats
- Operator employees only; contractor injuries are excluded (hours are operator-only)
- Commodity group and status are today's classification in the Mines file
- Silver and some segment-year cells have small hour bases; five-year totals are used to keep rates stable
- Accident type and body part are coded by the reporting operator
