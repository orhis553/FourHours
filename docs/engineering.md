# From a blackout to three dispatch thresholds

A house has 0.8 kWh left at 19:30. Is that enough for the next four hours? It depends on the order of demand and sunlight. With an empty battery, 0.95 kWh of load followed by 1.20 kWh of surplus leaves 0.95 kWh unmet. Reverse the same two half-hours and all the load is served. This is the first pair in the [executable cases](../ai/cases.json).

FourHours turns that timing problem into a storage value curve. A second control layer handles the grid connection shared by the homes. The [MathWorks project brief](https://github.com/mathworks/MATLAB-Simulink-Challenge-Project-Hub/tree/main/projects/Intelligent%20Energy%20Management%20Systems%20for%20Smart%20Grids) motivates the combination of forecasting, battery dispatch, demand response and validation. [Berkeley Lab's reserve study](https://eta.lbl.gov/publications/bill-savings-vs-backup-power) and its [follow-up paper](https://doi.org/10.1016/j.jup.2025.102035) examine how backup reserves trade against bill savings. Here the engineering question is how a household can spend a chosen allowance at the hours when stored energy changes the outcome most.

## The AC bus and the battery

A sample lasts 0.5 h. All flows below are interval energy. The battery state $x$ is usable DC energy between zero and $C=5$ kWh. The bidirectional inverter is rated at 2.5 kW, so each AC transfer is bounded by $L=1.25$ kWh per sample. The charge and discharge efficiencies are $\eta_c=\eta_d=0.95$. These are scenario assumptions.

Let $d$ be demand minus gross PV. Positive $u$ charges the battery. Signed grid import is $g=d+u$. Use $z^+=\max(z,0)$ and $z^-=\max(-z,0)$. Then

$$x'=x+\eta_c u^+-u^-/\eta_d.$$

The control path enforces both the AC power limit and DC headroom. Discharge cannot exceed demand after solar. The battery never exports to the grid. The simulator uses the current half-hour's net energy as an idealization of fast within-interval meter feedback. The stored targets never see future measured values. A controller that must commit its whole action before the interval would need a separate short-term forecast and a faster tracking loop.

During a grid interruption, the relay isolates the connection. We model 40% of general consumption as critical, preserve all available PV, and disconnect the remaining circuits. No measured circuit priority or outage record is inferred from the meters. In isolation, local demand takes priority, spare PV charges the battery and residual surplus is curtailed. We assume an island-capable inverter and available PV after grid loss.

## The exact shortfall curve

For a fixed sequence of critical net loads, define $J(x)$ as total unmet AC energy under the island policy. At the end of the window set $b=r=0$. For each sample, read from last to first, set

$$a=r + \min(d^+,L)/\eta_d - \eta_c\min(d^-,L),$$

$$b \leftarrow b+(d^+-L)^+ + \eta_d(a-C)^+, \qquad r \leftarrow \min(C,\max(0,a)).$$

The result is

$$J(x)=b+\eta_d(r-x)^+.$$

**Why the formula works.** Suppose the suffix of the outage has this form. A deficit removes up to $\min(d^+,L)/\eta_d$ from storage. If the starting state is smaller, the extra unmet demand contributes exactly the missing withdrawal times $\eta_d$. The new breakpoint is the previous one plus the requested DC withdrawal. Any load beyond the inverter rating is lost immediately. If the breakpoint exceeds capacity, the excess also becomes unavoidable. For a surplus, charging reduces the breakpoint by the usable DC gain. A negative breakpoint becomes zero, and saturation at full charge is harmless because the old breakpoint never exceeds capacity. These two cases preserve the form of the suffix loss. The zero terminal loss starts the induction.

At a single 1.75 kWh demand pulse with no sunlight, $r=1.25/0.95$ kWh and $b=0.50$ kWh. More charge can reduce shortfall only up to that breakpoint. The exact result concerns the specified dispatch rule and discrete energy model. It does not model voltage, startup surges, battery temperature or inverter protection dynamics.

The backward pass is in [fh_hinge.m](../matlab/fh_hinge.m). The physically ordered forward simulator [fh_island.m](../matlab/fh_island.m) shares no backward recurrence. Windows are evaluated from the pre-dispatch state at the instant of grid loss. Weekend, season and hour weights follow the meter calendar because each eligible start counts once.

## Historical distributions and control

The fit year supplies 4 calendar quarters × 48 time slots per home. For each cell we retain 11 equally weighted empirical net-load scenarios at probability midpoints. For every possible four-hour start in the fit year we compute the breakpoint. We average $\eta_d(r-x)^+$ at each of 51 equally spaced DC knots. The algorithm bins the breakpoint by its next knot and forms reverse cumulative counts and first moments. The mean hinge on each knot is then exact for the fit-year sample. The constant $b$ cannot influence dispatch and returns during scoring.

Within each quarter the optimization repeats a 48-step day. It uses **marginal slot distributions**, so it does not learn a full Markov weather process. Define $R_t(x)$ as the risk curve at a particular entry slot. At price $p_t$ and export credit $f$, the update is

$$V_t(x)=\lambda R_t(x)+\mathbb{E}_{d\mid t}\left[\min_{u\in\mathcal U(x,d)}\{p_t g^+-f g^-+V_{t+1}(x')\}\right].$$

We observe current net demand before applying the local dispatch law. The minimization therefore belongs inside the expectation. The risk price $\lambda$ is a tuning weight in the surrogate objective. It does not estimate actual outage frequency or a household's willingness to pay. Costs are normalized by subtracting the value at full charge. The normalized profile is iterated across days, independently per home and quarter, to an absolute change below $10^{-10}$ AUD. The bank rejects a candidate if the 96-day sweep limit is reached without convergence.

### Why three thresholds suffice

The continuation is convex and piecewise linear on the DC grid. Buying to charge costs $p_t/\eta_c$ per added DC kWh. Serving positive demand from the battery forgoes $p_t\eta_d$ per DC kWh kept. Putting surplus PV into storage instead of exporting it costs $f/\eta_c$. Each linear segment of the immediate cost therefore selects a minimizer of $V_{t+1}(z)+s z$. We use zero wear cost for the reported optimization. With the specified prices, the slopes are ordered from largest to smallest, giving three targets

$$B_t\le H_t\le S_t.$$

The controller retains the higher state on marginal cost ties. If demand remains after solar, it charges toward $B_t$ or serves local demand above $H_t$. When solar exceeds demand, it absorbs the surplus up to $S_t$ and can draw grid energy only to reach $B_t$. Each action is projected onto the inverter and state limits. The interpolation between adjacent knots preserves a continuous battery state during replay.

The [one-step tests](../tests/test_fourhours.m) enumerate state knots, the current state, the net-zero point and the two feasible endpoints for 400 randomized convex value curves. Comparing against that candidate set tests the actual dispatch map on both sides of the import/export boundary.

## Calibration without test-year tuning

The 28 fitted candidates comprise one economic policy, nine re-optimized fixed floors from 10% to 90%, nine time-varying risk weights and nine clock-blind risk weights. The two risk families use the same grid of weights from 0.002 to 1.5. The clock-blind variant averages risk over the 48 slots **within each quarter**. Prices, net-demand profiles and physical limits are unchanged.

Let $A$ be the second-year price-only bill and $P$ the second-year PV-only bill. For a budget fraction $q$ the calibration ceiling for that home is $A+q\max(P,0)$. The five budgets are 0.5%, 1%, 2%, 4% and 8%. The first candidate above the ceiling and its predecessor bracket a deterministic interpolation of the three target tables. Eight bisections retain the affordable side. If no candidate crosses the ceiling, the endpoint is retained. This procedure chooses an affordable controller on that path. It makes no claim of global budget optimality. It interpolates thresholds before dispatch, never the observed annual outcomes.

Each calibration or evaluation year starts with a full battery and runs continuously without daily resets. The remaining shortfall to full is priced at the cheapest import price including charging loss. This terminal accounting adjustment prevents free end-of-year depletion. It is excluded from the physical feeder trace and included in equivalent full cycles. Each synthetic interruption forks its own trajectory and leaves later starts unchanged.

## Shared charging and infeasibility

For each home let $q_i=(u_i-(-d_i)^+)^+$ be the charge bought from the grid. Let $B=\sum_i(d_i+u_i-q_i)$ be the AC energy left before grid-funded charging. With feeder limit $F$ kW and interval length $\Delta t$, compute

$$\alpha=\min(1,(F\Delta t-B)^+/\sum_i q_i),\qquad \tilde u_i=u_i-(1-\alpha)q_i.$$

When there are no grid requests the reference uses $\alpha=1$. The block diagram protects the denominator with a small positive constant. Both conventions produce zero accepted grid charging in that case. Residual excess $\max(0,B/\Delta t-F)$ is recorded as infeasible. The rule preserves on-site solar and household service. It does not reserve feeder capacity for later requests, and it assumes synchronized measurement and an instantaneous broadcast scalar.

[Shared limit in the native model](figures/sharing.png) · [MATLAB implementation](../matlab/fh_share.m) · [Independent aggregate replay](../analysis/stress.py)

## What a pilot would measure

Start in shadow mode with synchronized meter and inverter data. Separate essential circuits with a submeter, record actual transfer delays and identify the available DC capacity and efficiencies across state of charge and temperature. Compare requested and delivered grid power at the controller sampling rate. Before enabling dispatch, test loss of telemetry, stale coordination signals, reconnect behavior and the inverter's own limits on a hardware-in-the-loop bench. Use qualified installers and the applicable interconnection process for any energized pilot. A field trial would track customer overrides, measured interruption duration, battery throughput, voltage excursions and transformer loading.
