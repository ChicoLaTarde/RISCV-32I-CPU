"""Local synthesis statistics; not the Gradescope implementation/area flow."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time

ROOT=Path(__file__).resolve().parents[1]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--yosys',default=os.environ.get('YOSYS'))
    parser.add_argument('--liberty',type=Path)
    parser.add_argument('--output',type=Path,default=ROOT/'build/area_synthesis.json')
    parser.add_argument('--timeout',type=int,default=180)
    args=parser.parse_args()
    tool=args.yosys or shutil.which('yosys') or shutil.which('yowasp-yosys')
    if not tool: parser.error('Install yosys/yowasp-yosys or set YOSYS to its executable.')
    output=args.output.resolve();output.parent.mkdir(parents=True,exist_ok=True)
    log=output.with_suffix('.log')
    sources=[ROOT/name for name in (ROOT/'rtl/files.f').read_text().split()]
    command='read_verilog -sv '+' '.join(json.dumps(str(p)) for p in sources)
    if args.liberty:
        library=args.liberty.resolve()
        assert library.is_file(),library
        command+='; synth -top hart -flatten -noabc; dfflibmap -liberty '+json.dumps(str(library))
        command+='; abc -liberty '+json.dumps(str(library))+'; clean; stat -json -liberty '+json.dumps(str(library))
    else:
        command+='; synth -top hart -noabc; stat -json'
    report={'scope':'Local synthesis, not Gradescope area/Fmax',
        'flow':'Sky130/library mapping' if args.liberty else 'Generic cells; no ABC/library mapping',
        'tool':str(tool),'timeout_seconds':args.timeout,'log':str(log),
        'rtl_sha256':{str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}}
    if args.liberty:
        report['library_sha256']=hashlib.sha256(library.read_bytes()).hexdigest()
    start=time.monotonic()
    with log.open('w') as stream:
        try:
            result=subprocess.run([tool,'-T','-p',command],stdout=stream,stderr=subprocess.STDOUT,
                                  timeout=args.timeout,cwd=ROOT)
            report['status']='passed' if result.returncode==0 else 'failed'
        except subprocess.TimeoutExpired:
            report['status']='timeout'
    report['elapsed_seconds']=round(time.monotonic()-start,3)
    if report['status']=='passed':
        text=log.read_text();offset=text.rfind('\n{\n')+1
        try:
            report['statistics']=json.JSONDecoder().raw_decode(text[offset:])[0]['design']
        except (json.JSONDecodeError, KeyError):
            # Some tool builds exit during ABC without a final statistics report.
            # A zero exit code alone is not proof of completed mapping.
            report['status']='incomplete'
    output.write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:report[k] for k in ('status','flow','elapsed_seconds')},indent=2))
    print('Saved',output)
    raise SystemExit(0 if report['status']=='passed' else 1)


if __name__=='__main__': main()
