# configs/_base_

Pieces a recipe inherits. This product keeps its own dataset description here. Shared model and schedule JSON files stay inside the oriented-det module and are resolved when the local path is absent.

| Path | What it is for |
|------|----------------|
| [`datasets/`](datasets/README.md) | Where the tiles live and which labels the fine-tune trains |
