(() => {
  document.querySelectorAll('#year').forEach(node => { node.textContent = new Date().getFullYear(); });

  const themes = [
    { id: 'turquoise', label: 'Original turquoise', swatch: '#76d9d4', background: '#071013' },
    { id: 'midnight', label: 'Midnight blue', swatch: '#83baff', background: '#080f1d' },
    { id: 'violet', label: 'Ultraviolet', swatch: '#c5a0ff', background: '#100c1b' },
    { id: 'ember', label: 'Ember', swatch: '#ffad79', background: '#17100d' },
    { id: 'sakura', label: 'Sakura', swatch: '#ffa9d1', background: '#170e17' },
    { id: 'forest', label: 'Forest', swatch: '#9cdda5', background: '#0a140f' }
  ];
  const themeButton = document.getElementById('theme-toggle');
  if (themeButton) {
    const control = themeButton.closest('.theme-control');
    const menu = document.createElement('div');
    menu.id = 'theme-menu';
    menu.className = 'theme-menu';
    menu.hidden = true;
    menu.setAttribute('role', 'group');
    menu.setAttribute('aria-label', 'Color themes');
    const heading = document.createElement('p');
    heading.className = 'theme-menu-heading';
    heading.textContent = 'CHOOSE A THEME';
    menu.append(heading);
    const options = document.createElement('div');
    options.className = 'theme-options';
    for (const theme of themes) {
      const option = document.createElement('button');
      option.type = 'button';
      option.className = 'theme-option';
      option.dataset.themeChoice = theme.id;
      const swatch = document.createElement('span');
      swatch.className = 'theme-swatch';
      swatch.style.background = `linear-gradient(135deg, ${theme.background} 45%, ${theme.swatch} 45%)`;
      swatch.setAttribute('aria-hidden', 'true');
      const label = document.createElement('span');
      label.textContent = theme.label;
      const check = document.createElement('span');
      check.className = 'theme-check';
      check.textContent = '✓';
      check.setAttribute('aria-hidden', 'true');
      option.append(swatch, label, check);
      option.addEventListener('click', () => {
        setTheme(theme.id);
        closeMenu();
        themeButton.focus();
      });
      options.append(option);
    }
    menu.append(options);
    control.append(menu);
    themeButton.setAttribute('aria-haspopup', 'true');
    themeButton.setAttribute('aria-controls', 'theme-menu');

    function setTheme(id) {
      const theme = themes.find(item => item.id === id) || themes[0];
      document.documentElement.dataset.theme = theme.id;
      const meta = document.querySelector('meta[name="theme-color"]');
      meta?.setAttribute('content', theme.id === 'turquoise' ? meta.dataset.defaultColor || theme.background : theme.background);
      themeButton.title = `Color theme: ${theme.label}`;
      for (const option of options.children) {
        option.setAttribute('aria-pressed', String(option.dataset.themeChoice === theme.id));
      }
      try { localStorage.setItem('sido-theme', theme.id); } catch {}
    }
    function closeMenu() {
      menu.hidden = true;
      themeButton.setAttribute('aria-expanded', 'false');
    }
    themeButton.addEventListener('click', () => {
      menu.hidden = !menu.hidden;
      themeButton.setAttribute('aria-expanded', String(!menu.hidden));
      if (!menu.hidden) options.querySelector('[aria-pressed="true"]')?.focus();
    });
    menu.addEventListener('keydown', event => {
      if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return;
      const buttons = [...options.querySelectorAll('button')];
      const index = buttons.indexOf(document.activeElement);
      buttons[(index + (event.key === 'ArrowDown' ? 1 : -1) + buttons.length) % buttons.length].focus();
      event.preventDefault();
    });
    document.addEventListener('pointerdown', event => {
      if (!menu.hidden && !control.contains(event.target)) closeMenu();
    });
    document.addEventListener('keydown', event => {
      if (event.key === 'Escape' && !menu.hidden) {
        closeMenu();
        themeButton.focus();
      }
    });
    setTheme(document.documentElement.dataset.theme);
    closeMenu();
  }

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
