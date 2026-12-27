// Prototipo experimental, fora do boot atual: abertura arcade original do CarvalhoOS, desenhada em tempo real.
// Desenha em 480x270 e amplia 4x (pixel nitido) para 1920x1080 via DRM/KMS, sem GPU nem ambiente grafico.
//   ./arcade [--fps 60|30] [--seg 10]      toca na tela
//   ./arcade --quadros PASTA [--fps 30]    grava os quadros em BMP (para gerar o MP4 equivalente)
#include <algorithm>
#include <cerrno>
#include <cmath>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <poll.h>
#include <string>
#include <sys/mman.h>
#include <unistd.h>
#include <vector>
#include <xf86drm.h>
#include <xf86drmMode.h>
#include "logo.h"

static const int W = 480, H = 270, CHAO = 214;
static uint32_t tela[W * H];
static volatile sig_atomic_t parar = 0;

enum : uint32_t {
    FUNDO = 0x121212, MUSGO = 0x16221C, OLIVA = 0x736F36, OLIVA2 = 0x3A3A1E, DOURADO = 0xC5A059,
    OURO = 0xD4AF37, CREME = 0xF4EBD0, VERMELHO = 0xB83A2D, MARROM = 0x5A3A1C, ESCURO = 0x1A120A, BRONZE = 0x8A6630
};

static void px(int x, int y, uint32_t c) { if (x >= 0 && x < W && y >= 0 && y < H) tela[y * W + x] = c; }
static void ret(int x, int y, int w, int h, uint32_t c) {
    int x1 = std::min(W, x + w), y1 = std::min(H, y + h);
    for (int j = std::max(0, y); j < y1; j++) for (int i = std::max(0, x); i < x1; i++) tela[j * W + i] = c;
}
static uint32_t mistura(uint32_t a, uint32_t b, float k) {
    uint32_t r = 0;
    for (int s = 0; s < 24; s += 8) { float x = (a >> s) & 255, y = (b >> s) & 255; r |= uint32_t(x + (y - x) * k) << s; }
    return r;
}
static float suave(float x) { x = std::min(1.f, std::max(0.f, x)); return x * x * (3 - 2 * x); }

static uint32_t cor(char c) {
    switch (c) {
        case 'c': return OLIVA2; case 'C': return OLIVA; case 'b': return BRONZE; case 'B': return DOURADO;
        case 'k': return ESCURO; case 'w': return CREME; case 'r': return VERMELHO; case 'o': return OURO;
        case 'm': return MARROM; case 'R': return 0x7A241B; default: return 0;
    }
}
template <int N> static void sprite(const char *const (&s)[N], int x, int y, int e) {
    for (int j = 0; j < N; j++) for (int i = 0; s[j][i]; i++) if (s[j][i] != '.') ret(x + i * e, y + j * e, e, e, cor(s[j][i]));
}

// Bolota barbeira: personagem original
static const char *const BOLOTA[] = {
    ".......kk.....", "......kk......", "...cccccccc...", "..cCCcCCcCCc..", ".cCcCCcCCcCCc.", ".cCCcCCcCCcCc.",
    ".cccccccccccc.", "..bBBbbbbbbb..", "..bBBbwkbbwk..", "..bBBbwkbbwk..", "..bBbbbbbbbb..", "..bBbmmmmmmmm.",
    "..bbbmmbbmmb..", "...bbbbbbbb...", "...rrrrrrrr...", "....bbbbbb....", "......bb......"};
// Tufo de cabelo rebelde: obstaculo
static const char *const TUFO[] = {
    "..r...r..r..", ".rr.rrr.rr.r", ".rrrrrrrrrrr", "rrrrrrrrrrr.", "rrwkrrrwkrrr", "rrwkrrrwkrrr", ".rrrrrrrrrrr", ".rrrRRRRrrr.", "..RRRRRRRR.."};
static const char *const FOLHA[] = {"...o...", ".o.o.o.", ".ooooo.", "..oBo..", "oooBooo", ".ooBoo.", "...B...", "...B..."};

