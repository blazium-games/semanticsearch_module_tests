extends AutoworkTest


func test_async_search_worker_registration_and_error_paths() -> void:
	assert_true(ClassDB.class_exists("SemanticAsyncSearchWorker"), "SemanticAsyncSearchWorker should be registered")
	assert_true(ClassDB.can_instantiate("SemanticAsyncSearchWorker"), "SemanticAsyncSearchWorker should be instantiable")

	var worker = ClassDB.instantiate("SemanticAsyncSearchWorker")
	assert_not_null(worker)
	assert_true(worker is RefCounted, "SemanticAsyncSearchWorker should inherit RefCounted")
	assert_has_method(worker, "enqueue_search")
	assert_has_method(worker, "cancel_search")
	assert_has_method(worker, "poll_search")

	# Module initializes the singleton during EDITOR init; non-singleton instances guard enqueue_search.
	var job_id: String = worker.enqueue_search("test query", 5)
	assert_eq(job_id, "", "Non-singleton enqueue_search should safely return empty job id")

	# Unknown and empty job ids fail cleanly.
	assert_false(worker.cancel_search(""), "cancel_search with empty id should return false")
	assert_false(worker.cancel_search("nonexistent_job_123"), "cancel_search with unknown id should return false")

	var empty_poll: Dictionary = worker.poll_search("")
	assert_false(empty_poll.get("ok", true), "poll_search with empty id should return ok=false")
	assert_has(empty_poll, "error", "poll_search failure should include error field")

	var unknown_poll: Dictionary = worker.poll_search("nonexistent_job_123")
	assert_false(unknown_poll.get("ok", true), "poll_search with unknown id should return ok=false")
	assert_string_contains(String(unknown_poll.get("error", "")), "Unknown", "Error message should indicate unknown job")


func test_async_embed_worker_registration_and_error_paths() -> void:
	assert_true(ClassDB.class_exists("SemanticAsyncEmbedWorker"), "SemanticAsyncEmbedWorker should be registered")
	assert_true(ClassDB.can_instantiate("SemanticAsyncEmbedWorker"), "SemanticAsyncEmbedWorker should be instantiable")

	var worker = ClassDB.instantiate("SemanticAsyncEmbedWorker")
	assert_not_null(worker)
	assert_true(worker is RefCounted, "SemanticAsyncEmbedWorker should inherit RefCounted")
	assert_has_method(worker, "enqueue_refresh")
	assert_has_method(worker, "cancel_refresh")
	assert_has_method(worker, "poll_refresh")

	# Module initializes the singleton during EDITOR init; non-singleton instances guard enqueue_refresh.
	var job_id: String = worker.enqueue_refresh(true, false)
	assert_eq(job_id, "", "Non-singleton enqueue_refresh should safely return empty job id")

	# Unknown and empty job ids fail cleanly.
	assert_false(worker.cancel_refresh(""), "cancel_refresh with empty id should return false")
	assert_false(worker.cancel_refresh("nonexistent_embed_456"), "cancel_refresh with unknown id should return false")

	var empty_poll: Dictionary = worker.poll_refresh("")
	assert_false(empty_poll.get("ok", true), "poll_refresh with empty id should return ok=false")
	assert_has(empty_poll, "error", "poll_refresh failure should include error field")

	var unknown_poll: Dictionary = worker.poll_refresh("nonexistent_embed_456")
	assert_false(unknown_poll.get("ok", true), "poll_refresh with unknown id should return ok=false")
	assert_string_contains(String(unknown_poll.get("error", "")), "Unknown", "Error message should indicate unknown job")
