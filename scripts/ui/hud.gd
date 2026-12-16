extends CanvasLayer
## HUD minimo (historia #1): muestra el dinero ganado.
##
## Escucha la senal money_changed de GameManager y pinta el monto.
## El resto del HUD (pedido activo, combustible) llega con sus historias.

@onready var _money_label: Label = $MoneyLabel as Label


func _ready() -> void:
	GameManager.money_changed.connect(_on_money_changed)
	_paint(GameManager.money)


func _on_money_changed(new_amount: int) -> void:
	_paint(new_amount)


func _paint(amount: int) -> void:
	if _money_label != null:
		_money_label.text = "$%d" % amount