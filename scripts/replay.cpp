#include <array>
#include <map>
#include <vector>
#include <iostream>
#include <algorithm>
#include "kernel.h"
#undef min
#undef max
#ifdef NDEBUG
#error Compile without NDEBUG
#endif
using namespace std;
using State = array<u32, 7>;
using Bounds = pair<int, int>;
using Set = map<State, Bounds>;
State pack(const sock &s) {
  return {s.tp.cwnd, s.tp.snd_cwnd_cnt, s.ca.tcp_cwnd, s.ca.ack_cnt,
          s.ca.cnt,  s.ca.last_time,    s.ca.last_cwnd};
}
void unpack(sock &s, const State &k) {
  s.tp.cwnd = k[0];
  s.tp.snd_cwnd_cnt = k[1];
  s.ca.tcp_cwnd = k[2];
  s.ca.ack_cnt = k[3];
  s.ca.cnt = k[4];
  s.ca.last_time = k[5];
  s.ca.last_cwnd = k[6];
}
void merge_into(Set &set, const State &k, Bounds v) {
  auto [it, fresh] = set.try_emplace(k, v);
  if (!fresh) {
    it->second.first = min(it->second.first, v.first);
    it->second.second = max(it->second.second, v.second);
  }
}

// The environment supplies full flights, fixed minimum RTT, and one
// recovery round per common mark. No CA credits survive recovery.
void signal(sock &s) {
  s.tp.snd_cwnd_cnt = 0;
  s.tp.snd_ssthresh = cubictcp_recalc_ssthresh(&s);
  s.tp.cwnd = s.tp.snd_ssthresh;
}

sock start(int r, int p) {
  sock s = {};
  s.ca.delay_min = r * 1000;
  s.tp.snd_cwnd_clamp = 1000000;
  s.tp.cwnd = p;
  s.tp.snd_ssthresh = 1000000;
  return s;
}

// Dynamic programming on callback states. Fields not in the tuple
// are constant throughout this epoch after its first callback.
map<pair<int, int>, vector<Bounds>> prefixes;
void explore(int r, int p, int end, int states, int lower, int upper) {
  auto &seen = prefixes[{r, p}];
  seen.push_back({0, 0});
  sock init = start(r, p);
  signal(init);
  Set curr, nxt;
  curr[pack(init)] = {0, 0};
  sock base = init;
  base.ca.epoch_start = 1001;
  base.ca.bic_origin_point = p;
  base.ca.bic_K = cubic_root(cube_factor * (p - init.tp.cwnd));
  for (int j = 0; j < end; j++) {
    for (int w = curr.begin()->first[0]; w <= curr.rbegin()->first[0]; w++) {
      vector<Set> sub(w + 1);
      for (auto it = curr.lower_bound({(u32)w}); it != curr.end() && it->first[0] == w; ++it) {
        auto [l, h] = it->second;
        sub[0][it->first] = {l + w, h + w};
      }
      for (int i = 0; i < w; i++) {
        for (auto &[k, v] : sub[i]) {
          for (int d = 1; d <= 2 && i + d <= w; d++) {
            if (!j && !i && d > 1)
              continue;
            sock s = (i || j) ? base : init;
            unpack(s, k);
            tcp_jiffies32 = 1001 + j * r + (i + d - 1) * r / w;
            cubictcp_cong_avoid(&s, 0, d);
            merge_into(sub[i + d], pack(s), v);
          }
        }
        sub[i].clear();
      }
      for (auto &[k, v] : sub[w])
        merge_into(nxt, k, v);
    }
    swap(curr, nxt);
    nxt.clear();
    Bounds b = {10000000, 0};
    for (auto &[k, v] : curr) {
      b.first = min(b.first, v.first);
      b.second = max(b.second, v.second);
    }
    seen.push_back(b);
    int low = curr.begin()->first[0], high = curr.rbegin()->first[0];
    if (j + 1 < end) {
      assert(high <= p);
      if (p == 160 || p == 320)
        assert(high < p);
    } else {
      assert(low == p && high == p);
    }
  }
  int m = 10000000, M = 0;
  for (auto &[k, v] : curr) {
    m = min(m, v.first);
    M = max(M, v.second);
  }
  cout << "ACK search " << r << " " << p << " " << curr.size() << " " << m + p << " " << M + p
       << "\n";
  assert(curr.size() == states && m + p == lower && M + p == upper);
}

