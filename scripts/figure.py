"""Render the paired bars of the 272 ms example from its ACK recurrence."""

from verify import advance, check_pair, origin_time


def flights(peak):
    reduced = peak * 717 // 1024
    state = (reduced, 0, reduced, 0, 0, -10000, 0)
    k = origin_time(peak)
    openings = [reduced]
    for j in range(13):
        w = state[0]
        for i in range(w):
            state = advance(state, j * 272 + i * 272 // w, 1, peak, k, 272)
        openings.append(state[0])
    assert openings[-1] == peak
    return openings


early, late = flights(160), flights(20)
check_pair(early, late, 180, (2003, 267))
print("""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 980 326" role="img" aria-labelledby="title desc">
<title id="title">Opening windows at 272 ms</title>
<desc id="desc">The early sender grows from 112 to 160 segments. The late sender grows from 14 to 20 by round 5 and waits at 20. They repeat after the common mark at round 14.</desc>
<rect width="980" height="326" fill="#fbfaf6" rx="10"/>
<g font-family="system-ui, sans-serif" font-size="15" fill="#263e49">
<text x="26" y="33" font-size="17" font-weight="600">Opening window (segments)</text>
<rect x="488" y="20" width="14" height="14" fill="#006875"/>
<text x="510" y="33">Early sender</text>
<rect x="643" y="20" width="14" height="14" fill="#ba4e26"/>
<text x="665" y="33">Late sender</text>
<rect x="796" y="20" width="14" height="14" fill="#dbdcd2"/>
<text x="818" y="33">Common mark</text>""")
for i in (13, 27):
    print(f'<rect x="{59 + 32 * i}" y="53" width="32" height="207" fill="#dbdcd2"/>')
for v in range(0, 161, 40):
    y = 260 - 1.2 * v
    print(f'<path d="M59 {y:g}H955" stroke="#cbd4d2"/>')
    print(f'<text x="47" y="{y + 5:g}" text-anchor="end">{v}</text>')
for i, (a, b) in enumerate(zip(early * 2, late * 2)):
    x = 75 + 32 * i
    for pos, v, color in ((x - 11, a, "#006875"), (x + 1, b, "#ba4e26")):
        h = 1.2 * v
        print(
            f'<rect x="{pos}" y="{260 - h:g}" width="10" height="{h:g}" fill="{color}"/>'
        )
    if i % 14 in (0, 4, 7, 10, 13):
        print(f'<text x="{x}" y="282" text-anchor="middle">{i + 1}</text>')
print("""<text x="507" y="311" text-anchor="middle">Round after startup</text>
</g>
</svg>""")
