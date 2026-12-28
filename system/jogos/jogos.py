#!/usr/bin/env python3
"""Contagem de jogos no menu e cópia de jogos e BIOS a partir do pendrive.

  jogos.py contar               refaz os números "24 JOGOS" do tema
  jogos.py importar PASTA       copia de PASTA/Jogos e PASTA/BIOS e escreve PASTA/RELATORIO.txt
  jogos.py preparar PASTA       cria as pastas vazias e o LEIA-ME

Roda como o usuário do console, nunca como root. Nada é apagado nem substituído no console.
"""
import hashlib, os, re, shutil, struct, subprocess, sys, unicodedata
import xml.etree.ElementTree as ET

RAIZ = os.environ.get('CARVALHO_RAIZ', '')  # só para testes
CASA = os.path.expanduser('~')
ROMS, BIOS = CASA + '/RetroPie/roms', CASA + '/RetroPie/BIOS'
MENU = RAIZ + '/opt/retropie/configs/all/emulationstation'
RESERVA = int(os.environ.get('CARVALHO_RESERVA', 1 << 30))  # espaço que sempre sobra no cartão

# Nome da pasta no pendrive -> pasta do RetroPie
CONSOLES = {
    'Fliperama': 'arcade', 'Super Nintendo': 'snes', 'Nintendinho': 'nes', 'Nintendo 64': 'n64', 'Game Boy': 'gb',
    'Game Boy Color': 'gbc', 'Game Boy Advance': 'gba', 'Mega Drive': 'megadrive', 'Sega CD': 'segacd', 'Mega Drive 32X': 'sega32x',
    'Master System': 'mastersystem', 'Game Gear': 'gamegear', 'Dreamcast': 'dreamcast', 'PlayStation': 'psx', 'PSP': 'psp',
    'PC Engine': 'pcengine', 'Atari 2600': 'atari2600', 'Neo Geo Pocket': 'ngp', 'Neo Geo Pocket Color': 'ngpc',
}
# BIOS: destino, soma MD5 da documentação do Libretro e quem usa. Reconhecida pelo conteúdo ou pelo nome
LISTA_BIOS = [
    ('scph1001.bin', '924e392ed05558ffdb115408c263dccf', 'PlayStation'),
    ('scph5501.bin', '490f666e1afb15b7362b406ed1cea246', 'PlayStation'),
    ('scph7001.bin', '1e68c231d0896b7eadcad1d7d8e76129', 'PlayStation'),
    ('scph101.bin', '6e3735ff4c7dc899ee98981385f6f3d0', 'PlayStation'),
    ('bios_CD_U.bin', '854b9150240a198070150e4566ae1290', 'Sega CD (jogos dos EUA)'),
    ('bios_CD_E.bin', 'e66fa1dc5820d254611fdcdba0662372', 'Sega CD (jogos da Europa)'),
    ('bios_CD_J.bin', '278a9397d192149e84e820ac621a8edd', 'Sega CD (jogos do Japão)'),
    ('syscard3.pce', '38179df8f4ac870017db21ebcbf53114', 'PC Engine CD'),
    ('gba_bios.bin', 'a860e8c0b6d573d191e4ec7db1b1e4f6', 'Game Boy Advance'),
    ('dc/dc_boot.bin', 'e10c53c2f8b90bab96ead2d368858623', 'Dreamcast'),
    ('dc/dc_flash.bin', None, 'Dreamcast'),
    ('neogeo.zip', None, 'Neo Geo'),
]
BIOS_FLIPERAMA = {'neogeo.zip', 'pgm.zip', 'qsound.zip', 'qsound_hle.zip', 'decocass.zip', 'isgsm.zip', 'skns.zip', 'naomi.zip', 'awbios.zip', 'cpzn1.zip', 'cpzn2.zip'}
PEDACOS = {'.bin', '.img', '.raw', '.sub', '.sbi', '.iso', '.wav'}  # partes de um disco, ao lado do .cue/.gdi/.ccd/.m3u
INDICES = {'.cue', '.gdi', '.ccd', '.m3u', '.mds', '.toc'}


