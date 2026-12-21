const tokenEl = document.getElementById("token");
const salvarEl = document.getElementById("salvar");
const statusEl = document.getElementById("status");
const abasEl = document.getElementById("abas");

function mostrarStatus(st) {
  if (!st) return;
  statusEl.className = "status " + (st.conectada ? "ok" : "erro");
  statusEl.textContent = st.conectada
    ? `Conectada à Faísca (${st.abas || 0} aba(s) de IA acompanhada(s)).`
    : (st.erro || "Desconectada.");
  abasEl.innerHTML = "";
  for (const a of st.abasDetalhe || []) {
    const li = document.createElement("li");
    li.textContent = `${a.ia.toUpperCase()} — ${a.titulo} (${a.estado})`;
    abasEl.appendChild(li);
  }
}

chrome.storage.local.get("faiscaToken", ({ faiscaToken }) => {
  if (faiscaToken) tokenEl.value = faiscaToken;
  chrome.runtime.sendMessage({ tipo: "statusPopup" }, mostrarStatus);
});

salvarEl.addEventListener("click", async () => {
  const token = tokenEl.value.trim();
  await chrome.storage.local.set({ faiscaToken: token });
  statusEl.className = "status";
  statusEl.textContent = "Conectando…";
  chrome.runtime.sendMessage({ tipo: "testarConexao", token }, (res) => {
    if (res && res.ok) {
      mostrarStatus({ conectada: true, abas: 0 });
      setTimeout(() => chrome.runtime.sendMessage({ tipo: "statusPopup" }, mostrarStatus), 500);
    } else {
      mostrarStatus({ conectada: false, erro: (res && res.erro) || "Não foi possível conectar." });
    }
  });
});
