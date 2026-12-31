# Crash Town: what the original game actually shows

Status: **partial and in progress.** This document records only what can be seen
in real captures of *Yu-Gi-Oh! 5D's World Championship 2011: Over the Nexus*
(Nintendo DS), with the source and the timestamp beside every claim. Anything
not observed is listed as unverified at the bottom instead of being filled in.
No game-derived image is committed to this repository; the captures are viewed
outside it and cited by URL and timestamp.

## Reference inventory

| # | Source | What it is | Use |
|---|--------|-----------|-----|
| R1 | https://archive.org/details/yugioh5dsworldchampionship2011overthenexus-tas-garan | Full-game recording, 512x768, both DS screens stacked, 2:52:50 | Primary: layout, ground, buildings, landmarks |
| R2 | https://www.youtube.com/watch?v=hNLaxk1spBs | Normal playthrough, chapter 1 "Enter Crash Town", 31:47 | Secondary: slower walking passes, veranda detail (6:02) |
| R3 | https://www.spriters-resource.com/ds_dsi/yugioh5dsworldchampionship2011overthenexus/ | Sprite sheets, NPC sheets, a "Backgrounds" sheet (2104x1192) and a "Scenes" sheet | Unverified: asset pages were behind a human check and not yet viewed |
| R4 | https://models.spriters-resource.com/ds_dsi/yugioh5dsworldchampionship2011overthenexus/ | Character models and "Race Maps" (Duel Runner tracks) | Negative result: no town geometry is ripped or published |
| R5 | GameFAQs walkthroughs by Shotgunnova and nekofjung; Yugipedia chapter page | Prose descriptions of where shops and characters are | Cross-check only, never a substitute for R1/R2 |

There is no public extracted geometry, tilemap or coordinate data for the town.
R4 has characters and race tracks only; VGMaps has no map for this game. The
real material available is footage. That is the ceiling, and it is stated here
rather than papered over.

## How the original town is built

- The town is **3D geometry with 2D sprite characters** and a fixed third-person
  camera behind the player, not a painted 2D map. R1 1:21-1:33 shows the player
  sprite walking down a modelled street with parallax on both sides.
- Camera height is roughly chest height on the player, close behind, looking
  down the street; buildings converge with distance and the sky occupies the top
  third. R1 1:21, 1:27, 1:33.

## Ground and streets

- Streets and open ground are **bare packed dirt/sand**, ochre to tan, with no
  asphalt, no painted centre line, no curbs and no sidewalks. R1 1:21-1:33.
- The main street is wide, roughly four to five player-widths, and runs straight
  away from the camera to a vanishing point between the building rows. R1 1:21.
- Small low stone/concrete blocks sit at the street edge near the camera. R1 1:21.

## Buildings

- Both sides of the main street are lined **shoulder to shoulder**, with no gaps
  between fronts. R1 1:21-1:33.
- One to two storeys, **flat roofs with a raised parapet edge**; no pitched
  roofs, no roof tiles visible. R1 1:21.
- Walls are plaster in cream, off-white and tan, with occasional red and green
  fronts further down the street. R1 1:21-1:33.
- Openings are **dark unglazed rectangles** rather than windows with frames and
  glass. R1 1:21.
- Several fronts carry a **wooden porch/veranda**: posts, a flat canopy and a
  railing, standing on the dirt. R1 1:27.
- Signage is sparse: a few flat boards over doorways, not large illuminated signs.

## Landmarks

- **Town entrance:** a wooden sign on two posts reading "WELCOME TO CRASH TOWN",
  at the south approach, with a saguaro-type cactus beside it. R1 1:18-1:21.
- **Savepoint:** a floating blue crystal, at a junction of the street. R1 5:30-5:45.
- **The hideout:** a wooden shack behind a wooden fence, on ground that rises
  toward a red-brown rock cliff, with a cactus at its left. R1 5:45-7:20 shows the
  approach, the shack exterior and the interior.

## Backdrop

- **Red-brown rock cliffs and hills** stand close behind the town on the north and
  east sides, close enough to read as individual rock faces. R1 5:45.
- Distant blue-grey mountains sit beyond the town at the vanishing point of the
  main street. R1 1:21.
- Sky is a strong blue with large cumulus clouds; the palette is high-key and
  sunlit, not dusty or hazy. R1 1:21-1:33.