def sistemas():
    """pasta -> (nome do tema, extensões aceitas), como o menu enxerga"""
    lista = {}
    for arq in (MENU + '/es_systems.cfg', RAIZ + '/etc/emulationstation/es_systems.cfg'):
        if os.path.isfile(arq):
            for s in ET.parse(arq).getroot().iter('system'):
                pasta = os.path.basename((s.findtext('path') or '').rstrip('/'))
                lista[pasta] = (s.findtext('theme') or pasta, {e.lower() for e in (s.findtext('extension') or '').split()})
            break
    return lista


# ---- contagem ----
# Silkscreen (OFL), a fonte em pixel do tema: cinco linhas por letra
LETRAS = {
    '0': '..##.. .#..#. .#..#. .#..#. ..##..',
    '1': '.##.. ..#.. ..#.. ..#.. .###.',
    '2': '.###.. ....#. ..##.. .#.... .####.',
    '3': '.###.. ....#. ..##.. ....#. .###..',
    '4': '.#.#.. .#.#.. .####. ...#.. ...#..',
    '5': '.####. .#.... .###.. ....#. .###..',
    '6': '..##.. .#.... .###.. .#..#. ..##..',
    '7': '.####. ....#. ...#.. ..#... ..#...',
    '8': '..##.. .#..#. ..##.. .#..#. ..##..',
    '9': '..##.. .#..#. ..###. ....#. ..##..',
    'J': '....#. ....#. ....#. .#..#. ..##..',
    'O': '..##.. .#..#. .#..#. .#..#. ..##..',
    'G': '..###. .#.... .#.##. .#..#. ..##..',
    'S': '..###. .#.... ..##.. ....#. .###..',
    ' ': '.... .... .... .... ....',
}


def desenho(frase):
    d, x = '', 0
    for c in frase:
        linhas = LETRAS[c].split()
        d += ''.join(f'M{(x + i) * 4} {j * 4}h4v4h-4z' for j, linha in enumerate(linhas) for i, p in enumerate(linha) if p == '#')
        x += len(linhas[0])
    w = max(4, x * 4)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="20" viewBox="0 0 {w} 20"><path fill="#C5A059" d="{d or "M0 0h0z"}"/></svg>\n'


def contar():
    tema = MENU + '/themes/carvalho'
    if not os.path.isdir(tema):
        return
    totais, geral = {}, 0
    for pasta, (nome, exts) in sistemas().items():
        n = sum(1 for _, _, arqs in os.walk(f'{ROMS}/{pasta}') for a in arqs
                if not a.startswith('.') and os.path.splitext(a)[1].lower() in exts and a.lower() not in BIOS_FLIPERAMA)
        totais[nome] = totais.get(nome, 0) + n
        geral += n if pasta != 'retropie' else 0
    totais['auto-allgames'] = geral
    for nome in os.listdir(tema):
        if os.path.isfile(f'{tema}/{nome}/theme.xml'):
            n = totais.get(nome, 0) if nome != 'retropie' else 0
            with open(f'{tema}/{nome}/jogos.svg', 'w') as f:
                f.write(desenho(f'{n} JOGO{"S" if n > 1 else ""}' if n else ''))


# ---- pendrive ----
def simples(s):
    return re.sub('[^a-z0-9]', '', unicodedata.normalize('NFD', s.lower()))


def md5(arq):
    h = hashlib.md5()
    with open(arq, 'rb') as f:
        for parte in iter(lambda: f.read(1 << 20), b''):
            h.update(parte)
    return h.hexdigest()


def tamanho_imagem(arq):
    """Largura e altura de um PNG ou JPEG"""
    with open(arq, 'rb') as f:
        b = f.read(1 << 18)
    if b[:8] == b'\x89PNG\r\n\x1a\n':
        return struct.unpack('>II', b[16:24])
    i = 2
    while b[:2] == b'\xff\xd8' and i + 9 < len(b) and b[i] == 0xFF:
        if 0xC0 <= b[i + 1] <= 0xCF and b[i + 1] not in (0xC4, 0xC8, 0xCC):
            return struct.unpack('>HH', b[i + 5:i + 9])[::-1]
        i += 2 + struct.unpack('>H', b[i + 2:i + 4])[0]
    return None


