# UI da Árvore de Upgrades — painel 3D, zoom e pan

## Status

Implementado no modo incremental.

## Objetivo

- Manter a mão de `scenes/hand_player.tscn` no mundo 3D principal, com a mesma
  iluminação, sombras, DOF, Jelly e animações de CATCH.
- Manter a árvore de upgrades visualmente no mesmo ambiente da mão.
- Usar scroll para zoom da árvore.
- Usar clique + arraste fora dos nós para pan do canvas da árvore.
- Não desenhar o cursor 2D por cima da mão.

## Solução: UI 2D em um painel 3D

A árvore continua sendo uma UI 2D normal dentro de um `SubViewport`. A textura
dessa UI é aplicada em um `QuadMesh` preso à `Camera3D`, dentro do mundo 3D.

```text
Câmera ortográfica
   │
   ├── mão 3D (mundo principal, iluminação/CATCH normais)  ← mais perto
   ├── painel da árvore (QuadMesh com textura do SubViewport) ← atrás da mão
   └── tabuleiro / torre / inimigos                          ← mais atrás
```

A mão não é mais renderizada em um SubViewport separado. Não existe `HandOverlay`.
Isso elimina a diferença de iluminação e mantém `CATCH`, `IDLE`, `FLICK`,
`ArmJelly` e `OcclusionOutline` no viewport principal.

A UI é **unshaded**: a árvore não recebe iluminação 3D, o que preserva a
legibilidade. Quem fica no mesmo ambiente é a mão e a profundidade do painel.

## Profundidade

Valores atuais:

```text
mão:       ≈ z -20.5 (em relação à câmera)
árvore:    z = -23.0
board:     centro ≈ z -29.6
câmera:    z = 0 local
```

O painel fica atrás da mão e à frente do canto mais próximo do tabuleiro.
A distância é ajustável em `tree_distance` no `UpgradeTreeOverlay`.

Se o tabuleiro “atravessar” a árvore, diminuir `tree_distance` (painel mais
perto da câmera). Se a mão começar a atravessar o painel, aumentar a distância
entre a mão e o painel ou reduzir `tree_distance` mantendo a mão na frente.

## Montagem

```text
Camera3D
└── UpgradeTreeOverlay (Node3D)
    ├── TreeUIViewport (SubViewport)       # UI 2D existente
    │   └── Root (Control)                 # árvore, detalhe, pointer
    └── TreePanel (MeshInstance3D)         # QuadMesh com a textura
```

- `UpgradeTreeOverlay` é filho da `Camera3D` no `main.tscn`.
- `TreePanel` usa `QuadMesh`, material `UNSHADED`, `TRANSPARENCY_ALPHA`,
  `cull_mode = DISABLED`, `cast_shadow = OFF` e `no_depth_test = false`.
- O tamanho do quad é calculado pelo tamanho ortho da câmera e aspect ratio.
- O SubViewport renderiza a UI com oversampling nativo: `size_2d_override` é
  o tamanho lógico da tela, `size` é o lógico × `ui_oversampling` (padrão 2×),
  `size_2d_override_stretch = true` e `oversampling_override` recebe a escala.
  O `TreePanel` reduz a textura para a tela, então fontes e ícones ficam nítidos
  sem mudar o layout lógico. `MAX_UI_RENDER_SIZE = 4096` limita a textura; para
  aliviar o custo no Intel UHD, baixar `ui_oversampling` para 1.5 no Inspector.
- O fundo do `PanelContainer` é um `StyleBoxTexture` 9-slice com
  `pergaminho_painel_9slice.png` (margens de 32 px, `AXIS_STRETCH_MODE_TILE`) e
  `modulate_color` escurecido (`PANEL_TINT`), mantendo os textos claros legíveis
  e o grão do papel sem esticar o centro da textura.

## Input

A UI 2D não está mais em um `CanvasLayer` visível. O `UpgradeTreeOverlay` recebe
os eventos de mouse no `_input` e encaminha para o SubViewport:

```text
mouse na tela
  → UpgradeTreeOverlay._input()
  → TreeUIViewport.push_input(event, true)
  → UpgradeTreeViewport / botões / PointerCursor dentro do SubViewport
```