void prefix_margin(int r, int p, int q, int a, int b, int x, int y, int expected) {
  auto &A = prefixes.at({r, p}), &B = prefixes.at({r, q});
  assert(A.size() == B.size());
  int m = 10000000, U = a, V = b, J = 0;
  for (int j = 0; j < (int)A.size(); j++) {
    int u = a + A[j].first, v = b + B[j].second;
    m = min(m, y * u - x * v);
    if (u * V < v * U) {
      U = u;
      V = v;
      J = j;
    }
  }
  assert(m == expected);
  cout << "prefix " << r << " ms, margin " << m << ", minimum " << U << "/" << V << " at " << J
       << endl;
}
void flight(sock &s, u32 now, int r, bool batch, int ack = 1) {
  u32 w = s.tp.cwnd;
  for (u32 i = 0; i < w;) {
    u32 d = min(u32(ack), w - i);
    tcp_jiffies32 = now + (batch ? 0 : (i + d - 1) * r / w);
    cubictcp_cong_avoid(&s, 0, d);
    i += d;
  }
}

void paired(bool batch, int r, int lag, int B, int unmarked, int v1, int v2, int ack = 1) {
  sock x = start(r, 10), y = start(r, 10);
  u32 now = 1001;
  int marks = 0, rounds = 0, V = 0, W = 0;
  for (int j = 0; j < 1000 && marks < 4; j++, now += r) {
    int X = x.tp.cwnd, Y = (j < lag ? 0 : y.tp.cwnd);
    V += X;
    W += Y;
    assert(X + Y <= B);
    if (X + Y == B) {
      assert(Y == 20 || Y == 80);
      if (marks > 0)
        assert(rounds == unmarked && V == v1 && W == v2);
      else
        assert(j == lag + (Y == 20 ? 1 : 3));
      signal(x);
      signal(y);
      assert(x.ca.last_max_cwnd == X && y.ca.last_max_cwnd == Y);
      marks++;
      rounds = V = W = 0;
    } else {
      flight(x, now, r, batch, ack);
      if (Y)
        flight(y, now, r, batch, ack);
      rounds++;
    }
  }
  assert(marks == 4);
  cout << "startup " << r << " ack " << ack << " verified " << v1 << "/" << v2 << "\n";
}

// Record when a peak is first attained. All fixed points of the
// simultaneous-return test below are certified with one ACK per packet.
struct Row {
  int p, first, vol;
};
void interval(int r, int lo, int hi, int T, int gap, int lower, int upper) {
  vector<Row> data;
  for (int p = lo; p <= hi; p++) {
    sock s = start(r, p);
    signal(s);
    int first = 0, V = 0;
    for (int j = 1; j <= T; j++) {
      V += s.tp.cwnd;
      flight(s, 1001 + (j - 1) * r, r, false);
      if (s.tp.cwnd == p) {
        if (!first)
          first = j;
        // At every possible common mark, the following epoch
        // must get past the short-circuit in bictcp_update.
        const u32 next = 1001 + (j + 1) * r;
        const u32 after_reduction = (p * 717) / 1024;
        assert(s.ca.last_cwnd != after_reduction || next - s.ca.last_time > 31);
      }
    }
    assert(first && s.tp.cwnd == p);
    data.push_back({p, first, V + p});
  }
  assert(data.back().first == T);
  assert(data.front().vol == lower && data.back().vol == upper);
  int worst = 10000000;
  for (auto x : data)
    for (auto y : data)
      if (x.p < y.p) {
        int earliest = max(x.first, y.first);
        worst = min(worst, y.vol - x.vol - (T - earliest) * (y.p - x.p));
      }
  assert(worst == gap && gap > 0);
  cout << "family " << r << " ms, peaks " << lo << ".." << hi << ", T=" << T
       << ", gap=" << worst << ", volumes " << lower << ".." << upper << "\n";
}

