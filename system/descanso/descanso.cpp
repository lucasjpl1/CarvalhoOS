// Grava os quadros da tela de descanso com as peças da abertura (system/boot/arcade). Como gerar: docs/QUIOSQUE.md.
//   ./descanso PASTA
#define main abertura_main
#include "../boot/arcade/arcade.cpp"
#undef main

static const float FIM = 20, MARCA = 9; // segundos: total e entrada do "C"

// "FREE PLAY • APERTE START": a fonte da abertura não tem o Y nem o ponto
static void chamada(int cx, int y, float t) {
    const int e = 2, passo = 6 * e, x0 = cx - (24 * passo - e) / 2;
    uint32_t c = mistura(0x4A4438, CREME, .5f + .5f * std::cos(t * 6.2832f)); // pulsa uma vez por segundo
    auto escreve = [&](int dx, int dy, uint32_t k) {
        texto("FREE PLA", x0 + dx, y + dy, e, k);
        const unsigned char Y[7] = {17, 17, 10, 4, 4, 4, 4};
        for (int j = 0; j < 7; j++) for (int i = 0; i < 5; i++) if (Y[j] >> (4 - i) & 1) ret(x0 + 8 * passo + i * e + dx, y + j * e + dy, e, e, k);
        ret(x0 + 10 * passo + 4 + dx, y + 5 + dy, 4, 4, k == 0 ? 0u : uint32_t(VERMELHO));
        texto("APERTE START", x0 + 12 * passo + dx, y + dy, e, k);
    };
    escreve(e, e, 0); escreve(0, 0, c);
}

static void descanso(float t) {
    jogo(t);
    float k = suave((t - MARCA) / 1.2f);
    // Tudo anda um pouco, para não marcar a TV
    int cx = W / 2 + int(36 * std::sin((t - MARCA) * .55f)), cy = 86 + int(5 * std::sin((t - MARCA) * .9f));
    if (k > 0) {
        for (uint32_t &c : tela) c = mistura(c, FUNDO, .72f * k);
        const int R = 76;
        for (int y = -R; y <= R; y++) for (int x = -R; x <= R; x++) {
            int d = x * x + y * y, px_ = cx + x, py_ = cy + y;
            if (d > R * R || px_ < 0 || px_ >= W || py_ < 0 || py_ >= H) continue;
            uint32_t &p = tela[py_ * W + px_];
            p = mistura(p, d > (R - 3) * (R - 3) ? uint32_t(DOURADO) : uint32_t(FUNDO), d > (R - 3) * (R - 3) ? k : .8f * k);
        }
        for (int y = 0; y < LN; y++) for (int x = 0; x < LN; x++) {
            int al = LOGO[y * LN + x], xx = cx - LN / 2 + x, yy = cy - LN / 2 + y;
            if (al && xx >= 0 && xx < W && yy >= 0 && yy < H) tela[yy * W + xx] = mistura(tela[yy * W + xx], CREME, al / 255.f * k);
        }
    }
    if (k > 0) {
        const char *nome = "BARBEARIA CARVALHO", *frase = "ARCADE DA SALA DE ESPERA";
        texto(nome, cx - (18 * 6 - 1), 172, 2, mistura(FUNDO, CREME, k));
        // A fonte da abertura não tem o D
        const unsigned char D[7] = {30, 17, 17, 17, 17, 17, 30};
        int x0 = cx - (24 * 6 - 1) / 2;
        for (int n = 0; frase[n]; n++) {
            char letra[2] = {frase[n], 0};
            texto(letra, x0 + n * 6, 194, 1, mistura(FUNDO, DOURADO, k));
            if (frase[n] == 'D') for (int j = 0; j < 7; j++) for (int i = 0; i < 5; i++) if (D[j] >> (4 - i) & 1) ret(x0 + n * 6 + i, 194 + j, 1, 1, mistura(FUNDO, DOURADO, k));
        }
    }
    if (t > 1.2f) chamada(k > 0 ? cx : W / 2, k > 0 ? 220 : 64, t);
    float f = std::min(suave(t / .5f), suave((FIM - t) / .5f)); // emenda o fim no começo
    if (f < 1) for (uint32_t &c : tela) c = mistura(0, c, f);
}

static bool salvar(const char *pasta, int n) { // BMP de 24 bits
    char nome[512]; snprintf(nome, sizeof nome, "%s/q%04d.bmp", pasta, n + 1);
    FILE *a = fopen(nome, "wb"); if (!a) { perror(nome); return false; }
    unsigned char c[54] = {'B', 'M'}; uint32_t v[] = {uint32_t(54 + W * H * 3), 0, 54, 40, uint32_t(W), uint32_t(H)};
    memcpy(c + 2, v, 24); c[26] = 1; c[28] = 24; fwrite(c, 1, 54, a);
    for (int y = H - 1; y >= 0; y--) for (int x = 0; x < W; x++) fwrite(&tela[y * W + x], 1, 3, a);
    return fclose(a) == 0;
}

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "uso: descanso PASTA\n"); return 2; }
    for (int n = 0; n < int(FIM * 30); n++) {
        descanso(n / 30.f);
        if (!salvar(argv[1], n)) return 1;
    }
    return 0;
}
