"""Captured intervals and their existing gameplay destinations."""

from dataclasses import dataclass


@dataclass(frozen=True)
class Action:
    file: str
    start: int
    entry: int
    peak: int
    exit: int
    end: int
    marker: str = ""
    mirror: bool = False
    template: str = ""


# Zero-based source frames at 30 Hz. Strike entry/exit map to 0.42/0.59.
BOXING = "Boxing"
DOWNWARD = "Standing Melee Attack Downward"
INWARD = "Stable Sword Inward Slash"
HORIZONTAL = "Standing Melee Attack Horizontal"
ACTIONS = {
    "light": Action(BOXING, 0, 10, 13, 16, 39, "RightHand", True),
    "light2": Action(BOXING, 0, 10, 13, 16, 39, "LeftHand"),
    "heavy": Action("Martelo 2", 0, 13, 15, 19, 37, "LeftToeBase"),
    "counter": Action("Chapa-Giratoria", 48, 67, 69, 72, 90, "LeftToeBase"),
    "heavy_baton": Action(DOWNWARD, 0, 22, 24, 27, 57, "RightHand"),
    "light_knife": Action(INWARD, 3, 12, 15, 19, 27, "RightHand"),
    "light2_knife": Action("Stabbing", 1, 12, 17, 26, 54, "RightHand"),
    "heavy_knife": Action(INWARD, 2, 12, 15, 21, 28, "RightHand"),
    "counter_knife": Action(INWARD, 26, 35, 36, 38, 56, "RightHand"),
    "light_baton": Action(HORIZONTAL, 1, 24, 26, 28, 42, "RightHand"),
    "light2_baton": Action(HORIZONTAL, 4, 24, 26, 29, 45, "RightHand"),
    "counter_baton": Action(HORIZONTAL, 11, 24, 26, 29, 46, "RightHand"),
    "heavy_kick": Action("Kicking", 10, 31, 36, 39, 56, "LeftToeBase", template="heavy"),
    "heavy_roundhouse": Action("Roundhouse Kick", 10, 29, 32, 35, 54, "LeftToeBase", template="heavy"),
    "hit_flinch": Action("Hit Reaction", 4, 13, 33, 47, 71, template="hit"),
    "hit_getup": Action("Getting Up", 126, 135, 145, 160, 190, template="hit"),
    "hit_alt": Action("Taking Punch", 4, 12, 22, 28, 67, template="hit"),
    "equip_draw_knife": Action("Withdrawing Sword", 5, 11, 18, 28, 43, template="equip"),
    "equip_draw": Action("Unarmed Equip Over Shoulder", 0, 8, 25, 37, 49, template="equip"),
    "dodge_r_ginga": Action("Ginga Sideways To Au", 0, 5, 12, 17, 23, template="dodge_r"),
    "dodge_l_ginga": Action("Ginga Sideways To Au", 0, 5, 12, 17, 23, mirror=True, template="dodge_l"),
    "dodge_l_au": Action("Au To Role", 1, 8, 18, 24, 29, template="dodge_l"),
    "turn_l": Action("Standing Turn Left 90", 0, 9, 26, 41, 53, template="dodge_l"),
    "turn_r": Action("Standing Turn Right 90", 0, 8, 24, 37, 49, template="dodge_r"),
    "hit": Action("Reaction", 0, 6, 13, 19, 43),
    "down": Action("Death From Right", 0, 9, 42, 60, 96),
    "down_alt": Action("Dying", 68, 84, 119, 138, 165, template="down"),
    "down_back": Action("Death From The Back", 0, 8, 49, 62, 85, template="down"),
    "down_forward": Action("Dying (1)", 35, 47, 60, 81, 135, template="down"),
    "light_cross": Action("Cross Punch", 5, 30, 33, 36, 52, "RightHand", template="light"),
    "light_uppercut": Action("Boxing (2)", 0, 19, 21, 25, 55, "RightHand", template="light"),
    "heavy_kick_jump": Action("Kicking (2)", 5, 28, 31, 34, 45, "LeftToeBase", template="heavy"),
    "heavy_kick_double": Action("Kicking (4)", 44, 61, 64, 67, 82, "LeftToeBase", template="heavy"),
    "heavy_kick_air": Action("Kicking (5)", 23, 39, 42, 45, 58, "RightToeBase", template="heavy"),
    "heavy_capoeira_alt": Action("Capoeira (1)", 400, 417, 420, 425, 439, "LeftToeBase",
                                 template="heavy"),
    "heavy_capoeira": Action("Capoeira", 82, 94, 96, 99, 104, "RightToeBase", template="heavy"),
    "turn_l_pivot": Action("Pivot", 8, 16, 23, 30, 47, mirror=True, template="dodge_l"),
    "turn_r_pivot": Action("Pivot", 8, 16, 23, 30, 47, template="dodge_r"),
    "idle_ready": Action("Ready Idle", 0, 12, 33, 52, 75, template="idle"),
    "down_sweep": Action("Sweep Fall", 6, 23, 42, 55, 74, template="down"),
    "run_start": Action("Standing Sprint Forward", 0, 3, 6, 9, 15, template="run"),
    "walk_start": Action("Standing Walk Forward", 0, 7, 18, 30, 40, template="walk"),
    "dodge_backflip": Action("Backflip", 9, 19, 31, 42, 59, template="dodge_back"),
    "light_baton_combo": Action("Standing Melee Combo Attack Ver. 2", 12, 28, 30, 32, 43,
                                "RightHand", template="light_baton"),
    "light2_baton_combo": Action("Standing Melee Combo Attack Ver. 1", 6, 19, 23, 27, 43,
                                 "RightHand", template="light2_baton"),
    "heavy_baton_smash": Action("Smash", 12, 28, 31, 36, 56, "RightHand", template="heavy_baton"),
    "run_build": Action("Standing Run Forward", 0, 5, 10, 15, 22, template="run"),
    "side_l_ready": Action("Standing Walk Left", 0, 8, 18, 29, 37, template="guard_side_l"),
    "idle_knife": Action("Knife Idle", 0, 12, 25, 39, 48, template="idle_armed"),
    "idle_fight": Action("Fight Idle", 0, 14, 35, 55, 71, template="idle_armed"),
    "guard_idle": Action("Standing Block Idle", 0, 10, 24, 40, 55, template="idle"),
    "dodge_hop": Action("Standing Jump", 3, 11, 23, 36, 48, template="dodge"),
    "heavy_crescent_alt": Action("Inside Crescent Kick (1)", 28, 39, 41, 43, 60,
                                 "RightToeBase", template="heavy"),
    "heavy_meia": Action("Meia Lua De Compasso", 20, 35, 36, 39, 48,
                         "RightToeBase", template="heavy"),
    "dodge_vault": Action("Jumping Over Into Combat", 46, 55, 67, 80, 104, template="dodge"),
    "heavy_crescent": Action("Inside Crescent Kick", 24, 39, 41, 43, 62, "RightToeBase", template="heavy"),
    "counter_chapa_alt": Action("Chapa 2", 0, 14, 18, 22, 40, "RightToeBase", template="counter"),
    "heavy_kick_spin": Action("Kicking (3)", 16, 34, 37, 40, 58, "RightToeBase", template="heavy"),
    "light_quad": Action("Quad Punch", 13, 19, 21, 23, 29, "RightHand", template="light"),
    "light2_quad": Action("Quad Punch", 22, 27, 29, 31, 37, "LeftHand", template="light2"),
    "heavy_armada_esquiva": Action("Armada To Esquiva", 24, 36, 39, 43, 53,
                                  "LeftToeBase", template="heavy"),
    "heavy_bencao_alt": Action("Bencao (1)", 6, 16, 20, 23, 39, "RightToeBase", template="heavy"),
    "heavy_bencao": Action("Bencao", 2, 15, 18, 22, 40, "RightToeBase", template="heavy"),
    "heavy_armada": Action("Armada", 20, 35, 38, 41, 49, "LeftToeBase", template="heavy"),
    "parry_outward": Action("Outward Block", 9, 14, 22, 34, 53, template="parry"),
    "guard_block": Action("Blocking", 9, 14, 18, 24, 38, template="guard_hit"),
    "hit_heavy": Action("Reaction (1)", 0, 8, 21, 30, 45, template="hit"),
    "hit_heavy_alt": Action("Reaction (2)", 1, 9, 27, 38, 54, template="hit"),
    "hit_defeated": Action("Defeated", 32, 39, 47, 55, 74, template="hit"),
    "guard_deflect": Action("Two Hand Spell Casting", 32, 39, 46, 60, 82, template="guard_hit"),
    "heavy_knee_chain": Action("Knee Jabs To Uppercut", 35, 47, 50, 53, 59,
                               "RightLeg", template="heavy"),
    "heavy_knee": Action("Knee Kick Lead", 8, 22, 26, 31, 53, "LeftLeg", template="heavy"),
    "heavy_sweep": Action("Leg Sweep", 7, 27, 30, 34, 57, "RightToeBase", template="heavy"),
    "light_punch": Action("Punching", 0, 8, 11, 15, 26, "RightHand", template="light"),
    "guard": Action("Boxing (1)", 3, 7, 12, 15, 23),
    "heavy_kick_right": Action("Kicking (1)", 34, 54, 56, 59, 72, "RightToeBase", template="heavy"),
    "heavy_front": Action("Standing Melee Attack Kick Ver. 1", 2, 18, 21, 24, 48,
                          "RightToeBase", template="heavy"),
    "light2_knife_thrust": Action("Stabbing (1)", 6, 22, 27, 34, 60, "RightHand", True,
                                 template="light2_knife"),
    "heavy_lunge": Action("Brutal Assassination", 25, 38, 41, 44, 58, "RightToeBase", template="heavy"),
    "equip_draw_underarm": Action("Unarmed Equip Underarm", 0, 6, 13, 24, 37, template="equip"),
    "light2_elbow": Action("Elbow Punch", 0, 17, 19, 23, 44, "RightForeArm", template="light2"),
}
