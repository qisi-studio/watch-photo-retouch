# watch-photo-retouch

Turn a real photo of an Apple Watch (or any small screen) into a clean 3:4 cover, without generative AI.
Image generators tend to smear small text and bend watch hands. This script only uses ordinary Core Image
edits: exposure, color, blur, sharpening and copy-patching.

| Input with grid | Output |
|---|---|
| ![grid](examples/grid.jpg) | ![result](examples/focused.jpg) |

The images above are a synthetic test picture drawn by `tests/make_sample.swift`.

**中文简介**：把手表实拍图修成 3:4 封面，不用 AI 重绘，避免屏幕小字被涂糊。先用网格量坐标，再填配置出图。

## Requirements

macOS with the Xcode command line tools. No other dependencies.

## Use

1. Draw a coordinate grid over your photo (HEIC, JPEG or PNG):

   ```bash
   swift scripts/make_grid.swift photo.heic grid.jpg
   ```

   Cyan lines are 0.1 apart, faint yellow lines are halfway between.
   `x` runs left to right and `y_top` runs top to bottom, both from 0 to 1.

2. Copy `examples/config.example.json` and fill in the positions you read from the grid.

3. Render:

   ```bash
   swiftc -O scripts/retouch_watch.swift -o retouch_watch
   ./retouch_watch photo.heic config.json out
   ```

You get `focused.jpg` (cropped, clutter patched) and `full.jpg` (original framing, no patches), plus small previews.
Photos with another aspect ratio are center-cropped to 3:4, never stretched.

## Config

| Key | What it does |
|---|---|
| `bg_ev`, `bg_saturation`, `bg_blur` | Darken, mute and blur everything outside the focus area |
| `focus_ellipses` | Areas that stay sharp and bright |
| `watch_mask` | The screen: center, size, tilt (`angle_deg`, counterclockwise), color and sharpening |
| `patches` | Cover clutter with nearby pixels, moved by `dx` / `dy_top` |
| `icon_boost`, `secondary_boost` | Optional extra pop for one icon or one more area |
| `crop` | Crop and vignette for `focused.jpg` |

## Tips

- Colored fringe around the case? Shrink `watch_mask.w` / `h` by about 10%. The mask should sit inside the black glass.
- Fingers look smeared? Lower `bg_blur`.
- Check the result at full size and at thumbnail size, and look for private details in the background.

This is not lossless: pixels are resized, recolored and sharpened, and `patches` hides parts of the scene.
Don't use it where a photo has to serve as evidence.

## Test

```bash
tests/run.sh
```

MIT licensed.
