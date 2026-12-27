// Draws game/assets/textures/atlas.png: original hand-lettered signs and murals.
// Run: node tools/art/build_atlas.js   (needs Playwright with Chromium)
// Layout (1024 x 1024): 8 cells of 512 x 128 on top, 2 murals of 512 x 512 below.
// Cell 7 holds a plain white square (used by untextured faces) and the route plaque.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '../..');
const font = (name) => {
  const data = fs.readFileSync(path.join(__dirname, 'fonts', `${name}-Regular.ttf`)).toString('base64');
  return `@font-face{font-family:${name};src:url(data:font/ttf;base64,${data})}`;
};

// [background, letters, outline, font, big text, small text, decoration]
const signs = [
  ['#fff3d6', '#d8263f', '#1f5fa8', 'Lobster', 'Tacos El Carnal', 'suadero · tripa · campechanos', '#fbb84a'],
  ['#1f5fa8', '#ffe45c', '#0e2c52', 'Chango', 'TORTILLERÍA', 'La Esperanza de Doña Chole', '#ee4561'],
  ['#ffd23f', '#21122a', '#ffffff', 'Bangers', 'VULCANIZADORA 24 HRS', 'talachas · parches · aire', '#d8263f'],
  ['#ff7eb0', '#ffffff', '#7a2a78', 'Lobster', 'Estética Lupita', 'cortes · tintes · peinados de XV', '#7a2a78'],
  ['#19b5a5', '#fff3d6', '#0b4a55', 'Chango', 'MISCELÁNEA', 'Doña Mary · refrescos y botanas', '#fbb84a'],
  ['#21122a', '#4dffd2', '#ee4561', 'Bangers', 'SE ARREGLAN BOCINAS', 'sonido para toda ocasión', '#4dffd2'],
  ['#8a2f1d', '#ffe9b0', '#3d120a', 'Lobster', 'Pan de la Colonia', 'bolillo caliente 6 am y 6 pm', '#fbb84a'],
];

function sign([bg, ink, edge, family, big, small, deco], i) {
  const x = (i % 2) * 512;
  const y = Math.floor(i / 2) * 128;
  const stars = [22, 490].map((sx) => `<circle cx="${sx}" cy="64" r="9" fill="${deco}"/>`).join('');
  return `<svg x="${x}" y="${y}" width="512" height="128" viewBox="0 0 512 128">
    <rect width="512" height="128" fill="${bg}"/>
    <rect x="6" y="6" width="500" height="116" fill="none" stroke="${deco}" stroke-width="5"/>${stars}
    <text x="260" y="75" text-anchor="middle" font-family="${family}" font-size="62" fill="${edge}"
      textLength="430" lengthAdjust="spacingAndGlyphs">${big}</text>
    <text x="256" y="71" text-anchor="middle" font-family="${family}" font-size="62" fill="${ink}"
      textLength="430" lengthAdjust="spacingAndGlyphs">${big}</text>
    <path d="M60 86h392" stroke="${deco}" stroke-width="4"/>
    <text x="256" y="110" text-anchor="middle" font-family="Chango" font-size="17" fill="${ink}">${small}</text></svg>`;
}

const rays = (cx, cy, r, n, a, b) => Array.from({ length: n }, (_, i) => {
  const t = (k) => ((i + k) * 2 * Math.PI) / n;
  const p = (k) => `${cx + r * Math.cos(t(k))} ${cy + r * Math.sin(t(k))}`;
  return `<path d="M${cx} ${cy}L${p(0)}L${p(1)}z" fill="${i % 2 ? a : b}"/>`;
}).join('');

const agave = (x, y, s, c) => `<g transform="translate(${x} ${y}) scale(${s})" fill="${c}" stroke="#21122a" stroke-width="4">
  <path d="M0 0L-60 -50L-14 -18z"/><path d="M0 0L60 -50L14 -18z"/><path d="M0 0L-34 -84L-2 -20z"/><path d="M0 0L34 -84L2 -20z"/><path d="M-10 0L0 -104L10 0z"/></g>`;