class SemEspaco(Exception):
    pass


def copiar(origem, destino):
    """'novo', 'igual' ou 'diferente' (já havia outro com esse nome: fica o que estava)"""
    tam = os.path.getsize(origem)
    if os.path.lexists(destino):
        return 'igual' if os.path.isfile(destino) and os.path.getsize(destino) == tam else 'diferente'
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    if shutil.disk_usage(os.path.dirname(destino)).free - tam < RESERVA:
        raise SemEspaco
    tmp = os.path.join(os.path.dirname(destino), '.copiando')
    try:
        with open(origem, 'rb') as a, open(tmp, 'wb') as b:
            shutil.copyfileobj(a, b, 1 << 20)
            b.flush()
            os.fsync(b.fileno())
        os.rename(tmp, destino)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)
    return 'novo'


def arquivos(pasta):
    """Arquivos comuns, sem ocultos, atalhos nem nomes com caracteres de controle"""
    for raiz, dirs, arqs in os.walk(pasta):
        dirs[:] = sorted(d for d in dirs if not d.startswith('.') and not os.path.islink(os.path.join(raiz, d)))
        for a in sorted(arqs):
            c = os.path.join(raiz, a)
            if not a.startswith(('.', '~')) and a.isprintable() and a.lower() not in ('thumbs.db', 'desktop.ini', 'leia-me.txt') and os.path.isfile(c) and not os.path.islink(c):
                yield c


def por_imagem(pasta, imagens):
    """Liga cada imagem ao jogo na ficha do menu, sem mexer no que já está lá"""
    arq = f'{MENU}/gamelists/{pasta}/gamelist.xml'
    if os.path.isfile(f'{ROMS}/{pasta}/gamelist.xml'):
        arq = f'{ROMS}/{pasta}/gamelist.xml'
    lista = ET.parse(arq).getroot() if os.path.isfile(arq) else ET.Element('gameList')
    jogos = {g.findtext('path'): g for g in lista.iter('game')}
    for rom, imagem in imagens.items():
        g = jogos.get('./' + rom)
        if g is None:
            g = ET.SubElement(lista, 'game')
            ET.SubElement(g, 'path').text = './' + rom
            ET.SubElement(g, 'name').text = re.sub(r'\s*[(\[][^)\]]*[)\]]', '', os.path.splitext(os.path.basename(rom))[0]).strip()
        if not g.findtext('image'):
            (g.find('image') if g.find('image') is not None else ET.SubElement(g, 'image')).text = imagem
    os.makedirs(os.path.dirname(arq), exist_ok=True)
    ET.ElementTree(lista).write(arq + '.novo', encoding='utf-8', xml_declaration=True)
    os.replace(arq + '.novo', arq)


