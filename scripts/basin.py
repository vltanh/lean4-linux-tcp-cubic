"""Independent inequalities for the 2:3 cycle, with rational arithmetic.
The calculation uses the deficit equation and the closed-form root at ordinary stages."""

from fractions import Fraction as Q

if not __debug__:
    raise RuntimeError("Enable assertions")
S = 10**23


def up(x):
    return Q(-((-x * S) // 1), S)


def down(x):
    return Q((x * S) // 1, S)


def bracket(f):
    i, j = 0, 2 * S
    assert f(0) <= 0 <= f(2)
    while j - i > 1:
        k = (i + j) // 2
        if f(Q(k, S)) < 0:
            i = k
        else:
            j = k
    return Q(i, S), Q(j, S)


def root(a):
    return bracket(lambda z: z**3 - a)


def duration(a, b, k, h, d):
    if a == b == 1:
        # 2(t-k)^3+3(t-h)^3=0.
        q = root(Q(3, 2))
        values = [(k + r * h) / (1 + r) for r in q]
        return down(min(values)), up(max(values))
    return bracket(lambda t: 2 * (t - k) ** 3 + 3 * (t - h) ** 3 - d)


def certify(beta, lo, hi, trace=False):
    f = (1 + beta) / 2
    bound = Q(1)
    areas = [[0, 0], [0, 0]]
    for j, (a, b) in enumerate(((1, 1), (f, 1), (1, 1), (1, f))):
        yl, yh = (5 - 2 * hi) / 3, (5 - 2 * lo) / 3
        assert Q(".9") < min(lo, yl) and max(hi, yh) < Q("1.1")
        k = [root((a - beta) * lo)[0], root((a - beta) * hi)[1]]
        h = [root((b - beta) * yl)[0], root((b - beta) * yh)[1]]
        tl = duration(a, b, k[0], h[0], 2 * (1 - a) * lo + 3 * (1 - b) * yl)[0]
        th = duration(a, b, k[1], h[1], 2 * (1 - a) * hi + 3 * (1 - b) * yh)[1]
        if j in (1, 3):
            assert tl > max(k[1], h[1])
        if j == 2:
            assert hi < 1
        ds = []
        for group, (c, l, u, (v, w)) in enumerate(((a, lo, hi, k), (b, yl, yh, h))):
            left, right = tl - w, th - v
            far = max(abs(left), abs(right))
            near = max(0, left, -right)
            assert c - far**2 * w / l > Q(".65")
            ds.append(c - near**2 * v / u)
            areas[group][0] += c * l * tl + (near**4 - w**4) / 4
            areas[group][1] += c * u * th + (far**4 - v**4) / 4
        bound *= max(ds)
        if trace:
            print(j, *(round(float(r), 9) for r in (lo, hi, tl, th, max(ds))))
        lo, hi = down(a * lo + (tl - k[1]) ** 3), up(a * hi + (th - k[0]) ** 3)
    assert bound < Q(".9")
    return lo, hi, areas[0][0] / areas[1][1], areas[0][1] / areas[1][0]


if __name__ == "__main__":
    for b, s in ((Q(7, 10), "1.00318199194"), (Q(717, 1024), "1.00316426835")):
        print("beta", b)
        e = Q("1.005")
        certify(b, Q(1), e, True)
        for a, lower, upper in (
            (Q(1), Q("1.00087"), Q("1.00089")),
            (e, Q("1.00449"), Q("1.00451")),
        ):
            l, h, _, _ = certify(b, a, a)
            print("endpoint", float(a), float(l), float(h))
            assert lower < l <= h < upper
        x = Q(s)
        y = x + Q("1e-11")
        assert certify(b, x, x)[0] > x and certify(b, y, y)[1] < y
        _, _, l, h = certify(b, x, y)
        print("volume ratio", float(l), float(h))
        assert Q("0.964208") < l <= h < Q("0.964210")
    print("PASS")