- O evento é marcado como tratado no viewport principal, bloqueando o mundo.
- A câmera é ortográfica e o painel preenche a tela; o mapeamento é 1:1 no
  espaço lógico (`size_2d_override`). O stretch do SubViewport leva esse espaço
  ao render target com oversampling, sem remapear o mouse no `_input`.
- O `PointerCursor` fica dentro do SubViewport, atrás da mão em profundidade.
- Teclas `U`/`Esc` continuam sendo tratadas pelo `GameManager`.

## Zoom e pan

O `ScrollContainer` foi substituído por `UpgradeTreeViewport`:

- `Control` com `clip_contents = true` e `mouse_filter = STOP`.
- O canvas calcula o tamanho a partir dos `tree_position`, do frame de 100x100 e
  da área do nome.
- O viewport controla `_canvas.scale` e `_canvas.position`.
- Ao abrir, o viewport faz **fit-to-content**: centraliza a árvore inteira e
  aplica o zoom necessário, limitado por `MIN_ZOOM`.
- O botão **Centralizar** no header anima o pan e o zoom até o primeiro slot
  (raiz) ficar no centro em 100%; qualquer arraste ou scroll cancela a animação.
- Sem barras de rolagem.

### Zoom

- Scroll para cima: aproxima.
- Scroll para baixo: afasta.
- Zoom centrado no cursor.
- `MIN_ZOOM = 0.50`
- `MAX_ZOOM = 1.70`
- `ZOOM_STEP = 1.12`
- Abrir a árvore enquadra todo o conteúdo; depois o jogador pode aproximar.
- Ao passar do limite, o zoom estica no máximo 12% além dele
  (`ZOOM_OVERSHOOT_RATIO`), com resistência: cada scroll extra rende menos.
  Parando o scroll por `ZOOM_SETTLE_DELAY = 0.12 s`, um tween elástico devolve o
  zoom ao limite real, mantendo fixo o ponto no centro do viewport.

### Pan

- `_gui_input` inicia o arraste somente quando o clique chega ao viewport,
  ou seja, fora dos botões dos nós.
- `_input` continua recebendo o movimento e o release durante o arraste,
  mesmo passando por cima de um nó.
- O pan altera somente `_canvas.position` e respeita um limite: pelo menos
  `PAN_VISIBLE = 120 px` da árvore continuam visíveis em cada eixo.
- Ao arrastar além do limite, a posição é amortecida por uma curva assintótica
  (no máximo `PAN_RUBBER_MAX = 140 px` além da borda). Ao soltar, um tween
  elástico devolve a árvore para dentro do limite.
- Clique sem arraste no fundo (`CLICK_TOLERANCE = 6 px`) desmarca o nó e fecha
  o modal de detalhe com animação.
- O arraste é cancelado ao fechar a árvore ou perder foco, com snap imediato
  para o estado de repouso.

## Botões do header

- **CENTRALIZAR** e **FECHAR** usam `HoverTextButton`
  (`scripts/ui/components/hover_text_button.gd`) e a fonte
  `resources/font/Font_Alternative.ttf`, ficando só com texto (sem fundo).
- A fonte é gerada de `resources/font/Font_Alternative.png` por
  `tools/generate_alternative_font.py`. O TTF usa a face branca vetorizada de
  cada glifo; o contorno preto vem do outline do Button. O atlas só tem A-Z e
  `!`, então os textos dos botões ficam em ASCII (sem acentos/colchetes).
- Hover: `modulate` vai de branco para o dourado da paleta
  `Color(0.95, 0.78, 0.30)` e a escala sobe para `1.07` com `TRANS_BACK`
  (bounce na entrada). Ao sair, a cor volta suave e a escala retorna com
  `TRANS_QUAD`. O atalho U/Esc continua indicado no rodapé.

## Visual dos nós e conexões

- Cada nó é um card quadrado de 100x100 com `frame_upgrade.png` e nome em caixa
  alta abaixo, com contorno preto para não brigar com a seta.
