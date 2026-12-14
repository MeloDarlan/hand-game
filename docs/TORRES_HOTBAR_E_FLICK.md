# Torres, hotbar, peteleco e save v2

## Torres

- **Torre da Mão** (`resources/towers/core_tower.tres`, `id = core`)
  - sempre desbloqueada;
  - recebe Núcleo, Rápida e Gelo;
  - visual procedural.
- **Olho Laser** (`resources/towers/eye_laser_tower.tres`, `id = eye_laser`)
  - desbloqueado por `laser_1`;
  - usa `assets/oleos.glb` como `visual_scene`;
  - possui `base_abilities = [&"laser"]`;
  - recebe Foco Óptico, Perfuração, Cadeia e Prisma.

O laser não é mais um módulo da torre principal. O `TowerPiece` não cria mais o
`LaserEyeMount` procedural; o Olho é uma torre própria com o modelo antigo.

## Upgrades por torre

- `UpgradeData.target_tower` define a torre dos efeitos de TOWER.
- `UpgradeData.unlocks_tower` desbloqueia a torre (`laser_1 → eye_laser`).
- Núcleo/Rápida/Gelo → `core`.
- Laser 1–5 → `eye_laser`.
- Efeitos `Target.PLAYER` (créditos, vidas, peteleco) são globais.
- `ProgressionManager` mantém `tower_stats_by_id` e `unlocked_tower_ids`.
- O detalhe da árvore mostra a torre alvo e “Desbloqueia a torre: Olho Laser”.

## Hotbar

- 4 slots quadrados fixos (80×80) com cantos arredondados.
- Apenas torres **guardadas** mostram a miniatura renderizada do modelo 3D real,
  gerada uma vez por `TowerThumbnailCache`.
- A miniatura gira o modelo por `aim_yaw_offset_degrees` para mostrar a frente
  para a câmera: o Olho Laser (`oleos.glb`) tem a pupila em -Z local, então
  aparece com 180°. O giro de inspeção parte desse mesmo enquadramento.
- Quando a torre está na mão ou no tabuleiro, o slot fica vazio: apenas o
  quadrado, sem miniatura, tooltip ou destaque.
- A tooltip é um painel do HUD exibido logo acima do slot, centralizado; slots
  vazios não mostram tooltip.
- No hover de um slot com torre, a miniatura é substituída por um SubViewport
  3D ao vivo que gira o modelo 360° continuamente (turntable) para inspeção.
  Ao sair do slot, volta à textura estática original; fora do hover o viewport
  fica desativado.
- A hotbar é recortada pelas máscaras de silhueta da mão e da peça segurada
  (`hotbar_hand_mask.gdshader`), então a mão aparece por cima dos slots sem um
  segundo render da mão.
- Drag and drop:
  - pressionar e arrastar um slot guardado → pega a torre (grab imediato);
  - soltar em célula válida do tabuleiro → coloca/move;
  - soltar em slot vazio → guarda nele;
  - soltar em slot ocupado → troca: a torre arrastada ocupa o slot e a outra
    vai para a origem da arrastada (célula original ou slot original);
  - soltar em qualquer outro lugar (célula inválida, caminho, ocupada, vão
    entre slots, fora do tabuleiro) → volta para a origem: célula original se
    veio do tabuleiro, slot original se veio da hotbar;
  - clique simples (sem arrastar) em slot cheio → sem ação; `1`–`4` continuam
    como atalho de pegar/guardar.
- A torre entra na mão no press, sem esperar o atraso do CATCH. A animação de
  CATCH continua tocando como visual.
- O HUD captura o release do arraste antes do GUI, então o botão do slot não
  consome o evento e a torre não fica presa na mão.
- `Esc`/clique direito cancelam e devolvem a torre à origem (tabuleiro ou
  hotbar).
- Torres colocadas também podem ser pegas diretamente no tabuleiro; o
  `HandController` valida o `grab_radius` em espaço de tela.
