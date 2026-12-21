# Repository guide

Start with the [statement of record](../Palomar/Challenge.lean) or the [mathematical result map](results.md). The [manuscript](paper/main.pdf) develops the models and the [prior work](prior-work.md) distinguishes the underlying fairness tests.

## Lean imports

[Model](../Cubic/Model.lean) defines the arithmetic, the flow and cohort states, the execution rules, cumulative equality, the convergence test and the delayed opening sequence. The [entry point](../Cubic.lean) exports the proof library.

| Module | Uses | Main argument |
| --- | --- | --- |
| [Results](../Cubic/Results.lean) | Model | Startup and return certificates, repetition, bounded remainder and failure of equal sharing |
| [Prefixes](../Cubic/Prefixes.lean) | Results | Soundness of the factor-seven prefix scan |
| [Sharp](../Cubic/Sharp.lean) | Results | Startup margin, zero block discrepancy and witnesses to optimality |
| [Limits](../Cubic/Limits.lean) | Sharp | Reciprocal tolerances for every sufficiently long prefix |
| [Population](../Cubic/Population.lean) | Model | Threshold-independent certificates for arbitrary multiplicities |
| [Delay](../Cubic/Delay.lean) | Model | Single-sender scans and timing and volume bounds |
| [Return](../Cubic/Return.lean) | Delay, Results | Immediate return at 110 ms and direct summation with independent response lags |

The Challenge imports Std and contains the model definitions. The [Solution](../Palomar/Solution.lean) imports the library and proves the corresponding statements in a separate environment. [Comparator](../Palomar/comparator.json) checks the declarations named in the [alignment table](../Palomar/formalization.yaml). [Audit.lean](../scripts/Audit.lean) imports the proof bodies and checks their axiom dependencies.

## Manuscript and computation

[main.tex](paper/main.tex) controls the paper order. The [sections](paper/sections/) contain the mathematical arguments and [references.tex](paper/references.tex) contains the bibliography. [figure.py](../scripts/figure.py) renders the [README figure](figures/windows.svg) from the discrete recurrence.

The [verification guide](verification.md) lists the inputs, expected outputs and scope of the checks. The [Makefile](../Makefile) provides their command-line entry points. [Lean CI](../.github/workflows/lean.yml) covers routine checks. [Mechanical preflight](../.github/workflows/palomar-preflight.yml) is a separate manual workflow.
