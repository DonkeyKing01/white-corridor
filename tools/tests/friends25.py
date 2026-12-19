"""Run actual Godot instances over loopback. --exe can point at an exported build."""
from pathlib import Path
import subprocess, json, time, argparse
root=Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser()
p.add_argument('--loss',action='store_true')
p.add_argument('--full',action='store_true')
p.add_argument('--exe', type=Path,default=None)
p.add_argument('--engine',type=Path,default=root/'engine/Godot_v4.5.1-stable_win64_console.exe')
p.add_argument('--out',type=Path,default=root/'checks/v240/room')
p.add_argument('--count',type=int,choices=range(2,9),default=4)
p.add_argument('--breach',action='store_true')
p.add_argument('--rounds',action='store_true',help='verify HE changes on the fifth seat')
p.add_argument('--duration',type=int,default=24)
args=p.parse_args()
assert args.duration>=20
if args.breach and args.full:p.error('--breach sets its own team sizes')
if args.rounds and args.count<5:p.error('--rounds requires at least five players')
out=args.out.resolve()
out.mkdir(parents=True,exist_ok=True)
command=[str(args.exe.resolve())] if args.exe else [str(args.engine.resolve()),'--path',str(root/'game')]
processes=[]
results=[]
try:
    for role in range(args.count):
        log=out/f'{role}.log'
        marker=out/f'{role}.lobby'
        marker.unlink(missing_ok=True)
        opts=[flag for flag in ('full','loss','breach','rounds') if getattr(args,flag)]
        cmd=command+['--headless','--log-file',str(log),'--script',str(root/'tools/tests/friends25.gd'),
                     '--',str(role),str(args.count),str(args.duration),'jitter',f'--lobby-ack={marker}']+opts
        processes.append(subprocess.Popen(cmd,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0)))
        deadline=time.monotonic()+18
        while not marker.exists():
            if processes[-1].poll() is not None or time.monotonic()>deadline:
                raise RuntimeError(f'seat {role} failed to join, see {log}')
            time.sleep(.05)
    for proc in processes:proc.wait(timeout=args.duration+55)
    for role,proc in enumerate(processes):
        lines=(out/f'{role}.log').read_text(encoding='utf-8',errors='replace').splitlines()
        values=[json.loads(line[7:]) for line in lines if line.startswith('RESULT ')]
        print(role,proc.returncode,values)
        if proc.returncode or any(('ERROR:' in line or 'WARNING:' in line) for line in lines) or len(values)!=1:
            print('\n'.join(lines[:20]))
            continue
        result=values[0]
        if role%2  :result['score'].reverse()
        results.append(result)
    assert len(results)==args.count
    assert all(r['score']==results[0]['score'] and r['errors']==0 for r in results)
    assert sum(r['hits'] for r in results)>=1
    print('FRIENDS25 PASS',args.count,args.duration)
finally:
    for proc in processes:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=10)
