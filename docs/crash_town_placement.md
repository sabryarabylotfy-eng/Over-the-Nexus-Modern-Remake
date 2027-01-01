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

## Where our town differs today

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

## The fix, one street at a time

1. **Main street, entrance half.** Add the arcade front (plinth, steps, two
   arched blue-glazed openings, columns), the red brick front behind it, the
   "Red Sand" shop sign, the banner across the street at the entrance, and
   plant cacti and crates along the fronts. Every one of these traces to a
   timestamp in the table above.
2. **Main street, north half.** Leave the building placement alone and say so:
   no frame covers it in detail.
3. **Cross street arms and southern street.** Leave them as they are. They stay
   on the unverified list until a reference walks them.

One open question for the user, not for me to settle: the shop's board in the
original reads "Red Sand". Reproducing that name in our town is a reference-
derived label, not a ripped asset, but if he wants original names on the signs
then the board should carry a new name instead.
