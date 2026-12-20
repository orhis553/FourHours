# Contributor roles and AI-assisted testing

## Songtao Sang · Individual entrant

Songtao Sang chose the modeling topic and gathered background information on household electricity costs and backup power. After the simulations, Sang checked the reported results and proofread the final project materials.

## Generative AI tools

OpenAI Codex identified MathWorks Project 250, proposed the four-hour scenario and developed the outage-loss calculation and dispatch algorithm. Codex gathered additional technical references, implemented the models and experiment scripts, ran the comparisons, analyzed the results and drafted the documentation and video script. Kokoro generated the English voice-over.

During operation, the controller uses meter readings, battery state and a lookup table. It never sends meter data to a language model.

## A case that exposes the timing error

One tempting shortcut is to offset demand by all solar energy inside an outage. Codex constructed two traces that have the same totals. An empty battery first sees a 0.95 kWh demand, then 1.20 kWh of surplus. The first half hour goes unserved. Reversing the order gives the battery time to charge and all demand is served. A whole-window sum reports zero shortfall for both traces.

The repaired calculation works backwards. At each step it carries the amount needed at the next boundary, clips incoming power, accounts for conversion losses and separates the deficit that even a full battery cannot avoid. A chronological simulator checks the answer. This diagnosis can be replayed without a model subscription.

## Reproducible briefs

These are concise task descriptions for reproducing the checks, reconstructed from the development objectives. They are not a chat transcript.

1. Construct two eight-step outages with equal total demand and sunlight but different loss from an empty battery. Use half-hour energy units. Provide an independently calculable answer.
2. Find counterexamples that isolate inverter power, storage capacity, efficiency direction and the final sample. Keep the expected values simple enough to check by hand.
3. Make the fault tests executable. Inject one wrong physical assumption at a time and require that at least one precomputed case catches each fault.
4. Audit the economic baseline for hidden advantages. Equal marginal costs allow several actions. Apply the same rule to every policy and retain the higher energy state when costs tie.

## Inspect the evidence

Run `test_fourhours('build')` after adding `matlab` and `tests` to the path. The JSON in this directory is input data, with positive AC deficits and negative solar surpluses. Each row in `fault_matrix.csv` is an executed case. A one means that the case distinguishes the altered implementation from the hand-computable expectation. The tests also compare random forward trajectories with the backward formula, enumerate the feasible breakpoints of one-step optimization problems, and check the compressed risk curves against direct averages.

The [native simulation logs](../results/native/) and [independent replay checks](../results/crosscheck.csv) document the numerical tests. The results describe simulated battery operation under the stated conditions.