- Iniciar onda exige ao menos uma torre colocada. A torre ativa na mão é
  guardada/cancelada antes da WAVE.
- Hotbar desabilitada em WAVE/game over e oculta junto do HUD na árvore.

## Peteleco

- `HandController.flick_out_speed = 2.5`.
- `FlickController.impact_delay = 0.09 s` para acompanhar o pico mais rápido.
- `FlickController.cooldown = 2.5 s`.
- Barra `CooldownBar` no HUD, perto da mão:
  - cinza/azul;
  - enche de 0 a 100% até liberar o próximo peteleco;
  - some ao completar ou com a árvore aberta/game over.
- A `ChargeBar` ciano/âmbar continua exclusiva da carga.

## Save v2

```json
"towers": [
  { "id": "core", "cell": [4, 3] },
  { "id": "eye_laser", "cell": [5, 3] }
]
```

- Apenas torres colocadas são salvas.
- Torres guardadas são reconstruídas pelos upgrades comprados.
- Save v1 com `tower_cell` migra para `[{ "id": "core", "cell": ... }]`.
- `SaveManager.CURRENT_VERSION = 2`.

## Arquivos

| Arquivo | Mudança |
| --- | --- |
| `scripts/data/tower_data.gd` | `id`, `default_unlocked`, `base_abilities` |
| `resources/towers/core_tower.tres` | `id = core`, desbloqueada por padrão |
| `resources/towers/eye_laser_tower.tres` | novo, `oleos.glb`, laser |
| `scripts/progression/upgrade_data.gd` | `target_tower`, `unlocks_tower` |
| `scripts/progression/progression_manager.gd` | stats por torre, unlock |
| `scripts/progression/tower_stats.gd` | copia abilities base |
| `scripts/towers/tower_piece.gd` | remove módulo laser procedural |
| `scripts/build/build_controller.gd` | múltiplas torres e hotbar |
| `scripts/ui/tower_hotbar_button.gd` | slot quadrado da hotbar, tooltip própria |
| `scripts/ui/tower_thumbnail_cache.gd` | miniaturas 3D cacheadas |
| `hotbar_hand_mask.gdshader` | recorte da hotbar pela silhueta da mão/peça |
| `scripts/ui/hud.gd` / `hud.tscn` | hotbar, resumo por torre, cooldown |
| `scripts/game/game_manager.gd` | hotbar, save de torres, resumo |
| `scripts/game/save_manager.gd` | versão 2 e migração |
| `scripts/hand_controller.gd` | FLICK OUT 2.5x |
| `scripts/game/flick_controller.gd` | cooldown 2.5 + barra |
| `scripts/ui/upgrade_tree_overlay.gd` | preview por torre e unlock |

## Validação

- [x] `laser_1` desbloqueia o Olho; principal não ganha laser.
- [x] Laser 2 aumenta o dano do Olho e não altera a principal.
- [x] Núcleo/Rápida/Gelo não alteram o Olho.
- [x] Hotbar mostra Guardada/Na mão/No tabuleiro.
- [x] Hotbar exibe 4 slots quadrados; torres disponíveis mostram miniatura e
  slots vazios ficam apenas com o quadrado.
- [x] Arrastar da hotbar para o tabuleiro coloca a torre; soltar inválido volta
  ao slot original.
- [x] Arrastar uma torre do tabuleiro e soltar inválido a devolve à célula
  original; soltar em slot vazio guarda e em slot ocupado troca.
- [x] Clique sem arrastar em slot cheio não pega a torre; `1`–`4` continuam
  funcionando.
- [x] Qualquer torre pode ser movida para qualquer um dos 4 slots.
- [x] Duas torres podem ficar no tabuleiro.
- [x] Save v2 salva as duas células; recarga restaura as duas.
- [x] Migração de save v1 com `tower_cell` funciona.
- [x] FLICK OUT 2.5, cooldown 2.5, barra de cooldown.
- [x] Combate do Olho Laser e da principal sem erros de runtime.
- [x] Godot headless importa e roda sem erros de parse.
