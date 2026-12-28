# UI_RULES.md — Console Retrô Barbearia Carvalho (Raspberry Pi 4)

> **Status:** estas são as regras a alcançar. As telas de consoles e de jogos existem como [tema do menu](TEMA.md), ainda sem teste no Pi. O [modo quiosque](QUIOSQUE.md) cobre a tela de descanso e parte da seção 6. O menu durante o jogo usa as cores da Barbearia, mas não o layout. Direção de arte em [UI_DIRECAO.md](UI_DIRECAO.md).

## 1. Identidade Visual e Paleta Retrô/Arcade
Combinação da estética clássica da Barbearia Carvalho com linguagem visual de fliperama dos anos 80/90.

* **Fundo Principal:** Grafite / Preto fosco (`#121212` ou `#181818`) com textura sutil de madeira escura ou ruído fino (5%–10% opacidade).
* **Superfícies / Cards:** Cinza chumbo (`#222222`); item ativo em verde-musgo escuro (`#16221C`).
* **Cor de Destaque (Foco):** Dourado envelhecido / Latão (`#C5A059` ou `#D4AF37`).
* **Acento Arcade:** Vermelho arcade queimado (`#B83A2D`) para selos (`FREE PLAY`, `1-2P`) e botão de ação principal (`A`).
* **Tipografia / Textos:** Creme/âmbar suave (`#F4EBD0`) para títulos e itens ativos; cinza claro (`#A0A0A0`) para itens inativos.
* **Bordas e Molduras:** Bordas retas (ou chanfradas 45°), proibindo cantos excessivamente arredondados. Efeito de *glow* dourado deve ser pré-renderizado em PNG transparente para economizar GPU.
* **Textura CRT:** Overlay PNG de *scanlines* horizontais sutis (1–2 px, 6%–10% de opacidade) sobre o fundo e o preview de jogos.

## 2. Tipografia Híbrida e Legibilidade (10-Foot UI)
* **Resolução Base:** `1920 x 1080 px` (16:9), sRGB.
* **Safe Area (5%):** Margem de segurança obrigatória de `96 px` nas laterais e `54 px` no topo/base (área útil: `1728 x 972 px`).
* **Escala Tipográfica (leitura a 2–3 metros):**
  * **Marca e Consoles (Serifada Clássica):** `48 px` a `64 px`.
  * **Lista de Jogos (Sans-serif limpa — ex: Inter, Montserrat):** `30 px` a `36 px`, com truncamento obrigatório (`...`) para títulos longos não invadirem o badge `1-2P`.
  * **Badges, Contadores e Rodapé (Pixelada/Monoespaçada — ex: Silkscreen, Pixelify Sans, VT323, Press Start 2P):** `22 px` a `26 px` (nunca menor que `22 px`).
* **Microcopy de Fliperama:**
  * Topo direito: `FREE PLAY`
  * Rodapé direito: `CRÉDITOS: ∞`
  * Tela de descanso: `FREE PLAY • APERTE START` (pulsação/piscar suave de ~1s).
  * Cursor de seleção: `▶` dourado na Lista de Jogos e no Quick Menu.

## 3. As 4 Telas Oficiais
1. **Seleção de Consoles (Nível 1):** Logo da Barbearia Carvalho no topo, selo `FREE PLAY`, carrossel horizontal de consoles (foco central com fundo verde-escuro e borda dourada, altura fixa de título para evitar pulos verticais) e rodapé (`[A] ENTRAR`, `[← →] NAVEGAR`, `CRÉDITOS: ∞`).
2. **Lista de Jogos (Nível 2):** Lista à esquerda (7 a 9 itens visíveis, cursor `▶`, badge `1P/1-2P`), moldura CRT à direita com screenshot 4:3 + boxart secundária, contador `1 / 24` no topo e rodapé (`[A] JOGAR`, `[B] VOLTAR`).
3. **Descanso / Attract Mode:** Fundo escuro com blur/gameplay em baixa opacidade, monograma "C" centralizado no anel dourado e botão `FREE PLAY • APERTE START` piscando (evita *burn-in*).
4. **Modal / Quick Menu:** Sobreposição escura (`80%–85%` opacidade) sobre o jogo pausado, caixa reta com borda dourada e apenas 3 opções seguras: `Continuar`, `Reiniciar Jogo` e `Sair para o Menu`.

## 4. Regras de Navegação e Sala de Espera
* **Zero vazamento do SO:** Nunca exibir terminal, cursor de mouse ou caminhos de diretório.
* **Profundidade máxima:** 3 níveis (`Consoles` → `Jogos` → `Jogar`).
* **Regra dos 3 cliques:** Do menu inicial ao jogo rodando em no máximo 3 comandos.
* **Velocidade:** Animações entre `150 ms` e `250 ms` com interrupção imediata ao segurar o D-Pad.
* **Transições mascaradas:** *Fade-to-black* de `300–500 ms` ao abrir/fechar emuladores para evitar *flicker*.
* **Curadoria Pick-up-and-Play:** Priorizar jogos de partida rápida (luta, corrida, arcade, plataforma) na frente.

## 5. Orçamento de Performance (Raspberry Pi 4)
* **Meta de FPS:** 60 FPS cravados em 1080p (mínimo aceitável: 55 FPS em transições).
* **Assets 2D/2.5D:** Exportar PNGs no tamanho exato de exibição (evitar desperdício de VRAM).
* **Se usar 3D real em tempo real:** Máximo de 15.000 a 30.000 triângulos visíveis; texturas de 512x512 (ícones) e 1024x1024 (principal); proibido sombras dinâmicas/SSR (usar *baked lighting* ou *matcaps*); obrigatório descarregar cena 3D e liberar VRAM antes de invocar o RetroArch.
* **Temperatura em Idle (menu):** Abaixo de `65 °C`.

## 6. Modo Quiosque (3 Camadas de Blindagem)
* **Camada 1 — Frontend:** Modo Kiosk ativo por padrão; acesso de manutenção apenas via gesto secreto no controle (`L1 + R1 + Select` + PIN `↑ ↑ ↓ ↓`); **Auto-Reset por inatividade** (menu ocioso → Attract Mode; jogo abandonado por 5–10 min → fecha emulador e retorna ao menu limpo); volume máximo travado no `alsamixer`.
* **Camada 2 — Emulador (RetroArch):** `kiosk_mode_enable = "true"`, expondo apenas as 3 ações seguras no Quick Menu (ocultando Settings, Drivers e Core Options).
* **Camada 3 — Sistema Operacional (Linux):** Serviço `systemd` com `Restart=always` e `RestartSec=2` (recuperação automática de crash); bloqueio de TTY (`Ctrl+Alt+F1..F6`) e `Ctrl+Alt+Del`; **OverlayFS** (partição raiz `/` somente leitura, escrita liberada apenas em saves) para suportar corte de energia no fim do expediente sem corromper o cartão SD.

## 7. Critérios de QA Obrigatórios
* **Teste de Distância (2,5 m):** Validar legibilidade da fonte pixelada e contraste sob iluminação forte da barbearia.
* **Teste do Cliente Leigo:** Escolher um jogo, jogar e voltar ao menu em menos de 30s sem instruções.
* **Teste de Fuga (Breakout):** Tentar escapar do quiosque com combinações de controle e teclado USB.
* **Teste de Abandono:** Confirmar retorno automático ao menu/Attract Mode após inatividade.
* **Teste de Fim de Expediente:** Cortar energia da tomada e validar boot limpo com OverlayFS.