struct Letra { char c; unsigned char l[7]; };
static const Letra FONTE[] = {
    {'A', {14, 17, 17, 31, 17, 17, 17}}, {'B', {30, 17, 17, 30, 17, 17, 30}}, {'C', {14, 17, 16, 16, 16, 17, 14}},
    {'E', {31, 16, 16, 30, 16, 16, 31}}, {'F', {31, 16, 16, 30, 16, 16, 16}}, {'H', {17, 17, 17, 31, 17, 17, 17}},
    {'I', {14, 4, 4, 4, 4, 4, 14}}, {'L', {16, 16, 16, 16, 16, 16, 31}}, {'N', {17, 25, 21, 19, 17, 17, 17}},
    {'O', {14, 17, 17, 17, 17, 17, 14}}, {'P', {30, 17, 17, 30, 16, 16, 16}}, {'R', {30, 17, 17, 30, 20, 18, 17}},
    {'S', {15, 16, 16, 14, 1, 1, 30}}, {'T', {31, 4, 4, 4, 4, 4, 4}}, {'V', {17, 17, 17, 17, 17, 10, 4}},
    {'0', {14, 17, 19, 21, 25, 17, 14}}, {'1', {4, 12, 4, 4, 4, 4, 14}}, {'2', {14, 17, 1, 6, 8, 16, 31}},
    {'3', {30, 1, 1, 14, 1, 1, 30}}, {'4', {2, 6, 10, 18, 31, 2, 2}}, {'5', {31, 16, 30, 1, 1, 17, 14}},
    {'6', {14, 16, 30, 17, 17, 17, 14}}, {'7', {31, 1, 2, 4, 8, 8, 8}}, {'8', {14, 17, 17, 14, 17, 17, 14}},
    {'9', {14, 17, 17, 15, 1, 1, 14}}};
static void texto(const char *s, int x, int y, int e, uint32_t c) {
    for (; *s; s++, x += 6 * e)
        for (const Letra &f : FONTE) if (f.c == *s)
            for (int j = 0; j < 7; j++) for (int i = 0; i < 5; i++) if (f.l[j] >> (4 - i) & 1) ret(x + i * e, y + j * e, e, e, c);
}
static void centro(const char *s, int y, int e, uint32_t c) { texto(s, (W - (int(strlen(s)) * 6 - 1) * e) / 2, y, e, c); }

static const float VEL = 130, XH = 130;
static const float SALTOS[] = {1.9f, 3.3f, 4.7f, 6.1f};
static float altura(float t) {
    for (float s : SALTOS) { float d = (t - s) / 0.42f; if (d > -1 && d < 1) return 58 * (1 - d * d); }
    return 0;
}
static uint32_t acaso(uint32_t n) { n = (n ^ 61) ^ (n >> 16); n *= 9; n ^= n >> 4; n *= 0x27d4eb2d; return n ^ (n >> 15); }

static void cenario(float t) {
    for (int y = 0; y < H; y++) { uint32_t c = mistura(FUNDO, MUSGO, y / float(CHAO)); for (int x = 0; x < W; x++) tela[y * W + x] = c; }
    for (int i = 0; i < 40; i++) px(acaso(i) % W, acaso(i + 99) % 110, (int(t * 3) + i) % 7 ? 0x55503Au : uint32_t(CREME));
    for (int x = 0; x < W; x++) { // colinas
        float a = x + t * 16;
        ret(x, 168 - int(14 * std::sin(a * .013f) + 8 * std::sin(a * .031f)), 1, 60, 0x1B2A22);
    }
    for (int i = 0; i < 9; i++) { // carvalhos
        int x = int(std::fmod(i * 75 - t * 45 + 6750, 675)) - 90, v = i % 3 * 8;
        ret(x + 32, 150 - v, 8, 66 + v, 0x2A2116);
        const int f[][4] = {{8, 118, 56, 30}, {0, 128, 72, 18}, {18, 106, 36, 14}, {14, 144, 20, 8}, {46, 144, 16, 8}};
        for (auto &r : f) ret(x + r[0], r[1] - v, r[2], r[3], 0x26351F);
        ret(x + 14, 122 - v, 14, 4, 0x34462A); ret(x + 40, 130 - v, 18, 4, 0x34462A);
    }
    for (int i = 0; i < 3; i++) { // postes de barbeiro
        int x = int(std::fmod(i * 260 + 200 - t * 90 + 7800, 780)) - 40;
        ret(x - 2, CHAO - 70, 18, 6, DOURADO); ret(x - 2, CHAO - 8, 18, 8, DOURADO); ret(x + 3, CHAO - 76, 8, 6, OURO);
        for (int y = 0; y < 56; y++) for (int k = 0; k < 14; k++) {
            int f = (k + y + int(t * 24)) % 24; px(x + k, CHAO - 64 + y, f < 8 ? VERMELHO : f < 16 ? CREME : OLIVA);
        }
    }
    ret(0, CHAO, W, H - CHAO, 0x20180F); ret(0, CHAO, W, 3, DOURADO);
    int d = int(t * VEL) % 32;
    for (int j = 0; j < 3; j++) for (int x = -32 - d + (j & 1) * 16; x < W; x += 32) ret(x, CHAO + 6 + j * 17, 30, 14, j ? 0x2B2115 : 0x3A2C1A);
}

