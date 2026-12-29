// Draws the start pictures: game/assets/splash/cover.png (Godot and the loading screen), and
// icon.png and branding.png (the short screen that Android 12 and newer show first).
// Run: node tools/art/build_splash.js   (needs Playwright with Chromium)
// logo.png is the title for the main menu.
// Also the two layers of the launcher icon. Its background must stay one plain color: Android
// stretches that layer over the whole screen while the app starts.
// The cover is cut to the shape of the screen, so everything important stays near the middle.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '../..');
const out = path.join(root, 'game/assets/splash');
const font = (name) => {
  const data = fs.readFileSync(path.join(__dirname, 'fonts', `${name}-Regular.ttf`)).toString('base64');
  return `@font-face{font-family:${name};src:url(data:font/ttf;base64,${data})}`;
};
let seed = 57;
const next = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const INK = '#21122a';

// The combi seen from the front, with speakers on its roof. Its wheels stand on y = 0.
const combi = `<g stroke="${INK}" stroke-width="7" stroke-linejoin="round" stroke-linecap="round">
  <ellipse cx="0" cy="2" rx="150" ry="14" fill="#1a0c22" stroke="none" opacity="0.55"/>
  <rect x="-104" y="-34" width="44" height="36" rx="8" fill="${INK}"/><rect x="60" y="-34" width="44" height="36" rx="8" fill="${INK}"/>
  <rect x="-100" y="-262" width="200" height="14" rx="5" fill="${INK}"/>
  <g><rect x="-92" y="-340" width="88" height="82" rx="6" fill="#ee4561"/><circle cx="-48" cy="-299" r="29" fill="${INK}"/><circle cx="-48" cy="-299" r="11" fill="#fff3d6"/></g>
  <g><rect x="4" y="-332" width="88" height="74" rx="6" fill="#fbb84a"/><circle cx="48" cy="-295" r="27" fill="${INK}"/><circle cx="48" cy="-295" r="10" fill="#fff3d6"/></g>
  <path d="M-124 -26V-190q0 -58 56 -58H68q56 0 56 58V-26q0 10 -10 10H-114q-10 0 -10 -10z" fill="#19b5a5"/>
  <path d="M-124 -120V-190q0 -58 56 -58H68q56 0 56 58V-120z" fill="#fff3d6"/>
  <path d="M-102 -134V-188q0 -34 32 -34H70q32 0 32 34v54z" fill="#4a5a86"/><path d="M0 -222v88"/><path d="M-84 -150l40 -56M-60 -150l26 -38" stroke="#a9b8dc" stroke-width="6"/>
  <path d="M-124 -122H124v26H-124z" fill="#ee4561"/><path d="M0 -122L-26 -96H26z" fill="#fff3d6"/>
  <circle cx="-86" cy="-62" r="20" fill="#ffe08a"/><circle cx="86" cy="-62" r="20" fill="#ffe08a"/><path d="M-44 -72H44M-44 -56H44" stroke-width="8"/>
  <rect x="-132" y="-38" width="264" height="20" rx="8" fill="#e9e2ee"/><rect x="-30" y="-46" width="60" height="26" rx="4" fill="#fff8ec"/>
  <path d="M-124 -176h-22v34h22M124 -176h22v34h-22" fill="#ee4561"/>
</g><text x="0" y="-26" text-anchor="middle" font-family="Chango" font-size="18" fill="${INK}">57</text>`;
const waves = `<g fill="none" stroke="#fff3d6" stroke-width="13" stroke-linecap="round"><path d="M-172 -330q-34 42 0 84M-206 -356q-56 68 0 136M172 -330q34 42 0 84M206 -356q56 68 0 136"/></g>`;

const block = (x, w, h, base, color, windows) => {
  let art = `<path d="M${x} ${base}V${base - h}H${x + w}V${base}z" fill="${color}"/>`;
  if (next() < 0.7) art += `<path d="M${x + w * 0.3} ${base - h}v-12h8v-22q14 -10 28 0v22h8v12z" fill="${color}"/>`;
  else for (const k of [0.12, 0.5, 0.88]) art += `<path d="M${x + w * k} ${base - h}v-${16 + next() * 14}" stroke="${color}" stroke-width="4"/>`;
  if (windows) for (let y = base - h + 22; y < base - 30; y += 44) for (let k = 0; k < 2; k++) if (next() < 0.6) art += `<rect x="${x + w * (0.2 + k * 0.4)}" y="${y}" width="${w * 0.2}" height="20" fill="${next() < 0.6 ? '#ffc95c' : '#ff8a5a'}"/>`;
  return art;
};
const row = (base, low, high, color, windows) => {
  let art = '';
  for (let x = -20; x < 1640;) { const w = 62 + next() * 46; art += block(x, w, low + next() * (high - low), base, color, windows); x += w; }
  return art;
};
const palm = (x, base, s) => `<g transform="translate(${x} ${base}) scale(${s})" fill="#2a1338"><path d="M-9 0L-4 -250h10L11 0z"/>${[-168, -142, -100, -62, -30, -8, 196].map((a) => `<path transform="translate(1 -250) rotate(${a})" d="M0 -8Q60 -34 128 14Q58 4 0 10z"/>`).join('')}</g>`;
// The red coyote on its tower, as a simple silhouette of our own model.
const coyote = `<g transform="translate(400 660) scale(1.12)" stroke="#5a1236" stroke-width="5" stroke-linejoin="round"><path d="M-46 0L-34 -176H34L46 0z" fill="#b3203f"/><path d="M10 0L16 -176H34L46 0z" fill="#8a1a3c" stroke="none"/>
  <path d="M-36 -176L-44 -238L-20 -276L-70 -308L-128 -300L-134 -318L-66 -346L-22 -340L-10 -366L6 -338L30 -356L36 -318L52 -262L36 -176z" fill="#d8263f"/><path d="M-20 -276L36 -318L52 -262L36 -176H4z" fill="#a81f3e" stroke="none"/><path d="M-128 -300L-74 -318L-30 -314" fill="none"/></g>`;

