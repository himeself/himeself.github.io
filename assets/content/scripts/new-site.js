(() => {
  document.querySelectorAll('#year').forEach(node => { node.textContent = new Date().getFullYear(); });

  const palettes = [
    { name: 'turquoise', color: '#76d9d4' },
    { name: 'ice', color: '#8ae3f3' },
    { name: 'sea glass', color: '#a1f0e7' }
  ];
  const accentButton = document.getElementById('accent-toggle');
  let paletteIndex = 0;
  try { paletteIndex = Math.max(0, palettes.findIndex(item => item.name === localStorage.getItem('sido-accent-teal'))); } catch {}
  function setPalette() {
    const palette = palettes[paletteIndex];
    document.documentElement.style.setProperty('--lime', palette.color);
    document.documentElement.style.setProperty('--accent', palette.color);
    if (accentButton) accentButton.title = `Accent: ${palette.name}. Click to change`;
  }
  setPalette();
  accentButton?.addEventListener('click', () => {
    paletteIndex = (paletteIndex + 1) % palettes.length;
    setPalette();
    try { localStorage.setItem('sido-accent-teal', palettes[paletteIndex].name); } catch {}
  });

  const time = document.getElementById('clock-time');
  const date = document.getElementById('clock-date');
  if (time && date) {
    function updateClock() {
      const now = new Date();
      time.textContent = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
      date.textContent = now.toLocaleDateString([], { month: 'short', day: 'numeric' }).toUpperCase();
    }
    updateClock();
    setInterval(updateClock, 30000);
  }

  const motd = document.getElementById('motd');
  if (motd) fetch('assets/content/misc/motd.txt').then(response => response.ok ? response.text() : '').then(text => {
    const lines = text.split(/\r?\n/).map(line => line.trim()).filter(line => line.length && line.length < 150);
    if (lines.length) motd.textContent = lines[Math.floor(Math.random() * lines.length)];
  }).catch(() => {});

})();
