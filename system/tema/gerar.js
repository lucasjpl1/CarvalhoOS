// Gera as peças em SVG e as pastas de console do tema. Só é preciso ao mudar o desenho:
//   node system/tema/gerar.js
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const TEMA = path.join(__dirname, 'carvalho');
const CONSOLES = require('./consoles'), abrir = (ttf) => require('./letras')(path.join(TEMA, 'fontes', ttf));
const serifa = abrir('PlayfairDisplay-Bold.ttf'), pixel = abrir('Silkscreen-Regular.ttf');
const C = { fundo: '#121212', card: '#222222', verde: '#16221C', dourado: '#C5A059', vermelho: '#B83A2D', creme: '#F4EBD0', cinza: '#A0A0A0' };

// Texto em pixel: Silkscreen, com maiúsculas de 5 pixels de altura; p = tamanho do pixel, y = topo da letra.
// Os sinais que ela não tem são desenhados aqui, em 5 x 7 pixels menores
const SINAIS = { '<': [2, 6, 14, 30, 14, 6, 2], '>': [8, 12, 14, 15, 14, 12, 8], '\u221e': [0, 0, 10, 21, 21, 10, 0] };
const avanco = (c, p) => SINAIS[c] ? 6 * (p - 1) : pixel.largura(c, 8 * p);
const largura = (s, p) => [...s].reduce((v, c) => v + avanco(c, p), 0);
function texto(s, x, y, p, cor) {
    let corpo = '';
    for (const c of s) {
        if (SINAIS[c]) {
            const e = p - 1, topo = y + (5 * p - 7 * e) / 2; let d = '';
            SINAIS[c].forEach((linha, j) => { for (let i = 0; i < 5; i++) if (linha >> (4 - i) & 1) d += `M${x + i * e} ${topo + j * e}h${e}v${e}h-${e}z`; });
            corpo += `<path fill="${cor}" d="${d}"/>`;
        } else if (c === '\u00c9') { // acento mais baixo que o da fonte, para caber no rodapé
            corpo += pixel.texto('E', x, y + 5 * p, 8 * p, cor) + `<path fill="${cor}" d="M${x + 2 * p} ${y - 2 * p}h${2 * p}v${p}h-${2 * p}z"/>`;
        } else if (c !== ' ') corpo += pixel.texto(c, x, y + 5 * p, 8 * p, cor);
        x += avanco(c, p);
    }
    return corpo;
}
const ret = (x, y, w, h, cor, extra = '') => `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${cor}" ${extra}/>`;
const salvar = (nome, w, h, corpo) => fs.writeFileSync(path.join(TEMA, 'arte', nome + '.svg'), `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${corpo}</svg>\n`);
const borda = (w, h, b, dentro, cor) => ret(0, 0, w, h, cor) + ret(b, b, w - 2 * b, h - 2 * b, dentro);

// O menu guarda poucas imagens na memória (80 a 100 MB) e apaga as que não cabem. Por isso o fundo
// é uma faixa de 8 px esticada e as linhas de TV são um ladrilho: juntos, menos de 0,1 MB
function png(nome, w, h, cor) { // cor(x, y) = [r, g, b, a]
    const cru = Buffer.alloc((w * 4 + 1) * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) cru.set(cor(x, y), y * (w * 4 + 1) + 1 + x * 4);
    const parte = (tipo, d) => {
        const b = Buffer.concat([Buffer.alloc(4), Buffer.from(tipo), d, Buffer.alloc(4)]);
        b.writeUInt32BE(d.length); b.writeUInt32BE(crc(b.subarray(4, 8 + d.length)), 8 + d.length);
        return b;
    };
    const topo = Buffer.alloc(13); topo.writeUInt32BE(w); topo.writeUInt32BE(h, 4); topo.set([8, 6], 8);
    fs.writeFileSync(path.join(TEMA, 'arte', nome + '.png'), Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'),
        parte('IHDR', topo), parte('IDAT', zlib.deflateSync(cru, { level: 9 })), parte('IEND', Buffer.alloc(0))]));
}
function crc(b) {
    let c = ~0;
    for (const v of b) { c ^= v; for (let k = 0; k < 8; k++) c = c & 1 ? c >>> 1 ^ 0xEDB88320 : c >>> 1; }
    return ~c >>> 0;
}
const rgb = (hex) => [1, 3, 5].map((n) => parseInt(hex.slice(n, n + 2), 16)).concat(255);

// Fundo: grafite com tábuas de madeira quase invisíveis
png('fundo', 1920, 8, (x) => {
    const n = Math.floor(x / 240), d = x % 240, veio = 40 + n * 13, risco = 150 - n * 7;
    if (d >= risco && d < risco + 3) return rgb('#181512');
    if (d >= veio && d < veio + 2) return rgb('#191613');
    return rgb(d >= 238 ? C.fundo : ['#141312', '#161412', '#131211', '#151311'][n * 3 % 4]);
});
png('scanlines', 16, 4, (x, y) => [0, 0, 0, y ? 0 : 26]);

