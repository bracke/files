# Sample files for checking the launcher and files on screen

Generated on 12 December 2026 by `make_testfiles.py` in this folder; run
`python3 make_testfiles.py <empty folder>` to make a fresh set (needs Python
PIL and ImageMagick). Every picture
shows a sky at the top, green ground at the bottom, a red arrow pointing up
and the word TOP in the top-left corner, so a picture drawn upside down,
mirrored or rotated is easy to spot. The label in the bottom-left corner names
the variant.

Open the folder in `files`, and use Quick Look (and the thumbnail view) on each
subfolder.

## What to check

| Folder | What you should see |
|---|---|
| `photos-orientation/` | All ten pictures upright: arrow up, TOP top-left, text readable (not mirrored). The JPEGs store EXIF orientations 1–8; the two TIFFs store orientations 6 and 8. |
| `jpeg/` | Baseline 4:2:0 and 4:4:4, progressive, greyscale, CMYK, arithmetic-coded (sequential and progressive) and two 12-megapixel photos. Colours match the PNG versions; the large ones open quickly. |
| `png/` | RGB, RGBA with transparency (checkerboard or background shows through), 64-colour palette, greyscale, 16-bit greyscale, interlaced. |
| `gif/` | A still GIF and an animated one (12 frames; a thumbnail shows the first). |
| `webp/` | Lossy, lossless, both with alpha, and animated. |
| `tiff/` | Uncompressed, LZW, Deflate, PackBits, JPEG-in-TIFF, RGBA, greyscale, bilevel Group 4 fax, 3-page multipage (first page shown) and BigTIFF. |
| `other/` | BMP (24-bit and 8-bit palette), ICO (sizes 16–256), PPM, PGM, PBM and XPM. |
| `svg/` | Gradients and strokes; text in Latin, Arabic and Hebrew (right to left), Chinese, Japanese and Korean, combining accents, and ligatures; text in `.otf` fonts; filters (blur, drop shadow, turbulence noise, lighting, displacement); patterns, markers, clip path and mask; a gzipped `.svgz`. |
| `fonts/` | Two `.otf` (CFF) fonts, for any font preview. |
| `emoji/` | File names with colour emoji, including a ZWJ family sequence; a text file full of emoji, flags and skin tones. The emoji should be in colour in the file list and in Quick Look. |
| `damaged/` | Truncated and bit-flipped PNG, JPEG, WebP, TIFF and GIF; an empty `.jpg`; a text file named `.png`; an entity-expansion SVG. Each should show an error or a generic icon at once, with no crash, hang or garbage. |

## Decoder check

Decoding every file through imagelib (the shared decoder `files` and the
launcher use) on 12 December 2026, with imagelib 1e1a4ea and jpeglib 8fa0958:
every file outside `damaged/` decodes, and every file in `damaged/` is refused
cleanly except the entity-expansion SVG, which draws within its limits.

Three files failed with the earlier versions and were fixed that day:
`jpeg/large-12mp-progressive.jpg` (jpeglib overflowed its stack on 12 MP
progressive photos), `jpeg/arithmetic-progressive.jpg` (jpeglib's arithmetic
coding did not follow the JPEG standard) and `tiff/bilevel-g4.tif` (imagelib
had no CCITT fax TIFF support). If `files` still shows an error for these,
it was built against older imagelib or jpeglib.

## Launcher

The launcher doesn't use this folder. Run `bin/launcher` and check that the app
icons draw (most are SVG), that clicking outside the window closes it, that
Ctrl+V pastes into the search, and that Page Down moves through the list.
