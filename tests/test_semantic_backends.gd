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
	var backend = ClassDB.instantiate("LexicalTagBackend")
	assert_not_null(backend, "LexicalTagBackend should instantiate")
	assert_true(backend is RefCounted, "LexicalTagBackend should be RefCounted")

	var rebuild_err: int = backend.rebuild()
	assert_eq(rebuild_err, OK, "LexicalTagBackend.rebuild() should succeed against module singleton")

	var stats: Dictionary = backend.get_stats()
	assert_has(stats, "asset_count", "LexicalTagBackend.get_stats() should include asset_count")
	assert_has(stats, "token_count", "LexicalTagBackend.get_stats() should include token_count")

	var results: Array = backend.search("nonexistent_query_xyz", 10)
	assert_typeof(results, TYPE_ARRAY, "LexicalTagBackend.search() should return an Array")

	var similar: Array = backend.find_similar("res://nonexistent_asset.tscn", 5)
	assert_typeof(similar, TYPE_ARRAY, "LexicalTagBackend.find_similar() should return an Array")
	assert_eq(similar.size(), 0, "find_similar on unknown path should return empty array")
