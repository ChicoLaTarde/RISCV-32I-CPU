#!/usr/bin/env python3
"""Check correctness and report cycles/CPI under reproducible memory timing."""
from pathlib import Path
import argparse
import json
import re
import tempfile
import run_tests as suite

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--case', default='assembly-')
    parser.add_argument('--config', type=int, choices=range(len(suite.CONFIGS)), default=5)
    parser.add_argument('--rtl-root', type=Path, default=ROOT)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--baseline', type=Path)
    parser.add_argument('--no-predict', action='store_true')
    parser.add_argument('--narrow', action='store_true')
    parser.add_argument('--backend-width', type=int, choices=(2,4), default=4)
    args = parser.parse_args()
    source_root = args.rtl_root.resolve()
    config = suite.CONFIGS[args.config]
    cases = [c for c in suite.cases() if args.case in c[0] and c[3] == 0]
    if not cases: raise SystemExit('No matching programs')
    baseline = json.loads(args.baseline.read_text()) if args.baseline else None
    if baseline and baseline['configuration'] != list(config):
        raise SystemExit('Baseline memory configuration differs')
    bench_text=(source_root/'tb/ooo_tb.sv').read_text()
    matched_width=args.backend_width if 'parameter BACKEND_WIDTH' in bench_text else (2 if 'parameter WIDE_EN' in bench_text else 1)
    depth=re.search(r'entries\s*\[\s*0\s*:\s*(\d+)\s*\]',(source_root/'rtl/ooo_rob.sv').read_text())
    report = {'rob_entries': int(depth.group(1))+1 if depth else None, 'configuration': config, 'prediction_enabled': not args.no_predict and
              'parameter PREDICT_EN' in (source_root/'tb/ooo_tb.sv').read_text(), 'wide_mode': not args.narrow and 'parameter WIDE_EN' in (source_root/'tb/ooo_tb.sv').read_text(), 'backend_width': 1 if args.narrow else matched_width, 'programs': {}}
    sources = (source_root/'rtl/files.f').read_text().split()
    with tempfile.TemporaryDirectory(prefix='ooo-cpi-') as temp:
        temp = Path(temp)
        binaries = {}
        for name, program, start, _ in cases:
            if start not in binaries:
                binary = temp/f'tb-{start}'
                params = dict(zip(('CACHE_EN','I_LATENCY','D_LATENCY','INTERVAL','RANDOM_READY'), config))
                params['RESET_ADDR'] = start
                # Older baselines expose predictor control only at hart, not TB.
                if 'parameter PREDICT_EN' in (source_root/'tb/ooo_tb.sv').read_text():
                    params['PREDICT_EN'] = int(not args.no_predict)
                if 'parameter WIDE_EN' in (source_root/'tb/ooo_tb.sv').read_text():
                    params['WIDE_EN'] = int(not args.narrow)
                if 'parameter BACKEND_WIDTH' in (source_root/'tb/ooo_tb.sv').read_text():
                    params['BACKEND_WIDTH'] = args.backend_width
                suite.run(['iverilog','-g2012','-s','ooo_tb','-o',binary,
                    *[f'-Pooo_tb.{k}={v}' for k,v in params.items()], *sources,*(['tb/test_memory.sv'] if (source_root/'tb/test_memory.sv').exists() else []),'tb/ooo_tb.sv'],cwd=source_root)
                binaries[start] = binary
            words = [suite.model.NOP]*(start//4) + program
            words += [suite.model.NOP]*(16384-len(words))
            image, final = temp/'program.mem',temp/'final.mem'
            image.write_text(''.join(f'{b:02x}\n' for w in words for b in w.to_bytes(4,'little')))
            output = suite.run(['vvp',binaries[start],f'+PROGRAM={image}',f'+FINAL={final}'],cwd=source_root)
            retired = suite.check(program,start,output,final)
            done = next(line for line in output.splitlines() if line.startswith('DONE ')).split()
            cycles = int(done[1]); assert int(done[2]) == retired
            entry = {'cycles': cycles, 'instructions': retired, 'cpi': cycles/retired}
            profile = next((line.split()[1:] for line in output.splitlines() if line.startswith('PROFILE ')), [])
            if profile:
                entry['profile'] = dict(zip(('fetch_empty','rob_full','memory_busy','head_wait','redirects','issues'),map(int,profile)))
            backend = next((line.split()[1:] for line in output.splitlines() if line.startswith('BACKEND ')), [])
            if backend: entry['backend'] = dict(zip(('issue4_cycles','commit4_cycles','five_completions','max_issue','max_commit','memory_overlap'),map(int,backend)))
            report['programs'][name] = entry
            suffix = ''
            if baseline and name in baseline['programs']:
                old = baseline['programs'][name]
                assert old['instructions'] == retired
                suffix = f"  cycles saved={100*(1-cycles/old['cycles']):+.2f}%"
            print(f'{name:28s} cycles={cycles:6d} retired={retired:5d} CPI={cycles/retired:.4f}{suffix}',flush=True)
    report['cycles'] = sum(v['cycles'] for v in report['programs'].values())
    report['instructions'] = sum(v['instructions'] for v in report['programs'].values())
    report['cpi'] = report['cycles']/report['instructions']
    print(f"SUITE: {len(cases)} programs, {report['cycles']} cycles / {report['instructions']} instructions = {report['cpi']:.4f} weighted CPI")
    if args.output:
        args.output.parent.mkdir(parents=True,exist_ok=True)
        args.output.write_text(json.dumps(report,indent=2)+'\n')

if __name__ == '__main__': main()
