## Foto do dispositivo num tick, sem depender do singleton Input (testavel).
class_name InputState
extends RefCounted

var pressed := {}          # acao -> true
var just_pressed := {}     # acao -> true
var move := Vector2.ZERO
var evade := Vector2.ZERO
