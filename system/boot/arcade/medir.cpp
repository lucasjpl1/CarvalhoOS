// Executa um comando e mede, por fora: tempo ate a 1a imagem dele na tela, duracao, CPU e memoria de pico.
//   sudo ./medir NOME_DO_PROCESSO comando...
// Precisa de sudo para ler o estado da tela em debugfs; o comando roda como o usuario que chamou o sudo.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fcntl.h>
#include <grp.h>
#include <pwd.h>
#include <string>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

static double agora() { timespec s; clock_gettime(CLOCK_MONOTONIC, &s); return s.tv_sec + s.tv_nsec / 1e9; }

static bool na_tela(const std::string &alvo) {
    static char b[65536];
    for (int placa = 0; placa < 4; placa++) {
        int f = open(("/sys/kernel/debug/dri/" + std::to_string(placa) + "/state").c_str(), O_RDONLY);
        if (f < 0) continue;
        ssize_t n = 0, k;
        while (n < ssize_t(sizeof b) - 1 && (k = read(f, b + n, sizeof b - 1 - n)) > 0) n += k;
        close(f); b[n] = 0;
        if (strstr(b, alvo.c_str())) return true;
    }
    return false;
}

int main(int argc, char **argv) {
    const char *usuario = getenv("SUDO_USER"); passwd *u = usuario ? getpwnam(usuario) : nullptr;
    if (argc < 3 || geteuid() != 0 || !u) { fprintf(stderr, "uso: sudo ./medir NOME_DO_PROCESSO comando...\n"); return 2; }
    std::string alvo = std::string("allocated by = ") + argv[1];
    double t0 = agora(), imagem = -1;
    pid_t p = fork();
    if (p < 0) { perror("fork"); return 1; }
    if (p == 0) {
        if (initgroups(usuario, u->pw_gid) || setgid(u->pw_gid) || setuid(u->pw_uid)) _exit(126);
        execvp(argv[2], argv + 2); _exit(127);
    }
    int st; rusage r;
    while (wait4(p, &st, WNOHANG, &r) == 0) {
        if (imagem < 0 && na_tela(alvo)) imagem = agora() - t0;
        usleep(imagem < 0 ? 3000 : 20000);
    }
    double d = agora() - t0, cpu = r.ru_utime.tv_sec + r.ru_stime.tv_sec + (r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6;
    int saida = WIFEXITED(st) ? WEXITSTATUS(st) : -1;
    printf("1a_imagem=%.3fs duracao=%.2fs cpu=%.2fs cpu_media=%.1f%%_de_1_nucleo mem_pico=%.1fMB lido_disco=%.1fMB saida=%d\n",
           imagem, d, cpu, cpu / d * 100, r.ru_maxrss / 1024., r.ru_inblock / 2048., saida);
    return saida;
}
