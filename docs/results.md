# Results and proof map

[Manuscript](paper/main.pdf) · [Challenge](../Palomar/Challenge.lean) · [Solution](../Palomar/Solution.lean) · [Verification](verification.md)

Let $S_i(N)$ count the segments delivered by sender $i$ through $N$ rounds. Equal round duration and equal segment size make $S_1(N)/S_2(N)$ the ratio of average throughputs. The inequalities below use cross products even before the late sender has started. Ratios require a positive denominator.

## Periodic returns from startup

The [integer controller](paper/sections/controller.tex) starts each sender at ten segments. A marked round contributes its opening flight, suppresses growth and clears credit. The [Lean model](../Cubic/Model.lean) uses relative ticks, a 1000 Hz clock and one ACK per segment in the compared examples. With $s$ startup rounds and period $T$, the state after $s+kT$ rounds is the same for every natural $k$. The cumulative volumes are the startup pair plus $k$ times the block pair.

| Manuscript | RTT and feedback | Threshold | Head start | $s$ | Startup pair | $T$ | Block pair | Compared theorem |
| --- | --- | ---: | ---: | ---: | --- | ---: | --- | --- |
| Theorem 2.1 | 300 ms, opening tick | 180 | 3 | 5 | (310, 30) | 13 | (1865, 247) | [`burstExact`](../Cubic/Results.lean) |
| Theorem 3.1 | 272 ms, spread | 180 | 3 | 5 | (310, 30) | 14 | (2003, 267) | [`pacedExact`](../Cubic/Results.lean) |
| Corollary 3.3 | 110 ms, spread | 400 | 2 | 6 | (630, 150) | 45 | (13024, 3388) | [`shortExact`](../Cubic/Return.lean) |

For 300 ms the paper proves invariance under **every positive partition** of a growth flight into ACKs at its opening tick. The Reno estimate cannot overtake the window, and incoming credit is below the divisor. Quotient and remainder therefore depend only on the total acknowledged. [The arithmetic check](../scripts/verify.py) also verifies that independent changes of up to six ticks in the target arguments preserve the table, holding the shortcut decisions and batching fixed. [Linux replay](../scripts/replay.cpp) tests selected group sizes.

## Sharp prefix bounds

Write $A=S_1(N)$, $B=S_2(N)$ and let $(X,Y)$ be a block pair. Under [Corollary 3.2](paper/sections/feedback.tex), $XB<YA$ for every $N>0$. The infimum of $A/B$ is $X/Y$ and no finite prefix attains it.

| Lean declarations | What they establish |
| --- | --- |
| [`append`](../Cubic/Model.lean), [`periodic`, `allRounds`, `prefixBound`, `rates`](../Cubic/Results.lean) | Concatenation, return after arbitrary repetitions and a remainder bounded by the block pair. |
| [`burstEvery`, `pacedEvery`](../Cubic/Prefixes.lean) | $7B<A$ from the first nonempty prefix, including the rounds with $B=0$. |
| [`burstBound`, `pacedBound`](../Cubic/Sharp.lean) | $1865B<247A$ and $2003B<267A$ for the respective clocks. Each full block contributes zero to $YA-XB$. The smallest margins from the end of startup through a further block are 12731 and 12327, respectively. |
| [`burstOptimal`, `pacedOptimal`](../Cubic/Sharp.lean) | For $vX<uY$ there is a positive prefix with $vA<uB$. The proof uses $310v+1$ complete blocks. |
| [`burstLimit`, `pacedLimit`](../Cubic/Limits.lean) | For each positive integer $k$, eventually $B>0$ and $0<YA-XB<YB/k$. This implies convergence from above along all prefixes. |
| [`burstUnfair`, `pacedUnfair`](../Cubic/Results.lean) | The relative error test `EqualShare` fails already at tolerance one. |

## Cohorts and ACK choices

In [Theorem 3.1](paper/sections/feedback.tex), the multiplicities $m=(a,b,c,d)$ correspond to arrival rounds $0,1,2,3$, with $a>0$. Put $p=(160,80,40,20)$. For any sequence of integer thresholds satisfying $m\cdot p-a<B_j\le m\cdot p$, the first mark is at round 4 and marks repeat every 14 rounds. The threshold may vary within a block. At a mark a value below $m\cdot p$ permits overshoot.