def importar(base):
    rel, novos, iguais, cheio = [], 0, 0, False
    avisos = []
    aceitos = sistemas()
    nomes = {simples(k): v for k, v in CONSOLES.items()}
    nomes.update({v: v for v in CONSOLES.values()})
    titulo = {v: k for k, v in CONSOLES.items()}
    origem = base + '/Jogos'
    for entrada in sorted(os.listdir(origem)) if os.path.isdir(origem) else []:
        cheia = os.path.join(origem, entrada)
        if entrada.startswith('.') or os.path.islink(cheia):
            continue
        if not os.path.isdir(cheia):
            if entrada.lower() not in ('leia-me.txt', 'desktop.ini', 'thumbs.db'):
                avisos.append(f'{entrada}: está solto em Jogos. Coloque dentro da pasta do console.')
            continue
        pasta = nomes.get(simples(entrada))
        if not pasta or pasta not in aceitos:
            avisos.append(f'pasta "{entrada}": console desconhecido ou sem emulador instalado.')
            continue
        exts, copiados, imagens = aceitos[pasta][1], [], {}
        lista = list(arquivos(cheia))
        discos = {os.path.dirname(a) for a in lista if os.path.splitext(a)[1].lower() in INDICES}
        for a in lista:
            rel_a = os.path.relpath(a, cheia)
            ext = os.path.splitext(a)[1].lower()
            if ext in ('.png', '.jpg', '.jpeg'):
                imagens[os.path.splitext(rel_a)[0]] = a
                continue
            if not (ext in exts or ext in PEDACOS and os.path.dirname(a) in discos) or ext == '.sh':
                avisos.append(f'{entrada}/{rel_a}: este console não abre arquivos {ext or "sem extensão"}.')
                continue
            try:
                r = copiar(a, f'{ROMS}/{pasta}/{rel_a}')
            except SemEspaco:
                cheio = True
                avisos.append(f'{entrada}/{rel_a}: NÃO copiado, o cartão está cheio.')
                continue
            except OSError as e:
                avisos.append(f'{entrada}/{rel_a}: NÃO copiado ({e.strerror}).')
                continue
            novos += r == 'novo'
            iguais += r == 'igual'
            if r == 'novo':
                copiados.append(rel_a)
            elif r == 'diferente':
                avisos.append(f'{entrada}/{rel_a}: já existe outro com esse nome no console; foi mantido o que estava lá.')
        fichas = {}
        for nome, img in imagens.items():
            rom = next((r for r in (os.path.relpath(x, f'{ROMS}/{pasta}') for x in arquivos(f'{ROMS}/{pasta}')) if os.path.splitext(r)[0] == nome and os.path.splitext(r)[1].lower() in exts), None)
            tam = tamanho_imagem(img)
            if not rom:
                avisos.append(f'{entrada}/{os.path.relpath(img, cheia)}: imagem sem um jogo com o mesmo nome.')
            elif not tam or tam[0] > 1280 or tam[1] > 1280:
                avisos.append(f'{entrada}/{os.path.relpath(img, cheia)}: a imagem precisa ser PNG ou JPG de até 1280 x 1280.')
            else:
                destino = f'{MENU}/carvalho/imagens/{pasta}/{os.path.relpath(img, cheia)}'
                try:
                    novos += copiar(img, destino) == 'novo'
                    fichas[rom] = destino
                except (SemEspaco, OSError):
                    avisos.append(f'{entrada}/{os.path.relpath(img, cheia)}: NÃO copiada.')
        if fichas:
            try:
                por_imagem(pasta, fichas)
            except ET.ParseError:
                avisos.append(f'{entrada}: a ficha de jogos está com erro; as imagens não foram ligadas.')
        if copiados:
            rel.append(f'{titulo[pasta]}: {len(copiados)} arquivo(s) novo(s)')
            rel += [f'    {c}' for c in copiados]

    por_nome = {os.path.basename(d).lower(): d for d, _, _ in LISTA_BIOS}
    por_soma = {s: d for d, s, _ in LISTA_BIOS if s}
    somas = {d: s for d, s, _ in LISTA_BIOS}
    for a in arquivos(base + '/BIOS'):
        nome = os.path.basename(a)
        soma = md5(a) if os.path.getsize(a) < 1 << 24 else ''
        destino = por_soma.get(soma) or por_nome.get(nome.lower())
        if not destino:
            avisos.append(f'BIOS/{nome}: não reconhecida, não foi copiada.')
            continue
        if somas[destino] and soma != somas[destino]:
            avisos.append(f'BIOS/{nome}: é de uma versão diferente da recomendada; pode não funcionar.')
        alvo = f'{ROMS}/arcade/neogeo.zip' if destino == 'neogeo.zip' else f'{BIOS}/{destino}'
        try:
            r = copiar(a, alvo)
        except (SemEspaco, OSError):
            avisos.append(f'BIOS/{nome}: NÃO copiada.')
            continue
        novos += r == 'novo'
        iguais += r == 'igual'
        if r == 'novo':
            rel.append(f'BIOS: {nome} instalada como {destino}')
        elif r == 'diferente':
            avisos.append(f'BIOS/{nome}: já existe outra no console; foi mantida a que estava lá.')

    texto = ['RELATÓRIO DO CONSOLE - Barbearia Carvalho', '', f'{novos} arquivo(s) novo(s), {iguais} já estava(m) no console.', '']
    if cheio:
        texto += ['*** O CARTÃO DO CONSOLE ESTÁ CHEIO ***', '']
    texto += rel + ([''] if rel else [])
    if avisos:
        texto += ['ATENÇÃO:'] + ['  - ' + a for a in avisos] + ['']
    texto += situacao_bios() + ['', f'Espaço livre no cartão: {shutil.disk_usage(ROMS).free / 1e9:.1f} GB', '']
    conferir = os.path.join(os.path.dirname(os.path.realpath(__file__)), 'scripts/conferir-jogos.sh')
    if os.path.isfile(conferir):
        s = subprocess.run(['bash', conferir, '--faltando'], capture_output=True, text=True, env={**os.environ, 'ROMS': ROMS})
        texto += ['CATÁLOGO DA BARBEARIA:', s.stdout]
    texto = '\n'.join(texto)
    try:
        with open(base + '/RELATORIO.txt', 'w', encoding='utf-8-sig', newline='\r\n') as f:
            f.write(texto)
    except OSError:
        pass  # pendrive protegido contra gravação
    with open(CASA + '/RetroPie/relatorio-pendrive.txt', 'w') as f:
        f.write(texto)
    contar()
    return novos


