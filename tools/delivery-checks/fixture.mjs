// Sanitized reconstruction of failure mechanisms, not a copy of a business system.
import { createServer } from 'node:http';
import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

export async function startFixture(version, directory) {
  const repaired = version === 'repaired';
  const statePath = join(directory, 'state.json');
  await writeFile(statePath, JSON.stringify({ title: 'Original case', status: 'failed', packageReady: false }));
  const state = async () => JSON.parse(await readFile(statePath, 'utf8'));
  const server = createServer(async (req, res) => {
    try {
      const url = new URL(req.url, 'http://localhost');
      const send = (body, type = 'application/json') => { res.setHeader('Content-Type', type); res.end(body); };
      if (url.pathname === '/api/job' && req.method === 'GET') return send(JSON.stringify(await state()));
      if (url.pathname === '/api/jobs') {
        const job = await state();
        return send(JSON.stringify([{ ...job, canDownload: repaired ? job.packageReady : true }]));
      }
      if (url.pathname === '/api/job' && req.method === 'POST') {
        let body = ''; for await (const chunk of req) body += chunk;
        const patch = JSON.parse(body);
        if (repaired) await writeFile(statePath, JSON.stringify({ ...await state(), title: patch.title }));
        return send(JSON.stringify({ saved: true }));
      }
      if (url.pathname === '/export.csv') {
        res.setHeader('Content-Disposition', 'attachment; filename="cases.csv"');
        return send(repaired ? 'title\nOriginal case\n' : '', 'text/csv');
      }
      if (url.pathname !== '/') { res.statusCode = 404; return send('{"error":"not found"}'); }
      send(`<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Case workspace</title>
<style>body{font:16px system-ui;margin:40px;max-width:840px;color:#17212b;background:#fff}nav{display:flex;gap:24px}button,input,a{font:inherit}button{padding:10px 16px;margin:8px 8px 8px 0}a{color:#164f94}input{padding:10px}section{margin:28px 0}#message{min-height:24px}button:focus-visible,a:focus-visible,input:focus-visible{outline:3px solid #1764b4;outline-offset:3px}</style></head>
<body><nav aria-label="Workspace"><a href="/?view=jobs">My jobs</a><a href="/?view=assets">Assets</a></nav>
<main><h1>Case workspace</h1><div id="content"></div><p id="message" role="status"></p></main>
<script>
const repaired=${JSON.stringify(repaired)};
const view=new URL(location.href).searchParams.get('view')||'jobs';
const content=document.querySelector('#content');
async function render(){
 if(view==='jobs'){
  const [job]=await fetch('/api/jobs').then(r=>r.json());
  content.innerHTML='<section><h2>My jobs</h2><p>One case needs attention</p>'+
    (repaired?'<a href="/?view=case">View original case</a>':'')+
    '<p data-testid="list-eligibility">'+(job.canDownload?'Package ready':'Package pending')+'</p></section>';
 }else if(view==='case'){
  const job=await fetch('/api/job').then(r=>r.json());
  content.innerHTML='<section><h2>Original case</h2><p>Production failed. Your draft is retained.</p>'+
   '<label for="title">Title</label> <input id="title"> <button id="save">Save title</button>'+
   '<button id="retry">Retry production</button><p data-testid="detail-eligibility">'+(job.packageReady?'Package ready':'Package pending')+'</p></section>';
  document.querySelector('#title').value=job.title;
  document.querySelector('#save').onclick=async()=>{await fetch('/api/job',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({title:document.querySelector('#title').value})});document.querySelector('#message').textContent='Saved';};
  document.querySelector('#retry').onclick=()=>{document.querySelector('#message').textContent='Review the retained draft before submitting';};
 }else{
  content.innerHTML='<section><h2>Assets</h2><label for="search">Search assets</label> <input id="search">'+
   (repaired?'<button id="preview">Preview asset</button>':'')+
   '<a href="/export.csv" download>Download export</a><button id="refresh" '+(repaired?'aria-label="Refresh assets"':'')+'><span aria-hidden="true">↻</span></button></section>';
  document.querySelector('#refresh').onclick=()=>{document.querySelector('#message').textContent='Assets refreshed';};
  if(repaired)document.querySelector('#preview').onclick=()=>{document.querySelector('#message').textContent='Original asset preview';};
 }
}render();
</script></body></html>`, 'text/html; charset=utf-8');
    } catch (error) { res.statusCode = 500; res.end(JSON.stringify({ error: 'fixture error' })); }
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  return { url: `http://127.0.0.1:${server.address().port}`, statePath,
    close: () => new Promise(resolve => server.close(resolve)) };
}
