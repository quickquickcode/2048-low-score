"""Build every proof from source, check the published integers and audit dependencies."""
import csv
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
PIN = (HERE/'lean-toolchain').read_text().strip().split(':v')[-1]
LOCAL = ROOT/'build'/f'lean-{PIN}-darwin_aarch64'/'bin'/'lean'
LEAN = os.getenv('LEAN') or shutil.which('lean') or str(LOCAL)
if not shutil.which(LEAN):
    raise SystemExit(f'Install Lean {PIN} or set LEAN to the executable')
if '/' in LEAN:
    LEAN = os.path.abspath(LEAN)
MODULES = 'Tiles Moves Spawn Holes Round Bellman Storage Opening Policy Frontier Prices Check'.split()
ALLOWED = {'propext', 'Classical.choice', 'Quot.sound'}
CLOSED = {'opening_weight', 'integer_checks', 'covered', 'lower_replay', 'upper_replay'}


def run(args, **opts):
    p = subprocess.run(args, cwd=HERE, stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, text=True, **opts)
    if p.stdout:
        print(p.stdout, end='', flush=True)
    p.check_returncode()
    return p.stdout


def audit(output):
    seen = set()
    for name, raw in re.findall(
            r"'Low\.(\w+)' (?:does not depend on any axioms|depends on axioms: \[([^\]]*)\])",
            output):
        deps = {x.strip() for x in raw.split(',') if x.strip()}
        if deps - ALLOWED or (name in CLOSED and deps):
            raise ValueError(f'Unexpected axioms for {name}: {deps}')
        seen.add(name)
    expected = set(re.findall(r'^#print axioms (\w+)', (HERE/'Check.lean').read_text(), re.M))
    required = CLOSED | {'all_cutoffs', 'optimal_policy', 'result_from_frontier', 'endpoints', 'word_bounds'}
    if not required <= seen or seen != expected:
        raise ValueError('Missing theorem audit records')


def main():
    version = run([LEAN, '--version'])
    if f'version {PIN},' not in version:
        raise ValueError(f'Use Lean {PIN} as pinned in formal/lean-toolchain')
    with (ROOT/'results'/'bounds.csv').open() as f:
        rows = [r for r in csv.DictReader(f) if r['H'] == '74']
    if len(rows) != 1 or [rows[0][key] for key in ('lower_numerator', 'upper_numerator',
                                                   'denominator')] != [
            '122102053804', '122104551288', '1572864000']:
        raise ValueError('The published H=74 data have changed')
    (ROOT/'build').mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT/'build') as out:
        env = dict(os.environ, LEAN_PATH=str(out))
        for name in MODULES:
            print(f'Checking {name}.lean', flush=True)
            cmd = [LEAN, '-DwarningAsError=true', '-j2', '-o',
                   str(Path(out)/(name+'.olean')), name+'.lean']
            if name == 'Check':
                cmd.insert(1, '--trust=0')
            result = run(cmd, env=env)
        audit(result)
    print('Kernel checks passed. The H=74 numerical conclusion still requires Agree prices.')


if __name__ == '__main__':
    main()
