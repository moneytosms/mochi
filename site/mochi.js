// Mochi, ported from Sources/Mochi/Mascot.swift (MochiBody, MochiFace, BlobShape). Drawn in a 100x100 box.
export const COLORS = {
  pink: { light: '#FFD6E7', base: '#FF9CC5', dark: '#E46A9E', blush: '#FF7EAE' },
  peach: { light: '#FFE1CC', base: '#FFB38A', dark: '#E5865A', blush: '#FF8F70' },
  lavender: { light: '#E9DDFF', base: '#C3A6FF', dark: '#9273E0', blush: '#F59BD0' },
  mint: { light: '#D6F7E8', base: '#8EE3BE', dark: '#4FB98E', blush: '#FF9CB8' },
};
const INK = '#3A2633';
let colors = COLORS.pink;
let uid = 0;
const all = new Set();
// Only redraw Mochis on screen.
const seen = new IntersectionObserver(es => es.forEach(e => { e.target._m.on = e.isIntersecting; }));

function blobPath(phase, squish) {
  const n = 72, cx = 50, cy = 55;
  const rx = 46 * (1 + 0.025 * squish), ry = 40 * (1 - 0.025 * squish), floorY = ry * 0.62;
  const p = [];
  for (let i = 0; i < n; i++) {
    const a = (i / n) * 2 * Math.PI;
    const w = 1 + 0.03 * Math.sin(3 * a + phase) + 0.02 * Math.sin(5 * a - phase * 1.4);
    let x = Math.cos(a) * w * rx, y = Math.sin(a) * w * ry;
    if (y > floorY) { y = floorY + (y - floorY) * 0.25; x *= 1.04; }
    p.push([cx + x, cy + y]);
  }
  const mid = (a, b) => `${((a[0] + b[0]) / 2).toFixed(2)} ${((a[1] + b[1]) / 2).toFixed(2)}`;
  let d = `M${mid(p[n - 1], p[0])}`;
  for (let i = 0; i < n; i++) d += `Q${p[i][0].toFixed(2)} ${p[i][1].toFixed(2)} ${mid(p[i], p[(i + 1) % n])}`;
  return d + 'Z';
}

function face(mood, t, look) {
  const blink = t % 4.3 < 0.13;
  let lx = 0, ly = 0;
  if (mood === 'lookingAway') { lx = 5 + 2 * Math.sin(t * 0.7); ly = -3.5; }
  else if (look) { lx = look[0] * 5; ly = look[1] * 3.5; }
  const closed = mood === 'sleepy' || mood === 'cheering' || blink;
  const ey = 49 + ly + 4;
  let s = '';
  for (const side of [-1, 1]) {
    const ex = 50 + side * 14 + lx;
    if (closed) {
      const up = mood === 'cheering';
      s += up
        ? `<path d="M${ex - 4.5} ${ey + 2}Q${ex} ${ey - 6} ${ex + 4.5} ${ey + 2}" stroke="${INK}" stroke-width="2.2" stroke-linecap="round" fill="none"/>`
        : `<path d="M${ex - 4.5} ${ey - 2}Q${ex} ${ey + 6} ${ex + 4.5} ${ey - 2}" stroke="${INK}" stroke-width="2.2" stroke-linecap="round" fill="none"/>`;
    } else {
      s += `<ellipse cx="${ex}" cy="${ey}" rx="3.75" ry="5" fill="${INK}"/><circle cx="${ex - 1.2}" cy="${ey - 2.2}" r="1.5" fill="#fff"/>`;
    }
  }
  for (const side of [-1, 1]) s += `<ellipse cx="${50 + side * 25 + lx * 0.5}" cy="61" rx="5.5" ry="3" fill="${colors.blush}" opacity=".5"/>`;
  const mx = 50 + lx * 0.6, my = 61 + ly * 0.5;
  if (mood === 'cheering') s += `<path d="M${mx - 4.5} ${my - 3}H${mx + 4.5}Q${mx} ${my + 7.8} ${mx - 4.5} ${my - 3}Z" fill="${INK}"/>`;
  else if (mood === 'drinking') s += `<circle cx="${mx}" cy="${my}" r="1.75" stroke="${INK}" stroke-width="1.8" fill="none"/>`;
  else if (mood === 'sleepy') s += `<rect x="${mx - 2}" y="${my - 0.75}" width="4" height="1.5" rx=".75" fill="${INK}"/>`;
  else s += `<path d="M${mx - 3.5} ${my - 1.5}Q${mx} ${my + 3.3} ${mx + 3.5} ${my - 1.5}" stroke="${INK}" stroke-width="1.8" stroke-linecap="round" fill="none"/>`;
  return s;
}

