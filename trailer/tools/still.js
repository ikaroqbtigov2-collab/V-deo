// node still.js "takes=2&w=960" out t1 t2 ...   -> contact sheet
const { open } = require("../serve.js"); const O='/tmp/claude-0/s/920044276642/scratchpad/tr/'; const [,,q,out,...ts]=process.argv;
(async()=>{const s=await open(q); const st=q.includes('real')?null:1; let i=0; const a=Date.now(); for(const t of ts) await s.frame(+t,O+`${out}_${i++}.png`,{log:1}); console.log('s/frame',((Date.now()-a)/1000/ts.length).toFixed(2)); await s.close();
require('child_process').execSync(`cd ${O} && python3 -c "
from PIL import Image
n=${ts.length}; c=2 if n<5 else 3; r=(n+c-1)//c; f=[Image.open(f'${out}_{i}.png').convert('RGB') for i in range(n)]; W=1800//c; H=W*9//16
w=Image.new('RGB',(W*c,H*r))
for i,x in enumerate(f): w.paste(x.resize((W,H),Image.LANCZOS),(i%c*W,i//c*H))
w.save('${out}.png')"`);})();
