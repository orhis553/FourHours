# What the meter replay shows

## A different answer at every start time

At the main calibration allowance, FourHours reduced mean unserved energy from **110.58 to 74.65 Wh per four-hour interruption** relative to an individually tuned fixed floor. The paired difference was 35.93 Wh, with a 95% bootstrap interval of 31.16–40.71 Wh. The relative reduction was 32.50% (29.48–35.54%). The variable bill rose by A$2.41 per home over the test year (A$1.12–3.83). The fully served share increased by 3.15 percentage points (2.77–3.54).

The main comparison fixes the calibration allowance, not the following year's bill. On the calibration year, both policies targeted a mean of A$1,112.12. FourHours spent A$1,111.90 and the fixed floor spent A$1,112.06. Eight FourHours cases reached the largest available weight before using the entire allowance. At the FourHours test bill, linear interpolation between adjacent fixed-policy group means gives a descriptive 107.96 Wh comparator, or a 30.86% difference. That interpolation uses the test curve for context only. The controller never sees it.

![The three policy families across five calibration allowances](figures/tradeoff.png)

### Test design

Ausgrid's 300-home panel contains 264 homes with a complete three-year history and no estimated primary channel rows. General demand and gross PV measurements are paired within each home. A missing primary timestamp is never treated as zero. We keep the supplied local meter day and exclude the separately metered controlled-load channel from the backup bus.

| Dates, inclusive | Use | Days |
|---|---|---:|
| 1 Jul 2010 – 30 Jun 2011 | Fit distributions and risk curves | 365 |
| 1 Jul 2011 – 30 Jun 2012 | Set the bill allowance and interpolate policy tables | 366 |
| 1 Jul 2012 – 30 Jun 2013 | Evaluate dispatch and fork synthetic interruptions | 365 |

The scenario uses a 5 kWh usable battery, a 2.5 kW AC limit, 95% efficiency in each direction and 40% critical demand. Illustrative import rates are A$0.16/kWh from 00:00 to 06:00, A$0.52/kWh from 16:00 to 21:00, and A$0.30/kWh otherwise. PV exports receive A$0.06/kWh. The meter records are historical. Pricing, net billing, battery ownership, critical circuits and outages are modeled. The bill excludes fixed charges, taxes, capital expenditure and degradation.

Each test year provides 17,520 half hours. Eight intervals make a complete event, leaving 17,513 possible start times per home. Each event starts from that policy's own grid-connected state. We use all 4,623,432 overlapping windows and assign equal weight to each start. The resulting mean is conditional on a hypothetical interruption. It is not annual expected outage energy.

### Choice of comparator

| Policy | Annual bill per home (AUD) | Mean unmet (Wh) | Fully served (%) | Equivalent cycles |
|---|---:|---:|---:|---:|
| Price only | 1,022.65 | 165.65 | 84.93 | 383.6 |
| 20% floor | 1,081.59 | 80.08 | 92.61 | 336.5 |
| 50% floor | 1,201.48 | 31.27 | 97.39 | 247.0 |
| Tuned fixed floor | 1,052.89 | 110.58 | 88.96 | 358.9 |
| Clock-blind risk | 1,055.70 | 78.68 | 92.32 | 394.0 |
| **FourHours** | **1,055.30** | **74.65** | **92.11** | **393.3** |

The 50% floor gives the smallest shortfall in this table. It costs A$146.18 more per home than FourHours. The 20% floor supplies every interval slightly more often than FourHours, yet leaves more energy unserved on average. The clock-blind risk policy also achieves a slightly higher fully served share. In comparison, the time-specific risk term cuts mean shortfall a further 5.13% while reducing full service by 0.21 percentage points. The two metrics answer different questions.

Equivalent full cycles measure absolute DC throughput divided by twice usable capacity, including the terminal adjustment. FourHours adds 34.47 cycles per year relative to the tuned fixed policy. An assumed A$0.05 per extra cycle would add another A$1.72 to the A$2.41 bill difference. This is a cost sensitivity, not a battery life estimate.

[Per-home results](../results/home_metrics.csv) · [Policy summaries](../results/policies.csv) · [All budgets](../results/frontier.csv) · [Paired intervals](../results/paired_intervals.csv)

## Where the controller loses

252 homes had lower mean shortfall and 12 had higher shortfall. The median within-home reduction was 27.36 Wh. Only 102 homes reduced both the variable bill and shortfall. At 21:00, right as the peak price ends, a synthetic interruption left 505.52 Wh unmet under FourHours versus 462.56 Wh under the tuned fixed floor. At midnight the corresponding means were 342.86 and 256.93 Wh. These are useful commissioning cases for a household that values a particular hour more highly than the uniform-start experiment does.

![Ranked household differences and shortfall by start time](figures/who-benefits.png)

**Uncertainty.** The paired bootstrap draws 264 complete home histories with replacement for each of 10,000 replicates, using seed 20261220. For each replicate we recompute the ratio of the group means, never the mean of household percentages. Another 10,000 replicates resample 14-day circular blocks, synchronously across all homes, and truncate to 365 start-days. The latter gives a 29.85–34.80% interval for the relative reduction. Each calculation probes one source of variation. Neither makes this sample representative of other climates, tariffs or outage processes.