[Population.bandNonempty and Population.repeated](../Cubic/Population.lean) certify admissibility of the peak sum and the exact per-member totals with one ACK per segment. The certificate checks that every opening is either the simultaneous peak or at most $(159,80,40,20)$ componentwise. The theorem counts a representative at each arrival time, so a zero multiplicity contributes nothing to the aggregate.

$$
(310,150,70,30)+k(2003,1025,523,267)\qquad\text{after }5+14k\text{ rounds}.
$$

Corollary 3.5 assigns labels to balanced groups. For $n=4m_0$ and threshold $300m_0$, the paper obtains at least $4^n/(n+1)^3$ labeled long-run rate vectors. Nearly balanced groups give the same bound for other $n\ge4$ at their corresponding threshold.

### Mixed ACKs

The first ACK in each growth epoch covers one segment. Subsequent ACKs may cover one or two, independently. The [Python search](../scripts/verify.py) and [extracted callback search](../scripts/replay.cpp) merge identical controller states at the same flight position while keeping minimum and maximum volume. The manuscript proves that such states have identical possible continuations.

| RTT | Peaks in order | Minimum block volumes | Maximum block volumes | Attainable limiting ratios for the extreme pair | Sharp finite-prefix lower bound |
| --- | --- | --- | --- | --- | --- |
| 272 ms | (160, 80, 40, 20) | (2002, 1025, 521, 267) | (2006, 1027, 523, 267) | $[2002/267,2006/267]$ | $2002/267$, unattained |
| 110 ms | (320, 80) | (13024, 3387) | (13026, 3395) | $[13024/3395,13026/3387]$ | $1475/389$, attained |

Theorem 3.4 realizes every nonempty closed subinterval of either limiting range as the set of subsequential limits of a single history. The construction varies the frequency of the endpoint blocks. The 272 ms finite-prefix margin is 12237 from the end of startup through the first growth phase. At 110 ms the minimum occurs 25 growth rounds after startup, with totals $(7375,1945)$. [Search output](../scripts/expected-verify.txt)

## Peaks at an initialized mark

[Lemma 4.1](paper/sections/peaks.tex) considers isolated growth following a mark at peaks $p_i$ with remembered maxima at most $p_i$. Let $I_p=[L_p,H_p]$ be the integer ages at which the opening is $p$, when nonempty. With one ACK per segment and threshold $\sum_i p_i$, the next signal reproduces the peaks exactly if and only if the intervals intersect. The first common age is $\max_i L_{p_i}$. The volume through age $t$ has the form $pt+c_p$ on that interval.

Theorem 4.2 classifies ordered splits $(p,B-p)$ with both entries at least two. The [independent integer scan](../scripts/families.cpp) and [Linux replay](../scripts/replay.cpp) check these ranges. $T$ is a common growth age, excluding the marked round. The gap is the minimum guaranteed extra volume of a higher peak at a common return.

| RTT (ms) | $B$ | Returning $p$ | Ordered splits | $T$ | Endpoint volumes at $T$ | Min. gap |
| ---: | ---: | --- | ---: | ---: | --- | ---: |
| 20 | 2000 | $[744,1256]$ | 513 | 422 | (291726, 485061) | 7 |
| 40 | 1000 | $[293,707]$ | 415 | 168 | (46223, 108716) | 54 |
| 100 | 400 | $[81,319]$ | 239 | 48 | (3730, 14122) | 11 |
| 110 | 400 | $[74,326]$ | 253 | 44 | (3135, 13247) | 7 |
| 272 | 180 | $[20,160]$ | 141 | 13 | (267, 2003) | 1 |

Any population using peaks from one row returns under its own sum threshold. At 20 ms, fixing the extreme peaks and giving the others mean 1000 yields at least $513^{n-2}/(512(n-2)+1)$ labeled choices at threshold $1000n$. This construction starts at a mark. Reachability of every split from ten segments is open. [Scan output](../scripts/expected-families.txt)

## Delayed responses

