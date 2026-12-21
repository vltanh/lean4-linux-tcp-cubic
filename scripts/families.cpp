// Independent recurrence. Test every split of each capacity down to two.
// For a fixed peak p, the open-loop window only grows. The set of
// return times is thus empty or a consecutive interval of integers.
#include <cassert>
#include <algorithm>
#include <cstdint>
#include <iostream>
#include <vector>
#include <array>
#ifdef NDEBUG
#error Assertions are required
#endif
using namespace std;
using N = int64_t;

int K(int p) {
  constexpr int v[] = {0,   54,  54,  54,  118, 118, 118, 118, 123, 129, 134, 138, 143,
                       147, 151, 156, 157, 161, 164, 168, 170, 173, 176, 179, 181, 185,
                       187, 190, 192, 194, 197, 199, 200, 202, 204, 206, 209, 211, 213,
                       215, 217, 219, 221, 222, 224, 225, 227, 229, 231, 232, 234, 236,
                       237, 239, 240, 242, 244, 245, 246, 248, 250, 251, 252, 254};
  N a = ((1LL << 40) / 410) * (p - max(2, p * 717 / 1024));
  if (!a)
    return 0;
  int len = 0;
  for (N c = a; c; c /= 2)
    ++len;
  int h = len * 84 / 256 - 1;
  N z = (v[a >> (3 * h)] + 10) * (1LL << h) / 64;
  return (2 * z + a / (z * (z - 1))) * 341 / 1024;
}
struct Visits {
  int first = 0, last = 0;
  N volume = 0;
  N sum(int t, int p) const {
    assert(first > 0 && t >= first && t <= last);
    return volume + N(t - first + 1) * p;
  }
};
Visits visits(int p, int r) {
  int w = max(2, p * 717 / 1024), old = 0, when = -100, est = w, ac = 0, c = 0, d = 0, k = K(p);
  N served = 0;
  Visits out;
  for (int j = 1; j < 20000; j++) {
    const int f = w;
    served += f;
    for (int i = 0; i < f; i++) {
      int ms = (j - 1) * r + i * r / f;
      ac++;
      if (w != old || ms - when > 31) {
        if (ms != when) {
          N off = (ms + r) * 1024 / 1000 - k;
          assert(abs(off) < 100000);
          int g = p + 410 * off * off * off / (1LL << 40); // signed truncation towards zero
          d = g <= w ? w * 100 : w / (g - w);
          old = w;
          when = ms;
        }
        int den = 15 * w / 8;
        int inc = (ac - 1) / den;
        ac -= inc * den;
        est += inc;
        if (est > w)
          d = min(d, w / (est - w));
        d = max(d, 2);
      }
      if (c >= d) {
        c = 0;
        ++w;
      }
      if (++c == d) {
        ++w;
        c = 0;
      }
    }
    if (w > p)
      return out;
    if (w == p) {
      assert(old != max(2, p * 717 / 1024) || (j + 1) * r - when > 31);
      if (!out.first) {
        out.first = j;
        out.volume = served;
      }
      out.last = j;
    }
  }
  throw "finite loop limit exceeded";
}
void delays(const vector<Visits> &v, int r, int B, int d) {
  vector<int> eligible;
  for (int p = 2; p <= B - 2; p++) {
    auto x = v[p], y = v[B - p];
    if (x.first > d && y.first > d && max(x.first, y.first) + 2 * d <= min(x.last, y.last))
      eligible.push_back(p);
  }
  if (eligible.empty())
    return;
  int l = eligible.front(), h = eligible.back();
  int L = 0, H = 20000, first = 20000;
  for (int p = l; p <= h; p++) {
    assert(v[p].first > d);
    L = max(L, v[p].first);
    H = min(H, v[p].last);
    first = min(first, v[p].first);
  }
  assert(H >= L + 2 * d && int(eligible.size()) == h - l + 1);
  cout << "delay " << r << " " << d << " " << l << " " << h << " " << eligible.size() << " "
       << L << " " << H << " " << first << endl;
  if (r == 110 && d == 1) {
    for (int p : {80, 320})
      cout << "witness " << p << " " << v[p].first << " " << v[p].last << " " << v[p].sum(44, p)
           << endl;
  }
}

int main() {
  for (auto [r, B] :
       vector<pair<int, int>>{{20, 2000}, {40, 1000}, {100, 400}, {110, 400}, {272, 180}}) {
    vector<Visits> v(B);
    for (int i = 2; i <= B - 2; i++)
      v[i] = visits(i, r);
    vector<int> good;
    for (int i = 2; i <= B - 2; i++) {
      auto a = v[i], b = v[B - i];
      if (a.first && b.first && max(a.first, b.first) <= min(a.last, b.last))
        good.push_back(i);
    }
    assert(!good.empty());
    int l = good.front(), h = good.back(), t = v[h].first;
    N gap = INT64_MAX;
    for (int i = l; i <= h; i++) {
      assert(v[i].first && v[i].first <= t && v[i].last >= t);
      for (int j = l; j < i; j++) {
        int k = max(v[i].first, v[j].first);
        gap = min(gap, v[i].sum(k, i) - v[j].sum(k, j));
      }
    }
    assert(gap > 0);
    assert(int(good.size()) == h - l + 1);
    cout << r << " " << B << " " << l << " " << h << " " << good.size() << " " << t << " "
         << gap << " " << v[l].sum(t, l) << " " << v[h].sum(t, h) << endl;
    delays(v, r, B, r == 272 ? 2 : 10);
    if (r == 110)
      delays(v, r, B, 1);
  }
}
