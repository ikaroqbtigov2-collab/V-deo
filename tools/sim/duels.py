# The variants against one, two and three heroes, all at once: python3 tools/sim/duels.py [seeds] [show] [only Variant]
import subprocess, sys, os, tempfile, concurrent.futures as F
D = os.path.dirname(os.path.abspath(__file__)); src = open(D + '/duel.luau').read()
seeds = int(sys.argv[1]) if len(sys.argv) > 1 else 6; show = 'show' in sys.argv
packs = [['Flare'], ['Magnet'], ['Colorado'], ['Flare', 'Magnet'], ['Flare', 'Colorado'], ['Magnet', 'Colorado'], ['Flare', 'Magnet', 'Colorado']]
only = [v for v in ['Tyrant', 'Butcher', 'Comet', 'Ember'] if v in sys.argv] or ['Tyrant', 'Butcher', 'Comet', 'Ember']
def run(j):
    v, h = j
    f = tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False)
    f.write('JOB = { variant = "%s", heroes = { %s }, seeds = %d, show = %s }\n' % (v, ', '.join('"%s"' % x for x in h), seeds, 'true' if show else 'false') + src); f.close()
    try: return subprocess.run([sys.executable, D + '/run.py', f.name, os.devnull, '--world'], capture_output=True, text=True).stdout.strip()[-1500:]
    finally: os.unlink(f.name)
with F.ThreadPoolExecutor(os.cpu_count()) as ex:
    for out in ex.map(run, [(v, h) for v in only for h in packs]): print(out)
