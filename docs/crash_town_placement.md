# Crash Town: where the original puts things

The building language is settled (docs/crash_town_map.md). This document is about
placement: what stands where along each street in the original, and where our
town differs. Every placement claim below cites the frame it was read from. What
no frame settles is listed as unsettled rather than filled in.

## What the minimap can and cannot place

The minimap panels (R1 5:19, 5:27, 5:36) are the only plan view of the town, and
they were measured for street widths and the junction position in
docs/crash_town_map.md. For placement they give:

- the street skeleton: a main street, a cross street of about the same width
  crossing it low, a narrower southern approach, and the hideout yard at the
  north end;
- that the cross street's arms run to the panel edge and are clipped there;
- coarse recesses and dead ends at the arms' ends.

They do **not** place individual buildings. On the panel, building mass is one
flat mid-blue fill: neighbouring fronts merge into a single area with no
divisions between them, no widths, no setbacks, and no indication of which
front is which. Anything block-by-block has to come from the street-level
footage, not from the minimap.

## The entrance stretch of the main street, in order (R1 1:17-1:36)

This is the only stretch the reference walks at street level, and it is dense.
Read in order from the entrance inward:

| Time | What is there |
| --- | --- |
| 1:17-1:19 | The street seen from the entrance: wide bare dirt, cream and white plaster fronts on both sides, a red front further in on the left. |
| 1:20-1:23 | A wooden **"CRASH TOWN" board on two posts** at the roadside (seen from behind first, then from the front), and a white **"WELCOME TO CRASH TOWN" banner strung between two posts across the street**. |
| 1:26 | A corner with **stacked wooden crates** and a wooden rail, in front of a building whose roof edge is red. |
| 1:28-1:29 | A front built as an **arcade**: two arched openings with blue glazing, white columns between them, standing on a **raised white plinth with steps** up to it. Behind and beside it, a **red brick building with two rows of small dark windows**. |
| 1:31-1:32 | A cream **shop front with a "Red Sand" board** over the door, blue-glazed windows, stacked crates and green sacks outside, a chain fence on wooden posts in the foreground. |
| throughout | **Saguaro cacti planted along the fronts**, a **green corrugated awning or lean-to** at one stretch, and crates and sacks standing outside several fronts. |

Two consequences for placement, both read directly off those frames:

1. The fronts are **not all flush on one line**. The arcade stands on a plinth
   with steps up to it, so the street edge steps in and out along the row.
2. The town's **named and distinctive fronts sit in the entrance half** of the
   main street, not scattered along it: the arcade and the red brick building
   together, then the "Red Sand" shop.

## The hideout (R1 5:16-5:45)

Already documented in docs/crash_town_map.md: the plank cabin, its low deck and
steps, the split-rail fence, the saguaro, and the red-brown cliffs behind.

## What the references do not settle

- **The cross street's two arms.** No frame walks either arm. The minimap shows
  them as clipped corridors with a recess at the end, and nothing more.
- **The southern street beyond the entrance.** Seen only from a distance.
- **The northern half of the main street** between the junction and the hideout:
  passed at 5:16-5:20 but only as a corridor, with no frontage detail that can be
  placed.
- **Building counts and widths** anywhere.
- **Which side of the street a front is on** where the camera swings across the
  street: the frames show fronts clearly but not always which side they belong
  to, so a ledger of "left side, in order" would be a guess.

What would settle these: a playthrough that walks the cross street both ways and
the southern street at street level, or the game's own map art from the
Spriters Resource "Backgrounds" or "Scenes" sheets for this title (still blocked
by Cloudflare from here).

## Where our town differed before this pass

- Our main street is a continuous run of same-size blocks on one line. The
  original has an **arcade front on a raised plinth**, a **red brick two-storey
  front**, and a **named shop** at specific points in the entrance half.
- Our welcome sign is a board beside the street. The original also has a
  **white banner strung across the street** at the entrance.
- Our fronts are flush. The original's street edge **steps in and out**, at
  least at the arcade.
- Our crates and cacti are sparse and placed for texture. In the original they
  are **part of the street**: cacti planted along the fronts, crates and sacks
  outside shop doors, a chain fence on posts.

## What is built now (entrance half of the main street)

Built in `scripts/crash_town_dressing.gd`, on the two approach rows either side
of the entrance stretch. Each item names the frame it comes from:

