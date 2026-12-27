# Content registry test

Run with Godot 4.8:

```sh
godot --headless --path . --script res://tests/content_registry_smoke.gd
```

The test loads the explicitly synthetic package under `data/content/examples`; that package is not part of the runtime content directory and is not treated as game canon. It also verifies quest prerequisite gating, single-active-quest behavior, and defensive registry copies.
