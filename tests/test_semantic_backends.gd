extends AutoworkTest

var _manager: Object = null
var _registry: Object = null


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


func _clean_storage() -> void:
	_remove_dir_recursive(ProjectSettings.globalize_path("res://.blazium"))


func _before_each() -> void:
	_clean_storage()
	if ClassDB.class_exists("AssetTagManager"):
		ProjectSettings.set_setting("blazium/assettags/strict_paths", false)
		ProjectSettings.set_setting("blazium/assettags/strict_tags", false)
		_manager = ClassDB.instantiate("AssetTagManager")
	if ClassDB.class_exists("AssetTagRegistry"):
		_registry = ClassDB.instantiate("AssetTagRegistry")


func _after_each() -> void:
	if _registry != null and is_instance_valid(_registry):
		_registry.free()
		_registry = null
	if _manager != null and is_instance_valid(_manager):
		_manager.free()
		_manager = null
	_clean_storage()


func _after_all() -> void:
	_clean_storage()


func test_backend_class_hierarchy_and_abstractness() -> void:
	assert_true(ClassDB.class_exists("SemanticSearchBackend"), "SemanticSearchBackend should be registered")
	assert_false(ClassDB.can_instantiate("SemanticSearchBackend"), "SemanticSearchBackend should be abstract")

	assert_true(ClassDB.class_exists("LexicalTagBackend"), "LexicalTagBackend should be registered")
	assert_true(ClassDB.is_parent_class("LexicalTagBackend", "SemanticSearchBackend"), "LexicalTagBackend should inherit SemanticSearchBackend")
	assert_true(ClassDB.can_instantiate("LexicalTagBackend"), "LexicalTagBackend should be instantiable")

	assert_true(ClassDB.class_exists("EmbeddingBackend"), "EmbeddingBackend should be registered")
	assert_true(ClassDB.is_parent_class("EmbeddingBackend", "SemanticSearchBackend"), "EmbeddingBackend should inherit SemanticSearchBackend")
	assert_true(ClassDB.can_instantiate("EmbeddingBackend"), "EmbeddingBackend should be instantiable")

	var embed_backend = ClassDB.instantiate("EmbeddingBackend")
	assert_not_null(embed_backend, "EmbeddingBackend should instantiate")
	assert_true(embed_backend is RefCounted, "EmbeddingBackend should be RefCounted")


func test_project_settings_registered() -> void:
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/scan_filesystem"), "scan_filesystem setting should exist")
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/backend"), "backend setting should exist")
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/embedding_provider"), "embedding_provider setting should exist")
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/embedding_http_url"), "embedding_http_url setting should exist")
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/embedding_http_timeout_ms"), "embedding_http_timeout_ms setting should exist")
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/async_job_ttl_ms"), "async_job_ttl_ms setting should exist")
	assert_true(ProjectSettings.has_setting("blazium/semanticsearch/max_concurrent_async_jobs"), "max_concurrent_async_jobs setting should exist")


func test_lexical_tag_backend_rebuild_search_and_similar() -> void:
	if skip_if(_registry == null, "AssetTagRegistry required for LexicalTagBackend rebuild test"):
		return

	assert_eq(_registry.set_tags_for_asset("res://vfx/lava_eruption.tscn", PackedStringArray(["vfx.fire.lava", "biome.volcano"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://vfx/lava_sparks.tscn", PackedStringArray(["vfx.fire.sparks", "biome.volcano"])), OK)
	assert_eq(_registry.set_tags_for_asset("res://vfx/blizzard_snow.tscn", PackedStringArray(["vfx.ice.snow", "biome.tundra"])), OK)

	var backend = ClassDB.instantiate("LexicalTagBackend")
	assert_not_null(backend, "LexicalTagBackend should instantiate")

	var rebuild_err: int = backend.rebuild()
	assert_eq(rebuild_err, OK, "LexicalTagBackend.rebuild() should succeed against module singleton")

	var stats: Dictionary = backend.get_stats()
	assert_ge(int(stats.get("asset_count", 0)), 3, "Rebuilt index should contain at least 3 tagged assets")

	var results: Array = backend.search("volcano lava", 10)
	assert_ge(results.size(), 2, "Search should return both volcano lava assets")
	var found_paths: Array = []
	for item in results:
		found_paths.append(item.get("path", ""))
	assert_has(found_paths, "res://vfx/lava_eruption.tscn", "lava_eruption should match")
	assert_has(found_paths, "res://vfx/lava_sparks.tscn", "lava_sparks should match")

	var similar: Array = backend.find_similar("res://vfx/lava_eruption.tscn", 5)
	assert_gt(similar.size(), 0, "find_similar should find related volcano asset")
	assert_eq(similar[0].get("path", ""), "res://vfx/lava_sparks.tscn", "lava_sparks should rank as most similar to lava_eruption")

	# Clear registry and rebuild so singleton index is left clean.
	assert_eq(_registry.set_tags_for_asset("res://vfx/lava_eruption.tscn", PackedStringArray()), OK)
	assert_eq(_registry.set_tags_for_asset("res://vfx/lava_sparks.tscn", PackedStringArray()), OK)
	assert_eq(_registry.set_tags_for_asset("res://vfx/blizzard_snow.tscn", PackedStringArray()), OK)
	assert_eq(backend.rebuild(), OK)
