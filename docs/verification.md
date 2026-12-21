# Verification

## Lean proofs

Use [elan](https://github.com/leanprover/elan) with the [pinned release](../lean-toolchain). The [Lake manifest](../lake-manifest.json) has no external packages. Comparator uses Bubblewrap on Linux. Run as an unprivileged user from the repository root.

```sh
lake build
lake env lean scripts/Audit.lean
python3 scripts/check_sync.py
lake env lake comparator --config=Palomar/comparator.json
```

The [Challenge](../Palomar/Challenge.lean) has deliberate `sorry` proofs. The [Solution](../Palomar/Solution.lean) imports the proof library and is elaborated separately. The [audit](../scripts/Audit.lean) inspects public and private declarations in the library and Solution. It fails on any axiom outside `propext`, `Quot.sound` and `Classical.choice`. Finite return calculations use `decide +kernel`.

The [synchronization check](../scripts/check_sync.py) compares the definitions, theorem signatures, Comparator list, metadata alignment, audit imports, figure and documentation links. It checks the peak and delay tables against the independent scan and the mixed-ACK extrema against the replay output. Comparator checks Lean expressions and kernel acceptance. The [result map](results.md) explains how the formal statements relate to the manuscript.

## Independent calculations

Use Python 3.9 or later, GNU Make, `diff` and a C++17 compiler with undefined-behavior sanitization. Keep Python and C++ assertions enabled. The checks require no running TCP connections.

```sh
make certificates
```

| Program | Evidence |
| --- | --- |
| [verify.py](../scripts/verify.py) | Batch arithmetic, tick tolerance, small-flight rounding, reachable ACK states and finite-prefix extrema. Compare with [expected output](../scripts/expected-verify.txt). |
| [families.cpp](../scripts/families.cpp) | Isolated peak intervals, ordered splits, rate gaps and sufficient delay ranges. Compare with [expected output](../scripts/expected-families.txt). |
| [basin.py](../scripts/basin.py) | Outward bounds for the return map, branch signs, derivative estimates, fixed point and integrated volumes. |
| [fluid.py](../scripts/fluid.py) | Independent rational bracketing of the continuous crossing and fixed point. |

The interval programs use exact arithmetic for their assertions. Printed decimals serve only as a display. The state searches and rational calculations execute independently of the Lean proofs.

## Linux replay

For a local Linux checkout at tag `v6.18` or `v7.3`, use `make replay IPV4=/path/to/linux/net/ipv4`. The following commands download the required inputs into separate local directories.

```sh
set -e
for tag in v6.18 v7.3
do
    mkdir -p ".build/$tag"
    for file in tcp_cubic.c tcp_cong.c
    do
        curl -fsSL --retry 3 "https://raw.githubusercontent.com/torvalds/linux/$tag/net/ipv4/$file" \
            -o ".build/$tag/$file"
    done
    make replay IPV4=".build/$tag"
done
```

[extract.py](../scripts/extract.py) checks the SHA-256 pair before extracting the CUBIC root, update, congestion avoidance and reduction functions and the TCP slow-start and additive-increase functions. The extracted header stays local. [replay.cpp](../scripts/replay.cpp) supplies socket fields, minimum delay, a 1000 Hz clock and the mark and recovery rule. The [expected output](../scripts/expected-replay.txt) is common to the pinned tags.

The harness checks selected startup trajectories, mixed ACK searches, peak intervals and delay ranges. A replay assumes full opening flights and clears additive credit on reduction. It omits packet and ACK transport, queue dynamics, HyStart and proportional rate reduction. Agreement with Lean on shared examples does not establish equivalence of the C and Lean programs.

## Paper and figure

```sh
make paper
mkdir -p .build
python3 scripts/figure.py > .build/windows.svg
diff -u docs/figures/windows.svg .build/windows.svg
```

The paper uses pdfLaTeX with amsart, amssymb, Latin Modern, microtype, booktabs, graphicx, xcolor, geometry and hyperref. The target resolves cross-references and checks the log. The [figure generator](../scripts/figure.py) runs the spread ACK recurrence. The paper typesets the corresponding window bars directly in [the introduction](paper/sections/introduction.tex).

## Palomar

The [manual preflight](../.github/workflows/palomar-preflight.yml) pins the reusable verification workflow. Its public GitHub route requires a publicly accessible commit. A passing local Comparator run covers only part of the [mechanical preflight](https://github.com/PalomarRegistry/PalomarPolicy/blob/main/CONTRIBUTING.md). The report must refer to the exact commit intended for review.

| Field | Value |
| --- | --- |
| Repository | `formal-audit/lean4-linux-tcp-cubic` |
| Comparator | [Palomar/comparator.json](../Palomar/comparator.json) |
| Metadata | [Palomar/formalization.yaml](../Palomar/formalization.yaml) |
| Challenge and Solution | `Palomar.Challenge` and `Palomar.Solution` |
