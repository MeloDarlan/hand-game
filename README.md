# hand game — Hand Defense incremental

Protótipo 3D isométrico em **Godot 4.7** que virou um **incremental de defesa de ondas**.
O jogador posiciona a **Torre da Mão** e, após o upgrade, o **Olho Laser** com a
mão gigante. A evolução acontece por uma **árvore de upgrades** comprada com
créditos de onda.

![Godot](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white)
![Renderer](https://img.shields.io/badge/Renderer-Forward%2B-478CBF)
![Physics](https://img.shields.io/badge/Physics-Jolt%20Physics-478CBF)
![License](https://img.shields.io/badge/License-MIT-green)

## Alpha (Windows)

Builds de teste ficam na aba [Releases](../../releases). Baixe o `.exe` da tag
`v*-alpha`, execute e pronto — não precisa de instalador. O alpha é single-player
e ainda está em desenvolvimento.

## Loop

1. **BUILD** — arraste uma torre da hotbar (ou do tabuleiro) e solte em um tile
   válido para posicionar/mover. Use a hotbar (`1`–`4`) como atalho para trocar
   entre Torre da Mão e Olho Laser; torres colocadas podem ser movidas de graça.
2. **Árvore [U]** — compra upgrades com créditos. A árvore não abre sozinha.
   A mão continua seguindo o mouse; o peteleco fica desativado nessa janela.
3. **WAVE [Espaço]** — as torres miram e atacam sozinhas. Abates pagam créditos.
4. **Fim da onda** — bônus de créditos, toast de resultado e retorno ao BUILD.
5. **Repetir** — ondas autorais iniciais e depois geração procedural infinita.
   Se as vidas zerarem, repete a onda atual mantendo upgrades.

Não existe mais escolha de 4 torres. **Rápida** e **Gelo** são ramos da Torre da
Mão; **Laser** é a árvore do Olho Laser, uma segunda torre desbloqueada.

## Controles

| Ação | Comando |
| --- | --- |
| Mover a mão / cursor | Mouse |
| Arrastar e soltar a torre | Segurar e soltar o clique esquerdo |
| Abrir/fechar a árvore | `U` |
| Fechar a árvore | `U`, `Esc` ou botão Fechar |
| Zoom da árvore | Scroll do mouse sobre a árvore |
| Mover o campo da árvore | Clique + arraste fora dos nós |
| Iniciar onda | `Espaço` ou botão "Iniciar onda" |
| Atalho de torre na hotbar | `1`–`4` (pega/guarda; o mouse usa arraste) |
| Girar o tabuleiro 90° (só BUILD) | `Q` / `E` |
| Peteleco (mão vazia) | Segurar e soltar `P`; cooldown de 2,5 s |
| Repetir a onda após derrota | `R` ou botão "Repetir onda" |
| Pausar / retomar | `Esc` (com a árvore aberta, `Esc` fecha a árvore) |
| Alternar FOLLOW_MOUSE / FIXED_ARM | `M` |
| Debug: +100 créditos | `F2` (debug build) |

A mão continua no mundo 3D principal, com a mesma iluminação, sombras e
animações de CATCH/Jelly, e é desenhada por cima do painel 3D da árvore. A
árvore usa um cursor 2D dentro do SubViewport. Scroll dá zoom no cursor;
clique + arraste fora dos nós move o canvas da árvore. Detalhes em
[`docs/UI_ARVORE_UPGRADES.md`](docs/UI_ARVORE_UPGRADES.md).

## Pausa

- `Esc` durante BUILD/WAVE abre o menu de pausa; `Esc` de novo (ou **RESUME**)
  fecha com a mesma animação de slide de baixo para cima do painel da árvore.
- O jogo inteiro congela (`get_tree().paused`), o cursor do sistema aparece e a
  mão fica parada atrás do dim.
- **RETRY** repete a onda atual do checkpoint (vidas cheias, créditos do início
  da onda, upgrades e torres mantidos). Fica desabilitado no BUILD.
- **MENU** salva a run e volta ao menu inicial (CONTINUAR retoma na mesma onda).
- O painel usa o `caderno_painel_9slice.png` como fundo 9-slice, com o título
  `PAUSA` e os três botões em estilo de papel.
- Com a árvore aberta, `Esc` fecha a árvore primeiro; segurando uma torre, `Esc`
  cancela a colocação em vez de abrir a pausa.

## Torres e hotbar

- **Torre da Mão**: sempre disponível; recebe Núcleo, Rápida e Gelo.
- **Olho Laser**: desbloqueado por `laser_1`; usa `assets/oleos.glb` e recebe
  todos os upgrades do ramo Laser.
- A hotbar tem 4 slots quadrados fixos com cantos arredondados. Apenas torres
  **guardadas** mostram a miniatura renderizada do modelo 3D; quando a torre
  está na mão ou no tabuleiro, o slot fica vazio, apenas com o quadrado.
- Pressionar e arrastar um slot guardado pega a torre (grab imediato, sem
  esperar o CATCH). Soltar em um tile válido coloca; em um slot vazio guarda
  nele; em um slot ocupado troca (a torre do slot vai para a origem da
  arrastada). Soltar em qualquer outro lugar devolve à origem: célula original
  se veio do tabuleiro, slot original se veio da hotbar.
- Um clique sem arrastar não pega a torre; `1`–`4` continuam como atalho.
- Qualquer torre pode ocupar qualquer um dos 4 slots; o destino é o slot do
  drop ou o escolhido pelo atalho `1`–`4`.
- Torres no tabuleiro também podem ser arrastadas; soltar inválido devolve à
  célula original.
- Cancelar (`Esc`/clique direito) devolve à origem: tabuleiro ou hotbar.
- A mão e a peça segurada aparecem por cima dos slots através de uma máscara de
  silhueta; a tooltip surge acima do slot centralizada. O modal de game over usa
  a mesma máscara no painel e nos textos, então a mão também fica por cima dele.
- No hover de um slot preenchido, a miniatura exibe o modelo 3D girando 360°
  continuamente para inspeção; ao tirar o mouse, volta à miniatura estática.
- É possível manter as duas torres no tabuleiro ao mesmo tempo.
- A hotbar é desabilitada em WAVE e oculta junto do HUD quando a árvore abre.

## Árvore de upgrades — 24 nós

### Núcleo

Aplicado à **Torre da Mão**.

| Nó | Efeito |
| --- | --- |
| Núcleo | Raiz, já possuída |
| Calibragem I / II | +15% / +25% dano |
| Mira Longa | +0.6 alcance |
| Coleta I / II | +15% / +25% créditos por abate; +10% bônus de onda |
| Casco Reforçado | +2 vidas máximas |
| Ponto Fraco | +10% crítico, +0.5x dano crítico |
| Mão Pesada | +25% duração e +0.4 raio do peteleco |

### Rápida

Aplicado à **Torre da Mão**.

| Nó | Efeito |
| --- | --- |
| Mecanismo Rápido | +25% cadência |
| Sobrecarga | +30% cadência |
| Rajada | a cada 5 tiros, rajada de 3 |
| Canos Duplos | +1 projétil/feixe por ataque |
| Overclock | +25% cadência com 3+ inimigos no alcance |

### Gelo

Aplicado à **Torre da Mão**.

| Nó | Efeito |
| --- | --- |
| Toque Gélido | 30% slow por 1.5s |
| Frio Profundo | 45% slow por 2.2s |
| Congelamento | 15% de chance de congelar 0.6s |
| Estilhaçar | +30% dano contra lentos/congelados |
| Aura Gélida | slow passivo em raio 2.0 |

### Laser

Aplicado ao **Olho Laser**. O primeiro nó desbloqueia a torre.

| Nó | Efeito |
| --- | --- |
| Olho Laser | desbloqueia a torre Olho Laser (`assets/oleos.glb`) |
| Foco Óptico | +30% dano no modo laser |
| Perfuração | feixe atravessa +2 inimigos |
| Cadeia | feixe salta +1 inimigo |
| Prisma | +1 perfuração e +1 cadeia |

Os valores vivem em `resources/upgrades/**/*.tres` e o catálogo em
`resources/upgrades/upgrade_tree.tres`. O gerador fica em
`tools/generate_upgrade_resources.py`.

## Ondas e economia

- Ondas **1–5 autorais** (`resources/waves/wave_01..05.tres`).
- Onda **6+ procedural** com `resources/waves/wave_scaling.tres`:
  vida, velocidade, quantidade, recompensa e bônus crescem por onda.
- Elite a cada 5 ondas; chefe a cada 10.
- Créditos por abate + bônus de fim de onda; ambos recebem multiplicadores da árvore.
- Retry restaura vidas e o crédito do checkpoint do início da onda, mantendo upgrades.

## Save

- Arquivo `user://run_save.json`, um slot, versão `2`.
- Salva em: início de onda (checkpoint), fim de onda, compra, colocação de torre,
  game over, retry e saída.
- `towers` guarda `{id, cell}` para cada torre colocada; torres guardadas são
  reconstruídas pelos upgrades comprados.
- Save v1 com `tower_cell` migra automaticamente para a Torre da Mão.
- Sair no meio da WAVE volta para o BUILD daquela onda.
- `SaveManager` é autoload; o menu mostra **CONTINUAR** e **NOVO JOGO** quando
  existe save.

## Estrutura

```text
scenes/main.tscn                     gameplay: board, mão, managers e HUD
scenes/ui/hud.tscn                   top bar, hotbar, resumo, cooldown e game over
scenes/ui/upgrade_tree_overlay.tscn  árvore modal 3D com UI 2D em SubViewport
scenes/ui/pause_menu.tscn            pausa 2D com fundo de caderno 9-slice
scenes/ui/main_menu.tscn             menu com Continuar/Novo jogo

scripts/game/run_state.gd            créditos, vidas, onda, estado
scripts/game/game_manager.gd         orquestração e retry
scripts/game/save_manager.gd         autoload JSON
scripts/game/flick_controller.gd     peteleco + stats de stun
scripts/progression/                 UpgradeData, efeitos, stats e árvore
scripts/enemies/wave_director.gd     ondas autorais + procedurais
scripts/enemies/enemy.gd             escala, slow, freeze
scripts/towers/tower_piece.gd        torre visual, combate e módulos
scripts/build/build_controller.gd    hotbar e posicionamento das torres
scripts/ui/upgrade_tree_*.gd         UI, painel 3D e zoom/pan da árvore
scripts/ui/pause_menu.gd             abertura/fechamento animados da pausa
scripts/ui/tower_hotbar_button.gd    slot quadrado da hotbar de torres
scripts/ui/tower_thumbnail_cache.gd  miniaturas 3D cacheadas das torres
scripts/ui/pointer_cursor.gd         cursor 2D dentro do SubViewport
resources/towers/core_tower.tres     Torre da Mão
resources/towers/eye_laser_tower.tres Olho Laser (oleos.glb)
docs/UI_ARVORE_UPGRADES.md           detalhes do painel 3D, CATCH, zoom e pan
docs/TORRES_HOTBAR_E_FLICK.md        torres, hotbar, peteleco e save v2

### Fluxo de dados

```text
WaveDirector → GameManager → RunState (créditos/vidas/onda)
                       ↑            ↓
               ProgressionManager → TowerStats/PlayerStats
                       ↑            ↓
               UpgradeTreeOverlay → TowerPiece / FlickController / HUD
```

## Como rodar

1. Instale o [Godot 4.7](https://godotengine.org/download) (standard, sem .NET).
2. Abra o Godot, clique em **Import** e selecione `project.godot`.
3. Pressione **F5**.

Linha de comando (Windows):

```powershell
& 'C:\caminho\para\Godot_v4.7-stable_win64.exe' --path 'D:\hand-game'
```

## Tuning rápido

| O que | Onde |
| --- | --- |
| Stats base da Torre da Mão | `resources/towers/core_tower.tres` |
| Stats base do Olho Laser | `resources/towers/eye_laser_tower.tres` |
| Custo/efeito de upgrade | `resources/upgrades/**/*.tres` |
| Escala procedural | `resources/waves/wave_scaling.tres` |
| Ondas autorais | `resources/waves/wave_01..05.tres` |
| Dano/recompensa dos inimigos | `resources/enemies/*.tres` |
| Tamanho/pose da mão | `HandPlayer` no `main.tscn` |
| Peteleco | `FlickController` no `main.tscn` |
| Velocidade do FLICK OUT | `flick_out_speed` no `HandPlayer` |
| Cooldown do peteleco | `cooldown` no `FlickController`; barra no HUD |
| UI da árvore | `scripts/ui/upgrade_tree_overlay.gd` |
| Hotbar | `scripts/ui/tower_hotbar_button.gd` e `GameHUD` |
| Zoom/pan da árvore | `scripts/ui/upgrade_tree_viewport.gd` |
| Painel 3D da árvore | `tree_distance` no `UpgradeTreeOverlay` / `scenes/main.tscn` |

## Requisitos

- Godot **4.7** (Forward+ / D3D12 no Windows)
- Placa com Vulkan ou Direct3D 12

## Licença

MIT. Veja [LICENSE](LICENSE).
