extends Resource

enum Kind { TOOL, CELL, KEY, FUSE, CARD, DOCUMENT, STORY }
@export var id: String
@export var title: String
@export var kind: Kind
@export_multiline var description: String
@export var model: PackedScene
