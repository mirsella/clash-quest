# Clash Quest

Extracted assets from `com.supercell.clashquest_0.441.143-143.apkm`.

## Version

- Game version in source file name: `0.441.143`
- Version code from package metadata: `143`

## Contents

- `audio/`: OGG and WAV music/sfx
- `data/`: CSV, JSON, and strings data files
- `fonts/`: TTF, OTF, BMFont, and font textures
- `images/`: directly extracted PNG assets
- `metadata/`: original `.meta` and related package metadata files
- `models/`: original model files plus Blender-importable converted GLBs
- `shaders/`: `.vsh` and `.fsh` shader files
- `scripts/`: helper scripts used to organize, convert, merge, import, and render the model assets
- `supercell_sc/`: original Supercell `.sc` files plus extracted PNG/WEBP outputs
- `textures/`: original `.ktx` textures and generated PNG previews named `*.ktx2.png`
- `video/`: MP4 cutscenes/videos

## Extraction Notes

1. Unpacked the `.apkm` container as a ZIP archive.
2. Extracted every split APK inside it, including the base APK and Google Play asset pack split.
3. Collected the real game payload from:
   - `base/assets`
   - `split_googleplay_asset_pack/assets`
4. Identified directly usable assets:
   - audio: `.ogg`, `.wav`
   - video: `.mp4`
   - fonts: `.ttf`, `.otf`, `.fnt`, `.png`
   - data: `.csv`, `.json`, `.strings`
   - shaders: `.vsh`, `.fsh`
   - 3D resources: `.glb`, `.ktx`
   - Supercell 2D resources: `.sc`
5. Extracted the proprietary Supercell `.sc` files into PNG and WEBP outputs using a patched fork of `Supercell-Extractor`.
6. Converted all `.ktx` textures into PNG previews, keeping filenames in the form `name.ktx2.png` so the previews remain identifiable as exports from compressed texture assets.
7. Validated all `.glb` files:
   - only `2` are standard GLB v2 and imported in Blender
   - `760` have a non-standard `FLA2` first chunk and are not directly loadable with normal glTF tooling
8. Reorganized everything into asset-only folders for easier browsing.

## GLB Notes

- Valid standard GLB files are in `models/glb_standard_valid/`.
- Non-standard files are in `models/glb_nonstandard_FLA2/`.
- Blender-importable converted files are in `models/glb_converted_blender/`.
- Full validation report: `models/glb_validation_report.txt`

## Included Scripts

- `scripts/organize_assets.py`: builds the browsable asset-only tree from the extracted package contents
- `scripts/convert_supercell_fla2_models.py`: converts Supercell `FLA2` GLBs into Blender-importable GLBs
- `scripts/merge_supercell_animation_glbs.py`: merges compatible animation-only GLBs with their rig GLBs
- `scripts/import_glb_to_blend.py`: imports a GLB into Blender and saves a `.blend` file
- `scripts/render_glb_preview_blender.py`: renders a single orbit preview video for a GLB via Blender + ffmpeg
- `scripts/render_glb_preview_batch.py`: batch-renders preview videos for a directory of GLBs

## Supercell Extractor

The `.sc` extraction used a patched fork of `Supercell-Extractor` to:

- work around Node 25 `fetch`/WASM issues
- avoid crashes on malformed or oversized movie clips
- allow the extraction pass to complete file-by-file

- Fork URL: `https://github.com/mirsella/Supercell-Extractor`
