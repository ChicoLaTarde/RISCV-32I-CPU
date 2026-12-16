#!/usr/bin/env python3
"""Run distinct programs on the actual dual_core top and check each hart."""
from pathlib import Path
import argparse
import json
import tempfile
import run_tests as suite

ROOT = Path(__file__).resolve().parents[1]
# cache, instruction latencies, data latencies, interval, randomized ready
CONFIGS = [(1,2,2,9,9,1,0), (1,0,4,0,17,3,1),
           (0,0,0,0,0,1,0), (0,1,4,13,7,2,1)]


def cases():
    official = [c for c in suite.cases() if c[0].startswith('assembly-')]
    by_name = {c[0]: c[1] for c in official}
    sort = by_name['assembly-sort']
    for first, second in zip(official,reversed(official)):
        yield 'pair-'+first[0][9:], first[1], second[1], 0,0,0,0
    yield 'both-sort',sort,sort,0,0,0,0
    def private(value):
        return [suite.model.ri(1,0,value),suite.model.store(1,0),
                suite.model.ri(2,0,0,2,3),suite.model.HALT]
    yield 'private-memory',private(111),private(222),0,0,0,0
    pressure = next(c[1] for c in suite.cases() if c[0] == 'store-drain-pressure')
    yield 'drain-isolation',pressure,private(43),0,0,0,0
    yield 'halt-isolation',[suite.model.HALT],sort,0,0,0,0
    yield 'trap-isolation',[0xffffffff,suite.model.store(0,0)],private(77),0,0,0,0
    yield 'staggered-start',sort,private(55),0,0,11,0
    arithmetic = [suite.model.ri(1,0,0,2,3)]+[suite.model.ri(2,2,1)]*70+[suite.model.HALT]
    yield 'independent-reset',sort,arithmetic,0,256,0,10
    yield 'reset-vectors',[suite.model.upper(1,0,0x17),suite.model.HALT],private(88),64,256,0,0


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--case',default='')
    parser.add_argument('--config',type=int,choices=range(len(CONFIGS)))
    parser.add_argument('--output',type=Path)
    args=parser.parse_args()
    selected=[c for c in cases() if args.case in c[0]]
    if not selected: raise SystemExit('No matching dual-core case')
    configs=list(enumerate(CONFIGS)) if args.config is None else [(args.config,CONFIGS[args.config])]
    total=retired=overlap=0
    report=[]
    sources=(ROOT/'rtl/files.f').read_text().split()
    with tempfile.TemporaryDirectory(prefix='ooo-dual-') as temporary:
        temp=Path(temporary)
        for config_id,config in configs:
            binaries={}
            for name,program0,program1,start0,start1,delay,reset_at in selected:
                context=f'dual config={config_id} {name}'
                try:
                    key=(start0,start1)
                    if key not in binaries:
                        binary=temp/f'dual-{config_id}-{start0}-{start1}'
                        params=dict(zip(('CACHE_EN','I0','I1','D0','D1','INTERVAL','RANDOM_READY'),config))
                        params.update(RESET_ADDR0=start0,RESET_ADDR1=start1)
                        suite.run(['iverilog','-g2012','-s','dual_core_tb','-o',binary,
                            *[f'-Pdual_core_tb.{k}={v}' for k,v in params.items()],*sources,
                            'tb/test_memory.sv','tb/dual_core_tb.sv'],cwd=ROOT)
                        binaries[key]=binary
                    images=[]; finals=[]
                    for index,(program,start) in enumerate(((program0,start0),(program1,start1))):
                        words=[suite.model.NOP]*(start//4)+program
                        words += [suite.model.NOP]*(16384-len(words))
                        image=temp/f'program{index}.mem'; final=temp/f'final{index}.mem'
                        image.write_text(''.join(f'{b:02x}\n' for w in words for b in w.to_bytes(4,'little')))
                        images.append(image); finals.append(final)
                    output=suite.run(['vvp',binaries[key],f'+PROGRAM0={images[0]}',f'+PROGRAM1={images[1]}',
                        f'+FINAL0={finals[0]}',f'+FINAL1={finals[1]}',f'+START_DELAY={delay}',f'+RESET_AT={reset_at}'],cwd=ROOT)
                    cluster=next(line.split() for line in output.splitlines() if line.startswith('CLUSTER_DONE '))
                    entry={'case':name,'config':config_id,'elapsed_cycles':int(cluster[1]),'concurrent_retire_cycles':int(cluster[2]),'cores':[]}
                    overlap += entry['concurrent_retire_cycles']
                    for index,(program,start) in enumerate(((program0,start0),(program1,start1))):
                        records=[]
                        for line in output.splitlines():
                            if line.startswith(f'C{index} '):
                                payload=line.split(' ',1)[1]
                                if payload=='RESTART': records=[]
                                else: records.append(payload)
                        trace='\n'.join(records)
                        count=suite.check(program,start,trace,finals[index]);retired+=count
                        done=next(line.split() for line in records if line.startswith('DONE '))
                        assert int(done[2])==count
                        entry['cores'].append({'cycles':int(done[1]),'instructions':count,'cpi':int(done[1])/count})
                    report.append(entry);total+=1
                    if name=='both-sort':
                        work=sum(c['instructions'] for c in entry['cores'])
                        print(f"PASS: {context}: per-core CPI={entry['cores'][0]['cpi']:.4f}/{entry['cores'][1]['cpi']:.4f}; "
                              f"{work} total instructions / {entry['elapsed_cycles']} elapsed cycles = {work/entry['elapsed_cycles']:.4f} aggregate IPC",flush=True)
                except Exception as error:
                    raise AssertionError(context+': '+str(error)) from error
            print(f'PASS: dual config={config_id} {config}: {len(selected)} program pairs',flush=True)
    if not args.case and args.config is None: assert overlap>0
    print(f'PASS: {total} dual-core runs, {retired} retired instructions; {overlap} simultaneous-retirement cycles')
    if args.output:
        args.output.parent.mkdir(parents=True,exist_ok=True)
        args.output.write_text(json.dumps(report,indent=2)+'\n')

if __name__=='__main__': main()
