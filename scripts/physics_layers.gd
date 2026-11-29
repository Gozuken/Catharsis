class_name PhysicsLayers
extends RefCounted
## Collision layer bits, in one place. Names match project.godot [layer_names].

const WORLD := 1 << 0
const PLAYER := 1 << 1
const PLAYER_ATTACK := 1 << 2
const ENEMY_HURTBOX := 1 << 3
const HAZARD := 1 << 4
const ENEMY := 1 << 5
