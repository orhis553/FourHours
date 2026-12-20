# Reproduce FourHours

## A five-minute tour

1. Open [the offline replay](../demo/replay.html) in a browser after downloading the repository. Change the grid failure from 19:30 to 23:30 and choose 12 hours. Reset to return to the native reference.
2. In **Eight homes**, switch from 11 kW to 3 kW. The red status indicates that residual demand remains above the ceiling even with grid charging suspended.
3. In **Meter study**, switch between the five allowances. The annual bills on the horizontal axis are the realized test-year values. Export CSV saves the selected data locally.
4. Open the [house model](../models/FourHoursEMS.slx) or [feeder model](../models/FourHoursFeeder.slx) in Simulink R2025b or a compatible release. Each file includes a generated example in its model workspace. Press Run and inspect the Scope. Double-click a subsystem to see its equations.

## Build and verify the native models

Open MATLAB in the repository root. The self-contained test uses MATLAB and Simulink. It needs no network, external data or extra toolbox.

~~~matlab
report = run_demo();
assert(report.native.cases == 14)
assert(report.community.cases == 3)
open_system(fullfile('build','FourHoursFeeder.slx'))
~~~

Close an open model before rebuilding it. The builder refuses to replace an in-memory model. In a headless Linux session diagram export needs a display. Simulation and numerical comparisons work without the export. The [manual native verification](https://github.com/orhis553/FourHours/actions/runs/50598259223) used MATLAB R2025b Update 7 and Simulink on a Linux runner with a virtual display. The [checked files](../results/native/) preserve logs beyond runner retention.

For a generated three-year integration check, call the following from the root. The function makes and removes its own temporary workspace.

~~~matlab
addpath('matlab','tests')
test_pipeline(fullfile(pwd,'build'))
~~~

GNU Octave can run the numerical reference and the local study. It cannot compile Simulink. The reference validation, full historic run and native checks are separate evidence.

### Reading the outputs

* The house workspace signal contains time in seconds, AC load, PV, grid status and three DC targets. Energy samples are interval kWh. The reference starts at 2.2 kWh. In the demo the grid goes down at sample 40, indexed from 1, and returns at sample 48.
* The native log groups grid, loss, curtailed PV, signed battery flow, next state and entry state. The CSV exports use explicit headers. In the community schematic each of the six groups is an eight-element vector.
* For replay variants use Simulink.SimulationInput with the model workspace, as shown in [fh_validate.m](../simulink/fh_validate.m). The feeder file accepts a half-hour energy allowance. Multiply a kW ceiling by 0.5.
* The dashboard recalculates the home trace on the device. It checks 1,152 values against the two native traces at startup. The other tabs display recorded runs. A browser-only run never launches MATLAB.

## Full meter experiment

The following commands use the repository root as the working directory. A recent Python 3 installation with NumPy and SciPy is required for preparation. Matplotlib rebuilds the figures and ReportLab builds the PDF. The first step downloads the public archive once and verifies its SHA-256 digest. See [data provenance](../data/README.md). A local copy with the matching digest may be placed at cache/ausgrid.zip.

~~~sh
python -m pip install -r analysis/requirements.txt
python analysis/prepare.py
python analysis/export_meters.py
~~~

Then run the MATLAB source. Use a new empty cache for a changed experiment specification. Cached profiles and policy banks are derived data. Keep the supplied configuration when repeating the reported study.

~~~matlab
run_study
~~~

Run this command in a terminal instead if using Octave for the numerical part.

~~~sh
octave-cli --quiet --no-history --eval "run_study"
~~~

Finish in the same project root. The independent evaluator uses the saved policies, implements AC decisions separately and runs every island path forward. It checks individual bills and service outcomes against the MATLAB source output. The stress script consumes its local trajectory files.

~~~sh
python analysis/independent.py
python analysis/uncertainty.py
python analysis/stress.py
python analysis/package_checks.py
python analysis/device_check.py --cc clang
python analysis/figures.py
python analysis/brief.py
python analysis/make_demo.py
python tests/check_release.py
node tests/check_replay.js
~~~

Use GCC in place of Clang with the compiler option if preferred. The device check requires an ISO C11 compiler and only the standard C library. Node is needed only for the final browser-engine regression. Both SLX files and the browser replay can be used without a compiler.

## Versions and resources

The full meter calculation ran locally from MATLAB-compatible source under GNU Octave 11.3.0 on Windows with Python 3.11.8, NumPy 2.4.6 and SciPy 1.17.1. The independent plots used the separate Matplotlib 3.11.2 environment. The C host check used Clang 14.0.6. The original offline calculations, intermediate arrays and media were kept on the local experiment drive. The public runner processed only generated integration fixtures.

Allow several gigabytes of local scratch space for the meter files and six per-policy time traces. Run the scripts sequentially if memory is constrained. The six stored trace arrays are local intermediates and do not enter the public bundle. The fitting pass can resume from candidate files written successfully. The analysis scripts regenerate the tables and plots in place, so use an extracted working copy for a fresh reproduction.

Simulation differences at rounding precision can occur across platforms. The release tests check mathematical tolerances and reported values. Native archive creation times, internal IDs and graphics can differ after rebuilding.
