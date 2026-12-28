// Draws game/assets/textures/atlas.png: original hand-lettered signs and murals.
// Run: node tools/art/build_atlas.js   (needs Playwright with Chromium)
// Layout (2560 x 4096). The strip on the right (512 wide) is lettering and art for the
// landmarks, and it is full. The rest is 2048 wide. Its upper half has four squares of 1024:
//   top left:     8 cells of 512 x 128, then 2 murals of 512 x 512. Cell 7 holds a plain
//                 white square (used by untextured faces) and the route plaque.
//   top right:    16 more shop signs of 512 x 128
//   bottom left:  8 round logos of 256 x 256, then 8 tall signs of 128 x 512
//   bottom right: 4 billboards of 512 x 256, then 8 painted walls of 512 x 128
// The lower half has 64 parody signs of 512 x 128, drawn from tools/osm/places.json. Each
// has a square emblem on its left side, which is also used alone.
// Every business here is invented or a parody with its own art. Never draw a real logo.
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

const moreSigns = [
  ['#ffffff', '#1a9a5b', '#0c4a2c', 'Chango', 'FARMACIA', 'La Comadre · consulta y recargas', '#1a9a5b'],
  ['#d8263f', '#fff3d6', '#5a0f1c', 'Bangers', 'ZAPATERÍA PIE PLANO', 'del 22 al 31 · puro aguante', '#ffd23f'],
  ['#ff8a2b', '#21122a', '#ffe0b8', 'Chango', 'FERRETERÍA', 'El Tornillo Suelto', '#21122a'],
  ['#2a7a3b', '#fff3d6', '#d8263f', 'Lobster', 'Pizzas La Rebanada', 'de a cuarto y a domicilio', '#ffd23f'],
  ['#ffd23f', '#d8263f', '#7a1020', 'Lobster', 'El Gallo Ronco', 'pollos rostizados al carbón', '#d8263f'],
  ['#7a2a78', '#ffe45c', '#2c0c2e', 'Lobster', 'Carnitas El Güero Chido', 'maciza · cuerito · surtida', '#ff7eb0'],
  ['#21122a', '#ffd23f', '#6a5a20', 'Bangers', 'CERRAJERÍA LA GANZÚA', 'llaves al minuto · chapas', '#ffd23f'],
  ['#4aa3ff', '#ffffff', '#123a6a', 'Chango', 'PAPELERÍA', 'El Sacapuntas · copias y monografías', '#ffd23f'],
  ['#f7efe0', '#1f5fa8', '#ffb84a', 'Bangers', 'TLAPALERÍA EL BROCHAZO', 'pinturas · thinner · estopa', '#d8263f'],
  ['#1b2a4a', '#ff8a2b', '#000814', 'Bangers', 'REFACCIONES EL CÁCHARO', 'nuevas y de las otras no', '#4aa3ff'],
  ['#8b5cf6', '#ffffff', '#2f1a66', 'Chango', 'MUEBLES LA SIESTA', 'salas · colchones · a meses', '#ffd23f'],
  ['#cdeffc', '#1f5fa8', '#ffffff', 'Lobster', 'Lavandería La Burbuja', 'por kilo y por encargo', '#1f5fa8'],
  ['#b8d63a', '#7a1020', '#f3ffd0', 'Lobster', 'Jugos Vitamina Barrio', 'licuados · tortas · fruta', '#d8263f'],
  ['#ffffff', '#19a0b5', '#c9f0f5', 'Chango', 'DENTISTA', 'Muela de Oro · sin dolor (casi)', '#ffc53d'],
  ['#d8263f', '#ffffff', '#5a0f1c', 'Chango', 'ABARROTES', 'Los Compadres · vinos y carnes frías', '#ffe45c'],
  ['#ff4f8b', '#fff3d6', '#7a1040', 'Lobster', 'Salón Sueños de Quince', 'XV años · bodas · bautizos', '#ffe45c'],
];

