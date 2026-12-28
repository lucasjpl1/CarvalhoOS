// Transforma texto em contorno SVG a partir de um arquivo .ttf (o menu não escreve texto dentro de SVG).
const fs = require('fs');
module.exports = function abrir(arquivo) {
    const b = fs.readFileSync(arquivo), t = {};
    for (let i = 0; i < b.readUInt16BE(4); i++) { const o = 12 + i * 16; t[b.toString('latin1', o, o + 4)] = b.readUInt32BE(o + 8); }
    const em = b.readUInt16BE(t.head + 18), longo = b.readInt16BE(t.head + 50), nh = b.readUInt16BE(t.hhea + 34);
    let mapa;
    for (let i = 0; i < b.readUInt16BE(t.cmap + 2); i++) { const o = t.cmap + b.readUInt32BE(t.cmap + 8 + i * 8); if (b.readUInt16BE(o) === 4) mapa = o; }
    const indice = (u) => {
        const n = b.readUInt16BE(mapa + 6), fim = mapa + 14, ini = fim + n + 2;
        for (let i = 0; i < n; i += 2) if (u <= b.readUInt16BE(fim + i)) {
            const a = b.readUInt16BE(ini + i), salto = ini + 2 * n + i, r = b.readUInt16BE(salto);
            if (u < a) return 0;
            const g = r ? b.readUInt16BE(salto + r + (u - a) * 2) : u;
            return g ? (g + b.readUInt16BE(ini + n + i)) & 65535 : 0;
        }
        return 0;
    };
    const avanco = (g) => b.readUInt16BE(t.hmtx + Math.min(g, nh - 1) * 4);
    const onde = (g) => longo ? b.readUInt32BE(t.loca + g * 4) : b.readUInt16BE(t.loca + g * 2) * 2;
    function contornos(g) {
        let o = t.glyf + onde(g); if (onde(g) === onde(g + 1)) return [];
        const n = b.readInt16BE(o); o += 10;
        if (n < 0) { // letra acentuada: soma de outras duas
            const tudo = []; let f;
            do {
                f = b.readUInt16BE(o); const parte = b.readUInt16BE(o + 2); o += 4; let dx, dy;
                if (f & 1) { dx = b.readInt16BE(o); dy = b.readInt16BE(o + 2); o += 4; } else { dx = b.readInt8(o); dy = b.readInt8(o + 1); o += 2; }
                o += f & 8 ? 2 : f & 64 ? 4 : f & 128 ? 8 : 0;
                tudo.push(...contornos(parte).map((k) => k.map((q) => ({ ...q, x: q.x + dx, y: q.y + dy }))));
            } while (f & 32);
            return tudo;
        }
        const fins = Array.from({ length: n }, (_, i) => b.readUInt16BE(o + i * 2)); o += n * 2; o += 2 + b.readUInt16BE(o);
        const total = fins[n - 1] + 1, fl = [];
        while (fl.length < total) { const f = b[o++]; fl.push(f); if (f & 8) for (let k = b[o++]; k--;) fl.push(f); }
        const eixo = (curto, igual) => { let v = 0; return fl.map((f) => { if (f & curto) v += f & igual ? b[o++] : -b[o++]; else if (!(f & igual)) { v += b.readInt16BE(o); o += 2; } return v; }); };
        const xs = eixo(2, 16), ys = eixo(4, 32); let a = 0;
        return fins.map((z) => { const k = []; for (; a <= z; a++) k.push({ x: xs[a], y: ys[a], on: fl[a] & 1 }); return k; });
    }
    const largura = (s, px) => [...s].reduce((v, ch) => v + avanco(indice(ch.codePointAt(0))), 0) * px / em;
    const texto = (s, x, y, px, cor) => { // x = começo, y = linha de base
        let d = ''; const e = px / em;
        for (const ch of s) {
            const g = indice(ch.codePointAt(0)); if (!g) throw new Error('letra que a fonte não tem: ' + ch);
            const P = (q) => `${(x + q.x * e).toFixed(1)} ${(y - q.y * e).toFixed(1)}`, meio = (p, q) => ({ x: (p.x + q.x) / 2, y: (p.y + q.y) / 2, on: 1 });
            for (const k of contornos(g)) {
                const pts = []; k.forEach((q, i) => { const ant = k[(i || k.length) - 1]; if (!q.on && !ant.on) pts.push(meio(ant, q)); pts.push(q); });
                while (!pts[0].on) pts.push(pts.shift());
                d += 'M' + P(pts[0]);
                for (let i = 1; i <= pts.length; i++) { const q = pts[i % pts.length]; if (q.on) { if (i < pts.length) d += 'L' + P(q); } else { d += `Q${P(q)} ${P(pts[++i % pts.length])}`; } }
                d += 'z';
            }
            x += avanco(g) * e;
        }
        return `<path fill="${cor}" d="${d}"/>`;
    };
    return { texto, largura };
};
