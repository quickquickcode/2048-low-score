"""Recompute, cross-check or inspect the published intervals with integer arithmetic."""
import argparse
import csv
import re
import subprocess
from collections import Counter
from fractions import Fraction
from itertools import product
from pathlib import Path

from exact import CAP, TAIL, opening, swipe

ROOT = Path(__file__).resolve().parents[1]
DEN = 24000*65536
TARGET = Fraction(1, 100)
SIDES = ('lower', 'upper')


def endpoints(logs):
    result = []
    for pattern, output in logs:
        matches = re.findall(pattern, output, re.MULTILINE)
        if len(matches) != 1 or int(matches[0][1]) != DEN:
            raise ValueError('Missing or ambiguous opening fraction')
        result.append(int(matches[0][0]))
    if len(result) != 2 or not 0 <= result[0] <= result[1]:
        raise ValueError('Invalid bounds')
    return tuple(result)


def check_layers(output, h, mode):
    """Count slots independently, including the fixed points of reflection."""
    tiles = [0] + [1 << r for r in range(1, (2*h).bit_length())]
    lines = {swipe(r)[0] for r in product(tiles, repeat=4) if sum(r) <= 2*h}
    rows = Counter(sum(line)//2 for line in lines)

    def combine(a, b):
        result = Counter()
        for x, nx in a.items():
            for y, ny in b.items():
                if x+y <= h:
                    result[x+y] += nx*ny
        return result

    halves = combine(rows, rows)
    counts = combine(halves, halves)
    if mode == 'main':
        # A fixed point has the bottom half equal to the reversed top half.
        fixed = Counter({2*m: n for m, n in halves.items()})
    elif mode == 'fold':
        # If the two outer rows tie the checker keeps every middle pair.
        fixed = combine({2*m: n for m, n in rows.items()}, halves)
    if mode == 'main':
        pattern = r'^m=(\d+) slots=(\d+)'
    else:
        label = 'folded' if mode == 'fold' else 'ordered'
        pattern = rf'^mass=(\d+) {label} boards=(\d+)'
    reported = re.findall(pattern, output, re.MULTILINE)
    expected = [(str(m), str(counts[m] if mode == 'ordered' else (counts[m]+fixed[m])//2))
                for m in range(h-1, 1, -1)]
    if reported != expected:
        raise ValueError(f'{mode} layer sizes differ from row counts')


def solve(h, workers, mode, replay=False):
    logs = []
    for side in SIDES:
        if mode == 'main':
            args = ['build/interval', str(h), str(workers), side]
            pattern = rf'^H={h} {side} (\d+) / (\d+) ='
        else:
            args = ['build/independent', str(h), str(workers), side]
            if mode == 'fold':
                args.append('fold')
            pattern = r'^opening numerator (\d+) / (\d+)$'
        name = f'{mode}-{h}-{side}.log'
        if replay:
            output = (ROOT/'results'/'h74'/name).read_text()
            print('Reading saved output:', name)
        else:
            print('+', *args, flush=True)
            output = subprocess.check_output(args, cwd=ROOT, text=True)
            (ROOT/'build'/name).write_text(output)
        check_layers(output, h, mode)
        logs.append((pattern, output))
        print(output.strip().splitlines()[-1], flush=True)
    return endpoints(logs)


def published():
    with (ROOT/'results'/'bounds.csv').open() as f:
        table = {}
        for row in csv.DictReader(f):
            h = int(row['H'])
            if h in table or int(row['denominator']) != DEN:
                raise ValueError('Unexpected published fraction')
            table[h] = tuple(int(row[s+'_numerator']) for s in SIDES)
    return table


def report(h, values):
    a, b = values
    if not 0 <= a <= b:
        raise ValueError('Invalid order')
    # Display the endpoints and width rounded outwards, with no floats.
    def fmt(n, up):
        q = (10**9*n + (DEN-1 if up else 0))//DEN
        return f'{q//10**9}.{q%10**9:09}'
    print(f'H={h} [{fmt(a, False)}, {fmt(b, True)}]  width <= {fmt(b-a, True)}')
    if h == 74 and Fraction(b-a, DEN) >= TARGET:
        raise ValueError('H=74 failed the 0.01 target')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['summary', 'audit', 'compute', 'verify', 'test'])
    parser.add_argument('h', nargs='?', type=int, default=74, choices=range(8, 81))
    parser.add_argument('workers', nargs='?', type=int, default=4)
    args = parser.parse_args()
    table = published()
    if args.mode == 'summary':
        for h, pair in table.items():
            report(h, pair)
        return
    h = CAP if args.mode == 'test' else args.h
    replay = args.mode == 'audit'
    if replay and h != 74:
        parser.error('Only H=74 has saved logs')
    values = solve(h, args.workers, 'main', replay)
    if h in table and values != table[h]:
        raise ValueError(f'H={h} differs from published integers: {values} vs {table[h]}')
    if args.mode != 'compute':
        for mode in (['fold', 'ordered'] if args.mode == 'test' else ['fold']):
            other = solve(h, args.workers, mode, replay)
            if values != other:
                raise ValueError(f'H={h} {mode} mismatch: {values} vs {other}')
    if args.mode == 'test':
        opt = opening()
        low, high = [Fraction(n, DEN) for n in values]
        if not 0 <= opt-low < Fraction(CAP, 65536):
            raise ValueError('Lower rounding failed the exact reference')
        if not 0 <= high-(opt+TAIL) < Fraction(CAP, 256):
            raise ValueError('Upper rounding failed the exact reference')
        print('Exact reference passed:', opt)
    report(h, values)


if __name__ == '__main__':
    main()
