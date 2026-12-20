# semanticsearch_module_tests

<p align="center"><img src=".github/readme/card.png" width="100%" alt="Semantic Search module tests for Blazium Engine"></p>

**Semantic Search:** Searches tagged project assets by meaning, with lexical and embedding backends.

Main classes: `SemanticAssetIndex`, `EmbeddingBackend`, `LexicalTagBackend`.

## Watch it run

<a href="https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-semanticsearch-walkthrough.mp4"><img src=".github/readme/results.png" width="100%" alt="The Semantic Search tests running on Blazium 0.9.83"></a>

Recorded on 2026-12-19 with the released Blazium 0.9.83 editor for Windows (Godot 4.8 line): **12 tests, 128 checks, none failing.** [Watch the walkthrough](https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-semanticsearch-walkthrough.mp4) (28 s). It shows the test files, the code of one test and the real run, with nothing typed by hand.

Run the same tests yourself from this folder. The [Blazium CLI](https://blazium.app/download/cli) downloads the exact editor version and gives you its path, so you test on the same build as the recording:

```bash
blazium-cli install 0.9.83
"$(blazium-cli editors path 0.9.83)" --headless --editor --path . -s run_tests.gd
```

In PowerShell:

```powershell
blazium-cli install 0.9.83
& (blazium-cli editors path 0.9.83) --headless --editor --path . -s run_tests.gd
```

To try another build, install it by version number (`blazium-cli install <version>`) and pass that number to `editors path`. `blazium-cli editors` lists what you have installed.

`--editor` is needed because the module registers editor-only classes.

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
