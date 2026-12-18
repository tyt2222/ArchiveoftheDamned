class_name EffectEager
extends Effect


func describe() -> String:
	return Idioma.t("Herança: vira Soberano depois de 2 turnos na mesa")


func explain() -> String:
	return Idioma.t("Herança: se continuar na mesa por 2 turnos, vira o Soberano, mais forte.")
