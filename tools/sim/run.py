# LUAU=<luau cli> python3 tools/sim/run.py script.luau [out.json]: bundles game/ with the shim, runs, saves what is printed after JSON:
import os,sys,subprocess
G='/home/user/V-deo/game'; D=os.path.dirname(os.path.abspath(__file__)); L=os.environ.get('LUAU','/tmp/claude-0/s/920044276642/scratchpad/luau/luau')
q=lambda s:'[=======['+'\n'+s+']=======]'
out=['local env=(function()\n'+open(D+'/shim.luau').read()+'\nend)()']
for dp,dn,fn in os.walk(G):
    for f in fn:
        if f.endswith('.luau') and not f.endswith(('.client.luau','.server.luau')):
            rel=os.path.relpath(os.path.join(dp,f),G)[:-5].split('/')
            if rel[0] in('ReplicatedStorage','StarterPlayer','ServerStorage','ServerScriptService'):
                out.append('env.addModule({%s},%s)'%(','.join('"%s"'%r for r in rel),q(open(os.path.join(dp,f)).read())))
out.append('local f,e=loadstring(%s,"=main") assert(f,e) setfenv(f,env) f()'%q(open(sys.argv[1]).read()))
open(D+'/_b.luau','w').write('\n'.join(out))
r=subprocess.run([L,D+'/_b.luau'],capture_output=True,text=True,timeout=100)
for l in r.stdout.splitlines():
    if l.startswith('JSON:'): open(sys.argv[2],'w').write(l[5:])
    else: print(l)
print(r.stderr[-3000:])
