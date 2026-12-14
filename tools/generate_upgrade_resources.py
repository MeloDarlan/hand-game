"""Generate Hand Defense incremental resources (upgrades, core tower, waves)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UPGRADES = ROOT / "resources" / "upgrades"
TOWERS = ROOT / "resources" / "towers"
WAVES = ROOT / "resources" / "waves"

UPGRADE_SCRIPT = "res://scripts/progression/upgrade_data.gd"
EFFECT_SCRIPT = "res://scripts/progression/upgrade_effect.gd"

BRANCH = {"core": 0, "rapid": 1, "frost": 2, "laser": 3}
TARGET = {"tower": 0, "player": 1}
MODE = {"flat": 0, "pct": 1, "mult": 2}
STAT = {
    "damage": 0, "fire_rate": 1, "range": 2, "projectile_speed": 3,
    "crit_chance": 4, "crit_damage": 5, "slow_factor": 6, "slow_duration": 7,
    "freeze_chance": 8, "freeze_duration": 9, "shatter_bonus": 10,
    "projectile_count": 11, "aura_radius": 12, "aura_slow": 13,
    "laser_pierce": 14, "laser_chain": 15, "burst_every": 16,
    "burst_count": 17, "burst_interval": 18, "overclock_threshold": 19,
    "overclock_bonus": 20, "kill_credit_mult": 21, "wave_bonus_mult": 22,
    "max_lives": 23, "flick_stun_mult": 24, "flick_radius_bonus": 25,
}

CORE_COLOR = "Color(0.95, 0.78, 0.3, 1)"
RAPID_COLOR = "Color(0.95, 0.28, 0.68, 1)"
FROST_COLOR = "Color(0.35, 0.78, 1, 1)"
LASER_COLOR = "Color(0.35, 1, 0.48, 1)"

# Layout em árvore: raiz à esquerda, núcleo ao redor e três colunas à direita.
# O trilho da raiz desce até y=870 e sobe em cada coluna com curva.
POSITIONS = {
    "core_root": (240, 760),
    "core_damage_1": (60, 610),
    "core_damage_2": (60, 460),
    "core_crit_1": (200, 460),
    "core_lives_1": (340, 610),
    "core_range_1": (480, 610),
    "core_credits_1": (620, 610),
    "core_credits_2": (620, 460),
    "core_flick_1": (60, 910),
    "rapid_1": (780, 610),
    "rapid_2": (780, 460),
    "rapid_3": (700, 310),
    "rapid_4": (860, 310),
    "rapid_5": (780, 160),
    "frost_1": (1080, 610),
    "frost_2": (1080, 460),
    "frost_3": (1000, 310),
    "frost_4": (1160, 310),
    "frost_5": (1080, 160),
    "laser_1": (1380, 610),
    "laser_2": (1380, 460),
    "laser_3": (1300, 310),
    "laser_4": (1460, 310),
    "laser_5": (1380, 160),
}

ICON_OLHO_LASER = "res://resources/textures/paint_test/olho_laser_icon.tres"

UPGRADES_DATA = [
    # Core
    dict(id="core_root", name="Núcleo", branch="core", tier=0, cost=0,
         desc="A torre única. Todos os caminhos começam aqui.",
         prereq=[], grants=[], effects=[], pos=(200, 980), color=CORE_COLOR),
    dict(id="core_damage_1", name="Calibragem I", branch="core", tier=1, cost=50,
         desc="+15% de dano em todos os ataques.",
         prereq=["core_root"], grants=[], effects=[("tower", "damage", "pct", 0.15)],
         pos=(120, 850), color=CORE_COLOR),
    dict(id="core_damage_2", name="Calibragem II", branch="core", tier=2, cost=140,
         desc="+25% de dano. A base para builds de dano puro.",
         prereq=["core_damage_1"], grants=[], effects=[("tower", "damage", "pct", 0.25)],
         pos=(120, 710), color=CORE_COLOR),
    dict(id="core_range_1", name="Mira Longa", branch="core", tier=1, cost=60,
         desc="+0.6 de alcance. Cobre mais curvas do caminho.",
         prereq=["core_root"], grants=[], effects=[("tower", "range", "flat", 0.6)],
         pos=(260, 850), color=CORE_COLOR),
    dict(id="core_credits_1", name="Coleta I", branch="core", tier=1, cost=80,
         desc="+15% de créditos por abate. Acelera toda a árvore.",
         prereq=["core_root"], grants=[], effects=[("player", "kill_credit_mult", "pct", 0.15)],
         pos=(260, 710), color=CORE_COLOR),
    dict(id="core_credits_2", name="Coleta II", branch="core", tier=2, cost=220,
         desc="+25% de créditos por abate e +10% no bônus de onda.",
         prereq=["core_credits_1"], grants=[],
         effects=[("player", "kill_credit_mult", "pct", 0.25), ("player", "wave_bonus_mult", "pct", 0.10)],
         pos=(260, 570), color=CORE_COLOR),
    dict(id="core_lives_1", name="Casco Reforçado", branch="core", tier=1, cost=120,
         desc="+2 vidas máximas e cura 2 ao comprar.",
         prereq=["core_root"], grants=[], effects=[("player", "max_lives", "flat", 2)],
         pos=(380, 850), color=CORE_COLOR),
    dict(id="core_crit_1", name="Ponto Fraco", branch="core", tier=2, cost=180,
         desc="+10% de chance de crítico e +0.5x no multiplicador crítico.",
         prereq=["core_damage_1"], grants=[],
         effects=[("tower", "crit_chance", "flat", 0.10), ("tower", "crit_damage", "flat", 0.5)],
         pos=(120, 570), color=CORE_COLOR),
    dict(id="core_flick_1", name="Mão Pesada", branch="core", tier=1, cost=110,
         desc="+25% de duração e +0.4 de raio no peteleco.",
         prereq=["core_root"], grants=[],
         effects=[("player", "flick_stun_mult", "pct", 0.25), ("player", "flick_radius_bonus", "flat", 0.4)],
         pos=(380, 710), color=CORE_COLOR),
    # Rapid
    dict(id="rapid_1", name="Mecanismo Rápido", branch="rapid", tier=1, cost=60,
         desc="+25% de cadência. O antigo spirit da torre Rápida.",
         prereq=["core_root"], grants=["rapid"], effects=[("tower", "fire_rate", "pct", 0.25)],
         pos=(600, 850), color=RAPID_COLOR),
    dict(id="rapid_2", name="Sobrecarga", branch="rapid", tier=2, cost=150,
         desc="+30% de cadência. Dispara muito mais por segundo.",
         prereq=["rapid_1"], grants=[], effects=[("tower", "fire_rate", "pct", 0.30)],
         pos=(600, 710), color=RAPID_COLOR),
    dict(id="rapid_3", name="Rajada", branch="rapid", tier=3, cost=320,
         desc="A cada 5 tiros, dispara uma rajada de 3 tiros rápidos.",
         prereq=["rapid_2"], grants=["burst"],
         effects=[("tower", "burst_every", "flat", 5), ("tower", "burst_count", "flat", 3),
                  ("tower", "burst_interval", "flat", 0.08)],
         pos=(520, 570), color=RAPID_COLOR),
    dict(id="rapid_4", name="Canos Duplos", branch="rapid", tier=3, cost=400,
         desc="+1 projétil ou feixe por ataque. Divide o dano entre alvos.",
         prereq=["rapid_2"], grants=[], effects=[("tower", "projectile_count", "flat", 1)],
         pos=(680, 570), color=RAPID_COLOR),
    dict(id="rapid_5", name="Overclock", branch="rapid", tier=4, cost=650,
         desc="Com 3+ inimigos no alcance, ganha +25% de cadência.",
         prereq=["rapid_3", "rapid_4"], grants=[],
         effects=[("tower", "overclock_threshold", "flat", 3), ("tower", "overclock_bonus", "flat", 0.25)],
         pos=(600, 430), color=RAPID_COLOR),
    # Frost
    dict(id="frost_1", name="Toque Gélido", branch="frost", tier=1, cost=70,
         desc="Ataques aplicam 30% de slow por 1.5s.",
         prereq=["core_root"], grants=["frost"],
         effects=[("tower", "slow_factor", "flat", 0.30), ("tower", "slow_duration", "flat", 1.5)],
         pos=(1000, 850), color=FROST_COLOR),
    dict(id="frost_2", name="Frio Profundo", branch="frost", tier=2, cost=160,
         desc="Slow sobe para 45% e dura 2.2s.",
         prereq=["frost_1"], grants=[],
         effects=[("tower", "slow_factor", "flat", 0.15), ("tower", "slow_duration", "flat", 0.7)],
         pos=(1000, 710), color=FROST_COLOR),
    dict(id="frost_3", name="Congelamento", branch="frost", tier=3, cost=320,
         desc="15% de chance de congelar o alvo por 0.6s.",
         prereq=["frost_2"], grants=["freeze"],
         effects=[("tower", "freeze_chance", "flat", 0.15), ("tower", "freeze_duration", "flat", 0.6)],
         pos=(920, 570), color=FROST_COLOR),
    dict(id="frost_4", name="Estilhaçar", branch="frost", tier=3, cost=380,
         desc="+30% de dano contra inimigos lentos ou congelados.",
         prereq=["frost_2"], grants=[], effects=[("tower", "shatter_bonus", "flat", 0.30)],
         pos=(1080, 570), color=FROST_COLOR),
    dict(id="frost_5", name="Aura Gélida", branch="frost", tier=4, cost=600,
         desc="Inimigos num raio de 2.0 ficam 20% mais lentos.",
         prereq=["frost_3", "frost_4"], grants=["aura"],
         effects=[("tower", "aura_radius", "flat", 2.0), ("tower", "aura_slow", "flat", 0.20)],
         pos=(1000, 430), color=FROST_COLOR),
    # Laser
    dict(id="laser_1", name="Olho Laser", branch="laser", tier=1, cost=90,
         desc="Desbloqueia uma segunda torre: o Olho Laser, usando o modelo oleos.glb.",
         prereq=["core_root"], grants=[], effects=[],
         pos=(1400, 850), color=LASER_COLOR, icon=ICON_OLHO_LASER),
    dict(id="laser_2", name="Foco Óptico", branch="laser", tier=2, cost=180,
         desc="+30% de dano no modo laser.",
         prereq=["laser_1"], grants=[], effects=[("tower", "damage", "pct", 0.30)],
         pos=(1400, 710), color=LASER_COLOR),
    dict(id="laser_3", name="Perfuração", branch="laser", tier=3, cost=300,
         desc="O feixe atravessa +2 inimigos, com 50% de dano por salto.",
         prereq=["laser_1"], grants=[], effects=[("tower", "laser_pierce", "flat", 2)],
         pos=(1320, 570), color=LASER_COLOR),
    dict(id="laser_4", name="Cadeia", branch="laser", tier=3, cost=360,
         desc="O feixe salta para +1 inimigo próximo, com 50% de dano.",
         prereq=["laser_1"], grants=[], effects=[("tower", "laser_chain", "flat", 1)],
         pos=(1480, 570), color=LASER_COLOR),
    dict(id="laser_5", name="Prisma", branch="laser", tier=4, cost=650,
         desc="+1 perfuração e +1 cadeia. O feixe fica esmeralda.",
         prereq=["laser_3", "laser_4"], grants=[],
         effects=[("tower", "laser_pierce", "flat", 1), ("tower", "laser_chain", "flat", 1)],
         pos=(1400, 430), color=LASER_COLOR),
]


def effect_block(effects):
    if not effects:
        return "", "Array[UpgradeEffect]([])"
    lines = []
    refs = []
    for i, (target, stat, mode, value) in enumerate(effects, 1):
        ref = f"Effect_{i}"
        refs.append(f'SubResource("{ref}")')
        lines.extend([
            f'[sub_resource type="Resource" id="{ref}"]',
            f'script = ExtResource("2_effect")',
            f'target = {TARGET[target]}',
            f'stat = {STAT[stat]}',
            f'mode = {MODE[mode]}',
            f'value = {value}',
            "",
        ])
    return "\n".join(lines), f'Array[UpgradeEffect]([{", ".join(refs)}])'


def typed_string_array(values):
    if not values:
        return "Array[StringName]([])"
    return "Array[StringName]([" + ", ".join(f'&"{v}"' for v in values) + "])"


def write_upgrade(data):
    sub, effects = effect_block(data["effects"])
    branch_dir = UPGRADES / data["branch"]
    branch_dir.mkdir(parents=True, exist_ok=True)
    target_tower = "eye_laser" if data["branch"] == "laser" else "core"
    unlocks_tower = "eye_laser" if data["id"] == "laser_1" else ""
    icon_path = data.get("icon", "")
    icon_ext = (
        f'[ext_resource type="Texture2D" path="{icon_path}" id="3_icon"]\n'
        if icon_path else ""
    )
    icon_line = 'icon = ExtResource("3_icon")\n' if icon_path else ""
    text = f'''[gd_resource type="Resource" script_class="UpgradeData" format=3]

[ext_resource type="Script" path="{UPGRADE_SCRIPT}" id="1_data"]
[ext_resource type="Script" path="{EFFECT_SCRIPT}" id="2_effect"]
{icon_ext}
{sub}
[resource]
script = ExtResource("1_data")
id = &"{data["id"]}"
display_name = "{data["name"]}"
description = "{data["desc"]}"
branch = {BRANCH[data["branch"]]}
tier = {data["tier"]}
cost = {data["cost"]}
prerequisites = {typed_string_array(data["prereq"])}
target_tower = &"{target_tower}"
unlocks_tower = &"{unlocks_tower}"
grants = {typed_string_array(data["grants"])}
effects = {effects}
tree_position = Vector2({data["pos"][0]}, {data["pos"][1]})
accent_color = {data["color"]}
{icon_line}'''
    path = branch_dir / f'{data["id"]}.tres'
    path.write_text(text, encoding="utf-8")
    return path


def write_tree(paths):
    ext = []
    refs = []
    for i, p in enumerate(paths, 2):
        ref = f"node_{i}"
        ext.append(f'[ext_resource type="Resource" path="res://{p.relative_to(ROOT).as_posix()}" id="{ref}"]')
        refs.append(f'ExtResource("{ref}")')
    text = f'''[gd_resource type="Resource" script_class="UpgradeTreeData" format=3]

[ext_resource type="Script" path="res://scripts/progression/upgrade_tree_data.gd" id="1_tree"]
{chr(10).join(ext)}

[resource]
script = ExtResource("1_tree")
nodes = Array[UpgradeData]([{", ".join(refs)}])
root_id = &"core_root"
'''
    tree_path = UPGRADES / "upgrade_tree.tres"
    tree_path.write_text(text, encoding="utf-8")
    return tree_path


def write_core_tower():
    TOWERS.mkdir(parents=True, exist_ok=True)
    text = '''[gd_resource type="Resource" script_class="TowerData" format=3]

[ext_resource type="Script" path="res://scripts/data/tower_data.gd" id="1_data"]

[resource]
script = ExtResource("1_data")
id = &"core"
display_name = "Torre da Mão"
description = "A torre principal da run. Recebe Núcleo, Rápida e Gelo."
color = Color(0.95, 0.8, 0.25, 1)
grip_height = 0.9
default_unlocked = true
base_abilities = Array[StringName]([])
base_damage = 24.0
base_attack_range = 4.5
base_fire_interval = 1.2
base_projectile_speed = 12.0
anticipation_enabled = true
anticipation_duration = 0.2
'''
    path = TOWERS / "core_tower.tres"
    path.write_text(text, encoding="utf-8")
    return path


def write_eye_laser_tower():
    TOWERS.mkdir(parents=True, exist_ok=True)
    text = '''[gd_resource type="Resource" script_class="TowerData" format=3]

[ext_resource type="Script" path="res://scripts/data/tower_data.gd" id="1_data"]
[ext_resource type="PackedScene" path="res://assets/oleos.glb" id="2_eye"]

[resource]
script = ExtResource("1_data")
id = &"eye_laser"
display_name = "Olho Laser"
description = "Torre desbloqueada pela árvore. Ataca com um feixe laser hitscan."
color = Color(0.12, 0.32, 0.16, 1)
grip_height = 1.08
default_unlocked = false
base_abilities = Array[StringName]([&"laser"])
visual_scene = ExtResource("2_eye")
visual_scale = 0.25
muzzle_offset = Vector3(0, -0.21, -0.3)
aim_yaw_offset_degrees = 180.0
base_damage = 18.0
base_attack_range = 3.0
base_fire_interval = 1.5
base_projectile_speed = 18.0
anticipation_enabled = true
'''
    path = TOWERS / "eye_laser_tower.tres"
    path.write_text(text, encoding="utf-8")
    return path


def write_wave_scaling():
    wave_files = [
        "res://resources/waves/wave_01.tres",
        "res://resources/waves/wave_02.tres",
        "res://resources/waves/wave_03.tres",
        "res://resources/waves/wave_04.tres",
        "res://resources/waves/wave_05.tres",
    ]
    ext = []
    refs = []
    for i, p in enumerate(wave_files, 2):
        ref = f"wave_{i}"
        ext.append(f'[ext_resource type="Resource" path="{p}" id="{ref}"]')
        refs.append(f'ExtResource("{ref}")')
    text = f'''[gd_resource type="Resource" script_class="WaveScalingData" format=3]

[ext_resource type="Script" path="res://scripts/data/wave_scaling_data.gd" id="1_scale"]
{chr(10).join(ext)}

[resource]
script = ExtResource("1_scale")
authored_waves = Array[WaveData]([{", ".join(refs)}])
procedural_start_index = 5
base_runner_count = 10
runner_count_growth = 1.5
max_runner_count = 40
base_brute_count = 1
brute_count_growth = 0.5
max_brute_count = 12
brute_start_delay = 2.0
health_growth = 1.12
speed_growth = 1.015
max_speed_multiplier = 1.6
reward_growth = 1.08
spawn_interval_base = 0.9
spawn_interval_step = 0.02
min_spawn_interval = 0.35
bonus_base = 30
bonus_per_wave = 15
elite_every = 5
boss_every = 10
'''
    path = WAVES / "wave_scaling.tres"
    path.write_text(text, encoding="utf-8")
    return path


def write_wave(number, runners, brutes, runner_interval, brute_interval, start_delay, bonus):
    text = f'''[gd_resource type="Resource" script_class="WaveData" format=3]

[ext_resource type="Script" path="res://scripts/data/wave_data.gd" id="1_wave"]
[ext_resource type="Script" path="res://scripts/data/wave_group.gd" id="2_group"]
[ext_resource type="Resource" path="res://resources/enemies/runner.tres" id="3_runner"]
[ext_resource type="Resource" path="res://resources/enemies/brute.tres" id="4_brute"]

[sub_resource type="Resource" id="WaveGroup_1"]
script = ExtResource("2_group")
enemy_data = ExtResource("3_runner")
count = {runners}
spawn_interval = {runner_interval}

[sub_resource type="Resource" id="WaveGroup_2"]
script = ExtResource("2_group")
enemy_data = ExtResource("4_brute")
count = {brutes}
spawn_interval = {brute_interval}
start_delay = {start_delay}

[resource]
script = ExtResource("1_wave")
groups = [SubResource("WaveGroup_1"), SubResource("WaveGroup_2")]
bonus_credits = {bonus}
'''
    path = WAVES / f"wave_{number:02d}.tres"
    path.write_text(text, encoding="utf-8")
    return path


def main():
    UPGRADES.mkdir(parents=True, exist_ok=True)
    for data in UPGRADES_DATA:
        data["pos"] = POSITIONS[data["id"]]
    paths = []
    for data in UPGRADES_DATA:
        paths.append(write_upgrade(data))
    write_tree(paths)
    write_core_tower()
    write_eye_laser_tower()
    write_wave(4, 12, 4, 0.7, 1.2, 2.0, 35)
    write_wave(5, 14, 6, 0.65, 1.1, 2.5, 45)
    write_wave_scaling()
    print(f"Generated {len(paths)} upgrades, tree, towers and waves.")


if __name__ == "__main__":
    main()
