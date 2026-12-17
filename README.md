# semanticsearch_module_tests

Autowork test suite for the Blazium `semanticsearch` module.

## Supported Engine Branches

- blazium-dev, blazium_4.8

## Coverage

| Test File | Covered Classes | Key Areas Tested |
| --- | --- | --- |
| `tests/test_semantic_asset_index.gd` | `SemanticAssetIndex` | `get_stats` schema, `upsert_entry` / `get_asset_entry` / `remove_entry`, invalid path & extension rejection, `upsert_paths` / `remove_paths` batching, `search` ranking & limit enforcement, `search_filtered` (tag AND/OR), `search_with_filters` (`path_regex`, invalid regex handling), `find_similar` & `find_similar_with_filters`, nested `begin_batch`/`commit_batch` |
| `tests/test_semantic_backends.gd` | `SemanticSearchBackend`, `LexicalTagBackend`, `EmbeddingBackend` | Abstract base class verification, backend inheritance & instantiation, ProjectSettings keys, end-to-end `LexicalTagBackend` `rebuild()`, `get_stats()`, `search()`, and `find_similar()` backed by `AssetTagRegistry` |
| `tests/test_semantic_async_workers.gd` | `SemanticAsyncSearchWorker`, `SemanticAsyncEmbedWorker` | Class registration & bound methods, non-singleton `enqueue_search` / `enqueue_refresh` guard, unknown/empty job ID handling in `poll_search`, `cancel_search`, `poll_refresh`, and `cancel_refresh` |

## Running Locally

```bash
blazium --headless --editor --path . -s run_tests.gd
```

With JUnit output:

```bash
blazium --headless --editor --path . -s run_tests.gd --aw-junit=results/junit.xml
```
