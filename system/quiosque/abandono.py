#!/usr/bin/env python3
"""Fecha o jogo depois de SEGUNDOS sem ninguém tocar no controle ou no teclado; o menu volta sozinho.
Também fecha o jogo que está acabando com a memória, antes que o console inteiro trave.

  abandono.py SEGUNDOS PID    PID = o runcommand.sh do RetroPie que abriu o jogo

Na dúvida, não fecha: se não consegue ler nenhum controle, ou se outro programa segura o controle só para si.
"""
import errno, fcntl, glob, os, select, signal, struct, sys, syslog, time

EVENTO = struct.Struct('llHHi')  # struct input_event do Linux
TECLA, MOUSE, EIXO = 1, 2, 3
EVIOCGABS, EVIOCGRAB = 0x80184540, 0x40044590
MEMORIA = os.environ.get('CARVALHO_MEMINFO', '/proc/meminfo')
RAIZ = os.environ.get('CARVALHO_ENTRADAS', '/dev/input/event*')  # outro caminho só nos testes


def processos():
    """pid -> (pai, início), para achar os filhos e não confundir um pid reaproveitado"""
    lista = {}
    for d in glob.glob('/proc/[0-9]*/stat'):
        try:
            with open(d) as f:
                campos = f.read().rsplit(')', 1)[1].split()
            if campos[0] != 'Z':
                lista[int(d.split('/')[2])] = (int(campos[1]), campos[19])
        except (OSError, IndexError):
            pass
    return lista


def filhos(pid):
    lista, achados, fila = processos(), {}, [pid]
    while fila:
        pai = fila.pop()
        for p, (q, inicio) in lista.items():
            if q == pai and p != os.getpid():
                achados[p] = inicio
                fila.append(p)
    return achados


def primeiro_a_sair(pid):
    """Se o Linux precisar encerrar algo por falta de memória, que seja o jogo, não o menu"""
    for p in filhos(pid):
        try:
            with open(f'/proc/{p}/oom_score_adj', 'w') as f:
                f.write('500')
        except OSError:
            pass


def fechar(pid, prazo=10):
    """Pede para o jogo sair (salva o progresso); o que não sair em `prazo` segundos é encerrado"""
    alvo = filhos(pid)
    for sinal, espera in ((signal.SIGTERM, prazo), (signal.SIGKILL, 2)):
        for p in alvo:
            try:
                os.kill(p, sinal)
            except OSError:
                pass
        fim = time.monotonic() + espera
        while time.monotonic() < fim:
            vivos = processos()
            alvo = {p: i for p, i in alvo.items() if p in vivos and vivos[p][1] == i}
            if not alvo:
                return
            time.sleep(0.2)


def sem_memoria():
    """Menos de 100 MB livres e a memória comprimida quase no fim (ou desligada)"""
    try:
        with open(MEMORIA) as f:
            m = {l.split(':')[0]: int(l.split()[1]) for l in f if ':' in l}
        return m['MemAvailable'] < 100 * 1024 and m['MemAvailable'] + m['SwapFree'] < 220 * 1024
    except (OSError, ValueError, KeyError, IndexError):
        return False


class Controle:
    def __init__(self, caminho):
        self.fd = os.open(caminho, os.O_RDONLY | os.O_NONBLOCK)
        self.eixos = {}

    def folga(self, eixo):
        """1/8 do curso: um analógico gasto treme, e isso não é alguém jogando"""
        try:
            _, menor, maior, _, _, _ = struct.unpack('6i', fcntl.ioctl(self.fd, EVIOCGABS + eixo, bytes(24)))
        except OSError:
            return 0
        return (maior - menor) / 8

    def mexeu(self):
        """Lê o que chegou. OSError quando o controle desliga"""
        sim = False
        while True:
            try:
                dados = os.read(self.fd, EVENTO.size * 64)
            except BlockingIOError:
                return sim
            if not dados:
                return sim
            for _, _, tipo, codigo, valor in EVENTO.iter_unpack(dados[:len(dados) // EVENTO.size * EVENTO.size]):
                if tipo in (TECLA, MOUSE):
                    sim = True
                elif tipo == EIXO:
                    antes, folga = self.eixos.get(codigo, (None, 0))
                    if antes is None:
                        self.eixos[codigo] = (valor, self.folga(codigo))
                    elif abs(valor - antes) > folga:
                        self.eixos[codigo] = (valor, folga)
                        sim = True

    def preso(self):
        """Outro programa pegou o controle só para si: aqui não chega nada, mesmo com alguém jogando"""
        try:
            fcntl.ioctl(self.fd, EVIOCGRAB, 1)
            fcntl.ioctl(self.fd, EVIOCGRAB, 0)
        except OSError as e:
            return e.errno == errno.EBUSY
        return False


def vigiar(limite, pid):
    inicio = processos().get(pid, (0, None))[1]
    if inicio is None:
        return 'jogo não encontrado'
    controles, viu, ultimo, busca = {}, False, time.monotonic(), 0
    while True:
        agora = time.monotonic()
        if sem_memoria():
            fechar(pid, 2)  # sem tempo a perder
            return 'sem memória'
        if agora >= busca:  # a cada 2 s: o jogo ainda está aberto? chegou outro controle?
            busca = agora + 2
            if processos().get(pid, (0, None))[1] != inicio:
                return 'jogo fechado'
            primeiro_a_sair(pid)
            for caminho in glob.glob(RAIZ):
                if caminho not in controles:
                    try:
                        controles[caminho] = Controle(caminho)
                    except OSError:
                        continue
                    ultimo, viu = agora, True  # ligar um controle é sinal de gente
        prontos = select.select([c.fd for c in controles.values()], [], [], 1)[0] if controles else time.sleep(1)
        for caminho, c in list(controles.items()):
            if prontos and c.fd in prontos:
                try:
                    if c.mexeu():
                        ultimo = time.monotonic()
                except OSError:  # desligou: continua contando
                    os.close(c.fd)
                    del controles[caminho]
        if viu and time.monotonic() - ultimo >= limite:
            if any(c.preso() for c in controles.values()):
                ultimo = time.monotonic()
                continue
            fechar(pid)
            return 'abandonado'


if __name__ == '__main__':
    motivo = vigiar(float(sys.argv[1]), int(sys.argv[2]))
    if motivo != 'jogo fechado':
        syslog.syslog('CarvalhoOS: jogo encerrado, ' + motivo)
