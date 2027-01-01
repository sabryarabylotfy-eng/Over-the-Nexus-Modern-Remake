# Crash Town environment pass — sand, dust, sun and sunset

Owner request (2027-01-01, in his words): "get the sand to look realistic, and the
dust effects, and the lighting and the sunset and the sun."

This pass changes the ground, the air and the light. It does not touch a
building, the entrance board, the cabin or the canyon: their geometry and
materials are exactly what the reference pass left.

## The sun

| | value |
|---|---|
| elevation | 19.5° above the horizon |
| azimuth the sun sits at | 285° (west-north-west) |
| DirectionalLight3D rotation | `Vector3(-0.34034, -1.8326, 0)` |
| colour / energy | `Color(1, 0.827, 0.639)` / 1.45 |
| shadow range | 110 m, 4 splits |

19.5° is the number this project already committed to when the town was given its
dusk identity ("the sun drops to 19.5 degrees and warms"). It is now the scene's
only sun, so every view of the town is at that angle. Shadows run 2.8x object
height, which is what puts the long shadows across the street.

A second directional light, `SkyFill`, is a shadowless cool fill from the
opposite side at 0.28 energy. It exists so the shadowed half of the street still
has shape: with a single low sun the street's own buildings shadow all of it, and
an ambient term alone leaves the ground flat and unreadable.

The sky is a `ProceduralSkyMaterial` dusk gradient (blue above, warm horizon,
9° sun disc with a soft halo). Ambient is a warm-neutral colour at 1.0 energy
rather than a sky probe, because the sky's own radiance is almost all orange at
this hour and an orange ambient made every shadow orange with it.

## The ground

`assets/shaders/crash_town_sand.gdshader`, applied by
`scripts/crash_town_environment.gd` to `Ground/Mesh` and to `DistantGround`.

- **No tile, and no texture at all.** There is no UV in the shader. Every value is
  evaluated in world space from a 2D simplex field, so there is nothing that can
  repeat. Four scales are mixed: about 90 m patches, 12 m patches, 1 m grain and
  centimetre speckle, and the colour scales are domain-warped so no lattice shows
  as a grid. Simplex rather than value noise specifically because value noise's
  axis-aligned lattice showed as square patches under a low sun.
- **Relief.** The ground plane is subdivided 64x64 (8,192 triangles) and
  displaced by the same broad height function the shading reads, plus wind
  ripples. The street itself is graded nearly flat, the way a town grades its
  road, which also keeps the player's feet on the collision box. The fine relief
  is a shading normal taken from a height gradient, which is what a low sun turns
  into visible grain.
- **It responds to the sun.** The normal handed to the engine is the perturbed
  one, so the sand is lit by the real directional light: lower sun, longer shading
  across every ripple; different azimuth, different shading. `env_05` in the
  capture tool raises the sun to 55° on the same camera to show it (it moves the
  node named `DirectionalLight3D`, not the shadowless `SkyFill` that is also a
  DirectionalLight3D).

Two things the first render got wrong, and what fixed them:

- **The sand lost its warmth in shadow.** The street is where the player spends
  the whole game, and under the old palette it went grey-brown there, reading as
  wet concrete. The shadowed albedo now sits on the warm side of the palette
  (`color_pale` 0.800/0.667/0.478 through `color_far` 0.616/0.494/0.349), the
  ambient is a warm tint rather than neutral grey, and the contact shading is
  capped at 0.90 so a trough darkens without desaturating. Shadow costs the sand
  brightness; it no longer costs it its hue.
- **The grain smeared into stains at a rake.** At a grazing view the same relief
  that reads as grain under a normal view tilted troughs far enough from the sun
  to read as wet mud. Three changes bound it: `bump_strength` 0.95 with a
  `max_slope` clamp of 0.26 so no trough can tilt past it, the fine-relief normal
  fading to 40% at a rake (`relief_gain`, driven by how edge-on the ground is to
  the camera, because a grazing view averages many grains), and the albedo
  contact shading clamped at 0.90. Grain stays a texture; it is never a pattern.

The far colour exists so the near plane's edge cannot be seen against the distant
ground plane, which uses the same shader: past 84 m both are exactly `color_far`.

## The dust

Two `CPUParticles3D` systems in `scripts/crash_town_environment.gd`:

| node | particles | size | what it is |
|---|---|---|---|
| `AirDust` | 560 | 3–10 cm | motes in the air, additive, brighter toward the sun |
| `GroundDust` | 160 | 0.45–1.1 m | the low haze drifting over the ground |

CPU particles, not GPU: this project renders with the Compatibility renderer,
where GPU particles are not a safe assumption. 720 particles is a few hundred
microseconds of a frame, both systems are one draw call each, and neither casts a
shadow.

Two findings worth keeping:

1. `CPUParticles3D` draws nothing at all without a `mesh`; unlike GPUParticles3D
   it has no default quad. Both systems set a 1 m `QuadMesh`.
2. Under the Compatibility renderer the per-particle colour arrives as black, so
   anything using vertex colour as albedo (and any lifetime `color_ramp` fade)
   turns a soft dust billboard into a dark disc. The dust shader therefore takes
   its shape from `UV` and fades each mote over the emission volume's own
   boundary, so a recycled mote is at zero alpha where it appears and disappears.

Motes fade out above 1.8–3.6 m and within 3.5 m of the lens: an additive mote
against a dark sky reads as a star, which is the one thing air dust must not do.
They also fade on how large they land on screen (apparent size, a mote's scale
over its distance to the camera) rather than on metres alone, so a 1 m haze mote
drifting past the lens dissolves instead of reading as a smudge on the glass.

## What it costs

- Ground: 8,192 triangles instead of 2, on a plane that was already in the scene.
- Draw calls: +2 for the two dust systems, +0 for the ground (same two meshes,
  new materials).
- Lights: +1 shadowless directional fill. No new shadow-casting light.
- Per-pixel: the sand shader is the addition — roughly 13 simplex evaluations per
  ground pixel. Everything else is unchanged.
- No new dependency, asset, texture or import. Two `.gdshader` files and one
  script, all original.

## Not changed, and known consequences

- Buildings, the entrance board, the cabin and the canyon: geometry, materials
  and placement untouched.
- The player's toon shader was calibrated against the old, dimmer sun. Under this
  light its lit band pins at white on the sleeves and collar. That is the
  character's own constants, not the lighting, and it is reported rather than
  repainted.
- The dressing's dune spheres read as pale discs against the new sand. They are
  dressing from an earlier pass and were left alone.

## Evidence

`tools/capture_environment_shots.gd` renders the entrance, the north street, the
wide view (the same three cameras `tools/capture_town_shots.gd` uses, so runs
before and after this pass are comparable), a dedicated sunset frame looking into
the sun, a close grazing shot of the ground, and the entrance again with the sun
raised to 55°.

```
xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
  --resolution 1280x720 --script res://tools/capture_environment_shots.gd
```

Headless, on this commit: the main scene smoke test (120 frames),
`functional_smoke.gd`, `crash_town_props_smoke.gd`,
`crash_town_loop_entry_smoke.gd` and `crash_town_loop_return_smoke.gd` all pass
with zero lines matching `(ERROR|WARNING):`.
