# demo

One DOTA validation tile, so export and deploy can be tried before any fine-tune.

| File | What it is for |
|------|----------------|
| [`dota.jpg`](dota.jpg) | `P0170_0_57`, a 1024×1024 DOTA v1.0 validation tile (planes and vehicles). `make -C deploy test` posts it. `make infer-dota` runs the ONNX bundle on it |
| `out/` | JSON written by `make infer-dota`. Gitignored |

The photo is from the [DOTA dataset](https://captain-whu.github.io/DOTA/dataset.html). DOTA images are for academic, non-commercial use, and Google Earth imagery stays under the Google Earth terms. It is not covered by this repository’s Apache-2.0 license.

```bash
make publish-pretrained    # Hub RTMDet SS, DOTA classes
make -C deploy build && make -C deploy serve
make -C deploy test        # posts demo/dota.jpg

make export-pretrained
make infer-dota            # writes demo/out/
```

Pass `TEST_IMAGE=` to post a different tile.