[Theorem 5.1](paper/sections/delays.tex) uses one signal per upcrossing. Sender $i$ waits $d_{ik}\in[0,D]$ extra rounds to react to signal $k$, with immediate initial responses. Suppose $\min L>D$ and $\max L+2D\le\min H$. Then $M_k=\max_i(d_{ik}+L_{p_i})$ gives the trigger spacing $1+M_k$, and sender $i$ contributes $V_{p_i}(M_k)$ segments in that interval. The general proof is in the manuscript.

| RTT (ms) | $D$ | Sufficient peak range | $\min L$ | $\max L$ | $\min H$ |
| ---: | ---: | --- | ---: | ---: | ---: |
| 20 | 10 | $[774,1226]$ | 350 | 419 | 440 |
| 40 | 10 | $[324,676]$ | 122 | 165 | 186 |
| 100 | 10 | $[161,239]$ | 36 | 42 | 62 |
| 110 | 10 | $[177,223]$ | 34 | 37 | 57 |
| 110 | 1 | $[77,323]$ | 23 | 44 | 46 |
| 272 | 2 | $[44,136]$ | 7 | 12 | 16 |

At 110 ms the isolated equality ages are $[44,68]$ for peak 320 and $[23,47]$ for peak 80. [Delay.lean](../Cubic/Delay.lean) checks the needed openings through age 46, the delay inequalities and the arithmetic of plateau suffixes. In the [trigger proof](../Cubic/Return.lean) the index $t=0$ is the first opening after a signal. Write $a,b\in\{0,1\}$ for the lags of the larger and smaller senders.

| Compared declaration | Meaning |
| --- | --- |
| `crossing` | The sum is below 400 for $1\le t<44+a$. Both openings equal their peaks at $44+a$ and would stay there through $45+a$ if still waiting. If both responses wait, $t=0$ can still be at threshold. |
| `volumeStep` | The increment of the delayed volume at index $t$ equals the opening flight. |
| `interval` | The next $45+a$ openings deliver $(13024+320a,3388+80a)$ independently of $b$. |
| `shares` | Summing complete intervals for arbitrary lag sequences gives the cross-product bounds for $[13024/3388,13344/3468]$. |

For nonempty sums the denominator is positive. Bounded unfinished intervals give the corresponding bounds on the lower and upper limits over all prefixes in the paper.

## Real windows and continuous dynamics

These are mathematical results in the manuscript. The scripts certify the indicated finite inequalities using integers or rational intervals.

| Result | Hypotheses and conclusion | Calculation |
| --- | --- | --- |
| [Theorem 6.1](paper/sections/fractional.tex) | With batched single-segment ACKs and one slow-start increment at equality, $0<R\le30$ ms and $B=11$, a four-round cycle delivers $(23,13)$. With immediate avoidance, $0<R\le40$ ms and $B=16$, a seven-round cycle delivers $(51,40)$. | [Directed rounding](../scripts/verify.py) |
| [Theorem 7.1](paper/sections/dynamics.tex) | With fast convergence off, $1/2<\beta<1$ and nonuniform positive peaks, the range is $\Theta((1+k)^{-1/2})$ after $k$ signals. Cumulative ratios tend to one. | Analytic bounds on the range decrement |
| [Theorem 7.2](paper/sections/dynamics.tex) | For $\beta=7/10$ or $717/1024$, a group of proportion $2/5$ has per-member volume ratio in $(0.964208,0.964210)$ relative to the rest. The strict switch gives a locally attracting orbit of least period four. With normal multipliers, uniform groups and $1<x\le1.005$ it attracts the specified starts. Nearby group fractions give an unequal orbit for every sufficiently large population size. | [Basin and contraction bounds](../scripts/basin.py), [independent root brackets](../scripts/fluid.py) |
| [Theorem 8.1](paper/sections/transfer.tex) | For fixed positive $n$ divisible by five, $\beta=7/10$, threshold $nL$ and bounded ACK sizes, suitable marked starts give a limiting superior absolute ratio error of order $O(L^{-1/3})$ from the continuous ratio. The ratio has limsup below 0.965 for sufficiently large $L$. Initial normalized peaks can be arbitrarily close to equality. | Uniform tracking, transverse crossings and contraction |
