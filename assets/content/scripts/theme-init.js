(() => {
  const backgrounds = {
    turquoise: '#071013', midnight: '#080f1d', violet: '#100c1b',
    ember: '#17100d', sakura: '#170e17', forest: '#0a140f'
  };
  let saved;
  try { saved = localStorage.getItem('sido-theme'); } catch {}
  const theme = Object.hasOwn(backgrounds, saved) ? saved : 'turquoise';
  document.documentElement.dataset.theme = theme;
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) {
    meta.dataset.defaultColor = meta.getAttribute('content') || backgrounds.turquoise;
    if (theme !== 'turquoise') meta.setAttribute('content', backgrounds[theme]);
  }
})();
