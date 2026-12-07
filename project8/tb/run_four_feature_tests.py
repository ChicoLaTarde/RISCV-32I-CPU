"""Ablate all four optimization categories against the previous P8 revision."""
from pathlib import Path
import json
import os
import re
import tempfile
import run_optimization_tests as previous

ROOT=Path(__file__).resolve().parents[1]
suite=previous.suite
model=previous.model
CONFIGS=[
    ('previous',dict(HYBRID_EN=0,CACHE_UPGRADE=0,PREFETCH_EN=0,ASSOC_EN=0,VICTIM_LRU_EN=0)),
    ('hybrid-ras',dict(HYBRID_EN=1,CACHE_UPGRADE=0,PREFETCH_EN=0,ASSOC_EN=0,VICTIM_LRU_EN=0)),
    ('prefetch',dict(HYBRID_EN=0,CACHE_UPGRADE=1,PREFETCH_EN=1,ASSOC_EN=0,VICTIM_LRU_EN=0)),
    ('four-way',dict(HYBRID_EN=0,CACHE_UPGRADE=1,PREFETCH_EN=0,ASSOC_EN=1,VICTIM_LRU_EN=0)),
    ('victim-lru',dict(HYBRID_EN=0,CACHE_UPGRADE=1,PREFETCH_EN=0,ASSOC_EN=0,VICTIM_LRU_EN=1)),
    ('all-four',dict(HYBRID_EN=1,CACHE_UPGRADE=1,PREFETCH_EN=1,ASSOC_EN=1,VICTIM_LRU_EN=1)),
]


def workloads():
    yield from previous.workloads()
    m=model
    # Eleven cyclic same-set lines fit four main ways + eight victim lines,
    # but exceed the previous two-way + eight-line victim capacity.
    p=[m.upper(1,10)]
    for i in range(11): p += [m.ri(3,0,90+i),m.store(3,1),m.ri(1,1,512)]
    p += [m.ri(2,0,32),m.ri(5,0,0)]
    loop=len(p)
    p += [m.upper(1,10)]
    for i in range(11): p += [m.ri(4,1,0,2,3),m.rr(5,5,4),m.ri(1,1,512)]
    p += [m.ri(2,2,-1)]
    p += [m.branch(2,0,(loop-len(p))*4,1),m.HALT]
    yield 'eleven-conflicts',p
    # Repeatedly reuse nine lines while introducing a different cold line.
    p=[m.upper(1,8)]
    for i in range(32): p += [m.ri(3,0,i+1),m.store(3,1),m.ri(1,1,512)]
    p += [m.ri(2,0,16),m.upper(6,9),m.ri(6,6,512),m.ri(5,0,0)]
    loop=len(p)
    p += [m.upper(1,8)]
    for i in range(9): p += [m.ri(4,1,0,2,3),m.rr(5,5,4),m.ri(1,1,512)]
    p += [m.ri(4,6,0,2,3),m.rr(5,5,4),m.ri(6,6,512),m.ri(2,2,-1)]
    p += [m.branch(2,0,(loop-len(p))*4,1),m.HALT]
    yield 'hot-lines-with-cold-inserts',p


def official_binary(directory,params):
    text=(ROOT/'tb/tb.v').read_text()
    extra=', '+', '.join('.%s(%d)'%p for p in params.items())
    text,count=re.subn(r"(\.RESET_ADDR\s*\(\s*32'h0\s*\))",lambda m:m[1]+extra,text)
    assert count==1
    path=directory/'variant.v';path.write_text(text)
    binary=directory/'official'
    suite.run(['iverilog','-g2012','-s','hart_tb','-o',binary,*suite.RTL_SOURCES,ROOT/'tb/tb_memory.v',path])
    return binary


def main():
    report={'description':'Local four-category ablation, not the hidden benchmark','official':[],'stress':[]}
    golden={}
    programs=list(workloads())
    expected={name:model.reference(program+[model.NOP]*4096,0) for name,program in programs}
    with tempfile.TemporaryDirectory(prefix='p8-four-') as tmp:
        directory=Path(tmp)
        for config,params in CONFIGS:
            binary=official_binary(directory,params)
            for path in sorted((ROOT/'tests/asm').glob('*.hex')):
                cycles,n,trace,_=previous.cpi.simulate(binary,directory,path.stem)
                if config=='previous': golden[path.stem]=(n,trace)
                assert (n,trace)==golden[path.stem],(config,path.stem)
                report['official'].append(dict(config=config,program=path.stem,cycles=cycles,retired=n,cpi=cycles/n))
            print('PASS: 25 official traces, '+config,flush=True)
            for latency,interval in ((4,2),(9,3),(0,1)):
                binary=directory/'stress'
                options=dict(params,D_SIZE=65536,I_LATENCY=latency,D_LATENCY=latency,I_INTERVAL=interval,D_INTERVAL=interval)
                suite.run(['iverilog','-g2012','-s','multicycle_tb','-o',binary,
                           *['-Pmulticycle_tb.%s=%d'%p for p in options.items()],
                           *suite.RTL_SOURCES,ROOT/'tb/tb_memory.v',ROOT/'tb/multicycle_tb.sv'])
                for name,program in programs:
                    wanted,accesses,_=expected[name]
                    (directory/'program.mem').write_text('\n'.join('%02x'%b
                        for word in program+[model.NOP]*(4096-len(program)) for b in word.to_bytes(4,'little'))+'\n')
                    output=suite.run(['vvp',binary,'+PROGRAM='+str(directory/'program.mem'),'+FINAL='+str(directory/'final.mem')])
                    lines=[line for line in output.splitlines() if line.startswith('RET ')]
                    actual=[tuple(model.parse_word(x) for x in line.split()[2:]) for line in lines]
                    assert len(actual)==len(wanted),(config,name,len(actual),len(wanted))
                    for got,want in zip(actual,wanted):
                        assert all(w is None or g==w for g,w in zip(got,want)),(config,name,got,want)
                    assert 'DONE ' in output,(config,name)
                    memory=bytearray(65536);writes=[]
                    for ren,wen,addr,mask,data in accesses:
                        if wen:
                            for lane in range(4):
                                if mask&(1<<lane): memory[addr+lane]=(data>>(8*lane))&255
                            writes.append((addr,int.from_bytes(memory[addr:addr+4],'little')))
                    dumped=bytes(int(line,16) for line in (directory/'final.mem').read_text().splitlines()
                                 if line.strip() and not line.startswith('//'))
                    assert dumped==memory,(config,name,'backing memory')
                    backing=[tuple(model.parse_word(x) for x in line.split()[1:]) for line in output.splitlines()
                             if line.startswith('BACKING ')]
                    assert [(b[2],b[4]) for b in backing if b[1]]==writes,(config,name,'store ordering')
                    cycles=int(lines[-1].split()[1])
                    report['stress'].append(dict(config=config,program=name,latency=latency,interval=interval,
                                                  cycles=cycles,retired=len(actual),cpi=cycles/len(actual)))
                print('PASS: seven 64-KiB workloads, %s timing=%d/%d'%(config,latency,interval),flush=True)
    target=Path(os.environ.get('P8_FOUR_REPORT',ROOT/'build/four_feature_results.json'))
    target.parent.mkdir(parents=True,exist_ok=True);target.write_text(json.dumps(report,indent=2)+'\n')
    print('PASS: 150 official and 126 high-memory ablation runs; saved',target)


if __name__=='__main__': main()