static void jogo(float t) {
    cenario(t);
    int pontos = 0;
    for (int i = 0; i < 28; i++) { // folhas douradas
        float te = 1.0f + i * 0.2f; int x = int(XH + 10 + (te - t) * VEL), y = CHAO - 30 - int(altura(te));
        if (t >= te) { pontos += 100; float k = (t - te) / .3f; if (k < 1) for (int a = 0; a < 6; a++) ret(int(XH + 16 + std::cos(a * 1.047f) * k * 18), int(y + 7 + std::sin(a * 1.047f) * k * 18), 2, 2, CREME); }
        else if (x < W) sprite(FOLHA, x, y + int(2 * std::sin(t * 6 + i)), 2);
    }
    for (float s : SALTOS) { int x = int(XH + 4 + (s - t) * VEL); if (x > -30 && x < W) sprite(TUFO, x, CHAO - 18 + (int(t * 8) & 1), 2); }
    int a = int(altura(t)), p = int(t * 12) % 4, y = CHAO - 40 - a - (a ? 0 : p & 1);
    ret(int(XH) + 4, CHAO + 1, 22 - a / 6, 2, 0x0D0A06);
    int l = a ? 4 : (p == 0 ? 5 : p == 2 ? -5 : 0);
    ret(int(XH) + 8 - l, y + 33, 5, 5, MARROM); ret(int(XH) + 6 - l, y + 37, 8, 3, ESCURO);
    ret(int(XH) + 16 + l, y + 33, 5, 5, MARROM); ret(int(XH) + 15 + l, y + 37, 8, 3, ESCURO);
    sprite(BOLOTA, int(XH), y, 2);
    char s[32]; snprintf(s, sizeof s, "PONTOS %05d", pontos);
    texto(s, 17, 15, 2, 0x000000); texto(s, 16, 14, 2, CREME); texto("FASE 1", W - 86, 14, 2, DOURADO);
    if (t < 1.1f && int(t * 6) % 2 == 0) centro("PRONTO", 90, 4, OURO);
}

static void quadro(float t, float fim) {
    float tl = fim - 3.0f; // os 3 s finais montam o logo
    if (t < tl) jogo(t);
    else {
        float k = t - tl, esc = suave(k / .5f);
        jogo(t); for (uint32_t &c : tela) c = mistura(c, FUNDO, esc);
        int x0 = (W - LN) / 2, y0 = 44;
        for (int y = 0; y < LN; y++) for (int x = 0; x < LN; x++) { // cada pixel voa ate o lugar; o logo final nao e deformado
            int al = LOGO[y * LN + x]; if (al < 40) continue;
            uint32_t r = acaso((y / 4) * 64 + x / 4); float e = suave((k - (r % 60) / 100.f) / .8f); if (e <= 0) continue;
            int xi = int(XH + 14), yi = CHAO - 25, xd = x0 + x, yd = y0 + y;
            int xx = int(xi + (xd - xi) * e + std::sin(e * 3.14f) * (int(r >> 8 & 127) - 64)), yy = int(yi + (yd - yi) * e - std::sin(e * 3.14f) * (r >> 16 & 63));
            float br = (x + y) / 2.f - (k - 1.5f) * 220 + 40; uint32_t c = mistura(BRONZE, OURO, 1 - y / float(LN)); if (br > 0 && br < 14) c = CREME;
            if (xx >= 0 && xx < W && yy >= 0 && yy < H) tela[yy * W + xx] = mistura(tela[yy * W + xx], c, al / 255.f);
        }
        if (k > 1.3f) centro("BARBEARIA CARVALHO", 196, 2, mistura(FUNDO, CREME, suave((k - 1.3f) / .4f)));
    }
    float f = std::min(suave(t / .3f), suave((fim - t) / .4f));
    if (f < 1) for (uint32_t &c : tela) c = mistura(0, c, f);
}

