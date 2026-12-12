class_name EnemyData
extends Resource
## Dados de um tipo de inimigo (fonte: ENEMY_TYPES em src/config.ts).
## Comportamento (perseguir/atirar) vem dos campos; tipos novos nao exigem
## script novo enquanto couberem em melee ou atirador-com-distancia.

@export var display_name: String = "grunt"
@export var health: float = 20.0
@export var speed: float = 80.0
@export var damage: float = 10.0
@export var radius: float = 16.0
@export var can_shoot: bool = false
@export var shoot_rate: float = 1.5
@export var bullet_speed: float = 300.0
@export var preferred_range_min: float = 0.0 ## atirador recua abaixo disto
@export var preferred_range_max: float = 0.0 ## atirador avanca acima disto
@export var hunts_objective: bool = false ## archer do Castelo: ignora o jogador e caça o alvo do protect
@export var registrado: bool = false ## agente de crachá (Travessia): para e não atira com o jogador disfarçado
@export var nome_exibicao: String = "" ## nome que vai pra tela (display_name segue como chave interna)


## Nome mostrado em HUD/diálogo: o funcional quando definido, o id senão.
## O mapa aqui é o seguro: o editor 4.8 regravando .tres já apagou
## nome_exibicao uma vez — nome de chefe não depende de resave.
const NOME_EXIBICAO_POR_ID := {
	"mothership": "Dispersor", "sentinel": "Porteiro", "infernoPrime": "Fundidor",
	"alphaWolf": "Farejador", "crystalQueen": "Cristalina", "leviathan": "Dragador",
	"reiMutante": "Progenitor", "gargula": "Gárgula", "capitao": "Capitão",
	"cirurgiao": "Cirurgião", "pedagiario": "Pedagiário", "nucleo": "Núcleo",
	"rogerioInf": "Rogério Infectado",
}


func nome_mostrar() -> String:
	if nome_exibicao != "":
		return nome_exibicao
	return str(NOME_EXIBICAO_POR_ID.get(display_name, display_name))
@export var sprite: Texture2D
@export var tint: Color = Color(1, 1, 1)
@export var goo_color: Color = Color(0, 0, 0, 0) ## gosma no hit/morte; alpha 0 = sem gosma