## Street furniture

- Cacti, crates and barrels against building walls, and wooden posts. R1 1:21-1:33.


## Second pass: the veranda fronts (R2)

Read from the normal playthrough, R2 6:02, in front of the building West and Nico
stand at:

- Fronts carry a **raised wooden deck** along the street face, roughly knee height,
  with a **low wooden railing** and square timber posts carrying the upper floor
  or canopy. The deck runs the width of the front. R2 6:02.
- Doorways are **large dark open rectangles** with no door leaf visible; windows
  are tall, narrow and blue-glazed, set high in the wall. R2 6:02.
- Walls are smooth pale plaster (grey-cream), undecorated, with a plain parapet.
  R2 6:02.
- Ground is **orange-tan dirt with patches and small stones**, not a uniform
  colour, and no paving of any kind. R2 6:02.
- Characters are 2D sprites with a soft round shadow, standing on the dirt in
  front of the deck; the camera looks slightly down on them from behind the
  player. R2 6:02.

## Coverage note on R2

R2's chapter-1 video spends roughly 13:00-21:00 inside duels and 21:00 onward in
menus and the card shop. Its town exterior coverage is about 3:00-9:00. It does
not show the shop row, the crossroads, the bar or the mine, so none of those are
described here.


## The game's own minimap (R1 5:27)

The original shows a **plan-view minimap panel** on the DS top screen while the
player walks. R1 5:27 is a clean one. It is the only real plan of the town
available, and it is what the street layout should be measured from rather than
guessed from street-level frames.

What that capture shows:

- Walkable ground reads as a light blue band, building mass as darker blue blocks
  on both sides. R1 5:27.
- A **wide main street runs vertically** through the panel, with a **wide cross
  street meeting it roughly at mid-height**, so the town is a cross, not a single
  corridor. R1 5:27.
- The cross street is narrower than the main street and dead-ends into building
  mass on both sides within the panel. R1 5:27.
- A short spur runs off the main street near the top of the panel. R1 5:27.
- The player marker is a pink dot on the main street just above the junction.
  R1 5:27.

The panel shows one area at a time, so the full plan needs captures at several
positions; one panel is not the whole town. **Only one panel has been captured so
far (R1 5:27), and no proportions have been measured from it yet.** The TAS
recording does not open the map again anywhere else in the town, so closing the
plan needs a source where the map is opened at several positions along the main
street, both cross-street arms and the top spur.

## The main street at full resolution (R1 5:18)

- Flat-roofed fronts with a **thin dark trim along the parapet edge**, cream and
  white plaster, one red front and one green front further down. R1 5:18.
- A **wooden veranda deck with a slatted white-painted railing** on the left
  foreground, and a dark unglazed window opening above it. R1 5:18.
- A green-and-cream awning over a doorway on the left, and a wooden crate or box
  standing against the wall on the right. R1 5:18.
- The street is straight, wide, and runs to a **distant blue-grey mountain** at the
  vanishing point. R1 5:18.

## The hideout exterior (R1 5:39)

- A **vertical-plank wooden cabin** with a large dark open doorway, standing on a
  low deck reached by three or four wooden steps. R1 5:39.
- A **split-rail wooden fence** across the foreground left, a saguaro cactus
  beside it, and a small green shrub at the foot of the steps. R1 5:39.
- The cabin sits directly against **red-brown rock cliffs** that fill the
  background, with a second rounded hill behind. R1 5:39.
- Ground in front is flat, pale sand-coloured dirt. R1 5:39.

## Deliberately not yet verified

These are open, and the scene will not be built around a guess for them:

1. The full street plan beyond the single minimap panel: the shop row, the eastern
   bar and the southern street are named by R5 and the cross street is visible on
   the minimap, but no capture yet shows their building fronts or their lengths.
2. The mine and its exit, and where the town connects to the world map.
3. Where NPCs stand in the original, beyond the story beats R5 names.
4. Building counts and exact proportions along the main street.
5. Whether the "Backgrounds" sheet (R3) contains town backdrop art.

## Mapping method

Every claim above was read off a frame of R1 at the timestamp given, at the top
DS screen, cropped and upscaled for legibility. New claims get the same
treatment: source, timestamp, and what is visible. Anything that cannot be
observed stays in the unverified list.
