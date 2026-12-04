import { mochi, setColor } from './mochi.js';

const $ = s => document.querySelector(s);
const $$ = s => [...document.querySelectorAll(s)];
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;

const minis = new Map($$('.mochi').map(el => [el, mochi(el)]));

// Hero Mochi watches the cursor.
const hero = minis.get($('#hero-mochi'));
addEventListener('pointermove', e => {
  const r = hero.el.getBoundingClientRect();
  const dx = (e.clientX - (r.left + r.width / 2)) / innerWidth, dy = (e.clientY - (r.top + r.height / 2)) / innerHeight;
  hero.look = [Math.max(-1, Math.min(1, dx * 2.5)), Math.max(-1, Math.min(1, dy * 2.5))];
});

// Colors, as in Settings.
$$('.swatches button').forEach(b => b.addEventListener('click', () => {
  $$('.swatches button').forEach(o => o.setAttribute('aria-checked', o === b));
  setColor(b.dataset.color);
}));

// Copy buttons.
$$('[data-copy]').forEach(b => b.addEventListener('click', async () => {
  const hint = b.querySelector('.cmd-hint');
  try { await navigator.clipboard.writeText(b.dataset.copy); hint.textContent = 'Copied'; }
  catch { hint.textContent = 'Select it'; }
  setTimeout(() => (hint.textContent = 'Copy'), 1600);
}));

// Scroll reveal, added by JS so the page reads fine without it.
if (!still && 'IntersectionObserver' in window) {
  const io = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); } }), { rootMargin: '0px 0px -8% 0px' });
  $$('.section > *, .cards > *, .bento > *, .ways > *').forEach(el => { el.classList.add('reveal'); io.observe(el); });
}

// Film.
const video = $('#film-video');
$('.film-play').addEventListener('click', () => { video.controls = true; video.play(); });
video.addEventListener('play', () => $('.film').classList.add('playing'));
video.addEventListener('pause', () => $('.film').classList.remove('playing'));

