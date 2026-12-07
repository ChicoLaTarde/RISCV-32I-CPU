"""Feature ablations and 64 KiB workload checks; this is not the hidden benchmark."""
from pathlib import Path
import inspect
import json
import os
import re
import tempfile

import compare_cpi as cpi
import run_multicycle_tests as suite

ROOT = Path(__file__).resolve().parents[1]
model = suite.model
# Keep the independent instruction semantics unchanged. Only enlarge its backing
# memory and termination budget for these long, high-address stress programs.
source = inspect.getsource(model.reference)
source = source.replace('bytearray(4096)', 'bytearray(65536)').replace('range(20000)', 'range(200000)')
exec(compile(source, '<64-KiB RV32I reference>', 'exec'), model.__dict__)


def workloads():
    m = model
    # Stream across 4 KiB at 0x8000, then reread every word after capacity eviction.
    p = [m.upper(1, 8), m.ri(2, 0, 1024), m.ri(3, 0, 0)]
    loop = len(p)
    p += [m.store(3, 1), m.ri(3, 3, 1), m.ri(1, 1, 4), m.ri(2, 2, -1)]
    p += [m.branch(2, 0, (loop-len(p))*4, 1)]
    p += [m.upper(1, 8), m.ri(2, 0, 1024), m.ri(5, 0, 0)]
    loop = len(p)
    p += [m.ri(4, 1, 0, 2, 3), m.rr(5, 5, 4), m.ri(1, 1, 4), m.ri(2, 2, -1)]
    p += [m.branch(2, 0, (loop-len(p))*4, 1), m.HALT]
    yield 'stream-4KiB', p

    # Four lines map to the same main-cache set; a victim buffer should retain them.
    p = [m.upper(1, 14)]
    for i in range(4):
        p += [m.ri(3, 0, 31+i), m.store(3, 1, i*512)]
    p += [m.ri(2, 0, 64), m.ri(5, 0, 0)]
    loop = len(p)
    for i in range(4):
        p += [m.ri(4, 1, i*512, 2, 3), m.rr(5, 5, 4)]
    p += [m.ri(2, 2, -1), m.branch(2, 0, (loop-len(p)-1)*4, 1), m.HALT]
    yield 'conflicting-lines', p

    # Exceed both main ways and all eight victim entries; prove stores survive
    # eviction, including accesses near the top of the 64-KiB data address space.
    p = [m.upper(1, 10)]
    for i in range(24):
        p += [m.ri(3, 0, 100+i), m.store(3, 1), m.ri(1, 1, 512)]
    p += [m.upper(1, 10), m.ri(5, 0, 0)]
    for i in range(24):
        p += [m.ri(4, 1, 0, 2, 3), m.rr(5, 5, 4), m.ri(1, 1, 512)]
    p += [m.upper(1, 16), m.ri(1, 1, -4), m.store(5, 1), m.ri(6, 1, 0, 2, 3), m.HALT]
    yield 'eviction-and-high-address', p

    # Data-dependent xorshift branches plus a loop-exit prediction reversal.
    p = [m.upper(1, 0x12345), m.ri(1, 1, 0x678), m.ri(2, 0, 256), m.ri(5, 0, 0)]
    loop = len(p)
    p += [m.ri(3, 1, 13, 1), m.rr(1, 1, 3, 4), m.ri(3, 1, 17, 5),
          m.rr(1, 1, 3, 4), m.ri(3, 1, 5, 1), m.rr(1, 1, 3, 4),
          m.ri(4, 1, 1, 7), m.branch(4, 0, 8), m.ri(5, 5, 1), m.ri(2, 2, -1)]
    p += [m.branch(2, 0, (loop-len(p))*4, 1), m.HALT]
    yield 'data-dependent-branches', p

    # 4x4 matrix multiply, entirely RV32I: multiply each pair by repeated addition.
    p = [m.upper(1, 9)]
    for i in range(32):
        p += [m.ri(3, 0, i % 4 + 1), m.store(3, 1, 4*i)]
    for row in range(4):
        for col in range(4):
            p += [m.ri(5, 0, 0)]
            for k in range(4):
                p += [m.ri(3, 1, 4*(4*row+k), 2, 3), m.ri(4, 1, 64+4*(4*k+col), 2, 3)]
                loop = len(p)
                p += [m.rr(5, 5, 3), m.ri(4, 4, -1)]
                p += [m.branch(4, 0, (loop-len(p))*4, 1)]
            p += [m.store(5, 1, 128+4*(4*row+col))]
    yield 'matrix-4x4-rv32i', p+[m.HALT]