// Verify missing as well as present first returns, and every plateau
// used by a delayed sender. No simultaneous-return assumption is used
// while computing these arrays.
void exact(int r, int B, int lo, int hi, int d, int a, int b, int first, int L, int H) {
  vector<int> l(B), h(B);
  for (int p = 2; p <= B - 2; p++) {
    sock s = start(r, p);
    signal(s);
    const u32 reset = s.tp.cwnd;
    for (int j = 1; j < 20000; j++) {
      flight(s, 1001 + (j - 1) * r, r, false);
      if (s.tp.cwnd > p)
        break;
      assert(j + 1 < 20000);
      if (s.tp.cwnd == p) {
        if (!l[p])
          l[p] = j;
        h[p] = j;
        assert(s.ca.last_cwnd != reset || 1001 + (j + 1) * r - s.ca.last_time > 31);
      }
    }
  }
  for (int p = 2; p <= B - 2; p++) {
    int q = B - p;
    bool yes = l[p] && l[q] && max(l[p], l[q]) <= min(h[p], h[q]);
    assert((p >= lo && p <= hi) == yes);
  }
  auto test = [&](int x, int y, int u, int v, int w, int delay) {
    assert(*min_element(l.begin() + x, l.begin() + y + 1) == u && u > delay);
    assert(*max_element(l.begin() + x, l.begin() + y + 1) == v);
    assert(*min_element(h.begin() + x, h.begin() + y + 1) == w && v + 2 * delay <= w);
  };
  test(a, b, first, L, H, d);
  if (r == 110) {
    test(77, 323, 23, 44, 46, 1);
    assert(l[320] == 44 && l[80] == 23 && h[320] == 68 && h[80] == 47);
  }
  cout << "exact " << r << " ms, " << hi - lo + 1 << " returns, delay " << d << " verified"
       << endl;
}
int main() {
  setup();
  assert(beta_scale == 15 && cube_rtt_scale == 410 && beta == 717);
  assert(fast_convergence && tcp_friendliness);
  for (int a : {1, 2, 4, 8, 160})
    paired(true, 300, 3, 180, 12, 1865, 247, a);
  paired(false, 272, 3, 180, 13, 2003, 267);
  paired(false, 110, 2, 400, 44, 13024, 3388);
  explore(272, 160, 13, 333, 2002, 2006);
  explore(272, 80, 13, 300, 1025, 1027);
  explore(272, 40, 13, 105, 521, 523);
  explore(272, 20, 13, 6, 267, 267);
  explore(110, 320, 44, 26, 13024, 13026);
  explore(110, 80, 44, 1941, 3387, 3395);
  prefix_margin(272, 160, 20, 310, 30, 2002, 267, 12237);
  prefix_margin(110, 320, 80, 630, 150, 13024, 3395, -309840);
  interval(20, 744, 1256, 422, 7, 291726, 485061);
  interval(40, 293, 707, 168, 54, 46223, 108716);
  interval(100, 81, 319, 48, 11, 3730, 14122);
  interval(110, 74, 326, 44, 7, 3135, 13247);
  interval(272, 20, 160, 13, 1, 267, 2003);
  exact(20, 2000, 744, 1256, 10, 774, 1226, 350, 419, 440);
  exact(40, 1000, 293, 707, 10, 324, 676, 122, 165, 186);
  exact(100, 400, 81, 319, 10, 161, 239, 36, 42, 62);
  exact(110, 400, 74, 326, 10, 177, 223, 34, 37, 57);
  exact(272, 180, 20, 160, 2, 44, 136, 7, 12, 16);
  cout << "PASS\n";
}
