"""Second-revision driver (v2.2.0). Usage: python3 run.py /absolute/path/to/v2.0.0/data
Copies the four v2.0.0 inputs after SHA-256 checks, rebuilds the 1,037-week panel and the paired weekly
outcomes from the MFDS table, and runs the revision analyses. Results are written to results/.
Station-level rainfall alternatives need the processed KMA daily file (NORO_KMA_DAILY); it is not redistributed."""
import os,sys,hashlib,subprocess,shutil,json
from pathlib import Path as P
os.chdir(P(__file__).resolve().parent)
assert len(sys.argv)==2,'python3 run.py /path/to/v2.0.0/data'
P('data').mkdir(exist_ok=True)
for fn,h in json.loads(P('inputs.json').read_text()).items():
 src=P(sys.argv[1])/fn
 if hashlib.sha256(src.read_bytes()).hexdigest()!=h:raise ValueError(fn)
 shutil.copyfile(src,P('data')/fn)
P('results').mkdir(exist_ok=True)
def run(*cmd):subprocess.run(cmd,check=True)
run('Rscript','code/01_baseline.R')
run(sys.executable,'code/01_check_counts.py','data')
run(sys.executable,'code/02_panel_check.py')
if os.environ.get('NORO_KMA_DAILY'):run(sys.executable,'code/rain.py')
else:print('NORO_KMA_DAILY not set: station-level rainfall alternatives and the Figure 1 rainfall label are skipped')
for n in ['r2.R','paired.R','occurrence.R']:run('Rscript','code/'+n)
if P('results/rain_audit.csv').exists():run('Rscript','code/figure.R')
