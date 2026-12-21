// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Service worker da extensão de navegador (Camada 4): agrega todas as abas
// abertas de Claude, ChatGPT e Manus, envia para 127.0.0.1:47831 e executa
// cliques remotos de Autorizar / Recusar / Focar mesmo em segundo plano.
// ============================================================================

const ENDPOINT = "http://127.0.0.1:47831";
const SITES = [
  { ia: "claude", hosts: ["claude.ai", "claude.com"] },
  { ia: "gpt", hosts: ["chatgpt.com", "chat.openai.com"] },
  { ia: "manus", hosts: ["manus.im", "manus.ai"] },
];

const abasEstado = new Map();
const consumosPendentes = {};
let ultimoStatus = { conectada: false, erro: "Cole o token da Faísca para conectar.", abas: 0, hora: 0 };

function iaPorURL(urlStr) {
  try {
    const h = new URL(urlStr).hostname.toLowerCase();
    for (const s of SITES) {
      if (s.hosts.some((d) => h === d || h.endsWith("." + d))) return s.ia;
    }
  } catch (_) {}
  return null;
}

async function obterToken() {
  const { faiscaToken } = await chrome.storage.local.get("faiscaToken");
  return (faiscaToken || "").trim();
}

chrome.runtime.onMessage.addListener((msg, sender, sendResponse) => {
  if (!msg || typeof msg !== "object") return;

  if (msg.tipo === "estadoAba" && sender.tab && sender.tab.id != null) {
    const ia = iaPorURL(sender.tab.url || msg.url || "");
    if (!ia) return;
    abasEstado.set(sender.tab.id, {
      tabId: sender.tab.id,
      ia,
      url: sender.tab.url || msg.url || "",
      titulo: (msg.titulo || sender.tab.title || ia).slice(0, 70),
      estado: msg.estado || "parada",
      textoPedido: (msg.textoPedido || "").slice(0, 320),
      respostas: Array.isArray(msg.respostas) ? msg.respostas.slice(0, 6) : [],
      podeAutorizar: !!msg.podeAutorizar,
      podeRecusar: !!msg.podeRecusar,
      atualizada: Date.now(),
    });
    if (msg.consumo && typeof msg.consumo === "object") {
      consumosPendentes[ia] = msg.consumo;
    }
    sincronizarAgora();
    sendResponse({ ok: true });
    return;
  }

  if (msg.tipo === "statusPopup") {
    sendResponse({ ...ultimoStatus, abasDetalhe: Array.from(abasEstado.values()) });
    return;
  }

  if (msg.tipo === "testarConexao") {
    testarConexao(msg.token).then(sendResponse);
    return true;
  }
});

chrome.tabs.onRemoved.addListener((tabId) => {
  if (abasEstado.delete(tabId)) sincronizarAgora();
});

async function testarConexao(tokenInformado) {
  const token = (tokenInformado || (await obterToken())).trim();
  if (!token) return { ok: false, erro: "Token vazio." };
  try {
    const r = await fetch(`${ENDPOINT}/status`, {
      method: "GET",
      headers: { "X-Faisca-Token": token },
    });
    if (!r.ok) return { ok: false, erro: r.status === 401 ? "Token incorreto." : `HTTP ${r.status}` };
    const j = await r.json();
    ultimoStatus = { conectada: true, erro: "", abas: abasEstado.size, hora: Date.now(), versao: j.versao || "" };
    sincronizarAgora();
    return { ok: true, versao: j.versao || "" };
  } catch (e) {
    return { ok: false, erro: "A Faísca não está aberta neste Mac." };
  }
}

let sincronizando = false;
async function sincronizarAgora() {
  if (sincronizando) return;
  const token = await obterToken();
  if (!token) {
    ultimoStatus = { conectada: false, erro: "Cole o token da Faísca.", abas: abasEstado.size, hora: Date.now() };
    return;
  }
  sincronizando = true;
  try {
    // Garante que abas já fechadas não fiquem presas no mapa.
    const todas = await chrome.tabs.query({});
    const abertas = new Set(todas.map((t) => t.id));
    for (const id of abasEstado.keys()) {
      if (!abertas.has(id)) abasEstado.delete(id);
    }
    // Inclui abas abertas das IAs mesmo que ainda estejam recém-carregadas.
    for (const t of todas) {
      const ia = iaPorURL(t.url || "");
      if (ia && t.id != null && !abasEstado.has(t.id)) {
        abasEstado.set(t.id, {
          tabId: t.id,
          ia,
          url: t.url || "",
          titulo: (t.title || ia).slice(0, 70),
          estado: "parada",
          textoPedido: "",
          respostas: [],
          podeAutorizar: false,
          podeRecusar: false,
          atualizada: Date.now(),
        });
      }
    }

    const payload = { abas: Array.from(abasEstado.values()) };
    if (Object.keys(consumosPendentes).length > 0) {
      payload.consumos = { ...consumosPendentes };
      for (const k of Object.keys(consumosPendentes)) delete consumosPendentes[k];
    }

    const resp = await fetch(`${ENDPOINT}/estado`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Faisca-Token": token,
      },
      body: JSON.stringify(payload),
    });
    if (!resp.ok) {
      ultimoStatus = {
        conectada: false,
        erro: resp.status === 401 ? "Token inválido (copie de novo em Ajustes → Conexões)." : `Erro HTTP ${resp.status}`,
        abas: abasEstado.size,
        hora: Date.now(),
      };
      return;
    }
    const data = await resp.json();
    ultimoStatus = { conectada: true, erro: "", abas: abasEstado.size, hora: Date.now() };
    if (Array.isArray(data.comandos)) {
      for (const cmd of data.comandos) await executarComando(cmd);
    }
  } catch (_) {
    ultimoStatus = { conectada: false, erro: "Aguardando a Faísca abrir no Mac.", abas: abasEstado.size, hora: Date.now() };
  } finally {
    sincronizando = false;
  }
}

async function executarComando(cmd) {
  if (!cmd || cmd.tabId == null) return;
  try {
    if (cmd.acao === "focus") {
      const tab = await chrome.tabs.update(cmd.tabId, { active: true });
      if (tab && tab.windowId != null) await chrome.windows.update(tab.windowId, { focused: true });
      return;
    }
    if (cmd.acao === "allow" || cmd.acao === "deny") {
      await chrome.tabs.sendMessage(cmd.tabId, { tipo: "comandoRemoto", acao: cmd.acao });
    }
  } catch (_) {}
}

chrome.alarms.create("faisca-pulso", { periodInMinutes: 0.5 });
chrome.alarms.onAlarm.addListener((a) => {
  if (a.name === "faisca-pulso") sincronizarAgora();
});
setInterval(sincronizarAgora, 2500);
sincronizarAgora();
