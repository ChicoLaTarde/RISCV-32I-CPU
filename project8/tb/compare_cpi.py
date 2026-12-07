"""Compare cold-cache and cache-disabled runs with the same official testbench."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
PROGRAMS = ('01add', '06memory', 'sort')


def run(command, **kwargs):
    result = subprocess.run([str(value) for value in command], capture_output=True,
                            text=True, timeout=60, **kwargs)
    if result.returncode:
        raise RuntimeError(result.stdout + result.stderr)
    return result.stdout


def simulate(binary, directory, program):
    data = (ROOT / 'tests/asm' / (program + '.hex')).read_bytes()
    (directory / 'program.mem').write_text('\n'.join('%02x' % value for value in data) + '\n')
    output = run(['vvp', binary], cwd=directory)
    assert 'Program did not halt' not in output, program
    cycles = int(re.search(r'Program halted after\s+(\d+) cycles', output).group(1))
    retired = int(re.search(r'Total instructions retired:\s+(\d+)', output).group(1))
    traces = [line for line in output.splitlines() if line.startswith('[')]
    assert len(traces) == retired
    return cycles, retired, traces, hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cached_binary', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    cached_binary = args.cached_binary.resolve()
    report = {'testbench': 'tb/tb.v', 'memory_latency': 4, 'memory_interval': 2,
              'memory_size_bytes': 1024, 'cold_cache': True, 'programs': []}
    with tempfile.TemporaryDirectory(prefix='ece552-cpi-') as temporary:
        directory = Path(temporary)
        # Bind only CACHE_EN on the DUT; preserve every other testbench detail.
        text = (ROOT / 'tb/tb.v').read_text()
        text, replacements = re.subn(r"(\.RESET_ADDR\s*\(\s*32'h0\s*\))",
                                      r'\1, .CACHE_EN(0), .PREDICT_EN(0), .VICTIM_EN(0), .CACHE_UPGRADE(0), .HYBRID_EN(0)', text)
        assert replacements == 1, 'Cannot locate official testbench DUT parameter'
        baseline_tb = directory / 'uncached_tb.v'
        baseline_tb.write_text(text)
        uncached_binary = directory / 'uncached'
        sources = [ROOT / name for name in (ROOT / 'rtl/files.f').read_text().split()]
        sources.append(ROOT / 'tb/tb_memory.v')
        run(['iverilog', '-g2012', '-s', 'hart_tb', '-o', uncached_binary, *sources, baseline_tb])
        print('| Program | Instructions | No-cache cycles | Cached cycles | No-cache CPI | Cached CPI | Speedup |')
        print('| --- | ---: | ---: | ---: | ---: | ---: | ---: |')
        for program in PROGRAMS:
            old_cycles, old_retired, old_trace, digest = simulate(uncached_binary, directory, program)
            cycles, retired, trace, _ = simulate(cached_binary, directory, program)
            assert (retired, trace) == (old_retired, old_trace), program + ': architectural traces differ'
            entry = {'program': program, 'retired': retired, 'no_cache_cycles': old_cycles,
                     'cached_cycles': cycles, 'no_cache_cpi': old_cycles / retired,
                     'cached_cpi': cycles / retired, 'speedup': old_cycles / cycles,
                     'program_sha256': digest}
            report['programs'].append(entry)
            print('| %s | %d | %d | %d | %.3f | %.3f | %.3fx |' %
                  (program, retired, old_cycles, cycles, old_cycles/retired, cycles/retired, old_cycles/cycles))
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(report, indent=2) + '\n')
        print('Saved comparison to', args.output)


if __name__ == '__main__':
    main()
