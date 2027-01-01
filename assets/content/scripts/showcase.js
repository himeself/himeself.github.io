(() => {
  const root = document.getElementById('showcase');
  if (!root) return;
  const video = root.querySelector('video');
  const clips = [
    { file: 'interface-fixed.mp4', title: 'Interface', description: 'A closer look at the interface.' },
    { file: 'skywars.mp4', title: 'SkyWars', description: 'A look at SkyWars gameplay.' }
  ];
  const buttons = [...root.querySelectorAll('[data-showcase-index]')];
  const title = root.querySelector('#showcase-current');
  const description = root.querySelector('#showcase-description');
  const counter = root.querySelector('#showcase-counter');
  const progress = root.querySelector('#showcase-progress');
  const fullscreenSeek = root.querySelector('#showcase-fullscreen-seek');
  const seekControls = [progress, fullscreenSeek];
  const timings = [root.querySelector('#showcase-time'), root.querySelector('#showcase-fullscreen-time')];
  const fullscreenPause = root.querySelector('#showcase-fullscreen-pause');
  const toggle = root.querySelector('#showcase-toggle');
  const message = root.querySelector('#showcase-message');
  const screen = root.querySelector('.showcase-screen');
  const fullscreen = root.querySelector('#showcase-fullscreen');
  const exitFullscreen = root.querySelector('#showcase-exit-fullscreen');
  const isFullscreen = () => document.fullscreenElement === screen || document.fullscreenElement === video || video.webkitDisplayingFullscreen === true || screen.classList.contains('is-expanded');
  const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
  let index = 0;
  let loadedIndex = -1;
  let inView = false;
  let userPaused = motion.matches;
  let failed = false;
  let generation = 0;
  let scrubbing = null;

  video.muted = true;
  video.defaultMuted = true;

  function showMessage(text) {
    message.textContent = text;
    message.hidden = !text;
  }
  function updateToggle() {
    const paused = userPaused || failed;
    toggle.textContent = failed ? 'Retry' : paused ? 'Play' : 'Pause';
    toggle.setAttribute('aria-label', failed ? 'Retry showcase video' : paused ? 'Play showcase' : 'Pause showcase');
    fullscreenPause.textContent = toggle.textContent;
    fullscreenPause.setAttribute('aria-label', toggle.getAttribute('aria-label'));
  }
  function pause() {
    generation++;
    video.pause();
  }
  function load() {
    if (loadedIndex === index) return;
    pause();
    loadedIndex = index;
    failed = false;
    video.src = 'assets/content/media/showcase/' + clips[index].file;
    video.load();
  }
  function syncPlayback() {
    if ((!inView && !isFullscreen()) || document.hidden || userPaused || failed) {
      pause();
      return;
    }
    load();
    const attempt = ++generation;
    const playback = video.play();
    if (playback) playback.catch(error => {
      if (attempt !== generation || error.name === 'AbortError') return;
      userPaused = true;
      showMessage('Press Play to start the showcase.');
      updateToggle();
    });
  }
  function select(next, manual = false) {
    index = (next + clips.length) % clips.length;
    if (manual) userPaused = false;
    failed = false;
    const clip = clips[index];
    title.textContent = clip.title;
    description.textContent = clip.description;
    video.setAttribute('aria-label', clip.title + ' showcase video');
    counter.textContent = String(index + 1).padStart(2, '0') + ' / ' + String(clips.length).padStart(2, '0');
    buttons.forEach((button, i) => button.setAttribute('aria-pressed', String(i === index)));
    scrubbing = null;
    refreshSeek(true);
    showMessage('');
    // An inactive clip never keeps playing while the next clip loads.
    if (loadedIndex !== index) {
      pause();
      if (inView) load();
      else if (loadedIndex !== -1) {
        loadedIndex = -1;
        video.removeAttribute('src');
        video.load();
      }
    }
    if (userPaused && loadedIndex !== index) showMessage('Press Play to start the showcase.');
    updateToggle();
    syncPlayback();
  }

  buttons.forEach((button, i) => button.addEventListener('click', () => {
    if (i === index && !failed) {
      userPaused = false;
      showMessage('');
      updateToggle();
      syncPlayback();
    } else {
      if (failed && i === index) loadedIndex = -1;
      select(i, true);
    }
  }));
  toggle.addEventListener('click', () => {
    if (failed) {
      failed = false;
      loadedIndex = -1;
      userPaused = false;
      load();
    } else {
      userPaused = !userPaused;
    }
    if (!userPaused) showMessage('');
    updateToggle();
    syncPlayback();
  });
  video.addEventListener('ended', () => select(index + 1));
  function formatTime(seconds) {
    const sec = Math.max(0, Math.floor(seconds || 0));
    return Math.floor(sec / 60) + ':' + String(sec % 60).padStart(2, '0');
  }
  function refreshSeek(reset = false, targetTime = null) {
    if (!reset && targetTime === null && (scrubbing || video.seeking)) return;
    const duration = reset ? 0 : video.duration;
    const valid = Number.isFinite(duration) && duration > 0;
    const time = valid ? Math.min(targetTime ?? video.currentTime, duration) : 0;
    const fraction = valid ? time / duration : 0;
    seekControls.forEach(control => {
      control.disabled = !valid;
      control.value = Math.round(fraction * 1000);
      control.style.setProperty('--seek-fill', (fraction * 100) + '%');
      control.setAttribute('aria-valuetext', formatTime(time) + ' of ' + formatTime(valid ? duration : 0));
    });
    timings.forEach(label => { label.textContent = formatTime(time) + ' / ' + formatTime(valid ? duration : 0); });
  }
  seekControls.forEach(control => {
    control.addEventListener('pointerdown', () => { scrubbing = control; });
    const finish = () => {
      if (scrubbing === control) scrubbing = null;
      refreshSeek();
    };
    control.addEventListener('pointerup', finish);
    control.addEventListener('pointercancel', finish);
    control.addEventListener('change', finish);
    control.addEventListener('blur', finish);
    control.addEventListener('input', () => {
      if (!Number.isFinite(video.duration) || video.duration <= 0) return;
      const target = Math.min(video.duration, Number(control.value) / 1000 * video.duration);
      video.currentTime = target;
      refreshSeek(false, target);
    });
  });
  fullscreenPause.addEventListener('click', () => toggle.click());
  ['timeupdate', 'loadedmetadata', 'durationchange', 'seeked'].forEach(event => video.addEventListener(event, () => refreshSeek()));
  video.addEventListener('playing', () => showMessage(''));
  video.addEventListener('error', () => {
    if (loadedIndex !== index || !video.getAttribute('src')) return;
    failed = true;
    pause();
    showMessage('This video could not load. Try again or select another clip.');
    updateToggle();
  });
  function setExpanded(expanded) {
    screen.classList.toggle('is-expanded', expanded);
    document.body.classList.toggle('showcase-expanded', expanded);
    fullscreenChanged();
    if (expanded) exitFullscreen.focus();
    else fullscreen.focus();
  }
  async function toggleFullscreen() {
    if (screen.classList.contains('is-expanded')) {
      setExpanded(false);
      return;
    }
    try {
      if (document.fullscreenElement === screen || document.fullscreenElement === video) {
        await document.exitFullscreen();
        fullscreen.focus();
      } else if (video.webkitDisplayingFullscreen && video.webkitExitFullscreen) {
        video.webkitExitFullscreen();
      } else if (screen.requestFullscreen && document.fullscreenEnabled) {
        await screen.requestFullscreen();
      } else if (video.webkitEnterFullscreen) {
        video.webkitEnterFullscreen();
      } else {
        setExpanded(true);
      }
    } catch {
      // A browser that blocks the native API can still show the video edge-to-edge.
      setExpanded(true);
    }
  }
  function fullscreenChanged() {
    const active = isFullscreen();
    fullscreen.textContent = active ? 'Exit fullscreen' : 'Fullscreen';
    fullscreen.setAttribute('aria-label', active ? 'Exit fullscreen' : 'Enter fullscreen');
    syncPlayback();
  }
  fullscreen.addEventListener('click', toggleFullscreen);
  exitFullscreen.addEventListener('click', toggleFullscreen);
  document.addEventListener('fullscreenchange', fullscreenChanged);
  video.addEventListener('webkitbeginfullscreen', fullscreenChanged);
  video.addEventListener('webkitendfullscreen', fullscreenChanged);
  document.addEventListener('keydown', event => {
    if (event.key === 'Escape' && screen.classList.contains('is-expanded')) setExpanded(false);
  });
  document.addEventListener('visibilitychange', syncPlayback);
  if ('IntersectionObserver' in window) {
    new IntersectionObserver(entries => {
      inView = entries[0].isIntersecting;
      syncPlayback();
    }, { threshold: 0.01 }).observe(root.querySelector('.showcase-screen'));
  } else {
    const check = () => {
      const rect = root.querySelector('.showcase-screen').getBoundingClientRect();
      inView = rect.bottom > 0 && rect.top < window.innerHeight;
      syncPlayback();
    };
    window.addEventListener('scroll', check, { passive: true });
    window.addEventListener('resize', check);
    check();
  }
  select(0);
})();