salvar('filete', 1728, 2, ret(0, 0, 1728, 2, C.dourado));
// Card em foco: borda dupla e um brilho dourado em volta, já desenhado (o menu não calcula luz)
let foco = '';
for (let i = 0; i < 12; i++) foco += `<rect x="${i * 2}" y="${i * 2}" width="${472 - i * 4}" height="${656 - i * 4}" rx="${24 - i * 2}" fill="${C.dourado}" fill-opacity="0.025"/>`;
salvar('foco', 472, 656, foco + ret(24, 24, 424, 608, C.dourado) + ret(28, 28, 416, 600, C.fundo) + ret(32, 32, 408, 592, C.verde));
const frase = 'SALA DE ESPERA \u00b7 ESCOLHA O CONSOLE';
salvar('subtitulo', largura(frase, 4), 20, texto(frase, 0, 0, 4, C.dourado));
salvar('seletor', 900, 78, borda(900, 78, 3, C.verde, C.dourado) + `<path fill="${C.dourado}" d="M22 23L46 39L22 55z"/>`);
// Moldura da TV: a tela 4:3 tem 704x528 e começa em 24,24
salvar('moldura', 752, 576, ret(0, 0, 752, 576, C.dourado) + ret(3, 3, 746, 570, C.card) + ret(21, 21, 710, 534, '#000000') + ret(24, 24, 704, 528, '#0B0E0C'));

const selo = largura('FREE PLAY', 6) + 36;
salvar('freeplay', selo, 56, ret(0, 0, selo, 56, C.vermelho) + texto('FREE PLAY', 18, 13, 6, C.creme));
// Selo vermelho de jogadores: o número é escrito pelo menu antes do P
salvar('jogadores', 128, 48, ret(0, 0, 128, 48, C.vermelho) + texto('P', 84, 9, 6, C.creme));

function rodape(nome, itens) {
    let x = 0, corpo = '';
    for (const [botao, rotulo, cor] of itens) {
        const w = largura(botao, 5) + 20;
        corpo += ret(x, 0, w, 48, cor) + texto(botao, x + 10, 12, 5, C.creme); x += w + 16;
        corpo += texto(rotulo, x, 12, 5, C.creme); x += largura(rotulo, 5) + 56;
    }
    const creditos = 'CR\u00c9DITOS: \u221e';
    salvar(nome, 1728, 48, corpo + texto(creditos, 1728 - largura(creditos, 5), 12, 5, C.dourado));
}
rodape('rodape-consoles', [['A', 'ENTRAR', C.vermelho], ['< >', 'NAVEGAR', '#3A3A3A']]);
rodape('rodape-jogos', [['A', 'JOGAR', C.vermelho], ['B', 'VOLTAR', '#3A3A3A']]);

// Nome de cada console no menu. Os que não estão aqui usam o nome do RetroPie
const NOMES = {
    'auto-allgames': 'Todos os Jogos', 'auto-favorites': 'Favoritos', 'auto-lastplayed': 'Jogados por Último', ports: 'Jogos Extras',
    arcade: 'Fliperama', fba: 'Fliperama FBA', mame: 'Fliperama MAME', neogeo: 'Neo Geo', snes: 'Super Nintendo', nes: 'Nintendinho', n64: 'Nintendo 64',
    megadrive: 'Mega Drive', genesis: 'Mega Drive', segacd: 'Sega CD', sega32x: 'Mega Drive 32X', mastersystem: 'Master System', gamegear: 'Game Gear',
    psx: 'PlayStation', psp: 'PSP', dreamcast: 'Dreamcast', atari2600: 'Atari 2600', gb: 'Game Boy', gbc: 'Game Boy Color', gba: 'Game Boy Advance',
    pcengine: 'PC Engine', ngp: 'Neo Geo Pocket', ngpc: 'Neo Geo Pocket Color', retropie: 'Configurações',
};
// Card de cada console: desenho em cima e nome embaixo, em uma ou duas linhas
function card(pasta, nome) {
    const cabe = (s) => serifa.largura(s, 46) <= 370, palavras = nome.split(' ');
    const maior = (l) => Math.max(...l.map((s) => serifa.largura(s, 46)));
    let linhas = [nome];
    if (!cabe(nome)) linhas = palavras.slice(1).map((_, i) => [palavras.slice(0, i + 1).join(' '), palavras.slice(i + 1).join(' ')]).sort((a, b) => maior(a) - maior(b))[0] || linhas;
    const px = Math.min(46, ...linhas.map((s) => 46 * 370 / serifa.largura(s, 46)));
    const nomes = linhas.map((s, i) => serifa.texto(s, (416 - serifa.largura(s, px)) / 2, (linhas.length > 1 ? 402 : 428) + i * 54, px, C.creme)).join('');
    fs.writeFileSync(path.join(TEMA, pasta, 'card.svg'), `<svg xmlns="http://www.w3.org/2000/svg" width="416" height="545" viewBox="0 0 416 545">`
        + `<rect width="416" height="545" fill="#FFFFFF" fill-opacity="0.05"/>` + ret(24, 24, 368, 312, '#0F0F0F') + ret(24, 268, 368, 68, '#1B1815')
        + `<g transform="translate(30 30)">${CONSOLES[pasta]}</g>${nomes}</svg>\n`);
}
for (const [pasta, nome] of Object.entries(NOMES)) {
    fs.mkdirSync(path.join(TEMA, pasta), { recursive: true });
    card(pasta, nome);
    fs.writeFileSync(path.join(TEMA, pasta, 'theme.xml'), `<theme>
	<formatVersion>6</formatVersion>
	<resolution>1920 1080</resolution>
	<include>./../theme.xml</include>
	<view name="system">
		<image name="logo">
			<path>./card.svg</path>
		</image>
		<image name="contagem" extra="true">
			<path>./jogos.svg</path>
		</image>
	</view>
	<view name="basic, detailed, video, grid">
		<text name="titulo" extra="true">
			<text>${nome}</text>
		</text>
		<image name="contagem" extra="true">
			<path>./jogos.svg</path>
		</image>
	</view>
</theme>
`);
}
console.log('FREE PLAY', selo, '| subtitulo', largura(frase, 4));
