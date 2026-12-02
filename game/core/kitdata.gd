class_name KitData
extends Resource
## A world's baked kit (tools/godot/bake.sh → res://baked/kit_<world>.res): meshes and shared materials.

@export var meshes: Dictionary = {}
@export var side_left: Array = []
@export var side_right: Array = []
@export var decks: Array = []
@export var mats: Dictionary = {}
@export var side_left_lod: Array = []
@export var side_right_lod: Array = []
@export var decks_lod: Array = []