function draw(m, t) {
  const mood = m.el.dataset.mood || 'happy';
  const breathe = (Math.sin(t * 1.8) + 1) / 2;
  const bounce = mood === 'cheering' ? -Math.abs(Math.sin(t * 4)) * 6 : 0;
  m.body.setAttribute('transform', `translate(0 ${bounce})`);
  m.blob.forEach(b => b.setAttribute('d', blobPath(t * 1.5, breathe)));
  m.face.innerHTML = face(mood, t, m.look);
  m.drop.style.display = mood === 'drinking' ? '' : 'none';
  m.drop.setAttribute('transform', `translate(92 ${38 + Math.sin(t * 2) * 3})`);
}

export function mochi(el) {
  const id = `m${uid++}`;
  el.innerHTML = `<svg viewBox="0 0 100 100" overflow="visible" aria-hidden="true" focusable="false">
  <defs><linearGradient id="${id}g" x1="0" y1="0" x2="0" y2="1"><stop class="c-light" offset="0"/><stop class="c-base" offset="1"/></linearGradient>
  <linearGradient id="${id}w" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#CFEFFF"/><stop offset="1" stop-color="#6CC4FF"/></linearGradient>
  <filter id="${id}s" x="-20%" y="-200%" width="140%" height="500%"><feGaussianBlur stdDeviation="2"/></filter></defs>
  <ellipse cx="50" cy="86" rx="31" ry="3.5" fill="#000" opacity=".14" filter="url(#${id}s)"/>
  <g class="body"><path class="blob" fill="url(#${id}g)"/><path class="blob c-stroke" fill="none" stroke-opacity=".35" stroke-width="1.2"/>
  <ellipse cx="30" cy="33" rx="10" ry="5" fill="#fff" opacity=".6" transform="rotate(-28 30 33)"/>
  <g class="face"></g><path class="drop" fill="url(#${id}w)" d="M0 -11.5C2.55 -4.6 10.2 11.5 0 11.5C-10.2 11.5 -2.55 -4.6 0 -11.5Z"/></g></svg>`;
  const m = { el, body: el.querySelector('.body'), blob: el.querySelectorAll('.blob'), face: el.querySelector('.face'), drop: el.querySelector('.drop'), look: null };
  paint(m);
  all.add(m);
  el._m = m;
  seen.observe(el);
  draw(m, 0.6);
  return m;
}

function paint(m) {
  m.el.querySelector('.c-light').setAttribute('stop-color', colors.light);
  m.el.querySelector('.c-base').setAttribute('stop-color', colors.base);
  m.el.querySelector('.c-stroke').setAttribute('stroke', colors.dark);
}

export function setColor(name) {
  colors = COLORS[name];
  all.forEach(paint);
}


const still = matchMedia('(prefers-reduced-motion: reduce)');
let last = 0;
function tick(ms) {
  requestAnimationFrame(tick);
  if (ms - last < 33) return; // 30 fps, like the app's TimelineView
  last = ms;
  const t = still.matches ? 0.6 : ms / 1000;
  all.forEach(m => { if (m.on) draw(m, t); });
}
requestAnimationFrame(tick);
