"""Independent byte-data/write-through scoreboard for the optimized cache."""
from pathlib import Path
import itertools
import random
import tempfile
import run_cache_tests as base

ROOT=Path(__file__).resolve().parents[1]


def vectors(initial):
    records, final=base.transactions(initial,False)
    memory=bytearray(final)
    def access(addr,data=None,mask=15):
        if data is not None: base.write(memory,addr,mask,data)
        records.append((int(data is not None)|(mask<<4),addr,data or 0,base.word(memory,addr),0))
    # Sequential streams, followed by writes into next-line predictions before
    # and after fill completion. Check every mask and every word position.
    for start in (0x8000,0x9000):
        for offset in range(0,512,4): access(start+offset)
        for offset in range(0,512,4):
            access(start+offset,0xCAFE0000^offset,(offset>>2)&15)
        for offset in reversed(range(0,512,4)): access(start+offset)
    # More conflicts than the combined main/victim capacity, then revisit.
    for round_no in range(4):
        for line in range(16):
            addr=0xC000+line*512+((round_no&3)<<2)
            access(addr,0xFEED0000|round_no<<8|line,1<<(line&3))
        for line in reversed(range(16)):
            for word in range(4): access(0xC000+line*512+word*4)
    for addr in (0x3FC,0xFFC,0xFFFC):
        access(addr,0x12345678);access(addr)
    return records,memory


def main():
    rng=random.Random(0xF04C)
    initial=bytes(rng.randrange(256) for _ in range(base.SIZE))
    records,final=vectors(initial)
    configurations=[(ways,prefetch,victim,1) for ways,prefetch,victim in
                    itertools.product((2,4),(0,1),(0,1))]+[(4,1,1,0)]
    total=0
    with tempfile.TemporaryDirectory(prefix='p8-cache-advanced-') as tmp:
        directory=Path(tmp)
        for name,data in (('initial',initial),('final',final)):
            (directory/name).write_text('\n'.join('%02x'%b for b in data)+'\n')
        (directory/'vectors').write_text('\n'.join(''.join('%08x'%v for v in r) for r in records)+'\n')
        for ways,prefetch,victim,lru in configurations:
            for latency,interval,randomized in base.CONFIGURATIONS:
                binary=directory/'sim'
                params=dict(ADVANCED_EN=1,WAYS=ways,PREFETCH_EN=prefetch,VICTIM_EN=victim,
                            VICTIM_LRU_EN=lru,LATENCY=latency,INTERVAL=interval,RANDOM_READY=randomized)
                base.run(['iverilog','-g2012','-s','cache_regression_tb','-o',binary,
                    *['-Pcache_regression_tb.%s=%d'%p for p in params.items()],
                    *[ROOT/name for name in (ROOT/'rtl/files.f').read_text().split()],ROOT/'tb/tb_memory.v',
                    ROOT/'tb/cache_regression_tb.sv'])
                output=base.run(['vvp',binary,'+INITIAL='+str(directory/'initial'),
                    '+FINAL='+str(directory/'final'),'+VECTORS='+str(directory/'vectors'),'+COUNT=%d'%len(records)])
                assert 'PASS:' in output,output
                total+=len(records)
            print('PASS: advanced cache ways=%d prefetch=%d victim=%d LRU=%d: six timing/ready configurations'%
                  (ways,prefetch,victim,lru),flush=True)
    print('PASS: %d advanced-cache operations, %d configurations; all bytes and ordered stores checked'%
          (total,len(configurations)*len(base.CONFIGURATIONS)))


if __name__=='__main__': main()
