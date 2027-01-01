# Fonts

`Tajawal-*.ttf` are the Tajawal family by Boutros International, used for the
Arabic UI (the dialogue box and the name plates). They are licensed under the
SIL Open Font License 1.1, which is the `OFL.txt` file in this directory, and
they are redistributed here unmodified.

- Source: https://github.com/google/fonts/tree/main/ofl/tajawal
- Upstream family page: https://fonts.google.com/specimen/Tajawal
- Regular is the body text, Bold is the speaker name, Medium is the hint bar.

Godot's advanced text server shapes and joins Arabic with these files; the
dialogue box sets `text_direction` to RTL for Arabic lines so the punctuation
and the ellipsis land on the correct side.
