# Runtime content packages

Place reviewed, runtime-ready UTF-8 JSON packages in this directory (or its subdirectories). The `ContentRegistry` autoload loads JSON files recursively and publishes records only after parsing and cross-reference validation succeeds.

The synthetic fixtures under `data/content/examples/` are deliberately not loaded automatically. They are used only by automated tests until real story content has been verified and approved.
