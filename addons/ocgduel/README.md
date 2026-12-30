# Main-project OCG GDExtension

The descriptor and platform library are generated build outputs:

- `ocgduel.gdextension`
- `bin/libocgduel.so` (Linux x86_64)
- `bin/libocgduel.dll` (Windows, once its build/package proof is complete)

They are intentionally not committed. Godot must not be pointed at a library
that is absent on a developer's machine. See
`tools/write_gdextension_descriptor.py`; it writes entries only for binaries
that exist.

The main-project workflow builds the Linux extension, generates the descriptor,
stages pinned card data and Lua scripts under the ignored `ocg/` directory,
then runs the load and seat-aware duel smoke tests. These generated inputs are
not included in repository contents or CI artifacts.

GDScript must use the seat-only API through `OCGDuelSession` and
`DuelController`: `seat_view` and `seat_answer` are fixed to one seat and
one host-issued prompt id. Do not reintroduce raw process/respond/query APIs.

The ordinary Windows demo export does not yet include a verified native OCG DLL
and its dependency chain. See the project README for the current platform limit.
