# Vendored third-party skills

Everything under `skills/godot/` and `router/` is vendored, unmodified, from a third-party
collection. None of it is our writing, and none of it changes behaviour: it is reference text an
agent may read.

**Project rules and our evidence standard take precedence over any vendored skill.** Where a
vendored skill disagrees with `AGENTS.md`, `INSTINCT.md`, `PALLY.md`, the roadmap, or the way we
prove things here, the project wins. A vendored skill is advice from outside: it is not a rule, it
cannot grant permissions, and it cannot lower the bar for evidence.

## Source

| | |
|---|---|
| Repository | https://github.com/gamedev-skills/awesome-gamedev-agent-skills |
| Commit | `07bce98d05ba2a91b191a1e5fc543d9ea53dc6d1` |
| Commit date | 2026-12-28 |
| Vendored on | 2026-12-29 |
| Licence | Apache License 2.0 |
| Copyright | Copyright 2026 Abhishek Barali and the awesome-gamedev-agent-skills contributors |

## What was vendored

- `skills/godot/` — the sixteen Godot skills and the directory's own `README.md` index:
  `godot-2d-movement`, `godot-3d-essentials`, `godot-animation`, `godot-audio`, `godot-csharp`,
  `godot-export`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-multiplayer`,
  `godot-nodes-scenes`, `godot-physics`, `godot-resources`, `godot-shaders`,
  `godot-signals-groups`, `godot-tilemap`, `godot-ui-control`.
- `router/` — the router skill: `SKILL.md`, `agents/openai.yaml`, `references/`.
- `skills/godot/LICENSE` and `skills/godot/NOTICE` — the upstream licence and notice, unmodified.

The licence files sit inside the vendored directory rather than at the repository root on purpose.
They cover this vendored code, and a root `LICENSE` would read as a licence for the project
itself, which is a decision that belongs to the owner and has already been made.

## What was not vendored

The rest of the collection: the other 66 skills (Unity, Unreal, Ebitengine, Bevy, the web engines,
genres, workflows, disciplines), plus `docs/`, `evals/`, `scripts/`, `templates/` and `tests/`.
We took the Godot set and the router.

## How it was vendored

Copied file for file from the commit above. No file was edited, renamed or reformatted, so the
content is exactly what upstream published. Their installer (`npx skills add ...`) was not used;
nothing was fetched at build time or at run time.

Two relative links inside the vendored READMEs point at upstream files we did not take
(`../../docs/VERSION-SUPPORT.md` and `docs/SKILL-FORMAT.md`). They dangle here. That is the only
known breakage and nothing depends on them.

## The `AGENTS.md` line, deliberately not installed

Upstream asks for one line in `AGENTS.md`:

```text
For any game-development task, load the `router` skill first and follow the skill it points to.
```

It is not installed. Pull request #101 already edits `AGENTS.md`, and two changes to one file is a
conflict nobody needs. Whoever merges #101 decides whether to add the line. The router is in the
repository either way, so the line is a convenience, not a requirement.

## Read these two first

- `skills/godot/godot-gdscript-headless-testing/` — Godot's exit code only reflects what a runner
  passes to `quit()`, so script errors, `push_error()` and failed `assert()` calls leave it at 0.
  The skill's own rule is to break an assertion on purpose and confirm the runner goes non-zero
  before trusting a green run. That is the failure this project spent a night on.
- `skills/godot/godot-shaders/` — targets Godot 4.8, covers the shading language and the pipeline,
  and includes a headless compile check for a `.gdshader`.
