# Equal delay, unequal throughput in TCP CUBIC

[Read the AMS-style paper](paper/cubic_ams.pdf) · [LaTeX source](paper/cubic_ams.tex) · [Lean proofs](Cubic) · [Independent checks](check)

Two backlogged senders use the same delay and ACK policy. They start at ten segments, three rounds apart. In a slotted model of Linux CUBIC, the first sender subsequently delivers **2,003 segments for every 267** delivered by the second. The model gives them the same congestion signals. The smaller sender gets back to its old peak early and stays there until the larger sender also returns. Neither sees the strict decrease that would trigger fast convergence.

The target is the universal deterministic reading of [RFC 9438 §3.4](https://www.rfc-editor.org/rfc/rfc9438.html#section-3.4) and [§5.6](https://www.rfc-editor.org/rfc/rfc9438.html#section-5.6). The paper tests equality of cumulative data volumes in the limit. It specifies the link, recovery, startup, and ACK clock. Source replay and Lean establish results within that model. Reachability and prevalence on a full live TCP stack remain open.

## Findings

| Setting | Conclusion |
| --- | --- |
| 272 ms, spread ACKs, one segment per ACK | After five startup rounds the volumes are (310, 30). Each additional 14 rounds adds (2003, 267). The ratio exceeds 2003/267 at every finite prefix with positive second volume and tends to that bound. |
| 300 ms, one tick per flight | Any partition into ACKs delivers (1865, 247) per 13-round block. The sharp prefix bound is 1865/247. |
| 272 ms, mixed single and paired ACKs | The sharp uniform prefix bound is 2002/267. Every limiting ratio in [2002/267, 2006/267] is attainable. |
| Four staggered cohorts | Arbitrary cohort sizes with a nonempty earliest cohort and a band of time-varying thresholds give exact per-member volumes for single-segment ACKs. |
| 20 ms, threshold 2000 | Exactly 513 ordered two-sender peak splits recur at the next mark. Only one has equal rates. This count assumes initialized peaks. |
| 110 ms, independent delays of 0 or 1 extra rounds | After the initial simultaneous mark, the two-sender example keeps a limiting inferior ratio of at least 13024/3388 under the upcrossing rule. |
| Continuous cubic target | The peak range decays as the inverse square root of signal count without fast convergence. Enabling the strict switch allows an attracting unequal four-cycle. |
| Real windows with per-ACK updates | A separate small-flight example gives 23 versus 13 segments. A large-window tracking theorem transfers the continuous gap asymptotically. |

The mixed-ACK tests require the first ACK of each growth epoch to acknowledge one segment. In all examples a mark counts the full opening flight. The harness models recovery by clearing additive credit, calling the reduction function and using the reduced window on the next round. It does not simulate ACK transport, the queue, HyStart, or proportional rate reduction.

## What Lean proves

[Model.lean](Cubic/Model.lean) defines the integer round and callback recurrence using natural numbers on nonwrapping inputs. The single-ACK results are checked by the Lean kernel, with no Mathlib dependency.

| Module | Results |
| --- | --- |
| [Results](Cubic/Results.lean) | Exact state return from startup, arbitrary block counts, bounded remainders, and failure of equal sharing for both 300 and 272 ms |
| [Prefixes](Cubic/Prefixes.lean) | Strict factor-seven inequality for every nonempty prefix |
| [Sharp](Cubic/Sharp.lean) | Sharp all-prefix bounds, with finite counterexamples to every larger rational lower bound |
| [Population](Cubic/Population.lean) | Four-cohort return and volume formulas for every count vector and every threshold sequence satisfying the band |
| [Delay](Cubic/Delay.lean) | Individual window scans through age 46 at 110 ms, delay timing, trigger-volume arithmetic and sums of the resulting intervals |

The general delay scheduling proof, exhaustive ACK and peak searches, real analysis, and correspondence to C are outside the Lean proof. The paper distinguishes each type of evidence. [Audit.lean](Audit.lean) reports theorem dependencies. No placeholders, user axioms, or native decision procedure are needed.

## Reproduce

Use Lean 4.19.0 via elan, Python 3.9 or later, and GNU Make with a C++17 compiler supporting undefined-behavior sanitization. Keep assertions enabled. From the repository root run

```sh
make lean
make certificates
```

The first command runs `lake build` and `lake env lean Audit.lean`. The second runs the independent integer recurrence, directed rounding, two rational interval calculations and the exhaustive split checks. It compares the deterministic outputs with the tracked expected files. Floating-point values printed by the interval scripts are for display only.

### Replay the extracted Linux functions

Use a local Linux checkout of either pinned tag, or obtain just the two input files from each tag. No privileges, active sockets or running CUBIC kernel are required.

```sh
for tag in v6.18 v7.3
do
    mkdir -p ".build/$tag"
    for file in tcp_cubic.c tcp_cong.c
    do
        curl -fsSL "https://raw.githubusercontent.com/torvalds/linux/$tag/net/ipv4/$file" -o ".build/$tag/$file"
    done
    make replay IPV4=".build/$tag"
done
```

[extract.py](check/extract.py) accepts only the pinned SHA-256 pairs. It generates a local header from the source files and supplies socket fields, helpers, minimum delay, and a 1000 Hz clock. [replay.cpp](check/replay.cpp) runs the extracted bodies and compares its output with [expected-replay.txt](check/expected-replay.txt). The generated header and binaries stay out of version control. For a checkout, use `make replay IPV4=/path/to/linux/net/ipv4`.

### Rebuild the paper

Run `make paper` with pdfLaTeX, amsart, geometry, amssymb, booktabs, graphicx, xcolor and hyperref installed. The figure is typeset directly in the source.

## Priority

Earlier work documents long transients, synchronized losses and unfairness under ACK asymmetry or jitter. In particular see [Arun, Alizadeh and Balakrishnan (2022)](https://doi.org/10.1145/3544216.3544223) and [Belhareth et al. (2014)](https://webusers.i3s.unice.fr/~sassatelli/articles/ITC2014.pdf). Section 9 reviews these differences. No earlier proof of these specific recurrences or the attracting unequal-volume cycle was located. Priority is unconfirmed.