static double agora(clockid_t r = CLOCK_MONOTONIC) { timespec t; clock_gettime(r, &t); return t.tv_sec + t.tv_nsec / 1e9; }

static int gravar(const char *pasta, int fps, float seg) {
    for (int n = 0; n < int(seg * fps); n++) {
        quadro(n / float(fps), seg);
        char nome[512]; snprintf(nome, sizeof nome, "%s/q%04d.bmp", pasta, n + 1);
        FILE *a = fopen(nome, "wb"); if (!a) { perror(nome); return 1; }
        unsigned char c[54] = {'B', 'M'}; uint32_t v[] = {uint32_t(54 + W * H * 3), 0, 54, 40, uint32_t(W), uint32_t(H)};
        memcpy(c + 2, v, 24); c[26] = 1; c[28] = 24; fwrite(c, 1, 54, a);
        for (int y = H - 1; y >= 0; y--) for (int x = 0; x < W; x++) fwrite(&tela[y * W + x], 1, 3, a);
        fclose(a);
    }
    return 0;
}

struct Buf { uint32_t id = 0, passo = 0; uint8_t *mem = nullptr; };
static bool pendente = false;
static void virou(int, unsigned, unsigned, unsigned, void *) { pendente = false; }

// Primeira tela conectada da placa; 0 se nao houver
static uint32_t achar_tela(int fd, drmModeConnector *&con) {
    uint32_t crtc = 0;
    drmModeRes *res = drmModeGetResources(fd); if (!res) return 0;
    for (int i = 0; i < res->count_connectors && !crtc; i++) {
        con = drmModeGetConnector(fd, res->connectors[i]); if (!con) continue;
        if (con->connection == DRM_MODE_CONNECTED && con->count_modes)
            for (int e = 0; e < con->count_encoders && !crtc; e++) if (drmModeEncoder *en = drmModeGetEncoder(fd, con->encoders[e])) {
                for (int c = 0; c < res->count_crtcs && !crtc; c++) if (en->possible_crtcs & (1u << c)) crtc = res->crtcs[c];
                drmModeFreeEncoder(en);
            }
        if (!crtc) { drmModeFreeConnector(con); con = nullptr; }
    }
    drmModeFreeResources(res); return crtc;
}