**Data quality.** The expanded set permits supplier estimates but excludes the home missing 162 primary rows. On these 299 homes and 5,236,387 starts, the tuned fixed and FourHours outcomes were 104.75 and 70.37 Wh. This sensitivity shares households with the main panel.

[Clock profile](../results/by_clock.csv) · [Block sensitivity](../results/robustness_summary.json) · [Meter checks](../results/meters.json)

## Operating conditions

Each row changes one scenario at a time while keeping the fitted policy tables. The faded plant combines a 4 kWh usable capacity, 1.75 kW power and 90% efficiency each way as one joint derating scenario. Targets are clipped to available capacity. Except in the duration rows, interruptions last four hours.

| Scenario | Tuned fixed (Wh) | FourHours (Wh) |
|---|---:|---:|
| 2-hour interruption | 37.41 | 24.22 |
| 4-hour main case | 110.58 | 74.65 |
| 8-hour interruption | 309.22 | 249.19 |
| 20% critical fraction | 23.93 | 15.66 |
| 60% critical fraction | 252.85 | 196.28 |
| Faded plant | 141.26 | 97.62 |
| 25% less PV | 115.14 | 77.84 |
| 25% more load | 193.73 | 141.09 |

The seasonal clock mean estimated test-year net energy with a 374.78 Wh root-mean-square error, compared with 403.17 Wh for yesterday's same slot. Its mean absolute error was higher, 231.43 versus 211.66 Wh. These are point-profile diagnostics. The optimizer uses a distribution of net energy, not just its mean.

[All stress cases](../results/stress.csv) · [Demand and PV profile errors](../results/profiles.csv)

## A feeder constraint changes the decision

Aggregating the same 264 independent schedules created a 900.74 kW peak at midnight. A shared limit set to the fit-year PV-only maximum, 693.028 kW, restricted grid charging in 422 intervals. No interval exceeded that limit. Mean unmet energy increased from 74.645 to 74.962 Wh. The tuned fixed controller under the same cap yielded 110.781 Wh.

At 80% of the fit-year peak, one interval exceeded the 554.42 kW limit even after all discretionary grid charging stopped. Its residual load was 563.85 kW. The rule reports the violation. The meter panel is a virtual aggregate, with no assertion that the homes share a physical transformer or have compatible phase and voltage constraints. This coordination study followed the discovery of synchronized charging and is exploratory.

![Annual peak profiles on the virtual feeder](figures/feeder-peak.png)

The eight-home Simulink demonstration is a separate synthetic stress test. Its 11 kW cap binds in nine intervals without an overload. The 3 kW case leaves 29 of 96 intervals infeasible. All three native runs preserve the same test interruption.

[Virtual feeder](../results/feeder.csv) · [Independent feeder check](../results/feeder_check.csv) · [Native eight-home log](../results/native/community.csv)

## Numerical validity

1. **Outage physics.** A separate chronological simulation matches the backward curve over 184,320 generated paths to within 1.32 × 10⁻¹⁴ kWh in MATLAB. Four hundred convex one-step problems compare the threshold action against explicit breakpoint enumeration.
2. **Solver convergence.** An initial fixed eight-sweep calculation changed the price-only calibration bill by as much as A$73.34 in one household when compared with the converged solution. We replaced the fixed stop across all three families and reran the study. All 33,488 home-quarter-candidate combinations reached the normalized tolerance. The longest required 42 daily sweeps. The correction followed initial testing and used only fit-year residuals. The final year is a temporal holdout, not a second independent replication.
3. **Grid sensitivity.** On 24 homes stratified using fit-year demand, a joint check at 100 state intervals, 23 net-load scenarios and 16 sweeps produced 79.31 Wh versus 79.10 Wh at 50 intervals, 11 scenarios and eight sweeps for a common risk weight of 0.05. These are calibration diagnostics, not the final budget-matched strategies.
4. **Independent annual replay.** Across six policies and 299 homes, an AC-side Python implementation checked the MATLAB-source bills and forward-outage means, with maximum differences below 5.1 × 10⁻¹⁰ AUD and 3.3 × 10⁻¹⁰ Wh. It shares the learned policy tables but implements the physical update independently.
5. **Embedded representation.** The 192-row table uses 1,152 bytes on the tested C host. A compiled C11 controller matched 960 values across two native trajectories within 1.1 × 10⁻¹⁴ kWh. Quantizing the annual replay to whole-Wh thresholds changed the mean bill by +A$0.00089 and mean loss by −0.00109 Wh. These are software tests. No target board or live inverter was used.

[Solver diagnostics](../results/fit_diagnostics.csv) · [Horizon check](../results/horizons.csv) · [Grid sensitivity](../results/numerics.csv) · [Cross-check](../results/crosscheck.csv) · [C implementation](../device/fourhours.c) · [Device test](../results/device.json)
