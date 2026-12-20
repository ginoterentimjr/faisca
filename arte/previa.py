"""Gera a prévia interativa autocontida (HTML único)."""
import base64, json, re
from pathlib import Path
R = Path(__file__).resolve().parent.parent
b = lambda p: base64.b64encode(p.read_bytes()).decode()
pecas = {p.stem: "data:image/png;base64," + b(p) for p in (R/"Resources/pecas").glob("*.png")}
fontes = "".join(f"@font-face{{font-family:Poppins;font-weight:{w};src:url(data:font/ttf;base64,{b(R/'Resources/Fonts'/f'Poppins-{n}.ttf')})}}" for n, w in (("Regular", 400), ("Medium", 500), ("Bold", 700)))
motor = (R/"arte/motor.js").read_text().replace("export ", "")
html = f"""<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Faísca, prévia</title><style>{fontes}
:root{{--papel:#F6F2EC;--tinta:#2A211C;--corpo:#5A5045;--fio:#E2D9CD;--laranja:#E5662C;--cartao:#FAF7F1}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--papel);color:var(--tinta);font:400 15px/1.5 Poppins,sans-serif}}
main{{max-width:1000px;margin:0 auto;padding:28px 20px 40px}}h1{{font-size:28px;line-height:1.2;margin:0 0 4px}}h1 em{{font-style:normal;color:var(--laranja)}}p{{margin:0;color:var(--corpo)}}
.mesa{{position:relative;margin:20px 0 16px;height:600px;border-radius:18px;border:1px solid var(--fio);overflow:hidden;background:linear-gradient(160deg,#4A3A55,#8E5A4B 55%,#D08A52);transition:background .4s}}
.mesa.clara{{background:linear-gradient(160deg,#fff,#E9E2D6)}}.mesa.escura{{background:#1B1512}}
.jan{{position:absolute;left:6%;top:9%;width:56%;height:72%;border-radius:12px;background:#ffffffee;box-shadow:0 18px 50px #0004}}.jan i{{display:block;height:34px;border-bottom:1px solid #0001;border-radius:12px 12px 0 0;background:#f3f1ee}}
.jan b{{display:block;height:10px;border-radius:5px;background:#0000000d;margin:16px 22px 0}}
#chita{{position:absolute;right:34px;bottom:22px;cursor:grab;touch-action:none;user-select:none}}
.balao{{position:absolute;right:30px;bottom:344px;width:min(352px,calc(100% - 40px));background:var(--cartao);border:1px solid var(--fio);border-radius:16px;padding:14px 16px 14px;box-shadow:0 12px 34px #0003;display:none}}
.balao:after{{content:"";position:absolute;right:120px;bottom:-9px;width:16px;height:16px;background:var(--cartao);border:solid var(--fio);border-width:0 1px 1px 0;transform:rotate(45deg)}}
.balao.on{{display:block}}.topo{{display:flex;align-items:center;gap:9px;font-weight:700;font-size:13px}}.selo{{background:#2F6B6F;color:#fff;border-radius:20px;padding:2px 10px;font-size:11.5px}}.ha{{margin-left:auto;font-weight:500;color:#8D8377;font-size:12px}}
.ped{{font-size:14.5px;color:var(--tinta);margin:9px 0 5px;font-weight:500;line-height:1.4}}.sinal{{font-size:12.5px;color:var(--corpo)}}.sinal b{{color:#B04A1C}}
.ac{{display:flex;gap:8px;margin-top:11px;flex-wrap:wrap}}button{{font:500 13.5px Poppins;border-radius:20px;border:1px solid var(--fio);background:#fff;color:var(--tinta);padding:7px 15px;cursor:pointer}}button.p{{background:var(--laranja);border-color:var(--laranja);color:#fff}}button:focus-visible{{outline:3px solid #E5662C66}}
.ct{{display:flex;flex-wrap:wrap;gap:8px}}.ct button.on{{background:var(--tinta);color:#fff;border-color:var(--tinta)}}.rot{{font-weight:700;font-size:12px;letter-spacing:.09em;color:var(--laranja);margin:14px 0 7px}}input[type=range]{{width:220px;accent-color:var(--laranja)}}
</style></head><body><main><h1>Faísca, a chita robô <em>das suas IAs</em></h1><p>Escolha um momento, mude o tamanho, arraste a chita e faça carinho nela com um clique.</p>
<div class="mesa" id="mesa"><div class="jan"><i></i><b style="width:60%"></b><b style="width:82%"></b><b style="width:74%"></b><b style="width:40%"></b></div>
<div class="balao" id="balao"><div class="topo"><span class="selo">Manus</span><span>Agenda de janeiro</span><span class="ha">há 2 min</span></div><div class="ped">Criar três compromissos no Google Agenda.</div><div class="sinal"><b>Atenção:</b> altera a sua agenda. Exemplo, apenas ilustrativo.</div><div class="ac"><button class="p" data-r>Autorizar</button><button data-r>Recusar</button><button data-l>Dar autonomia</button></div></div>
<div id="chita"></div></div>
<div class="rot">MOMENTO</div><div class="ct" id="est"></div><div class="rot">FUNDO E TAMANHO</div><div class="ct" style="align-items:center"><button data-f="">Colorido</button><button data-f="clara">Claro</button><button data-f="escura">Escuro</button><input type="range" id="tam" min="90" max="400" value="235" aria-label="Tamanho da chita"></div></main>
<script>{motor}
const R={(R/'Resources/esqueleto.json').read_text()},I={json.dumps(pecas)};const $=s=>document.querySelector(s),nomes={{tranquila:'Tranquila',trabalhando:'IAs trabalhando',chamando:'Pedido de autorização',comemorando:'Pedido resolvido',dormindo:'Em silêncio',confusa:'Falta uma permissão'}};
let f,atual='tranquila',len=false;const alvo=$('#chita');
function criar(){{alvo.innerHTML='';f=criarFaisca(alvo,R,n=>I[n],+$('#tam').value);f.lenco=len;f.contagem=1;f.mudar(atual)}}
function ir(e,volta){{atual=e;f.mudar(e);$('#balao').classList.toggle('on',e==='chamando');pos();document.querySelectorAll('#est button').forEach(b=>b.classList.toggle('on',b.dataset.e===e));clearTimeout(ir.t);if(volta)ir.t=setTimeout(()=>ir(volta),2600)}}
function pos(){{$("#balao").style.bottom=Math.min(22+$("#tam").value*1.1+4,360)+"px"}}
for(const e in nomes){{const b=document.createElement('button');b.textContent=nomes[e];b.dataset.e=e;b.onclick=()=>ir(e);$('#est').appendChild(b)}}
const l=document.createElement('button');l.textContent='Com autonomia ligada (lenço)';l.onclick=()=>{{len=!len;l.classList.toggle('on',len);f.lenco=len;f.mudar(atual)}};$('#est').appendChild(l);
document.querySelectorAll('[data-r]').forEach(b=>b.onclick=()=>ir('comemorando','tranquila'));$('[data-l]').onclick=()=>{{if(!len)l.click();ir('comemorando','tranquila')}};
document.querySelectorAll('[data-f]').forEach(b=>b.onclick=()=>$('#mesa').className='mesa '+b.dataset.f);$('#tam').oninput=()=>{{criar();pos()}};
addEventListener('pointermove',e=>{{const r=alvo.getBoundingClientRect();if(!R.estados[atual].segueCursor)return f.olharPara(0,0);const dx=e.clientX-(r.left+r.width/2),dy=e.clientY-(r.top+r.height*.33),d=Math.hypot(dx,dy)||1,k=Math.min(1,d/160);f.olharPara(dx/d*k*11,dy/d*k*7)}});
let a=null;alvo.onpointerdown=e=>{{a={{x:e.clientX,y:e.clientY,r:parseFloat(getComputedStyle(alvo).right),b:parseFloat(getComputedStyle(alvo).bottom),m:0}};alvo.setPointerCapture(e.pointerId)}};alvo.onpointermove=e=>{{if(!a)return;const dx=e.clientX-a.x,dy=e.clientY-a.y;if(Math.hypot(dx,dy)>4)a.m=1;if(a.m){{alvo.style.right=a.r-dx+'px';alvo.style.bottom=a.b-dy+'px'}}}};alvo.onpointerup=()=>{{if(a&&!a.m&&atual!=='chamando')ir('carinho','tranquila');a=null}};
criar();ir('tranquila');</script></body></html>"""
out = R/"arte"/"previa.html"; out.write_text(html); print(len(html)//1024, "KB")
