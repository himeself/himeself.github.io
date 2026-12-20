(() => {
  const panel = document.getElementById('discord-presence');
  if (!panel) return;

  const userId = '967748086359293993';
  const status = document.getElementById('discord-status');
  const name = document.getElementById('discord-name');
  const spotify = document.getElementById('discord-spotify');
  const valorantPanel = document.getElementById('valorant-presence');
  const valorantStatus = document.getElementById('valorant-status');
  const labels = {
    online: 'Online',
    idle: 'Idle',
    dnd: 'Do not disturb',
    offline: 'Offline'
  };
  let lastUpdate = 0;
  let socket;
  let heartbeat;
  let retry;
  let attempts = 0;
  let stopped = false;

  function render(data) {
    if (!data || typeof data !== 'object') return;
    const state = Object.hasOwn(labels, data.discord_status) ? data.discord_status : 'offline';
    panel.dataset.status = state;
    status.textContent = labels[state];
    const username = data.discord_user?.username;
    name.textContent = `@${typeof username === 'string' && username ? username : 'real_sido'}`;
    const song = data.spotify?.song;
    const artist = data.spotify?.artist;
    spotify.textContent = data.listening_to_spotify && song
      ? `♫ ${song}${artist ? ` — ${artist}` : ''}`
      : 'No song playing on Spotify';
    if (valorantPanel) {
      const activities = Array.isArray(data.activities) ? data.activities : [];
      const game = activities.find(activity =>
        activity && activity.type === 0 && typeof activity.name === 'string' && /\bvalorant\b/i.test(activity.name)
      );
      const mode = game && [game.details, game.state]
        .filter(value => typeof value === 'string')
        .join(' ');
      if (state === 'offline') {
        valorantPanel.dataset.status = 'offline';
        valorantStatus.textContent = 'Offline';
      } else if (!game) {
        valorantPanel.dataset.status = 'idle';
        valorantStatus.textContent = 'Idle';
      } else {
        valorantPanel.dataset.status = 'playing';
        valorantStatus.textContent = /\bcompetitive\b/i.test(mode) ? 'Playing Competitive' : 'Playing VALORANT';
      }
    }
    lastUpdate = Date.now();
  }

  function showUnavailableIfStale() {
    if (Date.now() - lastUpdate < 120000) return;
    panel.dataset.status = 'unavailable';
    status.textContent = 'Unavailable';
    spotify.textContent = 'Could not load Discord presence';
    if (valorantPanel) {
      valorantPanel.dataset.status = 'unavailable';
      valorantStatus.textContent = 'Unavailable';
    }
  }

  async function refresh() {
    try {
      const response = await fetch(`https://api.lanyard.rest/v1/users/${userId}`, { cache: 'no-store' });
      if (!response.ok) throw new Error('Presence request failed');
      const payload = await response.json();
      if (!payload.success || !payload.data) throw new Error('Presence unavailable');
      render(payload.data);
    } catch {
      showUnavailableIfStale();
    }
  }

  function connect() {
    if (stopped || !('WebSocket' in window)) return;
    let ws;
    try {
      ws = new WebSocket('wss://api.lanyard.rest/socket');
      socket = ws;
    } catch {
      scheduleReconnect();
      return;
    }
    ws.addEventListener('message', event => {
      let packet;
      try { packet = JSON.parse(event.data); } catch { return; }
      if (packet.op === 1) {
        const interval = Math.max(5000, Number(packet.d?.heartbeat_interval) || 30000);
        clearInterval(heartbeat);
        heartbeat = setInterval(() => {
          if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ op: 3 }));
        }, interval);
        ws.send(JSON.stringify({ op: 2, d: { subscribe_to_id: userId } }));
      } else if (packet.op === 0 && (packet.t === 'INIT_STATE' || packet.t === 'PRESENCE_UPDATE')) {
        attempts = 0;
        render(packet.d);
      }
    });
    ws.addEventListener('close', () => {
      clearInterval(heartbeat);
      if (!stopped) scheduleReconnect();
    });
    ws.addEventListener('error', () => ws.close());
  }

  function scheduleReconnect() {
    clearTimeout(retry);
    const delay = Math.min(30000, 1500 * 2 ** Math.min(attempts++, 5));
    retry = setTimeout(connect, delay);
  }

  refresh();
  connect();
  const poll = setInterval(refresh, 60000);
  window.addEventListener('pagehide', () => {
    stopped = true;
    clearInterval(poll);
    clearInterval(heartbeat);
    clearTimeout(retry);
    socket?.close();
  });
})();
