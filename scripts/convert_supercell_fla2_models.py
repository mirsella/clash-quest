#!/usr/bin/env python3

from __future__ import annotations

import argparse
import os
import sys
from collections import Counter, defaultdict
from pathlib import Path


def add_default_site_packages() -> None:
    venv_root = Path.home() / "dev" / "tools" / "venvs" / "sc-flat-converter"
    candidates = sorted(venv_root.glob("lib/python*/site-packages"))
    for path in candidates:
        sys.path.insert(0, str(path))


def load_gltf_module(converter_dir: Path):
    add_default_site_packages()
    sys.path.insert(0, str(converter_dir))
    from lib.glTF import glTF  # type: ignore

    return glTF


def build_texture_index(textures_root: Path) -> dict[str, list[Path]]:
    index: dict[str, list[Path]] = defaultdict(list)
    for path in textures_root.rglob("*.ktx2.png"):
        stem = path.name.removesuffix(".ktx2.png")
        index[stem].append(path)
    return index


def fix_alpha_modes(doc: dict) -> int:
    fixed = 0
    alpha_modes = {0: "OPAQUE", 1: "MASK", 2: "BLEND"}
    for material in doc.get("materials", []):
        alpha_mode = material.get("alphaMode")
        if isinstance(alpha_mode, int):
            material["alphaMode"] = alpha_modes.get(alpha_mode, "OPAQUE")
            fixed += 1
    return fixed


def mask_component_types(doc: dict) -> int:
    fixed = 0
    for accessor in doc.get("accessors", []):
        component_type = accessor.get("componentType")
        if isinstance(component_type, int):
            masked = component_type & 0xFFFF
            if masked != component_type:
                accessor["componentType"] = masked
                fixed += 1
    return fixed


def rewrite_texture_uris(
    doc: dict, output_path: Path, texture_index: dict[str, list[Path]]
) -> tuple[int, list[str]]:
    rewritten = 0
    unresolved: list[str] = []
    for image in doc.get("images", []):
        uri = image.get("uri")
        if not isinstance(uri, str) or uri in {"", "."}:
            continue

        name = Path(uri).name
        stem = name.removesuffix(".pvr").removesuffix(".ktx")
        candidates = texture_index.get(stem)
        if not candidates:
            unresolved.append(uri)
            continue

        target = candidates[0]
        image["uri"] = os.path.relpath(target, start=output_path.parent)
        rewritten += 1
    return rewritten, unresolved


def convert_file(
    gltf_cls, src: Path, dst: Path, texture_index: dict[str, list[Path]]
) -> dict:
    gltf = gltf_cls()
    gltf.read(src.read_bytes())
    for chunk in gltf.chunks:
        chunk.deserialize_json()

    json_chunk = gltf.get_chunk("JSON")
    if not isinstance(json_chunk.data, dict):
        raise ValueError(f"Decoded JSON chunk is not a dict for {src}")

    doc = json_chunk.data
    alpha_fixed = fix_alpha_modes(doc)
    component_fixed = mask_component_types(doc)
    textures_rewritten, unresolved = rewrite_texture_uris(doc, dst, texture_index)

    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(gltf.write())

    return {
        "alpha_fixed": alpha_fixed,
        "component_fixed": component_fixed,
        "textures_rewritten": textures_rewritten,
        "unresolved": unresolved,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Convert Supercell FLA2 GLB files into Blender-importable GLB files."
    )
    parser.add_argument("input", type=Path, help="Input FLA2 GLB file or directory")
    parser.add_argument("output", type=Path, help="Output GLB file or directory")
    parser.add_argument(
        "--converter-dir",
        type=Path,
        default=Path.home() / "dev" / "Supercell-Flat-Converter",
        help="Path to Daniil-SV/Supercell-Flat-Converter clone",
    )
    parser.add_argument(
        "--textures-root",
        type=Path,
        default=Path(
            "/home/mirsella/dev/apks/organized_assets/com.supercell.clashquest_0.441.143-143/textures/png_from_ktx"
        ),
        help="Root of generated PNG texture previews",
    )
    args = parser.parse_args()

    gltf_cls = load_gltf_module(args.converter_dir)
    texture_index = build_texture_index(args.textures_root)

    if args.input.is_dir():
        sources = sorted(args.input.rglob("*.glb"))
        if args.output.exists() and not args.output.is_dir():
            raise ValueError("Output must be a directory when input is a directory")
    else:
        sources = [args.input]
        if args.output.suffix.lower() != ".glb":
            raise ValueError("Output must be a .glb path when input is a single file")

    stats = Counter()
    unresolved_report: list[tuple[Path, list[str]]] = []
    for src in sources:
        dst = args.output / src.name if args.input.is_dir() else args.output
        result = convert_file(gltf_cls, src, dst, texture_index)
        stats["files"] += 1
        stats["alpha_fixed"] += result["alpha_fixed"]
        stats["component_fixed"] += result["component_fixed"]
        stats["textures_rewritten"] += result["textures_rewritten"]
        if result["unresolved"]:
            unresolved_report.append((src, result["unresolved"]))
            stats["files_with_unresolved_textures"] += 1

    print(f"Converted {stats['files']} file(s)")
    print(f"Fixed material alphaMode fields: {stats['alpha_fixed']}")
    print(f"Masked accessor componentType fields: {stats['component_fixed']}")
    print(f"Rewritten texture URIs: {stats['textures_rewritten']}")
    print(
        f"Files with unresolved texture URIs: {stats['files_with_unresolved_textures']}"
    )
    if unresolved_report:
        print("Unresolved texture samples:")
        for src, unresolved in unresolved_report[:10]:
            print(f"  {src.name}: {', '.join(unresolved[:5])}")


if __name__ == "__main__":
    main()
