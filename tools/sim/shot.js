const {chromium}=require('playwright');const http=require('http'),fs=require('fs');const dir=__dirname;
(async()=>{const srv=http.createServer((q,a)=>{const f=dir+'/'+q.url.split('?')[0].slice(1);if(!fs.existsSync(f)){a.writeHead(404);return a.end()}a.writeHead(200,{'content-type':f.endsWith('js')?'text/javascript':f.endsWith('html')?'text/html':'application/json'});a.end(fs.readFileSync(f))}).listen(8899);
const b=await chromium.launch();const p=await b.newPage({viewport:{width:1100,height:560}});p.on('pageerror',e=>console.log(e.message));
await p.goto('http://localhost:8899/view.html?f='+process.argv[2]);await p.waitForFunction('window.ok');
for(const [n,...a] of JSON.parse(process.argv[3])){await p.evaluate(a=>go(...a),a);await p.screenshot({path:dir+'/'+n+'.png'})}
await b.close();srv.close()})()