function sign([bg, ink, edge, family, big, small, deco], i, left = 0) {
  const x = left + (i % 2) * 512;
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

// Logos: a shape on a disc, and a short name.
const logos = [
  ['#ffd23f', '#d8263f', 'ELECTRO RAYO', '<path d="M140 44L84 138h40l-16 70l66 -100h-42z"/>'],
  ['#d8263f', '#ffe45c', 'EL GALLO RONCO', '<path d="M92 192c-34 -40 -20 -86 22 -88l10 -34l14 12l14 -16l8 18l18 -4l-6 22l22 12l-22 10c4 40 -18 68 -44 72zM60 96q-18 40 22 74z"/>'],
  ['#19a0b5', '#ffffff', 'MUELA DE ORO', '<path d="M80 76c20 -20 36 -4 48 -4s30 -16 48 4c18 26 -4 56 -8 78s-8 46 -20 46s-8 -40 -20 -40s-8 40 -20 40s-16 -24 -20 -46s-26 -52 -8 -78z"/>'],
  ['#8a2f1d', '#ffcf7a', 'PAN DE LA COLONIA', '<path d="M52 150c0 -52 34 -82 76 -82s76 30 76 82c0 22 -152 22 -152 0z"/><path d="M92 84l14 60M128 78v66M164 84l-14 60" stroke="#8a2f1d" stroke-width="9"/>'],
  ['#ffffff', '#1a9a5b', 'LA COMADRE', '<path d="M104 58h48v46h46v48h-46v46h-48v-46h-46v-48h46z"/>'],
  ['#ff7eb0', '#7a2a78', 'LUPITA', '<path d="M78 60l62 86l-14 12zM178 60l-62 86l14 12z"/><g fill="none" stroke="#7a2a78" stroke-width="13"><circle cx="92" cy="174" r="20"/><circle cx="164" cy="174" r="20"/></g>'],
  ['#1b2a4a', '#ff8a2b', 'EL CÁCHARO', '<path d="M170 60a40 40 0 0 0 -50 50l-58 58a20 20 0 0 0 28 28l58 -58a40 40 0 0 0 50 -50l-24 24l-28 -28z"/>'],
  ['#8b5cf6', '#ffe45c', 'LUNA CALLEJERA', '<path d="M150 56a72 72 0 1 0 40 116a58 58 0 0 1 -40 -116z"/><path d="M178 70l8 18l20 2l-15 13l5 19l-18 -10l-17 10l4 -19l-14 -13l19 -2z"/>'],
];
const logo = ([bg, ink, name, shape], i) => `<svg x="${(i % 4) * 256}" y="${1024 + Math.floor(i / 4) * 256}" width="256" height="256" viewBox="0 0 256 256">
  <rect width="256" height="256" fill="${ink}"/><rect x="10" y="10" width="236" height="236" rx="20" fill="${bg}"/>
  <g transform="translate(18 0) scale(.86)" fill="${ink}" stroke-linejoin="round">${shape}</g>
  <text x="128" y="224" text-anchor="middle" font-family="Chango" font-size="27" fill="${ink}" textLength="206" lengthAdjust="spacingAndGlyphs">${name}</text></svg>`;

const tall = [['PAN', '#ffb347', '#a3271c'], ['FARMACIA', '#1f5fa8', '#ffe45c'], ['HOTEL', '#d8263f', '#ffffff'], ['MUEBLES', '#8b5cf6', '#ffe45c'],
  ['TACOS', '#ffd23f', '#d8263f'], ['LLANTAS', '#21122a', '#ffd23f'], ['DENTISTA', '#ffffff', '#19a0b5'], ['BAILE', '#ff4f8b', '#fff3d6']];
const totem = ([word, bg, ink], i) => {
  const step = 470 / word.length;
  return `<svg x="${i * 128}" y="1536" width="128" height="512" viewBox="0 0 128 512"><rect width="128" height="512" fill="${ink}"/>
    <rect x="7" y="7" width="114" height="498" fill="${bg}"/>${[...word].map((c, k) => `<text x="64" y="${21 + step * (k + 0.5) + Math.min(step, 92) * 0.33}"
      text-anchor="middle" font-family="Chango" font-size="${Math.min(step * 1.02, 88)}" fill="${ink}">${c}</text>`).join('')}</svg>`;
};

const heart = '<path d="M0 30C-60 -10 -40 -60 0 -30C40 -60 60 -10 0 30z"/>';
const boards = [
  `${rays(256, 250, 420, 22, '#2f1a66', '#8b5cf6')}${speaker(8, 90, 0.95, '#ff4f8b')}${speaker(398, 90, 0.95, '#ff4f8b')}
   <text x="256" y="62" text-anchor="middle" font-family="Bangers" font-size="46" fill="#ffe45c">GRAN BAILE EN LA CALLE</text>
   <text x="256" y="132" text-anchor="middle" font-family="Lobster" font-size="66" fill="#ffffff">Sonido Luna</text>
   <text x="256" y="196" text-anchor="middle" font-family="Lobster" font-size="66" fill="#ffffff">Callejera</text>
   <text x="256" y="238" text-anchor="middle" font-family="Chango" font-size="22" fill="#4dffd2">trae a tu jefita · hay pozole</text>`,
  `<rect width="512" height="256" fill="#ff8ab8"/><g fill="#fff3d6" opacity=".6"><g transform="translate(60 80)">${heart}</g><g transform="translate(460 200)">${heart}</g></g>
   <path d="M120 240c-70 0 -84 -20 -60 -60l44 -76h32l44 76c24 40 10 60 -60 60z" fill="#d8436f" stroke="#7a1040" stroke-width="5"/>
   <circle cx="120" cy="74" r="26" fill="#b5764a"/><path d="M92 70q2 -36 30 -36q30 0 28 40q-14 -22 -58 -4z" fill="#21122a"/><path d="M98 40l8 12l14 -18l14 18l8 -12l-4 22h-36z" fill="#ffe45c"/>
   <text x="342" y="88" text-anchor="middle" font-family="Lobster" font-size="62" fill="#7a1040">Tus XV aquí</text>
   <text x="342" y="146" text-anchor="middle" font-family="Chango" font-size="26" fill="#ffffff" textLength="300" lengthAdjust="spacingAndGlyphs">SUEÑOS DE QUINCE</text>
   <text x="342" y="190" text-anchor="middle" font-family="Chango" font-size="20" fill="#7a1040" textLength="290" lengthAdjust="spacingAndGlyphs">chambelanes incluidos</text>`,
  `<rect width="512" height="256" fill="#ffd23f"/><path d="M0 200h512v56H0z" fill="#8b5cf6"/>
   <rect x="28" y="110" width="190" height="62" rx="18" fill="#ffffff" stroke="#21122a" stroke-width="6"/><rect x="40" y="86" width="60" height="34" rx="12" fill="#4aa3ff" stroke="#21122a" stroke-width="5"/>
   <path d="M28 146h190" stroke="#8b5cf6" stroke-width="5"/>
   <text x="360" y="74" text-anchor="middle" font-family="Bangers" font-size="62" fill="#d8263f">¡COLCHONES!</text>
   <text x="360" y="128" text-anchor="middle" font-family="Lobster" font-size="40" fill="#21122a" textLength="250" lengthAdjust="spacingAndGlyphs">en abonos chiquitos</text>
   <text x="256" y="240" text-anchor="middle" font-family="Chango" font-size="34" fill="#ffffff">MUEBLES LA SIESTA</text>`,
  `<rect width="512" height="256" fill="#19b5a5"/><circle cx="110" cy="128" r="84" fill="#ffe45c"/><g transform="translate(30 50) scale(.62)" fill="#d8263f"><path d="M92 192c-34 -40 -20 -86 22 -88l10 -34l14 12l14 -16l8 18l18 -4l-6 22l22 12l-22 10c4 40 -18 68 -44 72zM60 96q-18 40 22 74z"/></g>
   <text x="352" y="84" text-anchor="middle" font-family="Lobster" font-size="54" fill="#fff3d6" textLength="270" lengthAdjust="spacingAndGlyphs">El Gallo Ronco</text>
   <text x="352" y="150" text-anchor="middle" font-family="Bangers" font-size="54" fill="#21122a">POLLO + SALSA</text>
   <text x="352" y="206" text-anchor="middle" font-family="Chango" font-size="22" fill="#fff3d6" textLength="270" lengthAdjust="spacingAndGlyphs">para toda la bandita</text>`,
].map((art, i) => `<svg x="${1024 + (i % 2) * 512}" y="${1024 + Math.floor(i / 2) * 256}" width="512" height="256" viewBox="0 0 512 256">${art}
  <rect x="4" y="4" width="504" height="248" fill="none" stroke="#fff3d6" stroke-width="8"/></svg>`);

// Walls painted by hand: big letters that fill the whole barda. The last two name landmarks.
const wall = (i, bg, art) => `<svg x="${1024 + (i % 2) * 512}" y="${1536 + Math.floor(i / 2) * 128}" width="512" height="128" viewBox="0 0 512 128"><rect width="512" height="128" fill="${bg}"/>${art}</svg>`;
const line = (y, size, ink, words, family = 'Bangers', width = 488) => `<text x="256" y="${y}" text-anchor="middle" font-family="${family}" font-size="${size}" fill="${ink}" textLength="${width}" lengthAdjust="spacingAndGlyphs">${words}</text>`;
const walls = [
  wall(0, '#fbf6ea', `<path d="M0 0h512v34H0z" fill="#ffd23f"/>${line(29, 32, '#21122a', 'SÁBADO 14 · EN LA CALLE DE SIEMPRE')}${line(118, 92, '#d8263f', 'GRAN BAILE')}`),
  wall(1, '#fbf6ea', `${line(74, 80, '#21122a', 'LUNA CALLEJERA')}<path d="M0 86h512v42H0z" fill="#d8263f"/>${line(119, 36, '#ffe45c', 'CUMBIA HASTA QUE SALGA EL SOL')}`),
  wall(2, '#ffd23f', `${line(76, 82, '#1f5fa8', 'SE HACEN FLETES')}${line(118, 36, '#21122a', 'mudanzas · sillas · hasta tu suegra', 'Lobster', 440)}`),
  wall(3, '#f3ead8', `${line(70, 70, '#1f5fa8', 'NO TIRE BASURA')}${line(116, 40, '#d8263f', 'sea chido con su calle', 'Lobster', 400)}`),
  wall(4, '#c9b3b8', `<g stroke="#21122a" stroke-width="12" paint-order="stroke" stroke-linejoin="round">${line(108, 120, '#4dffd2', 'NEZA', 'Bangers', 440)}</g><path d="M20 118q120 -26 230 -4t240 -8" fill="none" stroke="#ff4f8b" stroke-width="8"/>`),
  wall(5, '#19b5a5', `<g stroke="#7a2a78" stroke-width="10" paint-order="stroke" stroke-linejoin="round">${line(100, 100, '#ffe45c', 'BARRIO UNIDO')}</g>`),
  wall(6, '#2f52b8', line(90, 74, '#ffffff', 'ESTADIO NEZA 86', 'Chango')),
  wall(7, '#1f9a92', `${line(58, 44, '#ffffff', 'UNIVERSIDAD TECNOLÓGICA', 'Chango')}${line(108, 38, '#ffe45c', 'DE NEZAHUALCÓYOTL', 'Chango', 420)}`),
];

const emblems = {
  pyramid: '<path d="M8 86h84v-16H8zM20 66h60V52H20zM32 48h36V34H32zM42 30h16V16H42z"/>', arrow: '<path d="M50 94L16 54h22V8h24v46h22z"/>',
  bottle: '<path d="M40 6h20v18l12 16v54H28V40l12 -16z"/>', plus: '<path d="M36 8h28v28h28v28H64v28H36V64H8V36h28z"/>',
  coin: '<circle cx="50" cy="50" r="42"/><path d="M62 32c-6 -8 -26 -8 -26 6s28 8 28 22s-22 14 -30 4M50 18v64" fill="none" stroke="BG" stroke-width="9"/>',
  bag: '<path d="M16 34h68l8 58H8z"/><path d="M34 44V26q0 -18 16 -18t16 18v18" fill="none" stroke="INK" stroke-width="8"/>',
  mountain: '<path d="M4 88L38 20l16 30l12 -18l30 56z"/>', heart: '<path d="M50 92C-10 48 14 4 50 30C86 4 110 48 50 92z"/>',
  drop: '<path d="M50 4C70 36 82 50 82 66a32 28 0 0 1 -64 0C18 50 30 36 50 4z"/>',
  sun: '<circle cx="50" cy="50" r="24"/><path d="M50 2v18M50 80v18M2 50h18M80 50h18M16 16l13 13M71 71l13 13M84 16L71 29M29 71L16 84" stroke="INK" stroke-width="9"/>',
  cup: '<path d="M12 30h60v36q0 24 -24 24h-12q-24 0 -24 -24z"/><path d="M72 40q20 -2 20 14t-22 16" fill="none" stroke="INK" stroke-width="8"/><path d="M30 6q-8 8 0 18M50 6q-8 8 0 18" stroke="INK" stroke-width="6" fill="none"/>',
  basket: '<path d="M6 42h88l-12 48H18z"/><path d="M24 42L42 10M76 42L58 10" stroke="INK" stroke-width="8"/><path d="M36 52v28M50 52v28M64 52v28" stroke="BG" stroke-width="6"/>',
  frog: '<circle cx="28" cy="28" r="18"/><circle cx="72" cy="28" r="18"/><path d="M6 60q0 -30 44 -30t44 30t-44 30t-44 -30z"/><circle cx="28" cy="26" r="7" fill="BG"/><circle cx="72" cy="26" r="7" fill="BG"/><path d="M22 62q28 20 56 0" fill="none" stroke="BG" stroke-width="6"/>',
  hair: '<path d="M20 92V52q-6 -40 40 -44q34 2 28 34q-16 -14 -34 -6q20 6 24 20v36z"/>', bolt: '<path d="M62 2L18 58h28l-12 40l48 -58H52z"/>',
  key: '<circle cx="30" cy="30" r="24"/><circle cx="30" cy="30" r="10" fill="BG"/><path d="M44 46l44 44M72 74l12 -12M60 62l12 -12" stroke="INK" stroke-width="12"/>',
  burger: '<path d="M8 40q4 -30 42 -30t42 30zM6 48h88v14H6zM10 70h80q0 20 -20 20H30q-20 0 -20 -20z"/>',
  bird: '<path d="M14 88c-14 -40 14 -62 36 -50l6 -26l12 12l12 -10l2 18l16 8l-14 8c4 30 -14 42 -34 42z"/><circle cx="68" cy="38" r="5" fill="BG"/>',
  crown: '<path d="M8 84V24l22 24L50 10l20 38l22 -24v60z"/>', pizza: '<path d="M6 18q44 -22 88 0L50 96z"/><circle cx="38" cy="34" r="8" fill="BG"/><circle cx="62" cy="38" r="8" fill="BG"/><circle cx="50" cy="60" r="8" fill="BG"/>',
  cat: '<path d="M12 6l22 20h32L88 6v56q0 32 -38 32T12 62z"/><circle cx="34" cy="50" r="6" fill="BG"/><circle cx="66" cy="50" r="6" fill="BG"/><path d="M36 70q7 8 14 0q7 8 14 0" fill="none" stroke="BG" stroke-width="5"/>',
  shirt: '<path d="M30 8q20 16 40 0l28 18l-12 24l-12 -6v48H26V44l-12 6L2 26z"/>',
  owl: '<path d="M14 4l16 12h40L86 4v56q0 34 -36 34T14 60z"/><circle cx="34" cy="42" r="14" fill="BG"/><circle cx="66" cy="42" r="14" fill="BG"/><circle cx="34" cy="42" r="6"/><circle cx="66" cy="42" r="6"/><path d="M44 58h12l-6 12z" fill="BG"/>',
  film: '<path d="M8 34h84v56H8z"/><path d="M6 26L88 6l4 16L10 42z"/><path d="M40 50l26 14l-26 14z" fill="BG"/>', phone: '<rect x="24" y="4" width="52" height="92" rx="10"/><rect x="32" y="16" width="36" height="58" fill="BG"/>',
  mail: '<path d="M4 20h92v62H4z"/><path d="M6 24l44 34l44 -34" fill="none" stroke="BG" stroke-width="8"/>', chili: '<path d="M70 26c10 36 -20 66 -62 64c34 -12 34 -34 36 -58c6 -14 22 -14 26 -6z"/><path d="M62 24q0 -14 14 -18" fill="none" stroke="INK" stroke-width="8"/>',
  star: '<path d="M50 4l14 32l34 3l-26 23l8 34l-30 -18l-30 18l8 -34L2 39l34 -3z"/>', wrench: '<path d="M88 16a28 28 0 0 0 -38 34L10 78a11 11 0 0 0 14 14l28 -40a28 28 0 0 0 34 -38l-16 16l-12 -12z"/>',
  cone: '<path d="M26 48h48L50 98z"/><circle cx="50" cy="28" r="26"/>', book: '<path d="M4 18q24 -10 44 4v68q-20 -14 -44 -4zM96 18q-24 -10 -44 4v68q20 -14 44 -4z"/>', cross: '<path d="M41 6h18v24h24v18H59v46H41V48H17V30h24z"/>',
};
const spoofs = JSON.parse(fs.readFileSync(path.join(root, 'tools/osm/places.json'), 'utf8')).signs;
const spoof = ([name, small, bg, ink, accent, emblem], i) => {
  const family = ['Chango', 'Bangers', 'Lobster'][name === name.toUpperCase() && !/[·.]/.test(name) ? (name.length > 13 ? 1 : 0) : 0];
  const text = (y, size, fill, face, words, width) => `<text x="318" y="${y}" text-anchor="middle" font-family="${face}" font-size="${size}" fill="${fill}"
    ${width ? `textLength="${width}" lengthAdjust="spacingAndGlyphs"` : ''}>${words}</text>`;
  const wide = Math.min(346, name.length * 50);
  return `<svg x="${(i % 4) * 512}" y="${2048 + Math.floor(i / 4) * 128}" width="512" height="128" viewBox="0 0 512 128">
    <rect width="512" height="128" fill="#${bg}"/><rect width="128" height="128" fill="#${accent}"/>
    <g transform="translate(20 20) scale(.88)" fill="#${bg}">${emblems[emblem].replaceAll('BG', `#${accent}`).replaceAll('INK', `#${bg}`)}</g>
    ${text(76, 60, '#00000055', family, name, wide)}${text(72, 60, `#${ink}`, family, name, wide)}${text(111, 21, `#${ink}`, 'Chango', small, Math.min(346, small.length * 14))}
    <path d="M128 4h380v120H128" fill="none" stroke="#${accent}" stroke-width="6"/></svg>`;
};

// Landmarks: the right strip. Lettering follows what the real places say, drawn by hand.
const mark = (y, height, art, x = 0, width = 512) => `<svg x="${2048 + x}" y="${y}" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${art}</svg>`;
const plate = (words, x) => `<rect width="512" height="128" fill="#fbf4ea"/><text x="${x}" y="110" font-family="Bangers" font-size="88" fill="#8a5a1c" textLength="488" lengthAdjust="spacingAndGlyphs">${words}</text>
  <text x="${x}" y="104" font-family="Bangers" font-size="88" fill="#e0a52e" textLength="488" lengthAdjust="spacingAndGlyphs">${words}</text>`;
const wedge = (r0, r1, a0, a1, fill) => {
  const p = (r, a) => `${(256 + Math.cos(a) * r).toFixed(1)} ${(256 + Math.sin(a) * r).toFixed(1)}`;
  return `<path d="M${p(r0, a0)}L${p(r1, a0)}A${r1} ${r1} 0 0 1 ${p(r1, a1)}L${p(r0, a1)}A${r0} ${r0} 0 0 0 ${p(r0, a0)}" fill="${fill}" stroke="#21122a" stroke-width="5"/>`;
};
const rose = () => {
  let art = '<rect width="512" height="512" fill="#cbb6a4"/><circle cx="256" cy="256" r="250" fill="#a58d7c"/><circle cx="256" cy="256" r="226" fill="#21122a"/>';
  const warm = ['#ffc53d', '#f08a2b', '#ffe08a', '#d8602b'];
  const low = ['#c9263f', '#8a2b4a', '#ee4561', '#2f7fd0', '#7fd0ff', '#1f5fa8'];
  for (let i = 0; i < 24; i++) {
    const a = (Math.PI * 2 * i) / 24;
    const below = i > 0 && i < 12;
    art += wedge(160, 220, a, a + Math.PI / 12, below ? low[Math.floor(i / 2) % 6] : warm[i % 4]);
    if (i % 2 === 0) art += wedge(60, 156, a, a + Math.PI / 6, below ? low[i / 2] : ['#6a4ad0', '#8b6cf0', '#4a5ab8'][(i / 2) % 3]);
  }
  return `${art}<circle cx="256" cy="256" r="66" fill="#fff3d6"/><g transform="translate(256 226) scale(1.25)" fill="#ffffff" stroke="#21122a" stroke-width="4" stroke-linejoin="round">
    <path d="M-8 30C-60 34 -92 -6 -96 -54C-58 -48 -30 -34 -10 -4C0 -44 30 -66 78 -70C74 -30 52 16 22 30L34 74L6 60L-20 78z"/><circle cx="4" cy="-14" r="17"/></g>`;
};
const elder = `<rect width="512" height="384" fill="#efe7da"/><path d="M0 0h512v384H0z" fill="none"/><g stroke="#6a4a44" stroke-width="7" stroke-linejoin="round" stroke-linecap="round" fill="#d8c8b6">
  <path d="M40 384C60 330 110 306 170 300L176 250C128 230 116 170 130 120C150 60 250 40 310 78C346 100 348 130 346 150L374 206L346 216C350 236 344 250 330 256C334 284 316 296 270 288L262 306C340 316 392 340 410 384z"/>
  <path d="M112 132C110 60 190 16 262 26C322 34 356 66 362 104L340 116C290 92 200 96 134 146z" fill="#b89a88"/><path d="M150 112C210 78 290 74 350 98M142 126C120 170 116 220 128 262" fill="none"/>
  <path d="M250 28C300 -30 420 -20 500 40C440 34 380 44 330 66z" fill="#c9ac9a"/><path d="M286 36C350 6 420 14 470 34M206 26C210 0 230 -10 250 -14" fill="none"/>
  <path d="M278 156q22 -16 48 -4q-22 16 -48 4zM268 138q30 -20 64 -8M326 246q-24 -8 -44 4M214 190q20 40 12 84M300 180q12 22 4 38" fill="none"/><circle cx="196" cy="206" r="24" fill="#b89a88"/><circle cx="196" cy="206" r="9"/>
  <path d="M110 330q80 40 210 10M90 356q120 40 280 4" fill="none"/></g><g fill="none" stroke="#a88a7c" stroke-width="6"><path d="M430 130h54v-34h-34v20M430 200h54v-34h-34v20M430 270h54v-34h-34v20"/><path d="M20 60h54v34H40V74M20 140h54v34H40v-20M20 220h54v34H40v-20"/></g>`;
const lava = () => {
  // Fixed seed, so that the picture is the same on every run.
  let seed = 7;
  const next = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const points = [];
  for (let j = 0; j < 7; j++) for (let i = 0; i < 6; i++) points.push([(i + 0.5 + (j % 2) * 0.5) * 85 - 20 + next() * 34, (j + 0.5) * 73 + next() * 30 - 15]);
  let art = '<rect width="512" height="512" fill="#cdbcc0"/>';
  points.forEach(([x, y], k) => {
    const corners = [];
    for (let i = 0; i < 7; i++) {
      const a = (Math.PI * 2 * i) / 7 + next() * 0.35;
      corners.push(`${(x + Math.cos(a) * (50 + next() * 7)).toFixed(0)},${(y + Math.sin(a) * (44 + next() * 7)).toFixed(0)}`);
    }
    art += `<polygon points="${corners.join(' ')}" fill="${['#5a4a5e', '#4a3c50', '#6a586c', '#524456'][k % 4]}" stroke="#cdbcc0" stroke-width="7"/>`;
  });
  return art;
};
const clock = () => {
  let art = '<rect width="256" height="256" fill="#c4ae9c"/><rect x="22" y="22" width="212" height="212" fill="#fff8e8" stroke="#8a7468" stroke-width="8"/>';
  for (let i = 0; i < 12; i++) art += `<path d="M128 38v${i % 3 ? 14 : 26}" stroke="#21122a" stroke-width="${i % 3 ? 7 : 12}" transform="rotate(${i * 30} 128 128)"/>`;
  return `${art}<path d="M128 128V62M128 128L176 156" stroke="#21122a" stroke-width="13" stroke-linecap="round"/><circle cx="128" cy="128" r="12" fill="#d8263f"/>`;
};
const shield = `<rect width="256" height="256" fill="#fbf4ea"/><path d="M24 20h208v120q0 72 -104 104Q24 212 24 140z" fill="#8a2b4a" stroke="#e0a52e" stroke-width="12"/><circle cx="128" cy="112" r="58" fill="#ffe08a"/>
  <path d="M84 176V122l12 -42l16 26l30 -6l44 -26l8 14l-34 32q-4 30 -24 34l6 22z" fill="#21122a"/>`;
const lattice = () => {
  let art = '<rect width="256" height="256" fill="#cbb6a4"/><rect x="24" y="24" width="208" height="208" fill="#2a1c33"/>';
  for (let i = 0; i < 6; i++) art += `<path d="M${24 + i * 41.6} 24v208M24 ${24 + i * 41.6}h208" stroke="#a58d7c" stroke-width="9"/>`;
  for (let i = 0; i < 25; i++) if (i % 2) art += `<circle cx="${45 + (i % 5) * 41.6}" cy="${45 + Math.floor(i / 5) * 41.6}" r="9" fill="#ffc98a"/>`;
  return art;
};
const tiles = () => {
  let art = '<rect width="256" height="256" fill="#ffffff"/>';
  for (let i = 0; i < 8; i++) art += `<path d="M${i * 32} 0v256" stroke="#9a7f86" stroke-width="7"/><path d="M${i * 32 + 11} 0v256" stroke="#d8c6c6" stroke-width="6"/>`;
  for (let j = 0; j < 4; j++) art += `<path d="M0 ${j * 64 + 60}q16 -12 32 0t32 0t32 0t32 0t32 0t32 0t32 0t32 0" fill="none" stroke="#8a6f78" stroke-width="6"/>`;
  return art;
};
// El Castillito and the monuments of 0.5: painted stones, a dragon, an ogre, a door and signs.
const masonry = (width, height, row, seed) => {
  const next = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  let art = `<rect width="${width}" height="${height}" fill="#8d8fa0"/>`;
  for (let j = 0; j * row < height; j++) {
    for (let x = j % 2 ? -row * 0.9 : 0; x < width; x += row * 1.8) {
      art += `<rect x="${x + 2}" y="${j * row + 2}" width="${row * 1.8 - 4}" height="${row - 4}" rx="4" fill="${['#cfd0d8', '#c3c5d0', '#d9dae0', '#bbbdca'][Math.floor(next() * 4)]}"/>`;
    }
  }
  return art;
};
const ink = 'stroke="#21122a" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"';
const dragon = `${masonry(512, 400, 50, 11)}
  <path d="M330 400q-30 -40 10 -60q40 -10 60 20q50 -20 60 40z" fill="#7fb84e" opacity="0.9"/>
  <path d="M150 210C170 110 230 60 330 40C300 80 310 100 340 120C300 116 290 140 306 170C270 160 250 180 256 214C224 200 190 206 176 236z" fill="#2f2a4a" ${ink}/>
  <path d="M330 40C270 80 220 130 170 224M340 120C290 130 230 170 176 230M306 170C262 180 220 206 178 236" fill="none" stroke="#5a5290" stroke-width="6"/>
  <path d="M96 400C10 372 0 290 60 250C110 216 150 250 130 290C116 316 90 306 92 286C70 300 76 344 130 346C190 348 220 300 200 240C186 190 120 176 100 130C84 88 120 50 168 60C196 66 214 82 236 92L232 112L250 122C236 140 206 146 180 138C184 160 226 180 246 230C276 310 214 396 130 400z" fill="#2f7fd0" ${ink}/>
  <path d="M112 396C50 372 34 320 66 286M206 236C190 190 134 172 118 130" fill="none" stroke="#f0c98a" stroke-width="16"/><path d="M112 110q8 -34 48 -34" fill="none" stroke="#7fd0ff" stroke-width="9"/>
  <path d="M104 96L64 74L92 62L58 26L118 50L128 14L148 60z" fill="#7fd0ff" ${ink}/><circle cx="172" cy="90" r="10" fill="#ffe04a" ${ink}/>
  <path d="M226 116C290 96 340 118 392 106C430 98 470 120 500 96C490 150 440 176 400 170C350 200 300 176 226 124z" fill="#ff7a1f" ${ink}/><path d="M240 118C300 112 340 130 392 124C420 122 440 134 456 128C430 156 400 150 372 154C330 160 290 146 240 120z" fill="#ffe04a"/>
  <path d="M70 300l-30 -18M58 330l-36 -6M66 360l-32 14" ${ink} fill="none"/>`;
const ogre = `${masonry(256, 312, 50, 5)}
  <path d="M60 300L70 230L190 230L204 300L160 300L150 262L112 262L106 300z" fill="#1f8a9a" ${ink}/><path d="M56 216C70 262 196 262 206 214L196 250C180 274 90 276 70 252z" fill="#e8722a" ${ink}/>
  <path d="M78 96C30 110 20 190 58 222C90 250 176 250 204 216C236 180 222 108 176 94z" fill="#2ea3b4" ${ink}/><path d="M92 150C80 190 100 226 132 228C164 226 180 190 168 150z" fill="#8fe0d8"/>
  <path d="M44 120C6 150 14 196 60 190L118 176M212 118C250 140 246 200 196 196L140 182" fill="none" stroke="#21122a" stroke-width="42" stroke-linecap="round" stroke-linejoin="round"/><path d="M44 120C6 150 14 196 60 190L118 176M212 118C250 140 246 200 196 196L140 182" fill="none" stroke="#2ea3b4" stroke-width="28" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M78 60C80 14 172 12 178 60C184 104 160 118 128 118C94 118 74 104 78 60z" fill="#2ea3b4" ${ink}/><path d="M78 52L48 34L74 74M178 52L208 34L182 74" fill="#2ea3b4" ${ink}/>
  <path d="M94 78q34 -16 70 0q-4 30 -36 30t-34 -30z" fill="#7a1f3a" ${ink}/><path d="M104 80l8 -18l8 16M140 78l8 -16l8 18" fill="#fff8e8" stroke="#21122a" stroke-width="4"/><circle cx="108" cy="46" r="9" fill="#ffe04a" stroke="#21122a" stroke-width="5"/><circle cx="148" cy="46" r="9" fill="#ffe04a" stroke="#21122a" stroke-width="5"/>
  <path d="M0 312q30 -40 60 -10q20 -26 50 4q40 -30 70 0q30 -30 76 6z" fill="#4fa85a"/>`;
const castleDoor = `${masonry(256, 384, 55, 23)}<path d="M36 384V190C36 80 220 80 220 190V384z" fill="#8d8fa0" ${ink}/><path d="M60 384V194C60 108 196 108 196 194V384z" fill="#5a4248" ${ink}/>
  <path d="M94 134V384M128 124V384M162 134V384" stroke="#38262e" stroke-width="6"/><path d="M60 220H196M60 310H196" stroke="#21122a" stroke-width="14"/><circle cx="112" cy="268" r="10" fill="#f0b83c" stroke="#21122a" stroke-width="5"/>
  <path d="M0 384q24 -50 44 -16v16zM212 384q14 -44 44 -20v20z" fill="#4fa85a"/>`;
const memory = `<rect width="512" height="64" fill="#9c2f8e"/><text x="256" y="50" text-anchor="middle" font-family="Bangers" font-size="52" textLength="490" lengthAdjust="spacingAndGlyphs" fill="#fff3d6">MEMORIA, VERDAD Y JUSTICIA</text>`;
const noMore = `<rect width="256" height="64" fill="#9c2f8e"/><text x="128" y="47" text-anchor="middle" font-family="Bangers" font-size="44" textLength="232" lengthAdjust="spacingAndGlyphs" fill="#fff3d6">¡NI UNA MÁS!</text>`;
const busSign = `<rect width="512" height="64" fill="#fff8ec"/><path d="M0 0h512v7H0zM0 57h512v7H0z" fill="#3f78c0"/><text x="256" y="50" text-anchor="middle" font-family="Chango" font-size="40" fill="#2a4a86" textLength="440" lengthAdjust="spacingAndGlyphs">MEXI-BUSOTE</text>`;
const plate272 = `<rect width="256" height="128" fill="#4a4358"/><rect x="10" y="10" width="236" height="108" fill="none" stroke="#f0b83c" stroke-width="7"/><text x="128" y="98" text-anchor="middle" font-family="Chango" font-size="84" fill="#f0b83c" textLength="190" lengthAdjust="spacingAndGlyphs">272</text>`;
const poolSign = `<rect width="512" height="96" fill="#a9b4c6"/><text x="256" y="44" text-anchor="middle" font-family="Chango" font-size="42" fill="#ffe9a0" stroke="#7a6a3a" stroke-width="5" paint-order="stroke" textLength="470" lengthAdjust="spacingAndGlyphs">ALBERCA OLÍMPICA</text><text x="256" y="86" text-anchor="middle" font-family="Chango" font-size="34" fill="#ffe9a0" stroke="#7a6a3a" stroke-width="5" paint-order="stroke" textLength="420" lengthAdjust="spacingAndGlyphs">ESTADO DE MÉXICO</text>`;
const theaterSign = `<rect width="512" height="64" fill="#fbf3ea"/><text x="256" y="48" text-anchor="middle" font-family="Chango" font-size="38" fill="#2a4a86" textLength="490" lengthAdjust="spacingAndGlyphs">TEATRO JOSÉ VASCONCELOS</text>`;
const cultureSign = `<rect width="512" height="64" fill="#ec2f8c"/><text x="256" y="47" text-anchor="middle" font-family="Lobster" font-size="50" fill="#fff8ee" textLength="440" lengthAdjust="spacingAndGlyphs">Casa de Cultura</text>`;
const landmarks = [
  mark(0, 128, plate('H. AYUNTAMIENTO DE', 12)), mark(128, 128, plate('CD. NEZAHUALCÓYOTL', 12)),
  mark(256, 128, `<rect width="512" height="128" fill="#f3ede4"/><text x="256" y="106" text-anchor="middle" font-family="Chango" font-size="92" fill="#2f8fd0" textLength="480" lengthAdjust="spacingAndGlyphs">BIENVENIDOS</text>`),
  mark(384, 128, `<rect width="512" height="128" fill="#ffd23f"/><path d="M0 0h512v10H0zM0 118h512v10H0z" fill="#d8263f"/><text x="250" y="56" text-anchor="middle" font-family="Lobster" font-size="50" fill="#d83a8a" stroke="#ffffff" stroke-width="8" paint-order="stroke">¡Pásele, pásele!</text>
    <text x="256" y="110" text-anchor="middle" font-family="Bangers" font-size="58" fill="#21122a" textLength="450" lengthAdjust="spacingAndGlyphs">PARQUE DEL PUEBLO</text>`),
  mark(512, 512, rose()), mark(1024, 384, elder), mark(1408, 512, lava()),
  mark(1920, 256, clock(), 0, 256), mark(1920, 256, shield, 256, 256), mark(2176, 256, lattice(), 0, 256), mark(2176, 256, tiles(), 256, 256),
  mark(2432, 400, dragon), mark(2832, 312, ogre, 0, 256), mark(2832, 384, castleDoor, 256, 256), mark(3216, 400, masonry(512, 400, 50, 3)),
  mark(3616, 64, memory), mark(3680, 64, busSign), mark(3744, 128, plate272, 0, 256), mark(3744, 64, noMore, 256, 256),
  mark(3872, 96, poolSign), mark(3968, 64, theaterSign), mark(4032, 64, cultureSign),
];

const html = `<style>${['Lobster', 'Bangers', 'Chango'].map(font).join('')}body{margin:0}</style>
  <svg width="2560" height="4096" style="display:block"><rect width="2560" height="4096" fill="#fff"/>
  ${signs.map((s, i) => sign(s, i)).join('')}${moreSigns.map((s, i) => sign(s, i, 1024)).join('')}${logos.map(logo).join('')}${tall.map(totem).join('')}${boards.join('')}${walls.join('')}${spoofs.map(spoof).join('')}${plaque}${coyoteMural}${soundMural}${landmarks.join('')}</svg>`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 2560, height: 4096 } });
  await page.setContent(html);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: path.join(root, 'game/assets/textures/atlas.png') });
  await browser.close();
})();
