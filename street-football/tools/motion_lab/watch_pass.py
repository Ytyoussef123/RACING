"""Reads tests/watch_pass_lab: what the man who passed does until somebody has the ball.
  python3 tools/motion_lab/watch_pass.py before.json [after.json ...]
A line a file and a kind of pass: how many, seconds the ball travels, and in how many of them, before it arrives, he
turned his back on it (faces more than 100 degrees away from the ball), ran off with his back to it, ran (over 3 m/s), all from
0.6 s after the kick on; his usual and highest speed then; his average way in the second after the ball has arrived."""
import json, math, sys

# Pictures after the kick when he must have slowed down (0.6 s): before, his run carries him on.
LATE = 36


def ang(ax, az, bx, bz):
    a, b = math.hypot(ax, az), math.hypot(bx, bz)
    return 0.0 if a < 1e-6 or b < 1e-6 else math.degrees(math.acos(max(-1, min(1, (ax * bx + az * bz) / a / b))))


def read(path):
    d = json.load(open(path))
    for p in d['passes']:
        end = p['end'] if p['end'] >= 0 else len(p['rows'])
        rows = p['rows'][:end]
        p['secs'] = end / 60
        late = rows[LATE:]
        p['off'] = [ang(r[4], r[5], r[6] - r[0], r[8] - r[1]) for r in rows]
        p['v'] = [math.hypot(r[2], r[3]) for r in rows]
        p['back'] = any(a > 100 for a in p['off'][LATE:])
        p['runs_off'] = any(ang(r[4], r[5], r[6] - r[0], r[8] - r[1]) > 100 and math.hypot(r[2], r[3]) > 1.5 and ang(r[2], r[3], r[6] - r[0], r[8] - r[1]) > 90 for r in rows[LATE:])
        p['runs'] = any(math.hypot(r[2], r[3]) > 3.0 for r in rows[LATE:])
        p['turns'] = max([abs(ang(p['rows'][i][4], p['rows'][i][5], p['rows'][i - 1][4], p['rows'][i - 1][5])) * 60 for i in range(1, len(p['rows']))] or [0])
        p['top'] = max([math.hypot(r[2], r[3]) for r in late] or [0])
        p['mean'] = sum(math.hypot(r[2], r[3]) for r in late) / max(1, len(late))
        after = p['rows'][end:end + 60]
        p['next'] = math.hypot(after[-1][0] - after[0][0], after[-1][1] - after[0][1]) if len(after) > 40 else None
    return d


def line(name, l):
    if not l:
        return
    n = len(l); pc = lambda k: '%3d%%' % round(100 * sum(p[k] for p in l) / n)
    nx = [p['next'] for p in l if p['next'] is not None]
    print('  %-34s %4d  %.2f s | back %s  runs off %s  runs %s | mean %.1f top %.1f m/s | 1 s after: %.1f m' % (name, n, sum(p['secs'] for p in l) / n, pc('back'), pc('runs_off'), pc('runs'),
          sum(p['mean'] for p in l) / n, sum(p['top'] for p in l) / n, sum(nx) / max(1, len(nx))))


if __name__ == '__main__':
    for path in sys.argv[1:]:
        d = read(path); P = [p for p in d['passes'] if p['secs'] > 0.75]
        print(path, len(P), 'passes that travel more than 0.75 s')
        for team, who in ((0, "person's side"), (1, 'computer')):
            T = [p for p in P if p['team'] == team]
            line(who + ', all', T)
            line(who + ', ground', [p for p in T if p['up'] <= 2])
            line(who + ', in the air', [p for p in T if p['up'] > 2])
            line(who + ', to nobody', [p for p in T if p['target'] < 0])
        g = d['games']; k = len(g)
        s = lambda key, i: sum(x[key][i] for x in g) / k
        print('  %d matches: goals %.2f - %.2f, shots %.2f - %.2f, passes %.1f - %.1f, done %.1f - %.1f, won %.1f - %.1f' % (k, *[s(key, i) for key in ('goals', 'shots', 'passes', 'done', 'won') for i in (0, 1)]))
