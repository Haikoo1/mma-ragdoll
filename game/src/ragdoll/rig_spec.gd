## Dados do corpo: 16 corpos e 15 juntas. Massas de de Leva (1996), 77 kg.
class_name RigSpec
extends RefCounted

# nome: [massa kg, tamanho (caixa), centro em repouso]
const BODIES := {
	"pelvis": [8.6, Vector3(0.28, 0.16, 0.18), Vector3(0, 0.99, 0)],
	"abdomen": [12.6, Vector3(0.27, 0.18, 0.16), Vector3(0, 1.16, 0)],
	"chest": [12.3, Vector3(0.34, 0.24, 0.20), Vector3(0, 1.37, 0)],
	"head": [5.3, Vector3(0.16, 0.24, 0.19), Vector3(0, 1.64, 0)],
	"uarm_r": [2.09, Vector3(0.09, 0.28, 0.09), Vector3(0.22, 1.29, 0)],
	"farm_r": [1.00, Vector3(0.07, 0.25, 0.07), Vector3(0.22, 1.01, 0)],
	"hand_r": [0.72, Vector3(0.09, 0.10, 0.09), Vector3(0.22, 0.83, 0)],
	"uarm_l": [2.09, Vector3(0.09, 0.28, 0.09), Vector3(-0.22, 1.29, 0)],
	"farm_l": [1.00, Vector3(0.07, 0.25, 0.07), Vector3(-0.22, 1.01, 0)],
	"hand_l": [0.72, Vector3(0.09, 0.10, 0.09), Vector3(-0.22, 0.83, 0)],
	"thigh_r": [10.9, Vector3(0.14, 0.40, 0.14), Vector3(0.11, 0.71, 0)],
	"shin_r": [3.33, Vector3(0.10, 0.40, 0.10), Vector3(0.11, 0.29, 0)],
	"foot_r": [1.05, Vector3(0.11, 0.08, 0.26), Vector3(0.11, 0.04, -0.05)],
	"thigh_l": [10.9, Vector3(0.14, 0.40, 0.14), Vector3(-0.11, 0.71, 0)],
	"shin_l": [3.33, Vector3(0.10, 0.40, 0.10), Vector3(-0.11, 0.29, 0)],
	"foot_l": [1.05, Vector3(0.11, 0.08, 0.26), Vector3(-0.11, 0.04, -0.05)],
}

# filho: [pai, ancora, eixo do osso, limite torcao, limite flexao (X do mundo), limite lateral,
#         frequencia Hz, torque maximo Nm]. Graus, regra da mao direita.
const JOINTS := {
	"abdomen": ["pelvis", Vector3(0, 1.07, 0), "up", [-15, 15], [-40, 20], [-25, 25], 9.0, 450.0],
	"chest": ["abdomen", Vector3(0, 1.25, 0), "up", [-30, 30], [-35, 20], [-25, 25], 9.0, 400.0],
	"head": ["chest", Vector3(0, 1.50, 0), "up", [-70, 70], [-50, 55], [-40, 40], 7.0, 90.0],
	"uarm_r": ["chest", Vector3(0.22, 1.45, 0), "down", [-80, 80], [-110, 110], [-90, 90], 6.0, 150.0],
	"farm_r": ["uarm_r", Vector3(0.22, 1.14, 0), "down", [-80, 80], [0, 145], [-3, 3], 6.0, 90.0],
	"hand_r": ["farm_r", Vector3(0.22, 0.88, 0), "down", [-5, 5], [-60, 70], [-25, 25], 6.0, 25.0],
	"uarm_l": ["chest", Vector3(-0.22, 1.45, 0), "down", [-80, 80], [-110, 110], [-90, 90], 6.0, 150.0],
	"farm_l": ["uarm_l", Vector3(-0.22, 1.14, 0), "down", [-80, 80], [0, 145], [-3, 3], 6.0, 90.0],
	"hand_l": ["farm_l", Vector3(-0.22, 0.88, 0), "down", [-5, 5], [-60, 70], [-25, 25], 6.0, 25.0],
	"thigh_r": ["pelvis", Vector3(0.11, 0.91, 0), "down", [-45, 45], [-20, 120], [-30, 45], 8.0, 350.0],
	"shin_r": ["thigh_r", Vector3(0.11, 0.50, 0), "down", [-10, 10], [-140, 0], [-3, 3], 8.0, 300.0],
	"foot_r": ["shin_r", Vector3(0.11, 0.09, 0), "fwd", [-10, 10], [-45, 30], [-20, 20], 8.0, 200.0],
	"thigh_l": ["pelvis", Vector3(-0.11, 0.91, 0), "down", [-45, 45], [-20, 120], [-45, 30], 8.0, 350.0],
	"shin_l": ["thigh_l", Vector3(-0.11, 0.50, 0), "down", [-10, 10], [-140, 0], [-3, 3], 8.0, 300.0],
	"foot_l": ["shin_l", Vector3(-0.11, 0.09, 0), "fwd", [-10, 10], [-45, 30], [-20, 20], 8.0, 200.0],
}
