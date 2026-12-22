extends SceneTree
## Fleet purchases, live bin limits and save receipts. No 3D scene required.
const Ledger := preload("res://scripts/ledger.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _initialize() -> void:
	var path := "user://robot-upgrades-%d.json" % Time.get_ticks_usec()
	var book := Ledger.new(path)
	# Fund the purchases exclusively through ordinary sales.
	for pile in book.left.size():
		while not book.robot_unlocked() and book.clean(pile) > 0:
			book.sell()
		if book.robot_unlocked():
			break
	var earned := book.total_earned()
	check(book.robot_upgrade_cost(0) == -1 and not book.upgrade_robot(1), "Buy a robot first")
	check(book.buy_robot(), "Quarter milestone unlocks the robot")
	check(book.robot_posts == [Vector2.INF,Vector2.INF], "Initial posts use each robot’s normal spawn")
	var gallery := Vector2(58.25, 12.5)
	book.robot_posts[0] = gallery
	check(book.save_game() and book.load_game() and book.robot_posts == [gallery,Vector2.INF], "One assigned post")
	var initial: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(initial.robot_posts == [[gallery.x,gallery.y],null], "Posts serialize to plan coordinates and null")
	initial.erase("robot_posts")
	check(book._restore(initial) and book.robot_posts == [Vector2.INF,Vector2.INF], "Unassigned v8 save")
	initial.robot_posts = [[gallery.x,gallery.y],[0,2]]
	check(book._restore(initial) and book.robot_posts == [gallery,Vector2.INF], "Unowned robot ignores assignment")
	check(book.robot_capacity() == 6 and book.robot_speed() == .75 and book.robot_interval() == 8., "Base model")
	check(not book.upgrade_robot(-1) and not book.upgrade_robot(3), "Unknown refit rejected")
	book.voyage.accept(book.voyage.space())
	check(not book.upgrade_robot(0) and book.robot_levels == [0,0,0], "Warden must be present")
	book.voyage.tick(60.)
	var balance := book.gold
	book.gold = book.robot_upgrade_cost(0) - 1
	check(not book.upgrade_robot(0), "Insufficient gold")
	book.gold = balance
	var next := 0
	for tier in 3:
		if tier > 0:
			for index in 3:
				var price := book.robot_upgrade_cost(index)
				var before := book.gold
				check(price > 0 and book.upgrade_robot(index) and book.gold == before - price, "One charge per tier")
				check(book.load_game() and book.robot_levels[index] == tier and book.total_earned() == earned, "Refit receipt")
		check(book.robot_capacity() == 6 + 2*tier and book.robot_speed() == .75 + .25*tier \
			and book.robot_interval() == [8.,6.,4.5][tier], "Fleet at tier %d" % tier)
		while next < book.robot_capacity():
			check(book.vacuum(0, Vector2i(95,next)), "Fill enlarged bin")
			next += 1
		check(not book.vacuum(0, Vector2i(95,next)), "Stop at current bin limit")
		check(book.load_game() and book.bins[Ledger.ROBOT_BIN].size() == next, "Full bin survives reload")
	for index in 3:
		check(book.robot_upgrade_cost(index) == -1 and not book.upgrade_robot(index), "Last tier is final")
	check(book.buy_robot(), "Add the second robot")
	for slot in 10:
		check(book.vacuum(1, Vector2i(94,slot)), "Second robot inherits bin capacity")
	check(book.load_game() and book.total_earned() == earned, "Shared upgrades survive reload")
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for post: Variant in [[-500,0], [140,2], [0,-132], [0,-126], ["12",4], [1], {}, null]:
		snapshot.robot_posts[1] = post
		check(book._restore(snapshot) and book.robot_posts == [gallery, Vector2.INF],
				"An unusable or sealed post leaves the other robot and cargo intact")
	var key := book.find_at(66)
	check(book.claim_find(key) and book.sell_find(key) > 0, "Appraise the Grave Robber’s Key")
	var cistern := Vector2(21., -47.1 - Ledger.Levels.VAULT_OFFSET)
	book.robot_posts[1] = cistern
	check(book.save_game() and book.load_game() and book.robot_posts == [gallery,cistern],
			"An assigned underground robot retains its post after appraisal")
	snapshot = JSON.parse_string(FileAccess.get_file_as_string(path))
	snapshot.robot_posts[1] = [19.,-133.]
	check(book._restore(snapshot) and book.robot_posts == [gallery,Vector2.INF], "Cistern basin blocks placement")
	check(book.load_game() and book.robot_posts[1] == cistern, "Restore valid position before checking receipts")
	for forged: Variant in [null, [], [1,2], [0,2,2], [2,3,2], [2,2,1.5], [2,2,1]]:
		snapshot["robot_levels"] = forged
		check(not book._restore(snapshot) and book.robot_levels == [2,2,2], "Reject invalid ranks and receipts")
	var before_sale := book.total_left()
	check(book.sell_robot(0) > 0 and book.sell_robot(1) > 0, "Sell both full bins")
	check(book.load_game() and book.total_left() == before_sale - 20, "Count twenty pieces once")
	check(book.robot_posts == [gallery,cistern], "Delivery preserves both manual posts")
	book.reset()
	check(book.robot_posts == [Vector2.INF,Vector2.INF], "New campaign clears assignments")
	check(book.load_game() and book.robots == 0 and book.robot_levels == [0,0,0], "New game resets fleet")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not failures:
		print("PASS | Fleet upgrades, receipts, limits, inherited refits, saved posts, sales, reload and reset")
	quit(1 if failures else 0)