- **Red brick front**, east side, the first of the three on the walk in: brick
  colour over the plaster, two rows of four small dark windows, a door, a string
  course at the top. It sits between z 13.8 and 16.2, ahead of the arcade as the
  player comes in past the banner at z 19.4. R1 1:28-1:29.
- **Arcade front**, east side, the next block in: a raised plinth with three
  steps, two arched blue-glazed openings with columns between them, and a beam
  across the top. It sits between z 9.0 and 11.8. R1 1:28-1:29.
- **"Red Sand" shop front**, west side, opposite the arcade: a board over the
  door carrying the name the reference shows, plus stacked crates and green
  sacks outside. R1 1:31-1:32. The name stays as the original has it.
- **Banner across the street** at the entrance, reading WELCOME TO CRASH TOWN
  on both faces, on two posts. R1 1:20-1:23.
- **Street-level dressing**: saguaros planted along the fronts, a corner stack
  of crates, a chain fence on wooden posts along one stretch of the main
  street, and a green corrugated awning over one front. R1 1:17-1:36.

### The street props, built with Sculta

Three small objects from the same frames are now in the town as flat-shaded
Sculta meshes, placed by `scripts/crash_town_dressing.gd` under `ReferenceProps`
and argued in docs/crash_town_props.md:

- **The roadside "CRASH TOWN" board on two posts**, R1 1:20-1:23, at the south
  entrance, words on its north face so the walk in meets its back. This is a
  **restoration**: the board stood here as a primitive `WelcomeSign` and commit
  c83b69b deleted it when the banner went in, which left this document's pair of
  entrance objects as one. It is its own node again, not part of the banner.
- **The low stone/concrete blocks at the street edge**, R1 1:21, four of them
  along both edges of the entrance where the front row ends.
- **The wooden rail at the corner crate stack**, R1 1:26, beside the crates this
  pass already built. The frame records the rail without describing it, so a
  plain two-post rail is the reading.

The order of these along the walk is taken directly from the frames. Which side
of the street each sits on is the reading that fits them: the arcade and the
brick front appear together in the same shots, so they are adjacent, and the
shop appears later in the walk on the other side of the player's view. That
side assignment is the least certain part of this pass and is flagged here
rather than presented as measured.

## What is deliberately not changed

- **Main street, north half.** Building placement untouched; no frame covers it
  in detail.
- **Cross street arms and the southern street.** Untouched, still unverified.
- **The hideout.** Untouched by this pass.

## The reference pass of Jan 1: what each change traces to

The hunt found one real reference for the town's fronts and its buildings: the
Spriters Resource "Backgrounds" sheet for this title (asset 213169, a grid of the
game's own background renders), whose Crash Town tiles are the street from eye
level, a bar interior, a canyon road with a tunnel mouth, and a plank cabin in a
fenced yard. The full-game TAS at `archive.org/details/yugioh5dsworldchampionship2011overthenexus-tas-garan`
supplies the walk-in frames. Nothing from either is copied into the repository;
both are read as reference only.

| Change | Reference |
| --- | --- |
| Cream plaster box, thin dark parapet, one tall dark unglazed window, green corrugated awning on square posts over a raised veranda with slat railing | Backgrounds street tile; TAS 1:24-1:27, left side walking north |
| Green-painted front with its awning | Backgrounds street tile; TAS 1:26-1:27 |
| Red-brown fronts with dark awnings | Backgrounds street tile; TAS 1:30-1:33 |
| Yellow-cream fronts under a maroon awning, crates stacked against the wall | Backgrounds street tile; TAS 1:24-1:33, right side walking north |
| Hideout as a plank cabin: vertical plank walls, one large dark doorway, three-tread plank stair, split-rail fence, saguaro, red-brown dirt outcrop behind | Backgrounds cabin tile; the walkthroughs call the hideout a wooden cabin north of the crossroads |
| Mine backdrop: red-brown eroded rock wall, dark round tunnel mouth at its foot, dirt path, rock ledges | Backgrounds canyon tile |

Deliberately left as they were, and named here so the omission is on the record
rather than hidden: the cross-street arms both ways, the southern approach beyond
the entrance sign, the north half between the crossroads and the hideout, and the
hideout's position relative to the crossroads. The reference work closes here. One
sheet covers the fronts, the cabin and the canyon, and it shows no arm from eye
level; the one host that might have walked them is still rate-limited. No arm
placement is traced to anything, so none was changed.
