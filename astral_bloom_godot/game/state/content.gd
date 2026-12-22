extends RefCounted
## Only editable definitions live on disk. Build menu pools from their stable IDs
## each time a catalog is opened. Never keep second copies of costumes or dungeon rows.
static func read():
	var d=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	d.EVENT_DUNGEONS=d.DUNGEONS.filter(func(x):return x.get("event",false))
	d.COLLECTIBLE_ARTIFACTS=d.ARTIFACTS.filter(func(x):return not x.get("hidden",false))
	for t in d.COSTUME_TIERS:
		t.lineup=d.COSTUMES.filter(func(c):return t.id=="miracle" or c.tier==t.id)
	return d

## Gameplay callbacks stay native. Timing, names and scenery come from the data layer.
static func cards(patterns,metadata):
	var result=[]
	for i in patterns.size():
		var logic=patterns[i]
		var row=metadata[i]
		if logic is Array:
			result.append(cards(logic,row))
		else:
			var card=row.duplicate(true)
			for key in logic:
				if logic[key] is Callable:card[key]=logic[key]
			result.append(card)
	return result
