// Motor da prévia: monta as peças e anima com a mesma tabela usada pelo app.
export function criarFaisca(alvo, R, img, tam) {
  const [W, H] = R.tela, k = tam / W, el = {}, filhos = [];
  const raiz = document.createElement('div');
  raiz.style.cssText = `position:relative;width:${W*k}px;height:${H*k}px`;
  const palco = document.createElement('div');
  palco.style.cssText = `position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:0 0;transform:scale(${k})`;
  raiz.appendChild(palco); alvo.appendChild(raiz);
  for (const n of R.nos) {
    const d = document.createElement('div');
    d.style.cssText = `position:absolute;left:0;top:0;width:${W}px;height:${H}px;transform-origin:${n.pivo[0]}px ${n.pivo[1]}px;display:${n.visivel ? 'block' : 'none'}`;
    if (n.imagem) { const i = new Image(); i.src = img(n.imagem); const [x, y, w, h] = n.caixa; i.style.cssText = `position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px`; i.draggable = false; d.appendChild(i); d.img = i; if (n.filme) { d.filme = n.filme.map(q => { const z = new Image(); z.src = img(q); return z.src; }); d.ritmo = n.ritmo; } }
    if (n.mascara) { const [x, y, w, h] = n.mascaraCaixa, z = document.createElement('div'); d.style.left = '-30px'; d.style.top = '-50px'; d.style.width = '460px'; d.style.height = '500px'; d.style.transformOrigin = `${n.pivo[0] + 30}px ${n.pivo[1] + 50}px`;
      d.style.webkitMask = `url(${img(n.mascara)}) ${x + 30}px ${y + 50}px / ${w}px ${h}px no-repeat`; z.style.cssText = `position:absolute;left:30px;top:50px;width:${W}px;height:${H}px`; d.appendChild(z); d.dentro = z; }
    (n.pai ? el[n.pai].dentro || el[n.pai] : palco).appendChild(d); el[n.id] = d;
  }
  const c = document.createElement('canvas'), [lx, ly, lw, lh] = R.lcdCaixa, [px, py] = R.lcdPontos;
  c.width = lw * 4; c.height = lh * 4; c.style.cssText = `position:absolute;left:${lx}px;top:${ly}px;width:${lw}px;height:${lh}px`; el.lcd.appendChild(c);
  const g = c.getContext('2d'); let anims = [], tmr, f = { estado: null, contagem: 1, lenco: false, el, raiz };
  const pinta = (m) => { g.clearRect(0, 0, c.width, c.height); const s = c.width / px; for (let j = 0; j < py; j++) for (let i = 0; i < px; i++) { g.fillStyle = m[j][i] === '#' ? '#2A211C' : 'rgba(42,33,28,.06)'; g.fillRect(i*s + .8, j*s + .8, s - 1.6, s - 1.6); } };
  const numero = (n) => { const t = n > 9 ? '9+' : n + '!', m = Array.from({ length: py }, () => Array(px).fill('.')); let x = n > 9 ? 2 : 4; for (const ch of t) { const d = R.digitos[ch]; d.forEach((l, j) => [...l].forEach((v, i) => { if (v === '#') m[1 + j][x + i] = '#'; })); x += d[0].length + 2; } return m.map(l => l.join('')); };
  const P = { x: v => ({ translate: `${v}px 0`, composite: 'add' }), rotacao: v => ({ rotate: `${v}deg` }), opacidade: v => ({ opacity: v }) };
  f.mudar = (nome) => {
    const E = R.estados[nome]; f.estado = nome; anims.forEach(a => a.cancel()); anims = []; clearInterval(tmr);
    for (const n of R.nos) if (!n.visivel) el[n.id].style.display = (E.mostra.includes(n.id) || (n.id === 'lenco' && f.lenco && !f.bandana) || (n.id.startsWith('bandana') && f.bandana)) ? 'block' : 'none';
    el.gola.style.display = f.lenco && !f.bandana ? 'none' : 'block';
    el.olhos.img.src = img(E.olhos);
    const porNo = {};
    for (const t of E.trilhas.concat(R.lenco)) {
      const e = el[t.no], cv = t.curva === 'linear' ? 'linear' : 'ease-in-out';
      let q;
      if (t.prop === 'y') q = v => ({ translate: `0 ${v}px`, composite: 'add' });
      else if (t.prop === 'escalaX' || t.prop === 'escalaY') { (porNo[t.no] ||= {})[t.prop] = t; continue; }
      else q = P[t.prop];
      anims.push(e.animate(t.valores.map((v, i) => ({ ...q(v), offset: t.tempos[i], easing: cv })), { duration: t.dur * 1000, iterations: Infinity, delay: t.atraso * 1000, fill: 'backwards' }));
    }
    for (const n in porNo) { let { escalaX: X, escalaY: Y } = porNo[n];
      if (X && Y && X.dur === Y.dur) {   // cada eixo tem os seus instantes: a prévia os soma
        const em = (T, q) => { let i = 0; while (i < T.tempos.length - 2 && T.tempos[i + 1] < q) i++; const f = Math.min(1, Math.max(0, (q - T.tempos[i]) / (T.tempos[i + 1] - T.tempos[i] || 1))); return T.valores[i] + (T.valores[i + 1] - T.valores[i]) * f; };
        const ts = [...new Set([...X.tempos, ...Y.tempos])].sort((a, b) => a - b), nx = { ...X, tempos: ts, valores: ts.map(q => em(X, q)) }; Y = { ...Y, tempos: ts, valores: ts.map(q => em(Y, q)) }; X = nx; }
      const b = Y || X; anims.push(el[n].animate(b.valores.map((v, i) => ({ scale: X && Y ? `${X.valores[i]} ${Y.valores[i]}` : X ? `${v} 1` : `1 ${v}`, offset: b.tempos[i], easing: b.curva === 'linear' ? 'linear' : 'ease-in-out' })), { duration: b.dur * 1000, iterations: Infinity, delay: b.atraso * 1000, fill: 'backwards' })); }
    const q = E.lcd === 'contagem' ? [numero(f.contagem), Array(py).fill('.'.repeat(px))] : R.lcd[E.lcd]; let i = 0; pinta(q[0]);
    if (q.length > 1) tmr = setInterval(() => { i++; pinta(E.lcd === "contagem" ? q[i % 4 === 3 ? 1 : 0] : q[i % q.length]); }, E.lcd === "contagem" ? 280 : 650);
  };
  f.olharPara = (dx, dy) => { el.olhar.style.transition = 'translate .18s ease-out'; el.olhar.style.translate = `${dx}px ${dy}px`; };
  f.congelar = (seg) => { for (const n of R.nos) if (n.filme) el[n.id].img.src = el[n.id].filme[Math.floor(seg * n.ritmo) % n.filme.length]; anims.forEach(a => { a.pause(); a.currentTime = seg * 1000; }); for (const [i, o] of R.estados[f.estado].expressoes || []) if (seg >= i) el.olhos.img.src = img(o); };
  f.mudar('tranquila'); return f;
}
