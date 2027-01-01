"""Small rational reference, without value quantization or board packing."""
from fractions import Fraction
from functools import lru_cache
from itertools import permutations, product

CAP = 8
TAIL = 1 << 22
TILES = ((2, 9), (4, 1))


def swipe(line):
    q = [x for x in line if x]
    out, gain = [], 0
    while q:
        x = q.pop(0)
        if q and q[0] == x:
            x += q.pop(0)
            gain += x
        out.append(x)
    return tuple(out + [0]*(4-len(out))), gain


def decision(board):
    if sum(board) > 2*CAP:
        return Fraction(0)
    rows = [board[i:i+4] for i in range(0, 16, 4)]
    costs = []
    for lines in (rows, list(zip(*rows))):
        for step in (1, -1):
            original = tuple(r[::step] for r in lines)
            moved, gains = zip(*(swipe(r) for r in original))
            if moved != original:
                # Rotation/reflection leaves subsequent optimal cost invariant.
                costs.append(sum(gains) + chance(sum(moved, ())))
    return min(costs, default=Fraction(0))


@lru_cache(None)
def chance(board):
    return sum(weight*decision(board[:k]+(value,)+board[k+1:])
               for k, x in enumerate(board) if x == 0
               for value, weight in TILES) / (10*board.count(0))


def opening():
    total = Fraction(0)
    for i, j in permutations(range(16), 2):
        for (a, aw), (b, bw) in product(TILES, repeat=2):
            board = [0]*16
            board[i], board[j] = a, b
            total += aw*bw*decision(tuple(board))
    return total/24000


if __name__ == '__main__':
    opt = opening()
    print('exact zero boundary', opt, float(opt))
    # At mass <=8 a board contains at most 8 tiles. No game can die
    # before crossing the boundary, so the constant is paid exactly once.
    print('exact large boundary', opt+TAIL, float(opt+TAIL))