// ---- The menu ----
const fmtClock = s => { s = Math.max(0, Math.ceil(s)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
const fmtShort = s => (s >= 60 ? `${Math.ceil(s / 60)}m` : `${Math.max(0, Math.ceil(s))}s`);
const NAMES = { eye: 'Eye break', stretch: 'Stretch break', move: 'Move break' };
const every = { eye: 1200, stretch: 3600, move: 1800 };
const left = { eye: 720, stretch: 1140, move: 780 }; // same fictional moment as the film

function renderTimers() {
  for (const k in left) {
    $(`time[data-kind="${k}"]`).textContent = fmtClock(left[k]);
    $(`progress[data-kind="${k}"]`).value = 1 - left[k] / every[k];
  }
  const next = Object.keys(left).reduce((a, b) => (left[a] <= left[b] ? a : b));
  $('#mb-time').textContent = fmtShort(left[next]);
  $('#menu-next').textContent = `${NAMES[next]} in ${fmtShort(left[next])}`;
  const d = new Date();
  $('#clock').textContent = d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
}
setInterval(() => {
  if (overlay.hidden) for (const k in left) left[k] = left[k] > 1 ? left[k] - 1 : every[k];
  renderTimers();
}, 1000);
renderTimers();

const menuBtn = $('.mb-mochi'), menu = $('#menu');
menuBtn.addEventListener('click', () => {
  menuBtn.setAttribute('aria-expanded', !menu.classList.toggle('closed'));
});

let water = 3;
function renderWater() {
  $('#water').textContent = water;
  $('#water-ring').style.strokeDashoffset = 1 - Math.min(water, 8) / 8;
}
$$('[data-water]').forEach(b => b.addEventListener('click', () => { water = Math.max(0, Math.min(20, water + +b.dataset.water)); renderWater(); }));
renderWater();

// This week: fictional, like the film.
const taken = [5, 7, 6, 8, 4, 7, 5], skipped = [1, 0, 2, 0, 1, 0, 0];
function renderWeek() {
  const max = Math.max(...taken.map((t, i) => t + skipped[i]));
  $('#bars').innerHTML = taken.map((t, i) => {
    const day = new Date(Date.now() - (6 - i) * 864e5).toLocaleDateString('en', { weekday: 'narrow' });
    return `<div class="bar${i === 6 ? ' today' : ''}"><i class="sk" style="height:${(skipped[i] / max) * 56}px"></i><i class="tk" style="height:${(t / max) * 56}px"></i>${day}</div>`;
  }).join('');
  $('#week-sum').textContent = `${taken.reduce((a, b) => a + b)} taken · ${skipped.reduce((a, b) => a + b)} skipped`;
}
renderWeek();

const toast = $('#toast');
let toastTimer;
function say(text) {
  toast.textContent = text;
  toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove('show'), 2600);
}
$$('[data-snooze]').forEach(b => b.addEventListener('click', () => say(`Mochi would nap ${b.dataset.snooze === 'until you wake it' ? 'until you wake it' : 'for ' + b.dataset.snooze}. (Not here, this is a preview.)`)));

// ---- Breaks ----
const LINES = {
  eye: ["Your eyes called. They'd like a window seat.", 'Find the farthest thing you can see. Say hi to it.', 'The screen will still be here. Mochi checked.', "Blink like nobody's watching.", 'Twenty feet is about four Mochis stacked. Roughly.', 'Look at a tree. Trees are very restful. Ask any squirrel.'],
  stretch: ['Your neck has been doing a question mark impression.', 'Shoulders have been near your ears since lunch. Let them go.', "Sit tall, like there's a string on your head. Mochi has one. It's called a sprout.", "Slow is the point. This isn't a speedrun.", 'Stretching: like refactoring, but for your spine.'],
  move: ['Water first. Emails can wait.', 'Go touch some grass. Or at least a window.', 'Your chair will miss you. Briefly.', 'Walk somewhere. Anywhere. The kitchen counts.', 'Legs are not just for holding up the desk.'],
};
const EXERCISES = [
  { name: 'Side neck stretch', text: 'Slowly drop one ear toward your shoulder. Keep both shoulders soft and down, then switch sides.', cue: 'About 15 s each side' },
  { name: 'Shoulder rolls', text: 'Lift your shoulders up toward your ears, roll them back, then let them drop down. Nice and slow.', cue: '10 rolls backwards' },
  { name: 'Chin tucks', text: 'Keep your eyes level and glide your chin straight back, like making a double chin. Hold, then release.', cue: '8 reps, hold 3 s each' },
];
const pick = a => a[Math.floor(Math.random() * a.length)];

const overlay = $('#overlay'), headsUp = $('#heads-up'), bMochiEl = $('#b-mochi');
const bubbles = $('.bubbles');
for (let i = 0; i < 14; i++) {
  const b = document.createElement('i'), s = 20 + Math.random() * 60;
  Object.assign(b.style, { width: `${s}px`, height: `${s}px`, left: `${Math.random() * 100}%`, animationDuration: `${14 + Math.random() * 16}s`, animationDelay: `${-Math.random() * 30}s` });
  bubbles.append(b);
}

let run = null; // { kind, total, start, timer, back }

function startBreak(kind, back) {
  if (run) return;
  run = { kind, back };
  let n = still ? 0 : 3;
  const show = () => {
    $('#hu-title').textContent = `${NAMES[kind]} in ${n}s`;
    headsUp.hidden = false;
    requestAnimationFrame(() => headsUp.classList.add('show'));
  };
  if (!n) return openBreak();
  show();
  run.timer = setInterval(() => {
    if (--n > 0) return show();
    clearInterval(run.timer);
    headsUp.classList.remove('show');
    setTimeout(() => (headsUp.hidden = true), 500);
    openBreak();
  }, 1000);
}

function openBreak() {
  const { kind } = run;
  run.total = { eye: 20, stretch: 30, move: 180 }[kind];
  run.start = performance.now();
  $('#b-kind').textContent = NAMES[kind];
  $('#b-line').textContent = pick(LINES[kind]);
  $('#b-water').hidden = kind !== 'move';
  bMochiEl.dataset.mood = { eye: 'lookingAway', stretch: 'happy', move: 'drinking' }[kind];
  bMochiEl.classList.toggle('stretchy', kind === 'stretch');
  if (kind === 'eye') { $('#b-title').textContent = 'Look far away'; $('#b-text').textContent = 'Find something at least 20 feet (6 m) away and let your eyes go soft. Blink slowly.'; }
  if (kind === 'move') { $('#b-title').textContent = 'Up you get!'; $('#b-text').textContent = "Stand up, refill your water and walk around for a bit. Look out a window while you're at it."; $('#b-cue').textContent = ''; }
  overlay.hidden = false;
  document.body.style.overflow = 'hidden';
  requestAnimationFrame(() => overlay.classList.add('show'));
  $('#b-skip').focus();
  frame();
}

function frame() {
  if (!run || !run.start) return;
  const el = (performance.now() - run.start) / 1000, rem = run.total - el;
  $('#b-clock').textContent = fmtClock(rem);
  $('#b-progress').style.strokeDashoffset = Math.min(1, el / run.total);
  if (run.kind === 'eye') {
    // Calm 4-6, smoothstep like Breathing.phase in BreakView.swift.
    const t = el % 10, inhale = t < 4, x = inhale ? t / 4 : (t - 4) / 6, e = x * x * (3 - 2 * x);
    const s = inhale ? e : 1 - e;
    $('#b-cue').textContent = inhale ? 'Breathe in' : 'Breathe out';
    bMochiEl.style.transform = still ? '' : `scale(${0.88 + 0.2 * s})`;
  }
  if (run.kind === 'stretch') {
    const ex = EXERCISES[Math.min(2, Math.floor(el / 10))];
    $('#b-title').textContent = ex.name; $('#b-text').textContent = ex.text; $('#b-cue').textContent = ex.cue;
  }
  if (rem <= 0) return finish(true);
  run.raf = requestAnimationFrame(frame);
}

function finish(done) {
  if (!run) return;
  clearInterval(run.timer);
  cancelAnimationFrame(run.raf);
  const back = run.back;
  const close = () => {
    overlay.classList.remove('show');
    headsUp.classList.remove('show');
    headsUp.hidden = true;
    bMochiEl.style.transform = '';
    setTimeout(() => { overlay.hidden = true; document.body.style.overflow = ''; }, still ? 0 : 600);
    run = null;
    back?.focus();
  };
  if (done) {
    const k = run.kind; left[k] = every[k];
    taken[6]++; renderWeek();
    const streak = $('#streak'); streak.textContent = +streak.textContent + 1;
    bMochiEl.dataset.mood = 'cheering';
    $('#b-title').textContent = 'Nice.'; $('#b-cue').textContent = `${streak.textContent} breaks in a row.`;
    run.start = 0;
    setTimeout(close, 1600);
  } else {
    if (run.start) { skipped[6]++; renderWeek(); }
    close();
  }
}

$$('[data-break]').forEach(b => b.addEventListener('click', () => startBreak(b.dataset.break, b)));
$('#b-skip').addEventListener('click', () => finish(false));
$('#b-water').addEventListener('click', () => {
  water++; renderWater();
  bMochiEl.dataset.mood = 'cheering';
  $('#b-cue').textContent = `${water} of 8 glasses today.`;
  setTimeout(() => run && (bMochiEl.dataset.mood = 'drinking'), 1400);
});
addEventListener('keydown', e => { if (e.key === 'Escape' && run) finish(false); });
// Keep focus inside the break card.
overlay.addEventListener('keydown', e => {
  if (e.key !== 'Tab') return;
  const f = $$('.break button:not([hidden])');
  const i = f.indexOf(document.activeElement);
  if (e.shiftKey && i <= 0) { e.preventDefault(); f.at(-1).focus(); }
  else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
});

// Live star count; the button still says "Star" if GitHub's API is unreachable or rate-limited.
fetch('https://api.github.com/repos/moneytosms/mochi').then(r => r.ok && r.json()).then(d => {
  if (d?.stargazers_count > 0) $('#stars').textContent = `Star · ${d.stargazers_count.toLocaleString()}`;
}).catch(() => {});
