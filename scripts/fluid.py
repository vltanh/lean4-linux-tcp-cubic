"""Rational interval certificate for the continuous target model.
All decisions are exact. Only the log messages convert numbers to floats."""

from dataclasses import dataclass
from fractions import Fraction as F

if not __debug__:
    raise RuntimeError("Assertions must be enabled")


@dataclass(frozen=True)
class Box:
    l: F
    h: F

    def __add__(self, y):
        b = box(y)
        return Box(self.l + b.l, self.h + b.h)

    __radd__ = __add__

    def __neg__(self):
        return Box(-self.h, -self.l)

    def __sub__(self, y):
        return self + (-box(y))

    def __rsub__(self, y):
        return box(y) + (-self)

    def __mul__(self, y):
        b = box(y)
        prod = [a * c for a in (self.l, self.h) for c in (b.l, b.h)]
        return Box(min(prod), max(prod))

    __rmul__ = __mul__

    def __truediv__(self, y):
        b = box(y)
        assert b.l > 0
        return self * Box(1 / b.h, 1 / b.l)

    def __pow__(self, k):
        assert k in (2, 3, 4)
        ends = self.l**k, self.h**k
        lower = 0 if k % 2 == 0 and self.l <= 0 <= self.h else min(ends)
        return Box(F(lower), max(ends))

    def display(self):
        return f"[{float(self.l):.13f}, {float(self.h):.13f}]"


def box(x):
    return x if isinstance(x, Box) else Box(F(x), F(x))


def crossing(fn):
    # fn(t) encloses a strictly increasing function.
    # Search for a guaranteed lower and a guaranteed upper bracket.
    assert fn(F(0)).h < 0 < fn(F(2)).l
    out = []
    for upper in (False, True):
        a, b = F(0), F(2)
        for _ in range(70):
            m = (a + b) / 2
            val = fn(m)
            if (val.l if upper else val.h) < 0:
                a = m
            else:
                b = m
        out.append(b if upper else a)
    return Box(*out)


def root(v):
    return crossing(lambda t: t**3 - v)


def shared_crossing(flows, a, x, k, c, y, h):
    return crossing(
        lambda u: (
            flows * (a * x + (u - k) ** 3) + (1 - flows) * (c * y + (u - h) ** 3) - 1
        )
    )


def cycle(x, b, verbose=False):
    x = box(x)
    alpha = (1 + b) / 2
    flows = F(2, 5)
    A = B = box(0)
    contraction = F(1)
    for a, c, flags in (
        (1, 1, (-1, 1)),
        (alpha, 1, (1, 1)),
        (1, 1, (1, -1)),
        (1, alpha, (1, 1)),
    ):
        y = (1 - flows * x) / (1 - flows)
        k, h = root((a - b) * x), root((c - b) * y)
        t = shared_crossing(flows, a, x, k, c, y, h)
        dx, dy = t - k, t - h
        for dist, flag in zip([dx, dy], flags):
            assert (flag * dist).l > 0
        r = a - dx**2 * k / x
        s = c - dy**2 * h / y
        assert min(r.l, s.l) > 0 and max(r.h, s.h) < 1
        contraction *= max(r.h, s.h)
        A += a * x * t + (dx**4 - k**4) / 4
        B += c * y * t + (dy**4 - h**4) / 4
        if verbose:
            print("x", x.display(), "y", y.display(), "T", t.display())
        x = a * x + dx**3
    assert contraction < F("0.9")
    if verbose:
        print("A/B", (A / B).display(), "Lipschitz upper bound", float(contraction))
    return x, A / B


if __name__ == "__main__":
    for b, s in [(F(7, 10), "1.00318199194"), (F(717, 1024), "1.00316426835")]:
        print("beta", b)
        start = Box(F(s), F(s) + F(1, 10**11))
        end, ratio = cycle(start, b, True)
        assert F("0.9641") < ratio.l <= ratio.h < F("0.9643")
        for point, sign in ((start.l, 1), (start.h, -1)):
            image, _ = cycle(point, b)
            diff = image - point
            print("P(x)-x at", point, diff.display())
            assert (sign * diff).l > 0
            scaled = diff * 10**12
            if sign == 1:
                assert 1 < scaled.l <= scaled.h < 3
            else:
                assert -1 < scaled.l <= scaled.h < 0
    print("PASS")