def situacao_bios():
    linhas = ['BIOS NO CONSOLE:']
    for d, _, uso in LISTA_BIOS:
        tem = os.path.isfile(f'{ROMS}/arcade/{d}' if d == 'neogeo.zip' else f'{BIOS}/{d}')
        linhas.append(f'  [{"x" if tem else " "}] {os.path.basename(d):<15} {uso}')
    return linhas + ['  PlayStation precisa de só uma das quatro.']


LEIAME = """PENDRIVE DO CONSOLE - Barbearia Carvalho

1. Coloque cada jogo em Jogos, dentro da pasta do console dele.
2. Coloque os arquivos de BIOS na pasta BIOS. O nome não importa: o console reconhece pelo conteúdo.
3. Espete o pendrive no console, com ele ligado.
4. Quando o menu fechar e abrir de novo, terminou. Pode tirar o pendrive.
5. Abra o RELATORIO.txt no computador para ver o que entrou e o que falta.

- Se alguém estiver jogando, o menu só recarrega quando a partida acabar.
- Imagem do jogo (opcional): um PNG ou JPG com o mesmo nome do arquivo do jogo, até 1280 x 1280.
- Jogos de fliperama (.zip): não mude o nome do arquivo e não descompacte.
- Jogos em disco: mantenha juntos o .cue e o .bin. Se puder, use .chd, que ocupa menos.
- Nada é apagado do console por aqui.
- Não apague o chave.txt: é ele que autoriza este pendrive. Não empreste nem copie.

Use só jogos e BIOS que você tem o direito de usar.
"""


def preparar(base):
    for nome in CONSOLES:
        os.makedirs(f'{base}/Jogos/{nome}', exist_ok=True)
    os.makedirs(base + '/BIOS', exist_ok=True)
    with open(base + '/LEIA-ME.txt', 'w', encoding='utf-8-sig', newline='\r\n') as f:
        f.write(LEIAME)


if __name__ == '__main__':
    acao = sys.argv[1] if len(sys.argv) > 1 else ''
    if acao == 'contar':
        contar()
    elif acao == 'bios':
        print('\n'.join(situacao_bios()))
    elif acao == 'preparar' and len(sys.argv) == 3:
        preparar(sys.argv[2])
    elif acao == 'importar' and len(sys.argv) == 3:
        sys.exit(10 if importar(sys.argv[2]) else 0)  # 10 = entrou algo novo
    else:
        sys.exit(__doc__)
