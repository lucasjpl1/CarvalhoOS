## Descrição da Alteração
<!-- Descreva brevemente o que foi alterado e o motivo -->

### Tipo de Mudança
- [ ] Design / Tema UI (EmulationStation / Assets)
- [ ] Controles / Mapeamento / GPIO
- [ ] Emulador / RetroArch / Performance / Overclock
- [ ] Modo Quiosque / Segurança / Scripts Linux
- [ ] Correção de Bug (`fix`)

---

## Evidências Visuais (obrigatório para mudanças de UI)
<!-- Anexe prints ou vídeo curto rodando na TV/monitor em 1080p -->
- **Tela(s) afetada(s):**
- **Impacto estimado no tempo de boot:**

---

## Checklist de Revisão — Design & UI (`docs/UI_RULES.md`)
- [ ] Respeita a Safe Area de 5% (`1728 x 972 px`) sem cortes nas bordas.
- [ ] Segue a paleta oficial (grafite, verde-escuro, dourado, creme e vermelho arcade) e bordas retas.
- [ ] Legibilidade validada a 2,5 metros (fonte pixelada >= 22 px, títulos longos truncados com `...`).
- [ ] Assets otimizados no tamanho exato de exibição (sem desperdício de VRAM).

## Checklist de Revisão — Controles & Input
- [ ] Navegação 100% funcional no controle (zero dependência de mouse/teclado).
- [ ] Sem *input lag* perceptível ou botões fantasma (`jstest` / `evtest` validado).
- [ ] Hotkeys e botão de saída/menu funcionando em todos os cores afetados.
- [ ] Hotplug / reconexão de controle validada no menu e em jogo.

## Checklist de Testes — Hardware (Raspberry Pi 4)
- [ ] **Boot limpo:** Zero texto de Linux visível; vídeo de splash rodando liso; `systemd-analyze` abaixo de 25s.
- [ ] **Performance:** 60 FPS estáveis no menu e em jogos 16-bit/PS1; sem engasgos de áudio.
- [ ] **Térmico e Energia (30 min de carga):** Temperatura `< 75 °C` (e `< 65 °C` em idle); `vcgencmd get_throttled` retornando `0x0`.
- [ ] **Logs limpos:** Sem erros silenciosos em `/dev/shm/runcommand.log` ou logs do frontend.

## Checklist de Testes — Modo Quiosque (Sala de Espera)
- [ ] **Breakout Test:** Impossível acessar configurações do RetroArch ou terminal no modo usuário.
- [ ] **Crash Recovery:** Processo da UI relançado automaticamente pelo `systemd` em `< 3s`.
- [ ] **Auto-Reset:** Retorno automático para o menu/Attract Mode após inatividade validado.
- [ ] **Energia:** Desligamento seguro / integridade com OverlayFS validada.
