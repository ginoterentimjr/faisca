// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Content script (Camada 4): monitora o DOM real das páginas de Claude Web,
// ChatGPT e Manus mesmo quando a aba está em segundo plano, coleta consumo do
// plano pela sessão já autenticada e executa Autorizar/Recusar seguro.
// ============================================================================

(() => {
  const host = location.hostname.toLowerCase();
  const ia = host.includes("claude")
    ? "claude"
    : host.includes("chatgpt") || host.includes("openai")
      ? "gpt"
      : host.includes("manus")
        ? "manus"
        : null;
  if (!ia) return;

  const RE_PARAR = /^(stop|stop generating|stop response|stop streaming|parar|parar resposta|parar de gerar|interromper|interromper resposta)$/i;
  const RE_AMPLO = /(always allow|allow always|sempre permitir|permitir sempre|allow for this chat|permitir nesta conversa|allow for all)/i;
  const RE_PERMITIR = /^(allow|allow once|allow this once|permitir|permitir uma vez|permitir desta vez|autorizar|aprovar|approve|confirm|confirmar|accept|aceitar|continue|continuar|run|executar|proceed|yes|sim|yes,? allow( once)?|sim,? permitir( uma vez)?)$/i;
  const RE_RECUSAR = /^(deny|reject|decline|cancel|cancelar|recusar|negar|don['’]?t allow|não permitir|nao permitir|dismiss|skip|pular|no|não|nao)$/i;

  let ultimoEstado = "parada";
  let ultimoEnvio = "";
  let ultimoConsumoMs = 0;

  function visivel(el) {
    if (!el) return false;
    const style = window.getComputedStyle(el);
    if (style.display === "none" || style.visibility === "hidden" || style.opacity === "0") return false;
    return true;
  }

  function rotulo(el) {
    return ((el.innerText || el.textContent || el.getAttribute("aria-label") || el.getAttribute("title") || "").replace(/\s+/g, " ").trim());
  }

  function tituloConversa() {
    const generico = (s) => !s || /^(claude|claude web|chatgpt|manus|new chat|nova conversa|untitled)$/i.test(s);
    if (ia === "claude") {
      const seletores = ['[data-testid="chat-title-button"]', 'header [data-testid*="title"]', 'nav a[aria-current="page"]'];
      for (const sel of seletores) {
        const el = document.querySelector(sel);
        if (el && visivel(el)) {
          const r = rotulo(el);
          if (r && r.length <= 90 && !generico(r)) return r;
        }
      }
    }
    const t = (document.title || "").replace(/\s*[-—|·]\s*(Claude|ChatGPT|Manus).*$/i, "").trim();
    return t || (ia === "claude" ? "Claude Web" : ia === "gpt" ? "ChatGPT" : "Manus");
  }

  function encontrarBotaoParar() {
    const botoes = document.querySelectorAll('button, [role="button"]');
    for (const b of botoes) {
      if (!visivel(b)) continue;
      const r = rotulo(b);
      const aria = (b.getAttribute("aria-label") || "").trim();
      const dt = (b.getAttribute("data-testid") || "").toLowerCase();
      if (dt.includes("stop") || RE_PARAR.test(r) || RE_PARAR.test(aria)) {
        if (!/(record|grav|dictat|ditad|shar|compartilh)/i.test(r + " " + aria)) return b;
      }
    }
    return null;
  }

  function encontrarPedido() {
    const candidatos = Array.from(document.querySelectorAll('[role="dialog"], [role="alertdialog"], form, section, [class*="modal"], [class*="permission"], [class*="approval"], [class*="confirm"]'));
    // Também inclui o corpo principal caso o cartão de permissão apareça inline no chat.
    candidatos.push(document.body);

    for (const box of candidatos) {
      const botoes = Array.from(box.querySelectorAll('button, [role="button"]')).filter(visivel);
      if (botoes.length < 2 || botoes.length > 20) continue;
      let btnAllow = null;
      let btnDeny = null;
      const nomes = [];
      for (const b of botoes) {
        const r = rotulo(b);
        if (!r || r.length > 50) continue;
        if (RE_AMPLO.test(r)) {
          nomes.push(r);
          continue; // Nunca clica automaticamente em "Always allow" / "Sempre permitir".
        }
        if (RE_PERMITIR.test(r)) {
          if (!btnAllow || /once|uma vez/i.test(r)) btnAllow = b;
          nomes.push(r);
        } else if (RE_RECUSAR.test(r)) {
          if (!btnDeny) btnDeny = b;
          nomes.push(r);
        }
      }
      if (btnAllow && btnDeny) {
        // Garante proximidade DOM para não confundir botões soltos da página inteira.
        if (box === document.body) {
          let pai = btnAllow.parentElement;
          let perto = false;
          for (let i = 0; i < 4 && pai; i++) {
            if (pai.contains(btnDeny)) { perto = true; break; }
            pai = pai.parentElement;
          }
          if (!perto) continue;
        }
        const alvoTexto = box === document.body ? (btnAllow.closest("div, section, form") || btnAllow.parentElement?.parentElement) : box;
        const bruto = (alvoTexto?.innerText || "").replace(/\s+/g, " ").trim();
        const texto = bruto.slice(0, 320);
        if (texto.length >= 8) {
          return { texto, respostas: nomes.slice(0, 5), btnAllow, btnDeny };
        }
      }
    }
    return null;
  }

  async function coletarConsumoSeHora() {
    const agora = Date.now();
    if (agora - ultimoConsumoMs < 300_000) return null; // Máximo 1 vez a cada 5 minutos.
    ultimoConsumoMs = agora;

    try {
      if (ia === "claude") {
        const rOrg = await fetch("/api/organizations", { credentials: "include" });
        if (!rOrg.ok) return null;
        const orgs = await rOrg.json();
        const orgId = Array.isArray(orgs) && orgs[0] ? (orgs[0].uuid || orgs[0].id) : null;
        if (!orgId) return null;
        const rUso = await fetch(`/api/organizations/${orgId}/usage`, { credentials: "include" });
        if (!rUso.ok) return null;
        const uso = await rUso.json();
        try {
          const rExtra = await fetch(`/api/organizations/${orgId}/overage_spend_limit`, { credentials: "include" });
          if (rExtra.ok) {
            const extra = await rExtra.json();
            if (extra && typeof extra === "object") uso.extra_usage = extra;
          }
        } catch (_) {}
        return uso;
      }
    } catch (_) {}
    return null;
  }

  async function inspecionar(forcar = false) {
    const pedido = encontrarPedido();
    const streamingClaude = ia === "claude" && !!document.querySelector('[data-is-streaming="true"]');
    const rodando = !!encontrarBotaoParar() || streamingClaude;
    let estado = "parada";
    if (pedido) {
      estado = "pedido";
    } else if (rodando) {
      estado = "trabalhando";
    } else if (ultimoEstado === "trabalhando") {
      estado = "concluida";
    }

    const consumo = await coletarConsumoSeHora();
    const msg = {
      tipo: "estadoAba",
      url: location.href,
      titulo: tituloConversa(),
      estado,
      textoPedido: pedido ? pedido.texto : "",
      respostas: pedido ? pedido.respostas : [],
      podeAutorizar: !!pedido?.btnAllow,
      podeRecusar: !!pedido?.btnDeny,
      consumo: consumo || undefined,
    };

    const assinatura = JSON.stringify({ ...msg, consumo: !!consumo });
    if (forcar || assinatura !== ultimoEnvio || consumo) {
      ultimoEnvio = assinatura;
      ultimoEstado = estado;
      try { chrome.runtime.sendMessage(msg); } catch (_) {}
    }
  }

  chrome.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
    if (!msg || msg.tipo !== "comandoRemoto") return;
    const pedido = encontrarPedido();
    if (!pedido) {
      sendResponse({ ok: false, erro: "nenhum_pedido" });
      return;
    }
    const alvo = msg.acao === "allow" ? pedido.btnAllow : msg.acao === "deny" ? pedido.btnDeny : null;
    if (alvo && !RE_AMPLO.test(rotulo(alvo))) {
      alvo.click();
      setTimeout(() => inspecionar(true), 400);
      sendResponse({ ok: true });
    } else {
      sendResponse({ ok: false, erro: "botao_indisponivel" });
    }
  });

  const obs = new MutationObserver(() => inspecionar(false));
  obs.observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ["aria-label", "disabled", "class", "data-is-streaming"] });
  setInterval(() => inspecionar(false), 3000);
  setTimeout(() => inspecionar(true), 1200);
})();