const coyoteMural = `<svg x="0" y="512" width="512" height="512" viewBox="0 0 512 512">
  ${rays(256, 210, 520, 28, '#ff8f3f', '#ffb84a')}
  <circle cx="256" cy="200" r="138" fill="#fff0b8" stroke="#21122a" stroke-width="7"/>
  <g stroke="#21122a" stroke-width="7" stroke-linejoin="round">
    <path d="M150 392C146 300 190 262 222 226L206 158L246 194L276 122L292 190C322 176 356 158 392 122L404 134C388 172 360 208 326 228C346 280 352 336 344 392z" fill="#7a2a78"/>
    <path d="M190 392C188 330 214 300 250 284C286 312 300 350 300 392z" fill="#ee4561"/>
    <path d="M326 228C306 236 290 236 276 230" fill="none"/>
    <path d="M286 200q12 -12 24 -4" fill="none" stroke="#ffe45c"/></g>
  <g fill="none" stroke="#19b5a5" stroke-width="10" stroke-linecap="round">
    <path d="M418 92q20 22 4 48"/><path d="M440 70q36 42 8 90"/><path d="M462 48q54 62 12 132"/></g>
  ${agave(76, 404, 0.9, '#19b5a5')}${agave(438, 404, 0.9, '#19b5a5')}
  <path d="M0 392h512v120H0z" fill="#21122a"/>
  <text x="256" y="488" text-anchor="middle" font-family="Chango" font-size="96" fill="#ffe45c" textLength="450" lengthAdjust="spacingAndGlyphs">NEZA</text>
  </svg>`;

const speaker = (x, y, s, c) => `<g transform="translate(${x} ${y}) scale(${s})" stroke="#21122a" stroke-width="6">
  <rect width="110" height="150" rx="8" fill="${c}"/><circle cx="55" cy="98" r="40" fill="#21122a"/>
  <circle cx="55" cy="98" r="25" fill="#fff3d6"/><circle cx="55" cy="98" r="9" fill="#21122a"/>
  <circle cx="55" cy="32" r="17" fill="#fff3d6"/><circle cx="55" cy="32" r="6" fill="#21122a"/></g>`;

const soundMural = `<svg x="512" y="512" width="512" height="512" viewBox="0 0 512 512">
  ${rays(256, 300, 560, 24, '#0f7f86', '#19b5a5')}
  ${speaker(14, 226, 1, '#ee4561')}${speaker(14, 74, 1, '#fbb84a')}${speaker(388, 226, 1, '#ee4561')}${speaker(388, 74, 1, '#fbb84a')}
  <g stroke="#21122a" stroke-width="6" stroke-linejoin="round" stroke-linecap="round">
    <path d="M200 236q-26 14 -22 60l-12 78h30l12 -60l16 60h30l-14 -86l6 -50z" fill="#1f5fa8"/>
    <circle cx="214" cy="204" r="26" fill="#b5764a"/><path d="M184 196q30 -30 62 -4z" fill="#fff3d6"/>
    <path d="M296 238q28 10 22 50l40 84h-104l22 -84l-8 -46z" fill="#ff7eb0"/>
    <circle cx="288" cy="206" r="25" fill="#9c5f38"/><path d="M264 204q0 -34 30 -28q34 6 28 62q-12 -26 -16 -40z" fill="#21122a"/>
    <path d="M206 254L262 282M240 246L251 172L270 250" fill="none" stroke-width="13"/></g>
  <path d="M0 376h512v136H0z" fill="#7a2a78"/><path d="M0 376h512" stroke="#ffe45c" stroke-width="8"/>
  <text x="256" y="446" text-anchor="middle" font-family="Bangers" font-size="70" fill="#ffe45c" textLength="420" lengthAdjust="spacingAndGlyphs">PURO BARRIO</text>
  <text x="256" y="490" text-anchor="middle" font-family="Lobster" font-size="34" fill="#fff3d6">aquí se baila parejo</text></svg>`;

const plaque = `<svg x="640" y="384" width="384" height="128" viewBox="0 0 384 128"><rect width="384" height="128" fill="#fff3d6"/>
  <rect x="6" y="6" width="372" height="116" fill="none" stroke="#d8263f" stroke-width="8"/>
  <text x="192" y="68" text-anchor="middle" font-family="Chango" font-size="52" fill="#d8263f" textLength="320" lengthAdjust="spacingAndGlyphs">RUTA NEZA</text>
  <text x="192" y="106" text-anchor="middle" font-family="Chango" font-size="26" fill="#1f5fa8" textLength="330" lengthAdjust="spacingAndGlyphs">METRO · AVENIDA · BAILE</text></svg>`;

const html = `<style>${['Lobster', 'Bangers', 'Chango'].map(font).join('')}body{margin:0}</style>
  <svg width="1024" height="1024" style="display:block"><rect width="1024" height="1024" fill="#fff"/>
  ${signs.map(sign).join('')}${plaque}${coyoteMural}${soundMural}</svg>`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 } });
  await page.setContent(html);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: path.join(root, 'game/assets/textures/atlas.png') });
  await browser.close();
})();
