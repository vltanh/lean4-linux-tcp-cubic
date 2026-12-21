# Prior work

The central question is whether the **ratio of cumulative delivered volumes** must approach one when the senders have the same round-trip time (RTT) and acknowledgment policy. This test allows unequal instantaneous rates, long transients and a finite head start. A counterexample must survive averaging over arbitrarily long runs. [Model and criterion](paper/sections/introduction.tex) · [Results by proof method](results.md)

## The fairness claim

[Ha, Rhee and Xu (2008), §6.2 and Figure 8](https://cs.ucr.edu/~ztan/courses/CS204/papers/cubic08.pdf#page=8) measure throughput ratios between flows at equal RTTs as the common RTT varies. The [2014 Internet-Draft, §4.6](https://datatracker.ietf.org/doc/html/draft-zimmermann-tcpm-cubic-00#section-4.6) and [RFC 8312, §5.6](https://www.rfc-editor.org/rfc/rfc8312.html#section-5.6) describe convergence to equal shares on a common bottleneck. [RFC 9438, §3.4](https://www.rfc-editor.org/rfc/rfc9438.html#section-3.4) distinguishes eventual equality from the speed of convergence, and [§5.6](https://www.rfc-editor.org/rfc/rfc9438.html#section-5.6) states the equal-RTT claim independently of statistical multiplexing. [Canel (2026), §5.2.2.2](https://www.csd.cmu.edu/sites/default/files/phd-thesis/CMU-CS-26-128.pdf#page=86) uses equal-RTT convergence as background in discussing congestion signals.

The RFC leaves the queue law and the averaging experiment unspecified. Here a common aggregate threshold supplies the signals, each sender delivers the full marked flight and the next window follows a specified recovery rule. [Equation (1)](paper/sections/introduction.tex) tests a universal deterministic reading under those assumptions. The model does not estimate how often a FIFO queue, ECN receiver or full TCP stack would produce this feedback.

## Synchronization, plateaus and averaging

| Source | Evidence | Connection to the recurrence |
| --- | --- | --- |
| [Weigle, Sharma and Freeman (2006)](https://dl.ifip.org/db/conf/networking/networking2006/WeigleSF06.pdf) | ns-2 experiments with a late arrival, including CUBIC competitors and different buffer sizes. | Arrival order can matter even when the base RTTs agree. Here the initial windows and start rounds determine an exact return state. |
| [Leith, Shorten and McCullagh (2007), §IV](https://www.scss.tcd.ie/Doug.Leith/pubs/pfldnet2007_cubic_final.pdf) | Equal-RTT tests often took more than 300 seconds to converge. In sufficiently long runs the observed shares approached approximate equality. | The period proof separates an unequal limit from a slow transient. |
| [Leith and Shorten (2008), Figures 8 and 9](https://www.scss.tcd.ie/doug.leith/pubs/pfldnet2008_issues.pdf) | Linux transfers started five seconds apart show different completion times. | A finite download can finish before a later flow catches up. The recurrence asks what happens when both senders remain backlogged. |
| [Hassayoun and Ros (2009)](https://doi.org/10.1109/LCN.2009.5355190) | Study of loss synchronization, router buffers and RED. | Which senders receive simultaneous indications depends on the queue. The round model specifies that choice. |
| [Belhareth et al. (2013)](https://webusers.i3s.unice.fr/~sassatelli/articles/cloudnet2013.pdf) | A mean-field model of long-lived CUBIC flows compared with ns-2. | Population averages can hide which labeled sender receives which rate. The cohort result keeps each label's arrival class. |
| [Belhareth et al. (2014), Figures 1 and 9](https://webusers.i3s.unice.fr/~sassatelli/articles/ITC2014.pdf) | Synchronized congestion, time near the previous maximum, integer windows and the effect of fast convergence. Synchronization also occurred with the option off. | [Lemma 4.1](paper/sections/peaks.tex) gives the exact condition for simultaneous return under the sum threshold. The individual peak plateaus must intersect. |
| [Lautenschlaeger (2016)](https://arxiv.org/pdf/1610.09123) | Instantaneous shares fluctuate while the averages of carried volumes can converge slowly. | The proof counts openings over every prefix. Each complete period adds a fixed positive difference between cumulative volumes. |

The strict comparison itself has a direct precedent. In an ns-2 experiment with CUBIC competing against LEDBAT, [Kuhn, Lochin and Trang (2015)](https://mailarchive.ietf.org/arch/msg/tcpm/i8BunwamptHSgkjZqyxbVDzsFn4/) observed equal successive maxima and considered replacing the strict test by a weak one. [Cardwell's reply](https://mailarchive.ietf.org/arch/msg/tcpm/qoLapna_dB6JONBe8K3h1dzUWuM/) explains why regaining a peak can justify retaining it. [RFC 9438, §4.7](https://www.rfc-editor.org/rfc/rfc9438.html#section-4.7) specifies the strict test. In the integer examples both competitors regain their own peaks. Neither sees evidence in its local comparison that it should give up more capacity.

## Receiver behavior and signal statistics

[Arun, Alizadeh and Balakrishnan (2022), Figure 7](https://web.stanford.edu/class/cs244/papers/venkat_starvation.pdf#page=9) report a CUBIC throughput ratio of 3.2 with one receiver acknowledging every packet and the other delaying ACKs for up to four packets. [Agarwal, Arun and Seshan (2026), FRCC, Figures 19 to 21](https://108anup.github.io/assets/papers/FRCC-NSDI26.pdf) compare control runs with jitter and ACK aggregation. When ACKs are aggregated on one path, competing CUBIC flows can be starved. Their [work on congestion contracts](https://doi.org/10.4230/OASIcs.NINeS.2026.8) relates rate to steady-state statistics of the congestion signal.

The 272 ms witness has identical ACK rules, common marking times and positive rates for both senders. Each sees one mark per period. A statistic normalized by delivered segments would give different values, $1/2003$ and $1/267$. The [mixed-ACK search](paper/sections/feedback.tex) allows sender policies to vary, subject to a single-segment first ACK in each growth epoch.

## What the analytic models hold fixed

| Model | Signal rule and conclusion |
| --- | --- |
| [Vardoyan, Rao and Towsley (2016), Figure 8](https://people.cs.umass.edu/~gvardoyan/Pubs/ICNP2016.pdf) | A model of parallel streams represents the aggregate as a more aggressive flow. Its total throughput does not determine the division among senders. |
| [Poojary and Sharma, Proposition 1](https://arxiv.org/pdf/1510.08496) | A prescribed amount of data between losses yields a single-flow fixed point. The analysis leads to [random-loss throughput asymptotics](https://doi.org/10.1007/s11134-018-9594-x). |
| [Vardoyan, Hollot and Towsley (2018)](https://arxiv.org/abs/1801.02741) | A delay differential model treats stability of a fluid equilibrium. |
| [Continuous shared crossing, §7](paper/sections/dynamics.tex) | The aggregate reaches a threshold at a time determined by all peaks. Without fast convergence the spread decays as $k^{-1/2}$. With the strict switch an attracting orbit of period four has unequal integrated volumes. |
| [Real per-ACK updates, §8](paper/sections/transfer.tex) | The large-window argument controls the crossing-time and volume errors uniformly over bounded ACK group sizes. It gives no practical minimum window. |

In the continuous orbit the switch actually fires. In the integer return it stays inactive. The continuous decay theorem with the switch disabled therefore gives no guarantee of equality for integer windows.

## Formal precedents

[CCAC, Arun et al. (2021)](https://doi.org/10.1145/3452296.3472912) expresses a controller and path assumptions in first-order logic to prove bounds or find counterexamples. [Vu et al. (2024)](https://doi.org/10.1109/ICNP61940.2024.10858512) study properties across ACK sequences in loss-based implementations. Their [ASM experiments](https://github.com/verifiabletcp/asm/tree/d224df0049b3a779ba066ebe96214f8a5000925c) use KLEE to check aggregation equivalence and bounds on window growth for Linux Reno and CUBIC.

| Lean source | Property checked |
| --- | --- |
| [Pythia, CC.Cubic](https://github.com/athanor-ai/pythia/blob/65404339b5c6fe8004d91fdd9c0c14ceb0bf7cd3/Pythia/Networking/CC/Cubic.lean) | The modeled step floors the window at MSS and copies it to the pacing field. `no_starvation` preserves that lower bound through iteration. |
| [Colibri, Quic.Cubic](https://github.com/c4milo/colibri/blob/6e2175051beee51b4daf607632e261f57fcce413/spec/lean/Colibri/Quic/Cubic.lean) | Exact integer cube root within the specified range, bounds on targets and reduction, and an epoch-start inequality for QUIC. |
| [Pinc, TransportCcThm](https://github.com/sourcenetwork/pinc/blob/e4f6e52e49255d0fc2c3da81a8af89338e92895c/proofs/lean/Pinc/TransportCcThm.lean) | Per-call window and estimator bounds, loss filtering and pacing properties for its transport controller. |

These works address properties a single sender can satisfy while receiving a smaller share. The [Challenge](../Palomar/Challenge.lean) couples senders through the mark decision and compares cumulative data over unbounded histories. The Lean proofs use only the standard library. The Linux comparison uses the [v6.18](https://github.com/torvalds/linux/tree/v6.18/net/ipv4) and [v7.3](https://github.com/torvalds/linux/tree/v7.3/net/ipv4) source tags under the [replay assumptions](verification.md#linux-replay). [Rejected erratum 7806](https://www.rfc-editor.org/errata/eid7806) concerns the prior window and flight size, a separate issue from the convergence claim.

## Search scope

The search on 21 December 2026 covered RFCs and drafts, TCPM discussions, errata, conference proceedings, journal papers, theses, arXiv, public GitHub code and indexed Lean and Palomar results. Queries combined TCP CUBIC with equal RTT, intra-protocol fairness, staggered starts, loss synchronization, plateaus, fast convergence, starvation, ACK aggregation, periodic orbits, fluid stability and formal verification. Code searches included `tcp_cubic`, `cwnd` and `RFC 9438` in Lean.

The search found no earlier proof of these particular cumulative ratios, the peak classification with response lags, or the attracting orbit with its per-ACK transfer. Private repositories, unindexed discussions and work using different terminology may be missing. Priority remains open.
