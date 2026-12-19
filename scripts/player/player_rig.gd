extends CharacterBody3D
## ИГРОК (scenes/player.tscn). Здесь только настройки — вся логика в подземелье.
## Фонарь — узел Head/Lantern (OmniLight3D): цвет, яркость, дальность, тени правь прямо у него.
## Руки — Head/Camera/HandWeapon и HandShield: их положение задаётся ниже для FOV = tuned_fov,
## при другом FOV оружие само пересчитывается, чтобы на экране стоять там же и того же размера.

@export_group("Руки")
@export var tuned_fov := 78.0                          ## при этом FOV руки выглядят как задано ниже
@export var weapon_pos := Vector3(0.36, -0.26, -0.52)  ## оружие в правой руке (относительно камеры)
@export var shield_pos := Vector3(-0.34, -0.28, -0.38) ## щит опущен
@export var shield_block_pos := Vector3(-0.18, -0.14, -0.32)  ## щит поднят (блок)
@export var hand_scale := 1.0
@export var sway := 1.0                                ## покачивание при ходьбе

@export_group("Камера")
@export var head_bob := 1.0                            ## сила покачивания головы при ходьбе
