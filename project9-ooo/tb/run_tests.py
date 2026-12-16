#!/usr/bin/env python3
"""Architectural differential tests plus observable out-of-order evidence."""
from pathlib import Path
import argparse
import subprocess
import tempfile
import rv32_reference as model

ROOT = Path(__file__).resolve().parents[1]
CONFIGS = [
    (0, 0, 0, 1, 0), (0, 0, 23, 1, 0), (0, 1, 1, 1, 0),
    (0, 4, 13, 3, 1), (1, 0, 0, 1, 0), (1, 2, 9, 1, 0),
    (1, 4, 17, 5, 1), (1, 7, 3, 2, 1),
]


def cases():
    yield from model.cases()
    yield 'ooo-load-bypass', [model.ri(1, 0, 0, 2, 3), model.rr(2, 1, 1),
                             model.ri(3, 0, 7), model.rr(4, 3, 3), model.HALT], 0, 0
    yield 'rename-waw-war', [model.ri(1, 0, 5), model.ri(5, 0, 0, 2, 3),
                            model.rr(2, 1, 5), model.ri(1, 0, 9),
                            model.rr(3, 1, 1), model.store(3, 0), model.HALT], 0, 0
    yield 'window-full-wrap', [model.ri(1, 0, 0, 2, 3)] + [
        model.ri(2 + i % 20, 1, i) for i in range(40)] + [model.HALT], 0, 0
    yield 'wrong-path-store-and-halt', [model.ri(1, 0, 0, 2, 3),
        model.branch(1, 0, 16), model.ri(2, 0, 99), model.store(2, 0),
        model.HALT, model.ri(3, 0, 7), model.store(3, 0, 4), model.HALT], 0, 0
    yield 'trap-behind-load', [model.ri(1, 0, 0, 2, 3), 0xffffffff,
                             model.ri(2, 0, 99), model.store(2, 0), model.HALT], 0, 0
    yield 'store-load-order', [model.ri(1, 0, 91), model.store(1, 0),
        model.ri(2, 0, 0, 2, 3), model.store(2, 0, 1, 0),
        model.ri(3, 0, 0, 2, 3), model.HALT], 0, 0
    yield 'memory-64k', [model.upper(20, 15), model.ri(1, 0, -123),
        model.store(1, 20), model.ri(2, 20, 0, 2, 3),
        model.store(1, 20, 5, 0), model.store(1, 20, 6, 1),
        model.ri(3, 20, 5, 4, 3), model.ri(4, 20, 6, 1, 3), model.HALT], 0, 0
    yield 'early-branch-late-recovery', [model.ri(1, 0, 0, 2, 3),
        model.branch(0, 0, 16), model.ri(1, 0, 99), model.store(1, 0),
        0xffffffff, model.ri(2, 1, 3), model.store(2, 0, 4), model.HALT], 0, 0
    pressure = [model.ri(1, 0, 1), model.store(1, 0)]
    for index in range(40):
        pressure += [model.ri(1, 1, 1), model.store(1, 0, index % 4, 0)]
    yield 'store-drain-pressure', pressure + [model.HALT], 0, 0
    alias = [model.NOP] * 67
    alias[0] = model.ri(1, 0, 5)
    alias[1] = model.jump(0, 252)
    alias[64] = model.ri(1, 1, -1)
    alias[65] = model.branch(1, 0, -256, 1)
    alias[66] = model.HALT
    yield 'predictor-alias-recovery', alias, 0, 0
    yield 'wide-bundle-waw-raw', [model.ri(1,0,5), model.ri(1,1,7),
        model.rr(2,1,1), model.ri(1,0,9), model.rr(3,1,1),
        model.store(2,0), model.store(3,0,4), model.HALT], 0, 0
    yield 'wide-paired-waw', [model.ri(1,0,5),model.ri(1,0,9),
        model.rr(2,1,1),model.ri(3,1,1),model.store(2,0),model.store(3,0,4),
        model.ri(4,1,2),model.HALT],0,0
    yield 'wide-bundle-war', [model.ri(1,0,5), model.ri(5,0,0,2,3),
        model.rr(2,1,5), model.ri(1,0,9), model.store(2,0),model.HALT],0,0
    yield 'wide-lane1-terminal', [model.ri(1,0,19),model.HALT,
        model.store(1,0),model.ri(1,0,99)],0,0
    yield 'wide-lane1-trap', [model.ri(1,0,19),0xffffffff,
        model.store(1,0),model.HALT],0,0
    yield 'wide-lane1-redirect', [model.ri(1,0,9),model.jump(2,12),
        model.store(1,0),0xffffffff,model.rr(3,1,2),model.HALT],0,0
    for offset in (4,8,12):
        yield f'wide-unaligned-line-start-{offset}', [model.ri(1,0,9),
            model.ri(2,1,2),model.rr(3,1,2),model.HALT],offset,0
    throughput=[model.ri(10,0,100)]
    throughput += [model.ri(1+i%8,1+i%8,1) for i in range(64)]
    throughput += [model.ri(10,10,-1),model.branch(10,0,-260,1),model.HALT]
    yield 'wide-alu-throughput',throughput,0,0
    yield 'exec4-four-writers', [model.ri(1,0,n) for n in (1,2,3,4)] + [
        model.rr(2,1,1),model.store(2,0),model.ri(3,1,2),model.HALT],0,0
    for prefix in (2,3):
        pre=[model.ri(1+i,0,11+i) for i in range(prefix)]
        yield f'exec4-lane{prefix}-trap',pre+[0xffffffff,model.store(1,0),model.HALT],0,0
        yield f'exec4-lane{prefix}-halt',pre+[model.HALT,model.store(1,0)],0,0
        yield f'exec4-lane{prefix}-redirect',pre+[model.jump(5,12),model.store(1,0),0xffffffff,model.rr(6,1,5),model.HALT],0,0
    pressure=[model.ri(20,0,256),model.ri(21,0,3)]
    pressure += [model.ri(1,20,0,2,3)] + [model.ri(2+i%14,1,i) for i in range(40)]
    pressure += [model.ri(20,20,512),model.ri(21,21,-1),model.branch(21,0,-172,1),model.HALT]
    yield 'exec4-window-pressure',pressure,0,0
    for reset_after in (5, 15, 27):
        yield f'ooo-reset-pending-{reset_after}', [model.ri(1, 0, 0, 2, 3),
            model.rr(2, 1, 1), model.ri(3, 0, 7), model.HALT], 0, reset_after


