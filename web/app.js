(function () {
  const cfg = window.FUN_MILITIA_CONFIG || {};
  const params = new URLSearchParams(window.location.search);
  const initialApi = params.get("api") || localStorage.getItem("fm_api_url") || cfg.apiBaseUrl || "http://localhost:8080";

  let apiBase = initialApi.replace(/\/+$/, "");
  let activeMode = "ffa";

  const statusPill = document.getElementById("status-pill");
  const apiInput = document.getElementById("api-input");
  const wsHint = document.getElementById("ws-hint");
  const repoLink = document.getElementById("repo-link");

  const statRooms = document.getElementById("stat-rooms");
  const statPlayers = document.getElementById("stat-players");
  const statDb = document.getElementById("stat-db");
  const statUptime = document.getElementById("stat-uptime");

  const roomsCount = document.getElementById("rooms-count");
  const roomsBody = document.getElementById("rooms-body");
  const leaderboardBody = document.getElementById("leaderboard-body");
  const matchesBody = document.getElementById("matches-body");

  apiInput.value = apiBase;
  if (cfg.githubRepo) {
    repoLink.href = cfg.githubRepo;
  }

  function escapeHtml(text) {
    const div = document.createElement("div");
    div.textContent = text == null ? "" : String(text);
    return div.innerHTML;
  }

  function updateWsHint() {
    const wsUrl = apiBase.replace(/^https:\/\//i, "wss://").replace(/^http:\/\//i, "ws://") + "/ws";
    wsHint.textContent = "WebSocket endpoint: " + wsUrl;
  }

  function formatDuration(sec) {
    const s = Number(sec || 0);
    if (s < 60) return s + "s";
    if (s < 3600) return Math.floor(s / 60) + "m";
    return Math.floor(s / 3600) + "h " + Math.floor((s % 3600) / 60) + "m";
  }

  async function fetchJson(path) {
    const res = await fetch(apiBase + path, { headers: { Accept: "application/json" } });
    if (!res.ok) throw new Error("HTTP " + res.status);
    return res.json();
  }

  async function refreshAll() {
    updateWsHint();
    try {
      const [health, roomsData, lbData, matchesData] = await Promise.all([
        fetchJson("/api/health"),
        fetchJson("/api/rooms"),
        fetchJson("/api/leaderboard?mode=" + encodeURIComponent(activeMode) + "&limit=15"),
        fetchJson("/api/matches?limit=10")
      ]);

      statusPill.className = "pill pill-online";
      statusPill.textContent = "Server Online";

      statRooms.textContent = String(health.totalRooms ?? 0);
      statPlayers.textContent = String(health.totalClients ?? 0);
      statDb.textContent = health.dbConnected ? "Connected" : "Memory";
      statUptime.textContent = formatDuration(health.uptimeSeconds);

      const rooms = roomsData.rooms || [];
      roomsCount.textContent = rooms.length + " open";
      if (rooms.length === 0) {
        roomsBody.innerHTML = '<tr><td colspan="5" class="muted">No public rooms currently open. Launch Fun Militia on Android or click Battle to start one!</td></tr>';
      } else {
        roomsBody.innerHTML = rooms.map((r) => `
          <tr>
            <td><span class="code-badge">${escapeHtml(r.code)}</span></td>
            <td>${escapeHtml(String(r.mapId || "").toUpperCase())}</td>
            <td>${escapeHtml(String(r.mode || "").toUpperCase())}</td>
            <td>${escapeHtml(r.players)} / ${escapeHtml(r.maxPlayers)}</td>
            <td>${escapeHtml(r.status)}</td>
          </tr>
        `).join("");
      }

      const entries = lbData.entries || [];
      if (entries.length === 0) {
        leaderboardBody.innerHTML = '<tr><td colspan="6" class="muted">No ranked matches recorded yet for ' + escapeHtml(activeMode.toUpperCase()) + '.</td></tr>';
      } else {
        leaderboardBody.innerHTML = entries.map((e, i) => `
          <tr>
            <td>#${i + 1}</td>
            <td>${escapeHtml(e.displayName || e.username)}</td>
            <td>${escapeHtml(e.level || 1)}</td>
            <td>${escapeHtml(e.kills || 0)}</td>
            <td>${escapeHtml(e.deaths || 0)}</td>
            <td>${escapeHtml(e.wins || 0)}</td>
          </tr>
        `).join("");
      }

      const matches = matchesData.matches || [];
      if (matches.length === 0) {
        matchesBody.innerHTML = '<tr><td colspan="5" class="muted">No completed matches recorded yet.</td></tr>';
      } else {
        matchesBody.innerHTML = matches.map((m) => `
          <tr>
            <td><span class="code-badge">${escapeHtml(m.roomCode || "—")}</span></td>
            <td>${escapeHtml(String(m.mapId || "").toUpperCase())}</td>
            <td>${escapeHtml(String(m.mode || "").toUpperCase())}</td>
            <td>${escapeHtml(m.playerCount || 0)}</td>
            <td>${escapeHtml(m.winnerName || "Match Completed")}</td>
          </tr>
        `).join("");
      }
    } catch (err) {
      statusPill.className = "pill pill-offline";
      statusPill.textContent = "Server Offline / Unreachable";
      statRooms.textContent = "—";
      statPlayers.textContent = "—";
      statDb.textContent = "—";
      statUptime.textContent = "—";
    }
  }

  document.getElementById("btn-connect-api").addEventListener("click", () => {
    const val = apiInput.value.trim().replace(/\/+$/, "");
    if (!val) return;
    apiBase = val;
    localStorage.setItem("fm_api_url", apiBase);
    refreshAll();
  });

  document.getElementById("btn-refresh").addEventListener("click", refreshAll);

  document.getElementById("mode-tabs").addEventListener("click", (ev) => {
    const btn = ev.target.closest("button[data-mode]");
    if (!btn) return;
    activeMode = btn.dataset.mode;
    document.querySelectorAll("#mode-tabs .tab").forEach((el) => el.classList.remove("active"));
    btn.classList.add("active");
    refreshAll();
  });

  refreshAll();
  setInterval(refreshAll, 15000);
})();
