"""Build the userspace callback header from an unmodified Linux source directory."""

import hashlib
import sys
from pathlib import Path

if len(sys.argv) != 2:
    sys.exit("Usage: python extract.py PATH_TO_NET_IPV4")
base = Path(sys.argv[1])


def read(name):
    data = (base / name).read_bytes()
    return data.decode(), hashlib.sha256(data).hexdigest()


cub, h1 = read("tcp_cubic.c")
con, h2 = read("tcp_cong.c")
pair = {
    (
        "e4ad4de600b27350572e4efec428296b987e24eda787b86d65a6e046b7aecd5f",
        "4c2a11d8ea978faa0f0128817c3551c798ce5a3cbd7df44f34e6609701c82ba2",
    ): "v6.18",
    (
        "dfe1dda5edcd2020d2121bebe7bc88fc36233002c46acd4026cd12f5ad1773b9",
        "3d7630e44ac997567b618222e6639321aec5798f3fa73e9ed28fe04170cb8839",
    ): "v7.3",
}.get((h1, h2))
if pair is None:
    sys.exit("Input does not match either tested Linux tag.")
print("Extracting", pair)


def block(s, a, b):
    return s[s.index(a) : s.index(b, s.index(a))]


def fun(s, a):
    return block(s, a, "\n}") + "\n}\n"


s = """
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <assert.h>
#include <stdbool.h>
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef int32_t s32;
typedef uint64_t u64;
#define __read_mostly
#define __bpf_kfunc
#define min(a,b) ((a)<(b)?(a):(b))
#define max(a,b) ((a)>(b)?(a):(b))
#define div64_u64(x,y) ((x)/(y))
#define do_div(x,y) ((x)/=(y))
static u32 fls64(u64 a){return a?64-__builtin_clzll(a):0;}
#ifndef HZ
#define HZ 1000
#endif
static u32 tcp_jiffies32;
static u32 usecs_to_jiffies(u32 us){return ((u64)us*HZ+999999)/1000000;}
"""
s += block(cub, "#define BICTCP_BETA_SCALE", "module_param(")
s += block(cub, "struct bictcp {", "static inline void bictcp_reset")
s += """
struct tcp_sock { u32 cwnd,snd_ssthresh,snd_cwnd_cnt,snd_cwnd_clamp; };
struct sock {struct tcp_sock tp; struct bictcp ca;};
#define tcp_sk(sk) (&(sk)->tp)
#define inet_csk_ca(sk) (&(sk)->ca)
#define tcp_is_cwnd_limited(sk) 1
#define tcp_in_slow_start(tp) ((tp)->cwnd<(tp)->snd_ssthresh)
static u32 tcp_snd_cwnd(const struct tcp_sock *tp){return tp->cwnd;}
static void tcp_snd_cwnd_set(struct tcp_sock *tp,u32 n){tp->cwnd=n;}
"""
for a in ["__bpf_kfunc u32 tcp_slow_start", "__bpf_kfunc void tcp_cong_avoid_ai"]:
    s += fun(con, a)
s += block(cub, "static u32 cubic_root(", "__bpf_kfunc static void cubictcp_state(")
s += (
    "static void setup(void){\n"
    + block(cub, "beta_scale = 8*", "ret = register_btf")
    + "}\n"
)
Path("kernel.h").write_text(s)