def compile_official(directory, predict, victim):
    text = (ROOT/'tb/tb.v').read_text()
    text, count = re.subn(r"(\.RESET_ADDR\s*\(\s*32'h0\s*\))",
                         r'\1, .CACHE_UPGRADE(0), .HYBRID_EN(0), .PREDICT_EN(%d), .VICTIM_EN(%d)' % (predict, victim), text)
    assert count == 1
    tb = directory/'official_variant.v'
    tb.write_text(text)
    binary = directory/('official-%d-%d' % (predict, victim))
    suite.run(['iverilog', '-g2012', '-s', 'hart_tb', '-o', binary,
               *suite.RTL_SOURCES, ROOT/'tb/tb_memory.v', tb])
    return binary


def main():
    report = {'description': 'Local ablations; not the unreleased Gradescope benchmark',
              'official': [], 'stress': []}
    with tempfile.TemporaryDirectory(prefix='p8-optimizations-') as temporary:
        directory = Path(temporary)
        golden = {}
        workloads_list = list(workloads())
        for predict, victim in ((0, 0), (1, 0), (0, 1), (1, 1)):
            binary = compile_official(directory, predict, victim)
            for path in sorted((ROOT/'tests/asm').glob('*.hex')):
                cycles, retired, trace, _ = cpi.simulate(binary, directory, path.stem)
                if (predict, victim) == (0, 0):
                    golden[path.stem] = (retired, trace)
                assert (retired, trace) == golden[path.stem], path.stem
                report['official'].append(dict(program=path.stem, predict=predict, victim=victim,
                                               cycles=cycles, retired=retired, cpi=cycles/retired))
            print('PASS: 25 official ablation traces, predict=%d victim=%d' % (predict,victim), flush=True)
            for latency, interval in ((2, 1), (4, 2), (9, 3), (0, 1)):
                binary = directory/'stress'
                parameters = dict(PREDICT_EN=predict, VICTIM_EN=victim, CACHE_UPGRADE=0, HYBRID_EN=0, D_SIZE=65536,
                                  I_LATENCY=latency, D_LATENCY=latency,
                                  I_INTERVAL=interval, D_INTERVAL=interval)
                suite.run(['iverilog','-g2012','-s','multicycle_tb','-o',binary,
                           *['-Pmulticycle_tb.%s=%d' % item for item in parameters.items()],
                           *suite.RTL_SOURCES, ROOT/'tb/tb_memory.v', ROOT/'tb/multicycle_tb.sv'])
                for name, program in workloads_list:
                    expected, accesses, _ = model.reference(program+[model.NOP]*4096, 0)
                    (directory/'program.mem').write_text('\n'.join('%02x' % byte
                        for word in program+[model.NOP]*(4096-len(program))
                        for byte in word.to_bytes(4,'little'))+'\n')
                    output = suite.run(['vvp',binary,'+PROGRAM='+str(directory/'program.mem'),
                                        '+FINAL='+str(directory/'final.mem')])
                    actual = [tuple(model.parse_word(x) for x in line.split()[2:])
                              for line in output.splitlines() if line.startswith('RET ')]
                    assert len(actual) == len(expected), (name,'retired count')
                    for got,wanted in zip(actual,expected):
                        assert all(w is None or g==w for g,w in zip(got,wanted)), (name,got,wanted)
                    assert 'DONE ' in output, name
                    memory=bytearray(65536)
                    expected_writes=[]
                    for ren,wen,address,mask,data in accesses:
                        if wen:
                            for lane in range(4):
                                if mask & (1<<lane): memory[address+lane]=(data>>(8*lane))&255
                            expected_writes.append((address,int.from_bytes(memory[address:address+4],'little')))
                    dumped=bytes(int(line,16) for line in (directory/'final.mem').read_text().splitlines()
                                 if line.strip() and not line.startswith('//'))
                    assert dumped==memory,(name,'64-KiB backing memory mismatch')
                    backing=[tuple(model.parse_word(x) for x in line.split()[1:]) for line in output.splitlines()
                             if line.startswith('BACKING ')]
                    assert [(b[2],b[4]) for b in backing if b[1]]==expected_writes,(name,'write-through order')
                    cycles=int(next(line.split()[1] for line in reversed(output.splitlines()) if line.startswith('RET ')))
                    report['stress'].append(dict(program=name,predict=predict,victim=victim,
                        latency=latency,interval=interval,cycles=cycles,retired=len(actual),cpi=cycles/len(actual)))
                print('PASS: five 64-KiB workloads, predict=%d victim=%d timing=%d/%d' %
                      (predict,victim,latency,interval),flush=True)
    output=Path(os.environ.get('P8_OPTIMIZATION_REPORT', ROOT/'build/optimization_results.json'))
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(json.dumps(report,indent=2)+'\n')
    print('PASS: 100 official ablation runs and 80 high-memory stress runs; saved',output)


if __name__=='__main__':
    main()