- O nome do card usa `Font_Alternative.ttf` via override local na label
  (`theme_override_fonts/font`, `font_size = 20`, label de 300 px de largura),
  enquanto o restante do overlay continua no tema ModernDOS. A fonte é cerca de
  duas vezes mais larga que a Pepperoni; por isso a label cresceu de 210 para
  300 px. Nomes com duas ou mais palavras quebram em duas linhas no primeiro
  espaço (`MECANISMO` / `RAPIDO`). Como a Font_Alternative só tem A-Z, espaço e
  `!`, a label dobra os acentos para ASCII (`MECANISMO RAPIDO`, `NUCLEO`);
  tooltip e modal mantêm o nome acentuado.
- `inner_frame_upgrade.png` é uma moldura externa, maior que o card, visível
  apenas em **hover** e **seleção**. O `Glow` colorido foi removido.
- Frames e ícones do card e do painel usam
  `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (`texture_filter = 4`) e as texturas
  têm mipmaps gerados no import. Isso evita a perda bruta de texels quando o
  zoom chega ao mínimo (`MIN_ZOOM = 0.50`).
- A borda permanente do card é apenas o `frame_upgrade.png`; o estado fica no
  tint do frame, na cor do nome e no preço/status do painel.
- O `frame_upgrade.png` é verde sólido, então o tint não usa `modulate`
  multiplicativo (isso deixava o ramo Rápida preto): o `TextureRect` recebe um
  material de `texture_tint.gdshader` com `base_luminance = 0.7152`, que troca
  o matiz preservando a sombra e a borda da arte.
- A ordem vertical de cada nó é **seta de entrada -> nome -> frame com ícone**
  (de baixo para cima). O `UpgradeTreeCanvas` aplica `VERTICAL_SPACING_SCALE =
  1.35` e `HORIZONTAL_SPACING_SCALE = 1.2` nos `tree_position`; o último trecho
  dos conectores que entra por baixo termina em `entry_rect.end.y +
  UpgradeCard.NAME_HEIGHT` (62 px, área de nome em duas linhas). O barramento da
  raiz também nasce abaixo do nome do núcleo, centralizado no card, e só então
  desce e vira à direita.
- Os ramos **Gelo** e **Laser** usam x deslocados para os nomes longos
  (`CONGELAMENTO`, `ESTILHAÇAR`, `PERFURAÇÃO`) não se cruzarem: centro em
  1125/1480 e tier 3 em 1025/1225 e 1405/1555, com ~30 px de folga entre os
  textos. As demais posições continuam vindo de `tree_position`.
- `UpgradeCard` (`scenes/ui/components/upgrade_card.tscn`) concentra frame,
  hover frame, ícone, nome e estados. O ícone e o nome vêm de
  `UpgradeData.icon` e `display_name`; sem ícone, só o frame aparece.
- `UpgradeInfoPanel` (`scenes/ui/components/upgrade_info_panel.tscn`) usa
  `caderno_painel_9slice.png` como fundo (`NinePatchRect`, margens de patch de
  32 px e `AXIS_STRETCH_MODE_TILE`) com textos em tinta escura sobre o papel
  pautado, além de título, subtítulo do ramo, ícone, descrição, detalhes, custo,
  nível e botão.
- O modal de detalhe começa **oculto**: ao selecionar um nó ele entra da direita
  para a esquerda (`INFO_SLIDE_IN_DURATION`); ao clicar no pergaminho vazio ou
  fechar a árvore, ele sai de volta para a direita (`INFO_SLIDE_OUT_DURATION`).
- O modal flutua dentro da área da árvore (`TreeArea`, `clip_contents = true`),
  ancorado à direita com `INFO_PANEL_WIDTH = 400`. A árvore ocupa toda a largura
  central entre cabeçalho e rodapé e pode ser arrastada por baixo do modal.
- O tema `resources/ui/upgrade_tree_theme.tres` aplica `ModernDOS9x16.ttf` em
  todo o overlay via `_root.theme` (título, créditos, rodapé e modal de detalhe);
  os nomes dos cards e os botões do header usam `Font_Alternative.ttf`.
- `UpgradeConnector` compõe as setas com `NinePatchRect`:
  - a textura é dividida em ponta, corpo e base;
  - o corpo estica, ponta e base ficam fixas;
  - caminho reto usa a seta inteira;
  - caminho em L usa base+corpo no primeiro trecho, curva no canto e
    corpo+ponta no último;
  - o trilho da raiz usa só o corpo.
  O `UpgradeTreeRouter` calcula caminhos retos ou em L, evita os cards e, no
  empate, prefere entrar por baixo/cima para não dividir a borda com uma saída
  lateral do nó.
- A raiz desce para um trilho horizontal e cada coluna sobe com curva.
- As setas e curvas usam uma textura cinza única (`arrow_gray*.png`) colorida
  pelo shader `texture_tint.gdshader`. Caminho ativo usa o `accent_color` do
  ramo do card de destino; caminho bloqueado continua azul.
- A primeira seta de cada ramo de torre (trilho -> tier 1) usa o dourado do
  núcleo (`accent_color` do nó raiz); as setas seguintes daquele ramo usam o
  `accent_color` da torre.
- Para colorir qualquer outra textura cinza sem sprite por cor, anexe
  `scripts/ui/components/tintable_canvas_item.gd` a um `TextureRect`,
  `NinePatchRect` ou `Sprite2D` e escolha `tint` no Inspector. O shader
  preserva a sombra escura e o brilho branco da arte.
- `laser_1` usa o ícone recortado de `olho_laser.png`
  (`olho_laser_icon.tres`, região `Rect2(95, 66, 230, 266)`). O card reserva
  ~80x80 para o ícone e o painel usa um IconFrame de 100x100. Os demais nós
  mostram apenas o frame até receberem ícone.
- Cada sentido do L tem sua curva: `arrow_gray_connection.png` e
  `arrow_gray_connection_2.png`. A `_2` é a dobra espelhada; não há
  espelhamento por escala negativa em tempo de execução. As duas são cinza e
  recebem cor pelo shader.
- A curva do canto é um `NinePatchRect` próprio (`UpgradeCurve`) configurado
  por um `UpgradeCurveStyle`:
  - a dobra fica nas fatias fixas do patch;
  - os 4 px de braço nas bordas esticam até `reach_in`/`reach_out`;
  - o pivô é o canto real do caminho dentro do recorte, e o componente gira
    em torno dele. As setas são aparadas pelo alcance efetivo, então a ponta
    encosta exatamente no braço da curva.
- A cena `scenes/dev/curve_calibration.tscn` mostra os 4 sentidos × ativo/
  bloqueado, com spinboxes ligados ao `UpgradeCurveStyle` para ajuste ao vivo.
- A dobra espelhada cinza (`arrow_gray_connection_2.png`) é gerada por
  `tools/generate_curve_textures.py`, que também mantém as variantes coloridas
  antigas por histórico.

## HUD

Com a árvore no mundo 3D, o HUD 2D ficaria por cima do painel. Por isso o HUD
é ocultado enquanto a árvore está aberta e restaurado ao fechar. A árvore tem
seu próprio header com créditos, centralizar, fechar e detalhe.

## CATCH e peça na mão

Como a mão voltou ao mundo principal, o CATCH e o Jelly continuam normais.
Abrir a árvore:

- não cancela mais o placement;
- mantém a peça na mão, se houver;
- desativa apenas interação, peteleco, highlights e range;
- ao fechar, o placement continua.

Assim a mão pode terminar o CATCH e continuar segurando a peça acima da árvore.

## Arquivos

| Arquivo | Mudança |
| --- | --- |
| `scenes/main.tscn` | `UpgradeTreeOverlay` passa a ser filho da `Camera3D` |
| `scenes/ui/upgrade_tree_overlay.tscn` | Raiz `Node3D`, `tree_distance = 23.0` |
| `scripts/ui/upgrade_tree_overlay.gd` | SubViewport, QuadMesh, material, input e HUD |
| `scripts/ui/upgrade_tree_viewport.gd` | Zoom/pan e fit-to-content |
| `scripts/ui/upgrade_tree_router.gd` | Roteamento ortogonal dos caminhos |
| `scripts/ui/components/upgrade_card.gd` | Card do nó (frame, ícone, nome, estados) |
| `scripts/ui/components/upgrade_info_panel.gd` | Painel lateral de informações |
| `scripts/ui/components/upgrade_connector.gd` | Setas + posicionamento das curvas |
| `scripts/ui/components/upgrade_curve.gd` | Curva de canto em `NinePatchRect` |
| `scripts/ui/components/upgrade_curve_style.gd` | Ajustes da curva (região, pivô, escala, fatias) |
| `scripts/ui/components/tintable_canvas_item.gd` | Componente `Color` no Inspector para texturas cinza |
| `resources/shaders/texture_tint.gdshader` | Tint com sombra/brilho preservados |
| `resources/ui/curves/*.tres` | Estilos das curvas esquerda/direita |
| `scenes/ui/components/*.tscn` | Cenas-componente do card, painel, conector e curva |
| `scenes/dev/curve_calibration.tscn` | Calibração visual das curvas |
| `tools/generate_curve_textures.py` | Gera as dobras espelhadas e variantes antigas |
| `resources/textures/paint_test/*` | Frames, ícone recortado e setas/curvas |
| `scripts/ui/pointer_cursor.gd` | Cursor dentro do SubViewport, atrás da mão |
| `scripts/game/game_manager.gd` | Esconde/mostra HUD; não cancela placement |
| `scripts/build/build_controller.gd` | Suprime previews sem cancelar peça na mão |
| `scripts/hand_controller.gd` | CATCH continua mesmo com interação desativada |
| `scripts/ui/hand_overlay.gd` | Removido |
| `scenes/ui/hand_overlay.tscn` | Removido |
| `README.md` / `AGENT.md` | Documentação atualizada |

## Checklist de validação

- [x] Mão no mundo principal, com iluminação e CATCH normais.
- [x] Painel da árvore atrás da mão e à frente do tabuleiro.
- [x] Canto do tabuleiro não atravessa mais o painel.
- [x] HUD oculto enquanto a árvore está aberta.
- [x] CATCH continua ao abrir a árvore.
- [x] Peça na mão permanece visível acima da árvore.
- [x] Cursor 2D dentro do SubViewport, atrás da mão.
- [x] Scroll dá zoom no cursor.
- [x] Clique + arraste fora dos nós move o canvas.
- [x] Pan não inicia ao clicar em um nó.
- [x] Cliques nos nós continuam selecionando/comprando.
- [x] Cards quadrados com frame, nome e ícone opcional.
- [x] Inner frame externo, maior, só em hover/seleção.
- [x] Setas/curvas coloridas por shader a partir de uma textura cinza.
- [x] Setas em NinePatchRect com ponta/corpo/base e corpo esticável.
- [x] Curvas dos dois sentidos em NinePatchRect, ancoradas no canto real do
  caminho e tangentes aos trechos retos.
- [x] Dobra espelhada cinza gerada para a curva direita.
- [x] Olho Laser com a nova região e escala maior no card/painel.
- [x] Painel lateral com frame_info e botão de compra.
- [x] Árvore inteira enquadrada ao abrir.
- [x] Fechar restaura HUD, interação e peteleco.
- [x] Godot headless importa e roda `main.tscn` sem erros.
- [x] Capturas visuais confirmam painel, mão, CATCH e profundidade.

## Limitações e observações

- A UI é unshaded; ela não recebe sombra da mão. Um material lit exigiria
  reajustar a legibilidade da árvore.
- O cursor fica atrás da mão por design. Quando a mão cobre o cursor, o hover
  dos nós continua indicando a seleção.
- Não há pan da câmera 3D; só o canvas da árvore se move.
- Toque/mobile não está coberto; o controle é mouse + wheel.
- O layout continua vindo de `tree_position` nos `.tres`.
- Só `laser_1` tem ícone por enquanto; os outros nós mostram o frame vazio.
- A borda permanente é só o `frame_upgrade.png`; o `inner_frame_upgrade.png`
  aparece por fora no hover/seleção. O estado fica no tint do frame, na cor do
  nome e no painel.
- Em telas menores o fit-to-content reduz o zoom; o jogador pode aproximar
  com o scroll.
