extends BrushRow
## One line of the departure table: name, and what it pays or why it waits.

var departure: Departures.Departure


func setup(shown: Departures.Departure, variant: int) -> void:
	departure = shown
	fill(departure.title, _get_note(), variant, departure.state == Departures.State.LOCKED)


func _get_note() -> String:
	match departure.state:
		Departures.State.LOCKED:
			return "Locked"
		Departures.State.DONE:
			return "Done"
		Departures.State.HERE:
			return "You are here"
		Departures.State.ACTIVE:
			var done: int = departure.goals_done.count(true)
			var total: int = departure.goals_done.size()
			return "In progress" if total < 2 else "%d / %d goals" % [done, total]
	if departure.town and Towns.is_visited(departure.town):
		return "Visited"
	return "%d gold" % departure.gold if departure.gold > 0 else ""
