# Avataaars parts (tools)

Scripts that produce `StudyVerse/Avataaars/avataaars-parts.json`, the file the
app's offline avatar renderer (`AvataaarsRenderer.swift`) draws from. You only
need them to add parts or change the art; the app never runs them.

Art: [Avataaars](https://avataaars.com/) by Pablo Stanley, free for personal and
commercial use. Part templates come from
[@dicebear/avataaars](https://www.dicebear.com/styles/avataaars/) 9.4.2
(code MIT License, Copyright (c) 2024 Florian Körner).

Face art: [Vecteezy.com](https://www.vecteezy.com), "Set of diverse people
avatars, colorful cartoon portraits" (free license, commercial use with
attribution to Vecteezy.com). The script takes the head, ears, skin shading,
eyes, eyebrows, nose and mouth shapes of the six front-facing portraits, their
hair styles (plus the spiky hair of top-row portrait 5) and outfits (`vz…`
ids, recolored with `$hair` / `$hairShade` and `$clothes` / `$clothesShade` /
`$clothesDark`), and stores only those shapes in the parts file. Earrings and jackets are
StudyVerse additions, written in `convert_avataaars.py`.

## Steps (macOS, from the repo root)

1. Download the package into an empty folder and unpack it:

   ```sh
   mkdir -p /tmp/avataaars && cd /tmp/avataaars
   curl -fsSLO https://registry.npmjs.org/@dicebear/avataaars/-/avataaars-9.4.2.tgz
   tar xzf avataaars-9.4.2.tgz
   cd -
   ```

2. Get the Vecteezy face art: "Set of diverse people avatars, colorful cartoon
   portraits" from vecteezy.com, saved as one SVG (`avatars.svg`, 10 portraits,
   218 shapes). It is not in the repo. Then convert (Python 3, standard
   library only):

   ```sh
   python3 -I tools/avataaars/convert_avataaars.py /tmp/avataaars/package/lib \
       ~/Downloads/avatars.svg StudyVerse/Avataaars/avataaars-parts.json
   ```

3. Measure the circle fits (needs Xcode's `swiftc`; always run after step 2):

   ```sh
   tools/avataaars/run_measure.sh StudyVerse/Avataaars/avataaars-parts.json
   ```

4. Build the app and check the avatars (hair styles, hijab, hats, jackets).

## Files

- `convert_avataaars.py` picks the parts, turns each SVG template into shape
  nodes with color placeholders (`$hair`, `$skin`, `$clothes`, `$hat`,
  `$jacket`, `$brow`, `$shade`, `$mouth`, ...), extracts the Vecteezy face parts (female
  `-f` and male `-m` versions of each face preset), adds earrings + jackets, and inserts the
  jacket slot over the clothing.
- `measure_fits.swift` + `run_measure.sh` add `fits`: per hair / headwear part
  and head (`-f` / `-m`), the circle the avatar is cropped to, framed like the
  Vecteezy portraits (head in the upper part, shoulders and chest below).
- The converter also re-fits the Avataaars hair, hijab, turban, hats, glasses
  and beards to each Vecteezy head (one scale + move per head).
