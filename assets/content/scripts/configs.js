(() => {
  const grid = document.getElementById('config-client-grid');
  const detail = document.getElementById('config-detail-content');
  if (!grid || !detail || typeof archivedClients === 'undefined') return;

  const slug = name => name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  const configOnlyClients = [
    { name: 'Rise 7', image: 'assets/content/images/rise-7-logo.png', configOnly: true }
  ];
  const entries = [...configOnlyClients, ...archivedClients].map(client => ({ ...client, slug: slug(client.name) }));
  const selected = new URLSearchParams(location.search).get('client');
  document.getElementById('config-client-count').textContent = `${entries.length} clients`;

  const element = (tag, className, text) => {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text) node.textContent = text;
    return node;
  };

  for (const client of entries) {
    const card = element('a', 'config-client-card');
    card.href = `configs.html?client=${encodeURIComponent(client.slug)}#client-detail`;
    if (client.slug === selected) card.classList.add('is-selected');
    if (['sigma-5', 'sigma-4-11', 'zeroday', 'radium'].includes(client.slug)) card.classList.add('config-client-card-featured');
    if (client.slug === 'rise-7') card.classList.add('config-client-card-rise');
    const visual = element('span', 'config-client-visual');
    if (client.image) {
      const image = element('img');
      image.src = client.image;
      image.alt = '';
      image.loading = 'lazy';
      visual.append(image);
    } else {
      visual.append(element('span', 'config-client-letter', client.name[0]));
    }
    card.append(visual, element('strong', '', client.name), element('span', 'config-client-arrow', '↗'));
    grid.append(card);
  }

  const client = entries.find(entry => entry.slug === selected);
  if (!client) return;
  detail.replaceChildren();
  detail.append(element('p', 'eyebrow', 'CONFIGS & SCRIPTS / ' + client.name.toUpperCase()));
  const heading = element('h2', '', client.name);
  heading.id = 'config-detail-title';
  detail.append(heading);
  const configNotes = {
    'rise-7': 'Use the official Rewound config from Billionare.',
    'sigma-4-11': 'Use the official Hypixel config.',
    'exhibition': "It's shit for Rewound. Scaffold doesn't work, or maybe I'm trash at making configs.",
    'moon-3': "Can't find the file.",
    'tenacity': 'Use Fan instead.',
    'astolfo': 'Use the Rewound config with these scripts. Extract the ZIP into %appdata%/astolfo so the files land in its scripts folder.'
  };
  if (configNotes[client.slug]) {
    detail.append(element('p', 'config-detail-intro', configNotes[client.slug]));
  }

  const items = (configLibrary[client.slug] || []).filter(item =>
    item && typeof item.server === 'string' && typeof item.name === 'string' &&
    typeof item.url === 'string' && /^(https?:\/\/|archive\/configs\/)/.test(item.url)
  );
  if (!items.length) {
    const empty = element('div', 'config-empty');
    empty.append(element('span', 'config-empty-icon', '◇'));
    empty.append(element('h3', '', 'No uploads yet'));
    empty.append(element('p', '', `There are no ${client.name} configs or scripts in the archive yet. Check back when files are added.`));
    detail.append(empty);
  } else {
    const intro = element('p', 'config-detail-intro', `${items.length} ${items.length === 1 ? 'file' : 'files'} available. Choose a server below.`);
    detail.append(intro);
    const servers = [...new Set(items.map(item => item.server.trim()))];
    for (const server of servers) {
      const section = element('section', 'config-server');
      section.append(element('h3', '', server));
      const list = element('div', 'config-download-list');
      for (const item of items.filter(file => file.server.trim() === server)) {
        const row = element('div', 'config-download-row');
        const copy = element('div');
        copy.append(element('span', 'config-file-type', item.type === 'Script' ? 'SCRIPT' : 'CONFIG'));
        copy.append(element('strong', '', item.name));
        const link = element('a', 'button button-primary', 'Download ↗');
        link.href = item.url;
        if (/^https?:\/\//.test(item.url)) {
          link.target = '_blank';
          link.rel = 'noopener noreferrer';
        } else {
          link.download = '';
        }
        row.append(copy, link);
        list.append(row);
      }
      section.append(list);
      detail.append(section);
    }
  }
  if (!client.configOnly) {
    const back = element('a', 'text-link config-back', 'Get the client ↗');
    back.href = `old-clients.html#${client.slug}`;
    detail.append(back);
  }
})();
