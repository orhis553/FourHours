# FourHours

**How much charge should a solar home keep for the next four hours?**

[Global Student Challenge 2026](https://www.mathworks.com/academia/students/competitions/student-challenge/global-student-challenge.html) · Sustainability and Renewable Energy · [Project 250, Intelligent Energy Management Systems for Smart Grids](https://github.com/mathworks/MATLAB-Simulink-Challenge-Project-Hub/tree/main/projects/Intelligent%20Energy%20Management%20Systems%20for%20Smart%20Grids)

A solar home can discharge at the evening peak to reduce its bill. If the grid fails ten minutes later, how much energy remains for essential loads? FourHours learns the cost of that choice at each half hour. The device receives three stored-energy thresholds, meters net demand and reacts locally even when the grid disconnects.

## Try the model

Open the project root in MATLAB with Simulink and run

```matlab
report = run_demo();
open_system(fullfile('build','FourHoursEMS.slx'))
```

The self-contained example uses a synthetic two-day trace. It builds a native block diagram, compares six signals with a separate chronological implementation, and writes the results to `build/`. In GNU Octave or MATLAB without Simulink, the same command exercises only the numerical reference. The manual **Native MATLAB and Simulink verification** run uses only project-generated commissioning inputs.

## Method

For an outage starting with usable DC energy `x`, the shortfall is exactly `b + etaD * max(r - x, 0)` under the stated discrete plant. The backward pass finds both the unavoidable AC deficit `b` and the storage breakpoint `r`. This makes it possible to evaluate the consequence of an interruption at every boundary without letting future meter readings enter the dispatch decision.

MATLAB fits quarter-by-clock empirical risk curves and solves a stochastic storage problem on a 51-point state grid. A household-specific fixed reserve is re-optimized with the same prices, battery and bill allowance. Simulink implements the grid relay, threshold controller, inverter constraints, DC feedback and AC balance using ordinary blocks. The synthetic demonstration is separate from the three-year meter study.

## Evidence and reproduction

The study uses general demand and separately metered PV from the [Ausgrid Solar home electricity data archive](https://pierreh.eu/ausgrid-solar-data/), originally released by Ausgrid. Fit, monetary calibration and chronological evaluation use successive July-to-June years from 2010 through 2013. Only the measured inputs come from the archive. Tariffs, battery operation, the critical-load fraction and interruptions are scenarios.

Run `python analysis/prepare.py` and `python analysis/export_meters.py` with NumPy and SciPy, then call `run_study` from the project root. The source archive is retrieved into the ignored cache. See the [data notes](data/README.md).

## Generative AI

OpenAI Codex developed the implementation, proposed counterexamples and checked the engineering calculations. [AI design notes](ai/design-notes.md) connect these tasks to reproducible cases and seeded defects. Ten hand-computable scenarios catch six deliberately altered rules. The independent numerical suite also checks 184,320 island trajectories and 400 one-step optimization problems.

## Project map

| Folder | Contents |
|---|---|
| `matlab/` | Outage algebra, policy optimization, monetary calibration and chronological replay |
| `simulink/` | Model builder and signal-by-signal validation |
| `analysis/` | Data preparation and independent analysis |
| `tests/`, `ai/` | Test oracles, fault injection and AI contribution record |
| `data/` | Data provenance and handling rules |