def run(command, **kwargs):
    result = subprocess.run(list(map(str, command)), text=True, capture_output=True,
                            timeout=60, **kwargs)
    if result.returncode:
        raise AssertionError(' '.join(map(str, command)) + '\n' + result.stdout + result.stderr)
    return result.stdout


def check(program, start, output, final_path):
    words = [model.NOP] * (start // 4) + program
    words += [model.NOP] * (16384-len(words))
    expected, accesses, _ = model.reference(words, start)
    observed = [tuple(int(x, 16) for x in line.split()[1:])
                for line in output.splitlines() if line.startswith('RET ')]
    assert 'DONE ' in output, 'Missing terminal retirement'
    assert len(observed) == len(expected), ('trace length', len(observed), len(expected))
    for index, (got, want) in enumerate(zip(observed, expected)):
        for field, (actual, desired) in enumerate(zip(got, want)):
            assert desired is None or actual == desired, ('retirement', index, field, hex(actual), desired, want)
    memory = bytearray(65536)
    records = [line.split()[1:] for line in output.splitlines() if line.startswith('MEM ')]
    assert len(records) == len(expected)
    access_index = 0
    for trace, record in zip(expected, records):
        pc, ren, wen, addr, mask, data, raw = (model.parse_word(x) for x in record)
        assert pc == trace[0]
        if trace[2] or trace[1] & 127 not in (3, 0x23):
            assert (ren, wen) == (0, 0), ('spurious memory retirement', trace)
            continue
        wanted = accesses[access_index]
        access_index += 1
        assert (ren, wen, addr, mask) == wanted[:4], ('memory metadata', trace, record, wanted)
        for lane in range(4):
            if mask & (1 << lane):
                if wen:
                    assert (data >> (8*lane)) & 255 == (wanted[4] >> (8*lane)) & 255
                    memory[addr+lane] = (data >> (8*lane)) & 255
                else:
                    assert (raw >> (8*lane)) & 255 == memory[addr+lane], ('load raw', trace, record)
    assert access_index == len(accesses)
    dumped = bytes(int(line, 16) for line in final_path.read_text().splitlines()
                   if line and not line.startswith('//'))
    assert dumped == memory, 'Backing memory differs from committed stores'
    return len(expected)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--case', default='')
    parser.add_argument('--config', type=int, choices=range(len(CONFIGS)))
    parser.add_argument('--quick', action='store_true')
    parser.add_argument('--no-predict', action='store_true')
    parser.add_argument('--narrow', action='store_true')
    parser.add_argument('--backend-width', type=int, choices=(2,4), default=4)
    parser.add_argument('--wave', type=Path)
    parser.add_argument('--trace', type=Path)
    args = parser.parse_args()
    configs = [(args.config, CONFIGS[args.config])] if args.config is not None else list(enumerate(CONFIGS))
    if args.quick: configs = [configs[1], configs[5]] if len(configs) > 1 else configs
    selected = [c for c in cases() if args.case in c[0]]
    if not selected: raise SystemExit('No matching test case')
    if (args.wave or args.trace) and (len(selected) != 1 or len(configs) != 1):
        raise SystemExit('--wave/--trace require one --case and one --config')
    sources = (ROOT/'rtl/files.f').read_text().split()
    total = retired = dual = full = 0
    widths = [0,0,0]
    backend = [0,0,0,0,0,0]
    ooo_proven = False
    with tempfile.TemporaryDirectory(prefix='ooo-regression-') as temp:
        temp = Path(temp)
        for config_id, config in configs:
            binaries = {}
            for name, program, start, reset_after in selected:
                context = f'config={config_id} {name}'
                try:
                    if start not in binaries:
                        binary = temp / f'tb-{config_id}-{start}'
                        params = dict(zip(('CACHE_EN','I_LATENCY','D_LATENCY','INTERVAL','RANDOM_READY'), config))
                        params['RESET_ADDR'] = start
                        params['PREDICT_EN'] = int(not args.no_predict)
                        params['WIDE_EN'] = int(not args.narrow)
                        params['BACKEND_WIDTH'] = args.backend_width
                        run(['iverilog','-g2012','-s','ooo_tb','-o',binary,
                            *[f'-Pooo_tb.{key}={value}' for key,value in params.items()],
                            *sources, 'tb/test_memory.sv', 'tb/ooo_tb.sv'], cwd=ROOT)
                        binaries[start] = binary
                    words = [model.NOP] * (start//4) + program
                    words += [model.NOP] * (16384-len(words))
                    program_path, final_path = temp/'program.mem', temp/'final.mem'
                    program_path.write_text(''.join(f'{b:02x}\n' for word in words for b in word.to_bytes(4,'little')))
                    command = ['vvp', binaries[start], f'+PROGRAM={program_path}',
                               f'+FINAL={final_path}', f'+RESET_AFTER={reset_after}']
                    if args.wave: command += [f'+WAVE={args.wave.resolve()}']
                    output = run(command, cwd=ROOT)
                    if args.trace: args.trace.write_text(output)
                    retired += check(program, start, output, final_path)
                    total += 1
                    dual += output.count('DUAL_COMPLETE ')
                    full += output.count('FULL ')
                    width = next(line.split()[1:] for line in output.splitlines() if line.startswith('WIDTH '))
                    widths = [a+int(b) for a,b in zip(widths,width)]
                    sample = list(map(int,next(line.split()[1:] for line in output.splitlines() if line.startswith('BACKEND '))))
                    backend = [max(a,b) if i in (3,4) else a+b for i,(a,b) in enumerate(zip(backend,sample))]
                    if name == 'ooo-load-bypass' and config_id == 1:
                        pcs = [int(line.split()[2],16) for line in output.splitlines() if line.startswith('ISSUE ')]
                        assert pcs.index(8) < pcs.index(4), ('No actual out-of-order execution', pcs)
                        ooo_proven = True
                        print('PASS: younger PC=0x08 executed before blocked PC=0x04; retirement matched program order', flush=True)
                except Exception as error:
                    raise AssertionError(context + ': ' + str(error)) from error
            print(f'PASS: config={config_id} cache/I-latency/D-latency/interval/random={config}: {len(selected)} programs',flush=True)
    print(f'PASS: {total} runs; {retired} retired instructions matched the ISA model and backing memory')
    print(f'Coverage: out-of-order proof={ooo_proven}, concurrent ALU/memory completions={dual}, full-window cycles={full}')
    print(f'Width coverage: four-dispatch/dual-issue/dual-retire cycles={widths}')
    print(f'Backend coverage: exec4/commit4/five-complete/max-issue/max-commit/memory-overlap={backend}')
    if not args.case and args.config is None and not args.narrow and args.backend_width==4:
        assert backend[0]>0 and backend[1]>0 and backend[2]>0, 'Four-wide execution/commit/five-result paths were not exercised'
    if not args.case and args.config is None and not args.narrow:
        assert all(widths), 'Wide datapaths not exercised'
    if not args.case and args.config is None:
        assert ooo_proven and dual > 0 and full > 0, 'Required backend coverage was not exercised'


if __name__ == '__main__':
    main()
