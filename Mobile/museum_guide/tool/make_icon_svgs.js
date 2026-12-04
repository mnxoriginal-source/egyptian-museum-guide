// Draws the app logo as SVG from the same geometry as MuseumEmblem (lib/core/widgets/ornaments.dart),
// so the launcher icon matches the emblem on the welcome screen.
//   node tool/make_icon_svgs.js   -> assets/launcher/icon.svg, icon_foreground.svg, ../images/brand/museum-icon.svg
const fs = require('fs');
const path = require('path');

const GOLD = '#E3C477';
const BG_INNER = '#2C251D';
const BG_OUTER = '#15120E';

function emblem(s, ox, oy) {
  const f = (n) => +n.toFixed(2);
  const cx = ox + s / 2, cy = oy + s / 2;
  const r = s * 0.16, w = f(s * 0.045); // 1.5x the in-app stroke so it reads at launcher sizes
  const parts = [];
  parts.push(`<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(s * 0.46)}" fill="none" stroke="${GOLD}" stroke-opacity="0.45" stroke-width="${w}"/>`);
  parts.push(`<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(r)}" fill="${GOLD}"/>`);
  const d = [];
  for (const side of [-1, 1]) {
    for (let i = 0; i < 3; i++) {
      const len = s * (0.32 - i * 0.07);
      const y = cy + i * s * 0.06;
      const sx = cx + side * (r + s * 0.04);
      const ex = sx + side * len, ey = y - s * (0.1 - i * 0.03);
      const qx = (sx + ex) / 2, qy = y + s * 0.04;
      d.push(`M${f(sx)} ${f(y)}Q${f(qx)} ${f(qy)} ${f(ex)} ${f(ey)}`);
    }
  }
  d.push(`M${f(cx - s * 0.18)} ${f(cy + s * 0.36)}L${f(cx)} ${f(cy + s * 0.2)}L${f(cx + s * 0.18)} ${f(cy + s * 0.36)}`);
  parts.push(`<path d="${d.join('')}" fill="none" stroke="${GOLD}" stroke-width="${w}" stroke-linecap="round"/>`);
  return parts.join('\n  ');
}

function svg(size, body, background) {
  const bg = background
    ? `<defs><radialGradient id="bg" cx="50%" cy="45%" r="70%"><stop offset="0" stop-color="${BG_INNER}"/><stop offset="1" stop-color="${BG_OUTER}"/></radialGradient></defs>
  <rect width="${size}" height="${size}" fill="url(#bg)"/>
  `
    : '';
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="0 0 ${size} ${size}">
  ${bg}${body}
</svg>
`;
}

const root = path.join(__dirname, '..');
const out = path.join(root, 'assets', 'launcher');
fs.mkdirSync(out, { recursive: true });
const S = 1024;
// Full icon (iOS, web, legacy Android): emblem fills ~75 % of the square.
const full = svg(S, emblem(760, (S - 760) / 2, (S - 760) / 2), true);
fs.writeFileSync(path.join(out, 'icon.svg'), full);
// Android adaptive foreground: keep everything inside the 66 % safe zone.
fs.writeFileSync(path.join(out, 'icon_foreground.svg'), svg(S, emblem(580, (S - 580) / 2, (S - 580) / 2), false));
fs.writeFileSync(path.join(root, 'assets', 'images', 'brand', 'museum-icon.svg'), full);
console.log('written to', out);
