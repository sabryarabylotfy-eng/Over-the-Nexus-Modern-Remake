# Visual Art Direction — Over the Nexus Modern Remake

## Owner-facing commitment

The current Crash Town scene is a functional greybox/prototype, not the intended final visual quality. The project must not ship or be presented as complete with the current blockout buildings, primitive props, placeholder-like character construction, or prototype HUD.

The visual target is a cohesive, polished, anime-inspired 3D adventure presentation that evokes the atmosphere of Yu-Gi-Oh! 5D's while using original project-created assets and respecting the project's fan-remake boundaries. This is a direction brief, not a claim that the current build already meets it.

## World: Crash Town

### Mood and palette
- A dusty frontier settlement with a rugged industrial edge: weathered metal, sun-baked plaster/concrete, timber, faded paint, cables, pipes, workshop signage, scrap, and believable street wear.
- Strong late-afternoon / sunset identity: warm low-angle sunlight, long readable shadows, dusty sky gradient, and restrained warm practical lights.
- Use a controlled palette: sand/ochre and warm concrete as the base; charcoal/iron and muted blue-grey for industrial structures; selective amber/orange practical lights and cool cyan accents for navigation or technology.
- Avoid a generic dark-blue night scene, random neon everywhere, or flat unlit grey materials.

### Composition and landmarks
- The player should read the town as a place, not a test arena. Establish a main street, a recognizable garage/workshop, a small cluster of distinct buildings, a crossroads, and a visible route toward the next area.
- Give every important building a unique silhouette, roofline, facade rhythm, signage, and color blocking. Do not repeat identical cubes.
- Frame the garage as a destination with a distinctive facade, large door, sign, work lights, adjacent clutter, and a clear approach.
- Add layered depth: foreground props, playable street, midground facades, and distant skyline/terrain silhouettes. Keep gameplay routes and collision readable.

### Materials and environmental detail
- Replace flat single-color boxes with authored material variation: roughness, edge wear, trim, windows, doors, roof details, decals/signage created for this project, and controlled emissive elements.
- Add coherent street dressing: curb transitions, drainage, utility poles/wires, barrels, crates, scrap piles, fences, workshop equipment, and selected debris clusters.
- Use decals/texture atlases or procedural material variation where practical; avoid hundreds of individually expensive lights/meshes.
- Use a small number of intentional shadow-casting key lights; lamps should be warm and should not create an unbounded number of real-time lights.

## Characters and animation
- Replace procedural placeholder-looking humanoids with a consistent stylized character-art pipeline: recognizable silhouettes, intentional proportions, layered clothing, hair shapes, accessories, and distinct color identities.
- The protagonist must have a clear 5D's-era street-duelist identity without copying protected character art. NPCs should be visually distinct and readable at gameplay distance.
- Prioritize a real idle, walk, run, turn, and interaction animation set, with responsive movement and camera framing. Do not treat a static humanoid mesh as final character art.

## Camera, lighting, and presentation
- Third-person camera should frame the player and preserve environmental visibility; smooth follow, sensible collision, and no excessive camera lag.
- Establish a consistent exposure and color grade. The town should remain readable on both desktop and typical mobile screens.
- Add ambient audio and location-specific sound design later, after the visual blockout and movement are stable.

## UI and game presentation
- Replace debug/prototype panels with a cohesive in-world HUD and menu system: readable typography, restrained panels, consistent iconography, clear hierarchy, and deliberate transitions.
- Dialogue should present speaker identity and text cleanly without covering the action unnecessarily.
- Quest updates should be brief, animated notifications; active objectives remain visible and completion feedback is transient.
- Duel UI is a separate presentation system: card-first, legible card frames and field zones, clear LP/phase hierarchy, and cinematic Ace summon moments. Monsters remain represented by card artwork, not 3D monster models.

## Quality gates before calling Crash Town visually complete
1. No default primitive cube building may remain as a prominent player-facing landmark.
2. Main street, garage, crossroads, and at least one distant silhouette must be visually distinct and readable.
3. Player and NPCs must use approved, consistent character assets and basic locomotion/idle animations.
4. Materials, lighting, sky, shadows, and color grading must work together as one deliberate scene.
5. Walkthrough QA must cover the whole playable route, camera collisions, NPC interaction framing, garage approach, and pause/restart.
6. Capture fresh Godot 4.8 screenshots or a short QA recording for review. Keep captures attached to Issues/PRs only; do not commit captures or legacy/game-derived binary assets into this public repository.

## Implementation sequence

### Pass A — Visual foundation
- Agree on one target screenshot/composition for the street and garage.
- Replace the two prominent box buildings with distinct modular facades and a landmark garage exterior.
- Establish sky, sun direction, environment lighting, palette, road/curb treatment, and distant silhouettes.
- Keep all current quest/NPC/collision behavior intact.

### Pass B — Character and camera
- Select/build a consistent protagonist and NPC visual style.
- Add idle/walk/run/turn/interaction animation and refine camera collision/framing.
- Run Pally graphical QA.

### Pass C — Polish and content
- Add modular props, facade details, signs, utility dressing, decals, ambient effects, and sound.
- Replace placeholder dialogue/quest presentation with the final UI language.
- Expand the town only after the core street feels authored and memorable.

## Constraints
- Godot 4.8 is the target.
- Work only in the modern repository. The legacy repository remains read-only.
- The repository is public: no card scans, ripped game assets, legacy binary content, or private local assets may be committed.
- The game should remain fully playable offline.
- This is a personal fan project, not a commercial release.
