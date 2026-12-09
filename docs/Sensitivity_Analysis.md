# Sensitivity analysis: how each business rule changes Question 1

Snapshot: MSHA files downloaded 2026-12-07, about 9:45 pm CST. Metal/nonmetal operator data, 2015 to 2025.
Computed by `verification/sensitivity_q1_scenarios.py` directly from the raw files.
Rates are per 200,000 operator employee hours.

## Summary

| Scenario | 2015 all-injury rate | 2025 all-injury rate | Change | 2015 days-away rate | 2025 days-away rate | Change | All injuries 2015-2025 | Days-away injuries 2015-2025 |
|---|---|---|---|---|---|---|---|---|
| **A. Chosen rules** (codes 01-06; days away 03-04; all MSHA jurisdiction; active = hours > 0) | 2.15 | 1.58 | -26.7% | 0.79 | 0.61 | -22.6% | 33,471 | 12,736 |
| Q1 option B: all-injury includes occupational illness (01-07) | 2.26 | 1.64 | -27.4% | 0.79 | 0.61 | -22.6% | 35,043 | 12,736 |
| Q1 option C: all-injury includes first aid / other (01-06, 10) | 2.17 | 1.59 | -26.7% | 0.79 | 0.61 | -22.6% | 33,770 | 12,736 |
| Q2 option B: days away includes permanent disability (02-04) | 2.15 | 1.58 | -26.7% | 0.82 | 0.63 | -23.0% | 33,471 | 13,119 |
| Q3 option B: 50 states and DC only (no territories) | 2.15 | 1.58 | -26.8% | 0.79 | 0.61 | -23.1% | 33,257 | 12,550 |
| Q4 option B: active = any quarterly report row | 2.15 | 1.58 | -26.7% | 0.79 | 0.61 | -22.6% | 33,471 | 12,736 |
| Mistake 1: include contractor injuries (hours are operator-only) | 2.50 | 1.84 | -26.1% | 0.91 | 0.70 | -23.7% | 38,402 | 14,402 |
| Mistake 2: sum NO_INJURIES instead of counting reports | 2.17 | 1.59 | -26.8% | 0.80 | 0.61 | -23.5% | 33,825 | 12,907 |

## What this means

1. **The trend is robust.** Under every option the all-injury rate falls about 26 to 27% and the days-away rate about 23% between 2015 and 2025. An operations leader can trust the direction regardless of definitional choices.
2. **Levels are sensitive to two things.**
   - Including contractor injuries would overstate rates by about 16% (2.50 vs 2.15 in 2015), because contractor injuries would be divided by operator-only hours. This is the most important rule to get right.
   - Including occupational illness raises the all-injury rate about 4 to 5%. Worth stating explicitly when comparing with any external benchmark.
3. **Choices that barely matter.** Territories (about 220 reports over 11 years), first-aid cases, the active-mine rule and the permanent-disability code each move rates by 0.03 or less. These are good examples of decisions that were worth checking but do not change the story.
4. **Summing NO_INJURIES double counts** multi-person events (354 extra all-injury cases over 11 years). Small here, but it would matter more in a single-mine or single-event analysis.

## Year-by-year rates (all-injury / days-away)

| Year | A Chosen | Q1-B +illness | Q1-C +first aid | Q2-B +perm. disability | Q3-B states only | Q4-B any report row | Mistake 1 +contractors | Mistake 2 sum NO_INJURIES |
|---|---|---|---|---|---|---|---|---|
| 2015 | 2.15 / 0.79 | 2.26 / 0.79 | 2.17 / 0.79 | 2.15 / 0.82 | 2.15 / 0.79 | 2.15 / 0.79 | 2.50 / 0.91 | 2.17 / 0.80 |
| 2016 | 2.06 / 0.77 | 2.17 / 0.77 | 2.07 / 0.77 | 2.06 / 0.79 | 2.06 / 0.77 | 2.06 / 0.77 | 2.35 / 0.86 | 2.08 / 0.77 |
| 2017 | 1.89 / 0.73 | 1.99 / 0.73 | 1.92 / 0.73 | 1.89 / 0.74 | 1.90 / 0.73 | 1.89 / 0.73 | 2.15 / 0.82 | 1.92 / 0.75 |
| 2018 | 1.88 / 0.70 | 1.95 / 0.70 | 1.90 / 0.70 | 1.88 / 0.72 | 1.88 / 0.69 | 1.88 / 0.70 | 2.15 / 0.78 | 1.90 / 0.71 |
| 2019 | 1.86 / 0.70 | 1.94 / 0.70 | 1.87 / 0.70 | 1.86 / 0.72 | 1.86 / 0.69 | 1.86 / 0.70 | 2.11 / 0.79 | 1.86 / 0.71 |
| 2020 | 1.70 / 0.63 | 1.77 / 0.63 | 1.71 / 0.63 | 1.70 / 0.64 | 1.69 / 0.62 | 1.70 / 0.63 | 1.92 / 0.71 | 1.70 / 0.63 |
| 2021 | 1.79 / 0.71 | 1.87 / 0.71 | 1.80 / 0.71 | 1.79 / 0.73 | 1.79 / 0.70 | 1.79 / 0.71 | 2.03 / 0.78 | 1.80 / 0.71 |
| 2022 | 1.70 / 0.64 | 1.78 / 0.64 | 1.72 / 0.64 | 1.70 / 0.66 | 1.70 / 0.64 | 1.70 / 0.64 | 1.97 / 0.74 | 1.72 / 0.67 |
| 2023 | 1.69 / 0.65 | 1.78 / 0.65 | 1.71 / 0.65 | 1.69 / 0.68 | 1.69 / 0.65 | 1.69 / 0.65 | 1.96 / 0.74 | 1.71 / 0.67 |
| 2024 | 1.70 / 0.67 | 1.77 / 0.67 | 1.71 / 0.67 | 1.70 / 0.69 | 1.70 / 0.66 | 1.70 / 0.67 | 1.95 / 0.75 | 1.74 / 0.68 |
| 2025 | 1.58 / 0.61 | 1.64 / 0.61 | 1.59 / 0.61 | 1.58 / 0.63 | 1.58 / 0.61 | 1.58 / 0.61 | 1.84 / 0.70 | 1.59 / 0.61 |

## Related edge case
Mines.COAL_METAL_IND is today's classification. 8 mines classified metal/nonmetal today reported some hours as coal between 2015 and 2024 (at most 123,833 hours in a year against more than 320 million). Applying today's classification to both injuries and hours keeps the two sides consistent; the effect on rates is below 0.01.
