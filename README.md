# FourHours

**Songtao Sang** · Individual entry · [My contribution](#my-contribution) · [How I used generative AI](#how-i-used-generative-ai)

**How much charge should a solar home keep for the next four hours?**

[Global Student Challenge 2026](https://www.mathworks.com/academia/students/competitions/student-challenge/global-student-challenge.html) · Sustainability and Renewable Energy · [MathWorks Project 250](https://github.com/mathworks/MATLAB-Simulink-Challenge-Project-Hub/tree/main/projects/Intelligent%20Energy%20Management%20Systems%20for%20Smart%20Grids) · Intelligent Energy Management Systems for Smart Grids

A home battery can cut the evening bill by discharging now. That same energy may be needed if the grid fails half an hour later. FourHours learns a reserve for each time of day, then uses three thresholds to decide whether to buy, hold or absorb spare solar power. A shared limit keeps simultaneous grid charging from creating a new peak.

**[Watch the 4:22 project video on Bilibili](https://www.bilibili.com/video/BV1rpUsz5ERm/)** · English narration with English and Chinese captions. The Simulink walkthrough starts at 00:48, the Codex test cases at 01:09 and the meter study results at 02:52.

**[Download the project](https://github.com/orhis553/FourHours/archive/refs/heads/main.zip)** · [Four-page engineering brief](docs/FourHours.pdf) · [Walkthrough](docs/reproduce.md) · [See the native verification run](https://github.com/orhis553/FourHours/actions/runs/50598259223) · [Read the engineering details](docs/engineering.md)

## Start with one outage

Unzip the project and open **[demo/replay.html](demo/replay.html)** in a browser. It is self-contained. At 19:30, the simulated price-only battery has 0.80 kWh left. FourHours has 1.30 kWh. The four-hour shortfall falls from **643 Wh to 168 Wh** in this synthetic example. Move the outage to 23:30 and let it cross midnight, switch to eight homes or inspect the full-year comparison.

For MATLAB and Simulink, open either ready-to-run model or rebuild both in the repository root.

~~~matlab
report = run_demo();
open_system(fullfile('build','FourHoursEMS.slx'))
~~~

[Single home · 71 blocks](models/FourHoursEMS.slx) · [Eight homes · 90 blocks](models/FourHoursFeeder.slx) · [Native trace data](results/native/)

![Native Simulink model with grid relay, threshold dispatch, AC-DC battery and power balance](docs/figures/overview.png)

## What happened over the test year?

We replayed separately metered general demand and rooftop PV from 264 [Ausgrid solar homes](data/README.md). The first year fits the controller, the second calibrates its spending allowance, and the third evaluates independent dispatch trajectories. We started one hypothetical four-hour outage at every eligible half-hour boundary, giving 4,623,432 overlapping windows. The meter data are historical. The battery, critical demand share, interruptions and rates are modeled.

| Test-year outcome | Tuned fixed reserve | FourHours |
|---|---:|---:|
| Mean unserved energy per four-hour interruption | 110.58 Wh | **74.65 Wh** |
| Windows with full critical service | 88.96% | **92.11%** |
| Mean annual variable bill per home | A$1,052.89 | A$1,055.30 |
| Equivalent full battery cycles | 358.9 | 393.3 |

At the same 2% calibration allowance, FourHours reduced mean shortfall by **32.5%** (paired household 95% interval of 29.5–35.5%). The next year's bill was A$2.41 higher per home. Shortfall fell for 252 homes and rose for 12. A 50% fixed reserve served more demand at an additional A$146.18 per year relative to FourHours. Battery wear has a separate cost.

![Testing five allowances for three policy families](docs/figures/tradeoff.png)

The virtual aggregate reached 900.74 kW when many batteries began charging together. Scaling only grid-funded charging held the peak to the training-year reference of **693.03 kW**, with 0.32 Wh more shortfall per simulated interruption. The [feeder experiment](docs/findings.md#a-feeder-constraint-changes-the-decision) also reports what happens when the limit is infeasible.

[All results, sensitivity and failure cases](docs/findings.md) · [Reproduction guide](docs/reproduce.md) · [Machine-readable evidence](results/) · [Data and attribution](data/README.md)

## How it works

1. **Turn each interruption into a curve.** A backward pass reduces a sequence of load and sunlight to a breakpoint and the AC loss that remains even at full charge. It accounts for power clipping, conversion losses, saturation and timing.
2. **Choose a reserve, then act locally.** MATLAB solves a periodic stochastic storage problem from 192 empirical time profiles per home. The resulting three thresholds per slot fit in a [1,152-byte device table](device/fourhours.h). The controller needs the current net load, battery state and clock.
3. **Coordinate charging.** Simulink implements isolation, power constraints, conversion, feedback and feeder sharing using native blocks. If ordinary demand alone exceeds the allowed import, the model reports the violation.
4. **Check the result.** Native MATLAB R2025b and Simulink ran both models across 17 scenarios and checked 16,608 numerical values. Native MATLAB also exercised the full fitting and calibration workflow on generated data. The historical study ran locally from the same MATLAB source under GNU Octave 11.3.0 with an independent Python replay.

## My contribution

I chose to model the trade-off between lowering electricity bills and keeping backup power available for homes with rooftop solar. I gathered background information for the study. After the simulations, I checked the reported results and proofread the final project materials.

## How I used generative AI

OpenAI Codex suggested MathWorks Project 250 and proposed the four-hour outage scenario. I used Codex to develop the reserve policy, build the MATLAB and Simulink models, run and analyze the experiments, and draft the documentation and video script. Kokoro synthesized the English narration. The battery controller runs without a generative model.

One pair of Codex-generated tests reversed the order of a load pulse and a period of sunshine. The two traces had identical energy totals but different shortfalls. This exposed a flaw in simply summing energy over the outage. Ten executable cases caught all six injected faults. A numerical audit also uncovered a convergence problem in a small subset of homes, which led to a separate stopping check for each home and a full rerun.

The [AI contribution record](ai/design-notes.md) links the [case inputs](ai/cases.json), [test harness](tests/test_fourhours.m) and [fault matrix](results/native/fault_matrix.csv).

## Project map

| Path | Purpose |
|---|---|
| [matlab](matlab/) | Outage recurrence, optimization, calibration and annual replay |
| [simulink](simulink/) · [models](models/) | Build scripts, validation and standalone SLX models |
| [analysis](analysis/) | Meter preparation, independent AC-side evaluation and figures |
| [device](device/) | Portable C11 controller and host test driver |
| [demo](demo/) | Offline interactive replay, source and compiled HTML |
| [ai](ai/) · [tests](tests/) | Adversarial scenarios and automated checks |
| [docs](docs/) · [results](results/) | Derivation, verification, trade-offs, figures and CSVs |

The design is a simulation study. A [pilot plan](docs/engineering.md#what-a-pilot-would-measure) identifies the measurements and inverter tests needed before field use.