const title = `<g text-anchor="middle" stroke-linejoin="round" paint-order="stroke"><g transform="translate(800 294) rotate(-3)">
  <text font-family="Chango" font-size="178" y="14" x="8" fill="${INK}" stroke="${INK}" stroke-width="38">NEZA</text>
  <text font-family="Chango" font-size="178" fill="#ffd23f" stroke="${INK}" stroke-width="24">NEZA</text></g>
  <text x="816" y="380" font-family="Lobster" font-size="84" transform="rotate(-3 816 380)" fill="#fff3d6" stroke="${INK}" stroke-width="20">Puro Barrio</text></g>`;
const cover = `<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="900" style="display:block">
  <rect width="1600" height="900" fill="#5b2468"/><rect y="150" width="1600" height="200" fill="#7a2a78"/><rect y="300" width="1600" height="150" fill="#a8376f"/><rect y="420" width="1600" height="130" fill="#d9525c"/><rect y="520" width="1600" height="200" fill="#f38a4e"/>
  <circle cx="800" cy="470" r="250" fill="#ffb64d"/><circle cx="800" cy="470" r="214" fill="#ffd77a"/>
  ${row(650, 60, 120, '#8a2f6a', false)}${coyote}${palm(1190, 660, 1.0)}${palm(1290, 670, 0.8)}${palm(190, 670, 0.85)}
  ${row(700, 70, 190, '#4a1f58', true).replace(/<path d="M(6|7|8|9)\d\d[ .][^>]*>/g, '')}
  <rect y="690" width="1600" height="210" fill="#3d1a4a"/><path d="M560 900L752 690H848L1040 900z" fill="#54305e"/><path d="M794 700h12l4 26h-20zM786 752h28l6 48h-40z" fill="#ffd23f" opacity="0.8"/>
  <path d="M0 520Q400 610 800 540T1600 520" fill="none" stroke="#2a1338" stroke-width="4"/><path d="M0 480Q420 590 860 500T1600 470" fill="none" stroke="#2a1338" stroke-width="4"/>
  ${Array.from({ length: 19 }, (_, i) => { const x = 40 + i * 84; const y = 520 + 45 * Math.sin((x / 1600) * Math.PI * 2) * 0.55 + 32 * Math.sin((x / 1600) * Math.PI); return `<path d="M${x} ${y}h46l-6 40l-9 -8l-8 8l-8 -8l-9 8z" fill="${['#ee4561', '#19b5a5', '#ffd23f', '#ff7eb0', '#fff3d6'][i % 5]}"/>`; }).join('')}
  <g transform="translate(800 772) scale(0.92)">${waves}${combi}</g>${title}</svg>`;
const icon = `<svg xmlns="http://www.w3.org/2000/svg" width="1152" height="1152" style="display:block"><circle cx="576" cy="576" r="372" fill="#a8376f"/><circle cx="576" cy="560" r="300" fill="#ffb64d"/>
  <clipPath id="c"><circle cx="576" cy="576" r="372"/></clipPath><rect x="0" y="742" width="1152" height="300" fill="#3d1a4a" clip-path="url(#c)"/><g transform="translate(576 800) scale(1.22)">${waves}${combi}</g></svg>`;
const branding = `<svg xmlns="http://www.w3.org/2000/svg" width="800" height="320" style="display:block"><g text-anchor="middle" stroke-linejoin="round" paint-order="stroke">
  <text x="400" y="170" font-family="Chango" font-size="160" fill="#ffd23f" stroke="${INK}" stroke-width="22">NEZA</text><text x="400" y="262" font-family="Lobster" font-size="80" fill="#fff3d6" stroke="${INK}" stroke-width="18">Puro Barrio</text></g></svg>`;

const logo = `<svg xmlns="http://www.w3.org/2000/svg" width="760" height="334" style="display:block"><g transform="translate(-428 -112)">${title}</g></svg>`;

const small = fs.readFileSync(path.join(root, 'game/assets/icons/icon.svg'), 'utf8');
const bus = small.slice(small.indexOf('<g transform='), small.lastIndexOf('</svg>'));
// The part of the launcher icon that is always visible is the middle 264 of 432.
const front = `<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" style="display:block"><circle cx="216" cy="232" r="118" fill="#ee6a4b"/><path d="M0 290h432v142H0z" fill="#3d1a4a"/>${bus.replace('scale(1)', 'scale(0.66)')}</svg>`;
const back = '<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" style="display:block"><rect width="432" height="432" fill="#5b2468"/></svg>';

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  for (const [name, art, width, height] of [['cover', cover, 1600, 900], ['icon', icon, 1152, 1152], ['branding', branding, 800, 320], ['logo', logo, 760, 334],
    ['../icons/icon_foreground_432', front, 432, 432], ['../icons/icon_background_432', back, 432, 432]]) {
    const page = await browser.newPage({ viewport: { width, height } });
    await page.setContent(`<style>${['Lobster', 'Chango'].map(font).join('')}body{margin:0;background:transparent}</style>${art}`);
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ path: path.join(out, `${name}.png`), omitBackground: true });
  }
  await browser.close();
})();
