extends Node
## Buying with real money.
##
## A purchase is only marked finished with Apple or Google after its gems are in the save on the phone.
## Until then the store keeps it and sends it again at every start, so one that ends late (a password, a new
## card, a parent's yes) or after a crash is still delivered, and never twice.
##
## On a computer there is no store: the test build hands things out for free and says so.

signal updated
signal bought(id: String, what: Dictionary)
signal trouble(text: String)
signal restored(n: int)

var ready_ := false
var testing := false
var prices := {}
var busy := ""
var _restored := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	testing = OS.has_feature("pc") and not Apple.here()
	Apple.event.connect(on_event)
	if testing:
		ready_ = true
		for p in Catalog.PACKS:
			prices[p.id] = p.usd
	load_products()


func load_products() -> void:
	Apple.send("products", {"ids": Catalog.PACKS.map(func(p: Dictionary) -> String: return p.id)})


## What players know the store as.
func shop_name() -> String:
	return "Google Play" if OS.get_name() == "Android" else "The App Store"


func price(id: String) -> String:
	return prices.get(id, "")


func buy(id: String) -> void:
	if busy != "":
		return
	if testing:
		busy = id
		updated.emit()
		await get_tree().create_timer(0.5).timeout
		busy = ""
		deliver("test-%d-%d" % [Time.get_ticks_usec(), randi()], id)
		updated.emit()
	elif not prices.has(id):
		trouble.emit("%s isn't answering. Nothing was charged." % shop_name())
		load_products()
	else:
		busy = id
		updated.emit()
		Apple.send("buy", {"id": id})


func restore() -> void:
	_restored = 0
	if testing:
		restored.emit(0)
	else:
		busy = "restore"
		updated.emit()
		Apple.send("restore")


## Puts what was bought into the save. False means the save couldn't be written: don't finish, the store will send it again.
func deliver(tx: String, id: String) -> bool:
	if Save.d.receipts.has(tx):
		return true
	var what := {}
	for p in Catalog.PACKS:
		if p.id == id:
			what = {"gems": int(p.gems)} if p.has("gems") else {"energy": int(p.energy)}
	if id != Catalog.REMOVE_ADS and what.is_empty():
		return false                       # something this version doesn't know: leave it with the store
	var before: Dictionary = Save.d.duplicate(true)
	if id == Catalog.REMOVE_ADS:
		Save.d.patron = true
	for k: String in what:
		Save.d[k] = int(Save.d[k]) + int(what[k])
	Save.d.receipts.append(tx)
	while Save.d.receipts.size() > 300:
		Save.d.receipts.pop_front()
	if not Save.flush():
		Save.d = before
		return false
	Save.changed.emit()
	bought.emit(id, what)
	return true


func on_event(e: Dictionary) -> void:
	match e.get("ev", ""):
		"products":
			for p: Dictionary in e.get("list", []):
				prices[p.id] = p.price
			ready_ = not prices.is_empty()
			updated.emit()
		"tx":
			var id: String = e.get("product", "")
			match e.get("state", ""):
				"purchased", "restored":
					if deliver(str(e.tx), id):
						Apple.send("finish", {"tx": e.tx})
						if e.state == "restored":
							_restored += 1
					if busy == id:
						busy = ""
				"waiting":                  # a parent has to say yes: the player can go on, it arrives by itself
					if busy == id:
						busy = ""
						trouble.emit("Waiting for approval. It arrives by itself once it's approved.")
				"failed":
					Apple.send("finish", {"tx": e.get("tx", "")})
					if busy == id:
						busy = ""
						if not e.get("canceled", false):
							trouble.emit("The purchase didn't go through. Nothing was added.")
			updated.emit()
		"restored_all":
			busy = ""
			updated.emit()
			if e.get("error", "") != "":
				trouble.emit("Restoring didn't work. Please try again in a moment.")
			else:
				restored.emit(_restored)
