"""Integer and rational certificates for the round models. Python 3.9+.
No network, kernel, or third-party packages. Run without -O."""

from fractions import Fraction as Q

if not __debug__:
    raise RuntimeError("Assertions must be enabled")


def origin_time(peak):
    # Seed values at the lookup indices visited by the startup examples.
    a = (2**40 // 410) * (peak - peak * 717 // 1024)
    shift = (a.bit_length() * 84 >> 8) - 1
    seed = {14: 151, 29: 194, 59: 248}[a >> (3 * shift)]
    z = (seed + 10) * (1 << shift) // 64
    return (2 * z + a // (z * (z - 1))) * 341 // 1024


def target(p, k, ms):
    offset = 1024 * ms // 1000 - k
    mag = 410 * abs(offset) ** 3 // 2**40
    return p + (mag if offset >= 0 else -mag)


def batch(p):
    w = p * 717 // 1024
    k = origin_time(p)
    credit = 0
    flight, divisors, credits = [], [], []
    for j in range(1, 13):
        goal = target(p, k, 300 * j)
        for dt in range(-6, 7):
            assert target(p, k, 300 * j + dt) == goal
        divisor = max(2, w // (goal - w)) if goal > w else 100 * w
        assert credit < divisor
        flight.append(w)
        divisors.append(divisor)
        credits.append(credit)
        inc, credit = divmod(credit + w, divisor)
        w += inc
    assert w == p
    print(
        "batch",
        p,
        "K",
        k,
        "volumes",
        flight + [w],
        "divisors",
        divisors,
        "starting credits",
        credits,
        "total",
        sum(flight) + p,
    )
    return flight + [w]


def rfc(n, slow=False):
    # Directed rounding after each step. F(w) = w + 9/(17w) is
    # increasing above 1. Both bounds below are integers in units 10^-10.
    scale = 10**10
    lo = hi = 7 * n * scale // 10
    flights = []
    for j in range(3 if slow else 6):
        assert lo // scale == hi // scale
        flights.append(lo // scale)
        first = int(slow and j == 0)
        lo += first * scale
        hi += first * scale
        for _ in range(flights[-1] - first):
            lo += (9 * scale * scale) // (17 * lo)
            hi += (9 * scale * scale + 17 * hi - 1) // (17 * hi)
    assert lo // scale == hi // scale == n
    assert Q(9, 170) > Q(6, 5) * Q(21, 10) ** 2 / 100
    assert 2 * Q(9, 136) > Q(6, 5) * Q(18, 10) ** 2 * Q(3, 100)
    print(
        "RFC",
        n,
        flights + [n],
        "total",
        sum(flights) + n,
        "terminal bounds / 10^10",
        lo,
        hi,
    )
    return flights + [n]


def check_pair(x, y, threshold, total):
    assert len(x) == len(y)
    assert max(a + b for a, b in zip(x[:-1], y[:-1])) < threshold
    assert x[-1] + y[-1] == threshold
    assert (sum(x), sum(y)) == total


def advance(state, t, d, p, k, r):
    # Local time in ms relative to the first ACK. The initialized
    # tuple below represents state just after epoch initialization
    # and before processing that ACK. The clock is then translation invariant.
    w, c, e, a, h, last, prev = state
    a += d
    if w != prev or t - last > 31:
        if t != last:
            prev, last = w, t
            g = target(p, k, t + r)
            h = w // (g - w) if g > w else 100 * w
        unit = 15 * w // 8
        steps = (a - 1) // unit
        a -= steps * unit
        e += steps
        if e > w:
            h = min(h, w // (e - w))
        h = max(2, h)
    if c >= h:
        c, w = 0, w + 1
    jump, c = divmod(c + d, h)
    return w + jump, c, e, a, h, last, prev


def put(bucket, key, vol):
    old = bucket.get(key)
    if old is None:
        bucket[key] = vol
    else:
        bucket[key] = min(old[0], vol[0]), max(old[1], vol[1])


prefixes = {}


def spread(p, r, rounds, limit=2):
    """Full state exploration over every composition into 1s and 2s.
    The very first ACK of an avoidance epoch acknowledges one segment."""
    k = origin_time(p)
    b = 717 * p // 1024
    live = {(b, 0, b, 0, 0, -10000, 0): (0, 0)}
    records = [(0, 0)]
    for j in range(rounds):
        next_round = {}
        for w in {s[0] for s in live}:
            work = [{} for _ in range(w + 1)]
            for s, (lo, hi) in live.items():
                if s[0] == w:
                    work[0][s] = lo + w, hi + w
            for i in range(w):
                for d in range(1, 1 + min(w - i, 1 if i == j == 0 else limit)):
                    time = j * r + ((i + d - 1) * r) // w
                    for s, v in work[i].items():
                        put(work[i + d], advance(s, time, d, p, k, r), v)
                work[i].clear()
            for s, v in work[w].items():
                put(next_round, s, v)
        live = next_round
        records.append(
            (min(v[0] for v in live.values()), max(v[1] for v in live.values()))
        )
        sizes = {s[0] for s in live}
        if j < rounds - 1:
            assert max(sizes) < p if p in (160, 320) else max(sizes) <= p
        else:
            assert sizes == {p}
    result = (
        len(live),
        min(v[0] for v in live.values()) + p,
        max(v[1] for v in live.values()) + p,
    )
    prefixes[r, p, limit] = records
    print("spread", r, p, limit, result)
    return result


if __name__ == "__main__":
    assert list(map(origin_time, (160, 20, 320, 80, 40))) == [
        5046,
        2523,
        6359,
        4007,
        3179,
    ]
    check_pair(batch(160), batch(20), 180, (1865, 247))
    check_pair(rfc(7, True), rfc(4, True), 11, (23, 13))
    check_pair(rfc(9), rfc(7), 16, (51, 40))
    assert spread(160, 272, 13, 1) == (1, 2003, 2003)
    assert spread(20, 272, 13, 1) == (1, 267, 267)
    assert spread(160, 272, 13) == (333, 2002, 2006)
    assert spread(80, 272, 13) == (300, 1025, 1027)
    assert spread(40, 272, 13) == (105, 521, 523)
    assert spread(20, 272, 13) == (6, 267, 267)
    assert spread(320, 110, 44) == (26, 13024, 13026)
    assert spread(80, 110, 44) == (1941, 3387, 3395)
    for r, p, q, a, b, x, y in [
        (272, 160, 20, 310, 30, 2002, 267),
        (110, 320, 80, 630, 150, 13024, 3395),
    ]:
        values = [
            y * (a + A[0]) - x * (b + B[1])
            for A, B in zip(prefixes[r, p, 2], prefixes[r, q, 2])
        ]
        margin = min(values)
        assert margin == (12237 if r == 272 else -309840)
        ratios = [
            Q(a + A[0], b + B[1]) for A, B in zip(prefixes[r, p, 2], prefixes[r, q, 2])
        ]
        rmin = min(ratios)
        assert (rmin, ratios.index(rmin)) == (
            (Q(1679, 217), 10) if r == 272 else (Q(1475, 389), 25)
        )
        print(
            "prefix",
            r,
            "margin",
            margin,
            "minimum after startup through first growth phase",
            rmin,
            "age",
            ratios.index(rmin),
        )
    print("PASS")
