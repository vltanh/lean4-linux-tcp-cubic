# Equal delay, unequal throughput in TCP CUBIC, in Lean 4

[![Lean Action CI](https://github.com/formal-audit/lean4-linux-tcp-cubic/actions/workflows/lean.yml/badge.svg?branch=main)](https://github.com/formal-audit/lean4-linux-tcp-cubic/actions/workflows/lean.yml?query=branch%3Amain)

Can a head start of three round trips affect a sender's share forever? In a slotted model of Linux TCP CUBIC, both senders start at ten segments, have a 272 ms round-trip time and receive one acknowledgment (ACK) per segment. They react to the same congestion signals. After startup the early sender delivers **2,003 segments for every 267** delivered by the late sender.

If $S_i(N)$ is sender $i$'s cumulative delivery through $N$ rounds, then

$$
267 S_1(N) > 2003 S_2(N) \quad (N>0), \qquad
\lim_{N\to\infty}\frac{S_1(N)}{S_2(N)}=\frac{2003}{267}.
$$

[Manuscript (PDF)](docs/paper/main.pdf) · [Manuscript source](docs/paper/) · [Results and proof map](docs/results.md) · [RFC 9438, §5.6](https://www.rfc-editor.org/rfc/rfc9438.html#section-5.6)

![Opening windows in successive periods. The early sender grows from 112 to 160 while the late sender reaches 20 in round five and stays there until the mark.](docs/figures/windows.svg)

*Each shaded round marks both senders. Each has regained exactly its own previous peak. CUBIC's fast-convergence rule requires a strict decrease, so the same windows recur.*

## Definitions

In the [integer model](Cubic/Model.lean), a backlogged sender delivers its opening window each round. Before the first mark, active windows double on unmarked rounds. When the aggregate reaches the threshold, the full flight counts, credit clears and the reduced window applies next round. ACKs during growth either share the opening tick or arrive at times spread across the round.

[Equal sharing](docs/paper/sections/introduction.tex) means that the ratio of cumulative volumes tends to one. This tests a deterministic reading of [RFC 9438, §3.4](https://www.rfc-editor.org/rfc/rfc9438.html#section-3.4). The marking rule and recovery model are assumptions. Whether full TCP connections on a live bottleneck generate these histories remains open.

## Results

The [Challenge](Palomar/Challenge.lean) states the integer results for one ACK per segment. The [Solution](Palomar/Solution.lean) proves them from the library. Names below are in `CubicClaim`.

| Declaration | Statement |
| --- | --- |
| `pacedExact`, `burstExact`, `shortExact` | The post-mark controller state returns and the volumes follow the block formulas below for every repetition count. |
| `pacedBound`, `burstBound` | Strict cross-product bounds hold at every nonempty prefix at 272 and 300 ms. |
| `pacedOptimal`, `burstOptimal` | Every larger rational lower bound fails at a finite prefix. |
| `pacedLimit`, `burstLimit` | The ratios converge from above to $2003/267$ and $1865/247$, including unfinished blocks. |
| `pacedUnfair`, `burstUnfair` | Both histories fail the cumulative equal-sharing test. |
| `bandNonempty`, `repeated` | For staggered cohorts the peak sum is admissible when the earliest cohort is nonempty. Every threshold history in the band gives $(310,150,70,30)+k(2003,1025,523,267)$ per member through $5+14k$ rounds. |
| `crossing`, `volumeStep`, `interval`, `shares` | At 110 ms with response lags of zero or one round, the openings determine the next upcrossing, the volumes $(13024+320a,3388+80a)$ for early-sender lag $a$, and bounds over complete intervals. |

| RTT and ACK timing | Threshold | Startup rounds | Startup volumes | Period | Volumes per period |
| --- | ---: | ---: | --- | ---: | --- |
| 272 ms, spread | 180 | 5 | (310, 30) | 14 | (2003, 267) |
| 300 ms, batched | 180 | 5 | (310, 30) | 13 | (1865, 247) |
| 110 ms, spread | 400 | 6 | (630, 150) | 45 | (13024, 3388) |

The manuscript and independent checks cover broader settings. The [result map](docs/results.md) gives the hypotheses and evidence for each claim.

| Setting | Conclusion |
| --- | --- |
| [Labeled rates](docs/results.md#cohorts-and-ack-choices) | At population $n=4m$ and threshold $300m$, balanced staggered starts give at least $4^n/(n+1)^3$ distinct labeled rate vectors. |
| [ACK grouping](docs/results.md#mixed-acks) | Every positive partition works at 300 ms. For mixed single and paired ACKs at 272 and 110 ms the sharp prefix bounds are $2002/267$ and $1475/389$. Every nonempty closed subinterval of the respective limiting range can occur as the set of subsequential limits. |
| [Recurring peaks](docs/results.md#peaks-at-an-initialized-mark) | At 20 ms and threshold 2000 the ordered returning splits are exactly $(p,2000-p)$ with $744\le p\le1256$. Higher peaks have higher rates. |
| [Response delays](docs/results.md#delayed-responses) | Overlapping plateaus sustain unequal shares even with independently chosen response lags of up to ten rounds in the specified ranges. |
| [Fractional windows](docs/paper/sections/fractional.tex) | Small-flight cycles deliver $(23,13)$ or $(51,40)$ depending on the slow-start boundary rule. |
| [Continuous dynamics](docs/paper/sections/dynamics.tex) | Without fast convergence, the peak range decays as $k^{-1/2}$. With it, an attracting four-cycle gives a per-sender volume ratio between 0.964208 and 0.964210. |
| [Large windows](docs/paper/sections/transfer.tex) | Real per-ACK updates track the unequal cycle with asymptotic ratio error $O(L^{-1/3})$ at window scale $L$. |

## Proof outline

The startup flights at 272 ms are $(10,0),(20,0),(40,0),(80,10),(160,20)$. Reduction takes the pair to $(112,14)$. A finite evaluation returns the entire relative controller state after fourteen rounds. Induction gives cumulative volumes $(310+2003k,30+267k)$ at the block boundaries.

Every complete block adds zero to $267S_1-2003S_2$. Checking the startup prefixes and a further block with the startup totals retained proves strict positivity forever. The bounded remainder gives convergence. The endpoint formula rules out every larger lower bound.

| Proof step | Lean |
| --- | --- |
| Compute the controller and concatenate traces | [Model](Cubic/Model.lean), [Results](Cubic/Results.lean) |
| Compare finite prefixes and take the limit | [Prefixes](Cubic/Prefixes.lean), [Sharp](Cubic/Sharp.lean), [Limits](Cubic/Limits.lean) |
| Compare cohort totals against varying thresholds | [Population](Cubic/Population.lean) |
| Locate peak plateaus and sum delayed flights | [Delay](Cubic/Delay.lean), [Return](Cubic/Return.lean) |

## Prior work

[Leith, Shorten and McCullagh](https://www.scss.tcd.ie/Doug.Leith/pubs/pfldnet2007_cubic_final.pdf) observed long imbalances before approximate equality. [Belhareth et al.](https://webusers.i3s.unice.fr/~sassatelli/articles/ITC2014.pdf) studied synchronization and plateaus. [Kuhn, Lochin and Trang](https://mailarchive.ietf.org/arch/msg/tcpm/i8BunwamptHSgkjZqyxbVDzsFn4/) identified the equal-peak comparison in competition with LEDBAT. [Arun, Alizadeh and Balakrishnan](https://doi.org/10.1145/3544216.3544223) measured unequal CUBIC rates with different ACK policies. Here identical policies give an exact unequal limit. [Literature and formal precedents](docs/prior-work.md)

## Verification

Lean 4.37.1 uses the standard library alone. From the repository root run the following checks. [Verification guide and Linux replay](docs/verification.md)

```sh
lake build
lake env lean scripts/Audit.lean
python3 scripts/check_sync.py
make certificates
lake env lake comparator --config=Palomar/comparator.json
make paper
```

[Comparator configuration](Palomar/comparator.json) · [Palomar metadata](Palomar/formalization.yaml)

## Layout

```text
Cubic/    integer controller, periodic histories, prefix bounds and delays
Palomar/  Challenge, Solution, Comparator configuration and metadata
docs/     manuscript, figure, result map, prior work and verification guide
scripts/  axiom audit, consistency checks, numerical certificates and Linux replay
```

[Library entry point](Cubic.lean) · [Repository guide](docs/layout.md)

## Credits

The-Anh Vu-Le maintains the repository. [Development and review](docs/CREDITS.md)

## License

[Apache-2.0](LICENSE)