int main(int argc, char **argv) {
    int fps = 60; float seg = 10; const char *pasta = nullptr;
    for (int i = 1; i < argc; i += 2) {
        std::string a = argv[i]; const char *v = i + 1 < argc ? argv[i + 1] : "";
        if (a == "--fps") fps = atoi(v); else if (a == "--seg") seg = atof(v); else if (a == "--quadros" && *v) pasta = v; else fps = 0;
    }
    if (fps < 1 || fps > 120 || !(seg >= 4 && seg <= 60)) {
        fprintf(stderr, "uso: arcade [--fps 1-120] [--seg 4-60] [--quadros PASTA]\n"); return 2;
    }
    if (pasta) return gravar(pasta, fps, seg);
    struct sigaction sa {}; sa.sa_handler = [](int) { parar = 1; }; sigaction(SIGTERM, &sa, nullptr); sigaction(SIGINT, &sa, nullptr);

    // No Pi 4 a saida de video e a GPU 3D sao placas separadas, em ordem variavel: procura a que tem tela.
    // Tenta por 5 s, porque no inicio do boot a placa pode ainda nao existir
    int fd = -1; uint32_t crtc = 0; drmModeConnector *con = nullptr;
    for (int tentativa = 0; tentativa < 100 && !crtc && !parar; tentativa++) {
        if (tentativa) usleep(50000);
        for (int placa = 0; placa < 4 && !crtc; placa++) {
            fd = open(("/dev/dri/card" + std::to_string(placa)).c_str(), O_RDWR | O_CLOEXEC);
            if (fd < 0) continue;
            crtc = achar_tela(fd, con);
            if (!crtc) close(fd);
        }
    }
    if (parar) return 0;
    if (!crtc) { fprintf(stderr, "nenhuma tela encontrada em /dev/dri\n"); return 1; }
    drmModeModeInfo modo = con->modes[0]; int mw = modo.hdisplay, mh = modo.vdisplay, e = std::max(1, std::min(mw / W, mh / H));
    if (mw < W || mh < H) { fprintf(stderr, "tela pequena demais\n"); return 1; }
    Buf b[2];
    for (Buf &q : b) {
        drm_mode_create_dumb c {}; c.width = mw; c.height = mh; c.bpp = 32;
        drm_mode_map_dumb m {};
        if (drmIoctl(fd, DRM_IOCTL_MODE_CREATE_DUMB, &c)) { perror("buffer"); return 1; }
        m.handle = c.handle; q.passo = c.pitch;
        if (drmModeAddFB(fd, mw, mh, 24, 32, c.pitch, c.handle, &q.id) || drmIoctl(fd, DRM_IOCTL_MODE_MAP_DUMB, &m)) { perror("fb"); return 1; }
        q.mem = static_cast<uint8_t *>(mmap(nullptr, c.size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, m.offset));
        if (q.mem == MAP_FAILED) { perror("mmap"); return 1; }
        memset(q.mem, 0, c.size);
    }
    if (drmModeSetCrtc(fd, crtc, b[0].id, 0, 0, &con->connector_id, 1, &modo)) { perror("modo"); return 1; }

    std::vector<uint32_t> linha(W * e); std::vector<float> custo, passo;
    int total = int(seg * fps), pulados = 0, ox = (mw - W * e) / 2 * 4, oy = (mh - H * e) / 2, atual = 1;
    drmEventContext ev {}; ev.version = 2; ev.page_flip_handler = virou;
    double t0 = agora(), ult = 0;
    for (int n = 0; n < total && !parar; n++) {
        int devia = int((agora() - t0) * fps); if (devia > n) { pulados += devia - n; n = devia; if (n >= total) break; }
        double alvo = t0 + n / double(fps); timespec ts {time_t(alvo), long((alvo - floor(alvo)) * 1e9)};
        clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &ts, nullptr);
        double c0 = agora();
        quadro(n / float(fps), seg);
        for (int y = 0; y < H; y++) {
            for (int x = 0; x < W; x++) std::fill_n(&linha[x * e], e, tela[y * W + x]);
            for (int j = 0; j < e; j++) memcpy(b[atual].mem + size_t(oy + y * e + j) * b[atual].passo + ox, linha.data(), linha.size() * 4);
        }
        custo.push_back((agora() - c0) * 1000);
        pendente = true;
        if (drmModePageFlip(fd, crtc, b[atual].id, DRM_MODE_PAGE_FLIP_EVENT, nullptr)) { perror("flip"); return 1; }
        while (pendente && !parar) { pollfd p {fd, POLLIN, 0}; int r = poll(&p, 1, 1000); if (r > 0) drmHandleEvent(fd, &ev); else if (r == 0) { fprintf(stderr, "sem resposta da tela\n"); return 1; } }
        double f = agora(); if (ult) passo.push_back((f - ult) * 1000); ult = f; atual ^= 1;
    }
    auto pc = [](std::vector<float> v, float p) { if (v.empty()) return 0.f; std::sort(v.begin(), v.end()); return v[size_t(p * (v.size() - 1))]; };
    fprintf(stderr, "quadros=%zu pulados=%d desenho_ms p50=%.2f p99=%.2f max=%.2f intervalo_ms p50=%.2f p99=%.2f max=%.2f\n", custo.size(), pulados,
            pc(custo, .5f), pc(custo, .99f), pc(custo, 1), pc(passo, .5f), pc(passo, .99f), pc(passo, 1));
    return 0; // o kernel libera buffers e devolve a tela ao sair
}
