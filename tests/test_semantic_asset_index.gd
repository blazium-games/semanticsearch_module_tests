extends AutoworkTest

var _index: Object = null
var _manager: Object = null
var _registry: Object = null
var _tmp_dir_res: String = "res://.test_tmp_semantic_index"


func _remove_dir_recursive(abs_path: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	var dir := DirAccess.open(abs_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child := abs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_path)


func _clean_all() -> void:
	_remove_dir_recursive(ProjectSettings.globalize_path(_tmp_dir_res))
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium"))


func _touch_temp_asset(rel_name: String) -> String:
	var abs_dir := ProjectSettings.globalize_path(_tmp_dir_res)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var res_path := _tmp_dir_res.path_join(rel_name)
	var f := FileAccess.open(res_path, FileAccess.WRITE)
	if f != null:
		f.store_string("# semantic test fixture\n")
		f.close()
	return res_path


func _before_each() -> void:
	_clean_all()
	if ClassDB.class_exists("AssetTagManager"):
		ProjectSettings.set_setting("blazium/assettags/strict_paths", false)
		ProjectSettings.set_setting("blazium/assettags/strict_tags", false)
		_manager = ClassDB.instantiate("AssetTagManager")
	if ClassDB.class_exists("AssetTagRegistry"):
		_registry = ClassDB.instantiate("AssetTagRegistry")
	_index = ClassDB.instantiate("SemanticAssetIndex")
	assert_not_null(_index, "SemanticAssetIndex should instantiate")
	# Keep local test index in a batch so deferred saves do not fire after free().
	_index.begin_batch()


func _after_each() -> void:
	if _index != null and is_instance_valid(_index):
		_index.free()
		_index = null
	if _registry != null and is_instance_valid(_registry):
		_registry.free()
		_registry = null
	if _manager != null and is_instance_valid(_manager):
		_manager.free()
		_manager = null
	_clean_all()


func _after_all() -> void:
	_clean_all()


func test_class_registration_and_stats_schema() -> void:
	assert_true(ClassDB.class_exists("SemanticAssetIndex"), "SemanticAssetIndex should be registered")
	assert_true(ClassDB.can_instantiate("SemanticAssetIndex"), "SemanticAssetIndex should be instantiable")

	var stats: Dictionary = _index.get_stats()
	assert_eq(stats.get("asset_count", -1), 0, "Fresh index should start with 0 assets")
	assert_has(stats, "token_count", "Stats should include token_count")
	assert_has(stats, "prefix_count", "Stats should include prefix_count")
	assert_has(stats, "dirty_count", "Stats should include dirty_count")
	assert_has(stats, "index_path", "Stats should include index_path")
	assert_has(stats, "configured_backend", "Stats should include configured_backend")
	assert_has(stats, "effective_backend", "Stats should include effective_backend")
	assert_has(stats, "embedding_ready", "Stats should include embedding_ready")
	assert_has(stats, "embedding_mode", "Stats should include embedding_mode")
	assert_has(stats, "vector_index_entries", "Stats should include vector_index_entries")
	assert_has(stats, "bm25_documents", "Stats should include bm25_documents")
	assert_has(stats, "index_version", "Stats should include index_version")
	assert_has(stats, "stale_embedding_count", "Stats should include stale_embedding_count")


func test_upsert_get_and_remove_entry() -> void:
	var path := "res://weapons/fire_sword.tscn"
	assert_eq(_index.upsert_entry(path), OK, "upsert_entry should accept valid res:// taggable asset path")

	var entry: Dictionary = _index.get_asset_entry(path)
	assert_true(entry.get("ok", false), "get_asset_entry should succeed for indexed path")
	assert_eq(entry.get("path", ""), path, "Entry path should match")
	assert_typeof(entry.get("tokens", null), TYPE_ARRAY, "Entry tokens should be an Array")
	assert_gt(entry.get("tokens", []).size(), 0, "Indexed path should produce lexical tokens")
	assert_eq(_index.get_stats().get("asset_count", -1), 1, "asset_count should be 1 after upsert")

	# Invalid paths are rejected.
	assert_eq(_index.upsert_entry(""), ERR_INVALID_PARAMETER, "Empty path should fail")
	assert_eq(_index.upsert_entry("user://not_res.gd"), ERR_INVALID_PARAMETER, "Non-res:// path should fail")
	assert_eq(_index.upsert_entry("res://unsupported_file.nonexistent_ext_xyz"), ERR_INVALID_PARAMETER, "Non-taggable extension should fail")

	# Missing entry lookup returns ok=false.
	var missing: Dictionary = _index.get_asset_entry("res://weapons/missing.tscn")
	assert_false(missing.get("ok", true), "Missing entry should return ok=false")
	assert_has(missing, "error", "Missing entry should include error field")

	# Removing existing and already-absent entries both return OK.
	assert_eq(_index.remove_entry(path), OK, "remove_entry should succeed")
	assert_eq(_index.get_stats().get("asset_count", -1), 0, "asset_count should return to 0 after removal")
	assert_eq(_index.remove_entry("res://weapons/never_indexed.tscn"), OK, "Removing non-existent entry should be a safe OK no-op")


func test_upsert_paths_and_remove_paths_batch() -> void:
	var p1 := _touch_temp_asset("alpha_dragon.gd")
	var p2 := _touch_temp_asset("beta_phoenix.gd")
	var missing := _tmp_dir_res.path_join("does_not_exist.gd")

	_index.upsert_paths(PackedStringArray([p1, p2, missing]))
	assert_eq(_index.get_stats().get("asset_count", -1), 2, "upsert_paths should index existing files and skip/remove missing ones")
	assert_true(_index.get_asset_entry(p1).get("ok", false), "Existing file p1 should be indexed")
	assert_true(_index.get_asset_entry(p2).get("ok", false), "Existing file p2 should be indexed")
	assert_false(_index.get_asset_entry(missing).get("ok", true), "Missing file should not be indexed")

	_index.remove_paths(PackedStringArray([p1, p2]))
	assert_eq(_index.get_stats().get("asset_count", -1), 0, "remove_paths should remove all specified paths")


func test_lexical_search_and_limit() -> void:
	assert_eq(_index.upsert_entry("res://env/forest_pine_tree.tscn"), OK)
	assert_eq(_index.upsert_entry("res://env/forest_oak_tree.tscn"), OK)
	assert_eq(_index.upsert_entry("res://env/desert_cactus.tscn"), OK)

	var results: Array = _index.search("forest tree", 10)
	assert_eq(results.size(), 2, "Search for 'forest tree' should match both forest tree assets")
	for item in results:
		assert_typeof(item, TYPE_DICTIONARY, "Each search result should be a Dictionary")
		assert_has(item, "path", "Result item should contain path")
		assert_has(item, "score", "Result item should contain score")
		assert_gt(float(item.get("score", 0.0)), 0.0, "Score should be positive")

	# Limit enforcement.
	var limited: Array = _index.search("forest", 1)
	assert_eq(limited.size(), 1, "Limit=1 should return at most 1 result")

	# Empty query returns empty results.
	assert_eq(_index.search("", 10).size(), 0, "Empty query should return no results")


func test_search_filtered_and_search_with_filters() -> void:
	if _registry != null:
		assert_eq(_registry.set_tags_for_asset("res://props/castle_stone_wall.tscn", PackedStringArray(["arch.castle", "mat.stone"])), OK)
		assert_eq(_registry.set_tags_for_asset("res://props/castle_wood_door.tscn", PackedStringArray(["arch.castle", "mat.wood"])), OK)
		assert_eq(_registry.set_tags_for_asset("res://nature/stone_boulder.tscn", PackedStringArray(["env.rock", "mat.stone"])), OK)

	assert_eq(_index.upsert_entry("res://props/castle_stone_wall.tscn"), OK)
	assert_eq(_index.upsert_entry("res://props/castle_wood_door.tscn"), OK)
	assert_eq(_index.upsert_entry("res://nature/stone_boulder.tscn"), OK)

	# Tag-filtered search (require_all=true vs false).
	if _registry != null:
		var both_tags: Array = _index.search_filtered("stone", 10, PackedStringArray(["arch.castle", "mat.stone"]), true)
		assert_eq(both_tags.size(), 1, "AND tag filter should match only castle_stone_wall")
		assert_eq(both_tags[0].get("path", ""), "res://props/castle_stone_wall.tscn")

		var any_tag: Array = _index.search_filtered("castle", 10, PackedStringArray(["mat.stone", "mat.wood"]), false)
		assert_eq(any_tag.size(), 2, "OR tag filter should match both castle assets")

	# Regex path filter via search_with_filters.
	var props_only: Array = _index.search_with_filters("stone", 10, PackedStringArray(), false, "^res://props/", "")
	assert_eq(props_only.size(), 1, "path_regex should restrict results to res://props/")
	assert_eq(props_only[0].get("path", ""), "res://props/castle_stone_wall.tscn")

	# Invalid regex fails gracefully with empty results.
	var bad_regex: Array = _index.search_with_filters("stone", 10, PackedStringArray(), false, "[unclosed_group", "")
	assert_eq(bad_regex.size(), 0, "Invalid path_regex should return empty array without crashing")


func test_find_similar_and_with_filters() -> void:
	assert_eq(_index.upsert_entry("res://audio/combat_sword_slash.gd"), OK)
	assert_eq(_index.upsert_entry("res://audio/combat_sword_parry.gd"), OK)
	assert_eq(_index.upsert_entry("res://audio/combat_axe_swing.gd"), OK)
	assert_eq(_index.upsert_entry("res://ui/menu_button_click.gd"), OK)

	var similar: Array = _index.find_similar("res://audio/combat_sword_slash.gd", 5)
	assert_gt(similar.size(), 0, "find_similar should return related assets")
	for item in similar:
		assert_ne(item.get("path", ""), "res://audio/combat_sword_slash.gd", "find_similar must exclude the source asset itself")
	assert_eq(similar[0].get("path", ""), "res://audio/combat_sword_parry.gd", "Most similar asset should share both 'combat' and 'sword' tokens")

	var filtered: Array = _index.find_similar_with_filters("res://audio/combat_sword_slash.gd", 5, "axe", "")
	assert_eq(filtered.size(), 1, "find_similar_with_filters should respect path_regex")
	assert_eq(filtered[0].get("path", ""), "res://audio/combat_axe_swing.gd")

	# Missing source path returns empty results.
	assert_eq(_index.find_similar("res://audio/not_indexed.gd", 5).size(), 0, "find_similar on unindexed path should return empty array")


func test_nested_batch_commit_is_safe() -> void:
	_index.begin_batch()
	assert_eq(_index.upsert_entry("res://batch/test_item.gd"), OK)
	_index.commit_batch()
	assert_true(_index.get_asset_entry("res://batch/test_item.gd").get("ok", false), "Entry should remain indexed after nested commit_batch")
