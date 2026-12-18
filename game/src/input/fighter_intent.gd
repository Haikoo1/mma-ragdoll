## O que o lutador quer fazer. Jogador e IA produzem o mesmo objeto.
class_name FighterIntent
extends RefCounted

enum Level { HEAD, BODY, LEG }
enum Defense { NONE, BLOCK_HIGH, BLOCK_LOW }

var move := Vector2.ZERO          # relativo ao oponente; y positivo = avancar
var evade := Vector2.ZERO         # esquiva de cabeca e tronco
var level := Level.HEAD
var technique: StringName = &""
var defense := Defense.NONE
var grapple: StringName = &""
