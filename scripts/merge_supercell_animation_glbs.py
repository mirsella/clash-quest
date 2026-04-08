#!/usr/bin/env python3
from __future__ import annotations

import argparse
import copy
import json
import struct
from dataclasses import dataclass
from pathlib import Path


JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942
GLB_MAGIC = 0x46546C67


@dataclass
class GlbFile:
    path: Path
    json_obj: dict
    bin_chunk: bytes


def align4(value: int) -> int:
    return (value + 3) & ~3


def padded_json_bytes(obj: dict) -> bytes:
    data = json.dumps(obj, separators=(",", ":")).encode("utf-8")
    return data + (b" " * (align4(len(data)) - len(data)))


def padded_bin_bytes(data: bytes) -> bytes:
    return data + (b"\x00" * (align4(len(data)) - len(data)))


def read_glb(path: Path) -> GlbFile:
    raw = path.read_bytes()
    if len(raw) < 20:
        raise ValueError(f"GLB too small: {path}")

    magic, version, _length = struct.unpack_from("<III", raw, 0)
    if magic != GLB_MAGIC or version != 2:
        raise ValueError(f"Not a GLB v2 file: {path}")

    json_len, json_type = struct.unpack_from("<II", raw, 12)
    if json_type != JSON_CHUNK:
        raise ValueError(f"Missing JSON chunk: {path}")

    json_start = 20
    json_end = json_start + json_len
    json_obj = json.loads(raw[json_start:json_end])

    if json_end + 8 > len(raw):
        raise ValueError(f"Missing BIN chunk header: {path}")

    bin_len, bin_type = struct.unpack_from("<II", raw, json_end)
    if bin_type != BIN_CHUNK:
        raise ValueError(f"Missing BIN chunk: {path}")

    bin_start = json_end + 8
    bin_end = bin_start + bin_len
    return GlbFile(path=path, json_obj=json_obj, bin_chunk=raw[bin_start:bin_end])


def write_glb(path: Path, json_obj: dict, bin_chunk: bytes) -> None:
    json_bytes = padded_json_bytes(json_obj)
    bin_bytes = padded_bin_bytes(bin_chunk)
    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)

    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as fh:
        fh.write(struct.pack("<III", GLB_MAGIC, 2, total_len))
        fh.write(struct.pack("<II", len(json_bytes), JSON_CHUNK))
        fh.write(json_bytes)
        fh.write(struct.pack("<II", len(bin_bytes), BIN_CHUNK))
        fh.write(bin_bytes)


def get_node_names(glb: GlbFile) -> list[str | None]:
    return [node.get("name") for node in glb.json_obj.get("nodes", [])]


def merge_animation_with_rig(rig: GlbFile, animation: GlbFile) -> dict:
    rig_names = get_node_names(rig)
    anim_names = get_node_names(animation)
    if rig_names != anim_names:
        raise ValueError("Node layout differs from rig")

    anims = animation.json_obj.get("animations") or []
    if not anims:
        raise ValueError("Animation file has no animations")

    merged_json = copy.deepcopy(rig.json_obj)
    merged_bin_offset = align4(len(rig.bin_chunk))
    merged_bin = (
        rig.bin_chunk
        + (b"\x00" * (merged_bin_offset - len(rig.bin_chunk)))
        + animation.bin_chunk
    )

    buffer_views = merged_json.setdefault("bufferViews", [])
    accessors = merged_json.setdefault("accessors", [])
    merged_animations = merged_json.setdefault("animations", [])

    buffer_view_offset = len(buffer_views)
    accessor_offset = len(accessors)

    for buffer_view in animation.json_obj.get("bufferViews", []):
        new_view = copy.deepcopy(buffer_view)
        new_view["buffer"] = 0
        new_view["byteOffset"] = merged_bin_offset + buffer_view.get("byteOffset", 0)
        buffer_views.append(new_view)

    for accessor in animation.json_obj.get("accessors", []):
        new_accessor = copy.deepcopy(accessor)
        if "bufferView" in new_accessor:
            new_accessor["bufferView"] += buffer_view_offset
        accessors.append(new_accessor)

    for animation_obj in anims:
        new_animation = copy.deepcopy(animation_obj)
        for sampler in new_animation.get("samplers", []):
            sampler["input"] += accessor_offset
            sampler["output"] += accessor_offset
        merged_animations.append(new_animation)

    merged_json["buffers"][0]["byteLength"] = len(merged_bin)
    return {"json": merged_json, "bin": merged_bin}


def find_matching_rig(animation_name: str, available_files: set[str]) -> str | None:
    if "_anim_" not in animation_name:
        return None

    direct = animation_name.split("_anim_", 1)[0] + "_rig.glb"
    if direct in available_files:
        return direct

    return None


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Merge Supercell animation-only GLBs with matching rig GLBs"
    )
    parser.add_argument("input_dir", type=Path)
    parser.add_argument("output_dir", type=Path)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()

    files = {path.name: path for path in args.input_dir.glob("*.glb")}
    merged = 0
    skipped_no_rig: list[str] = []
    skipped_no_animation: list[str] = []
    skipped_invalid: list[str] = []

    for name, path in sorted(files.items()):
        if "_anim_" not in name:
            continue

        rig_name = find_matching_rig(name, set(files))
        if rig_name is None:
            skipped_no_rig.append(name)
            continue

        rig = read_glb(files[rig_name])
        animation = read_glb(path)
        if not (animation.json_obj.get("animations") or []):
            skipped_no_animation.append(name)
            continue

        try:
            merged_glb = merge_animation_with_rig(rig, animation)
        except Exception as exc:
            skipped_invalid.append(f"{name}: {exc}")
            continue

        output_name = name.replace("_anim_", "_merged_anim_", 1)
        write_glb(args.output_dir / output_name, merged_glb["json"], merged_glb["bin"])
        merged += 1

    report_lines = [
        f"Merged animation files: {merged}",
        f"Skipped without matching rig: {len(skipped_no_rig)}",
        f"Skipped without animation tracks: {len(skipped_no_animation)}",
        f"Skipped due to merge validation errors: {len(skipped_invalid)}",
        "",
        "No matching rig samples:",
        *skipped_no_rig[:50],
        "",
        "No animation track samples:",
        *skipped_no_animation[:50],
        "",
        "Validation error samples:",
        *skipped_invalid[:50],
    ]

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text("\n".join(report_lines) + "\n", encoding="utf-8")

    print(f"Merged {merged} animation file(s)")
    print(f"Skipped without matching rig: {len(skipped_no_rig)}")
    print(f"Skipped without animation tracks: {len(skipped_no_animation)}")
    print(f"Skipped due to merge validation errors: {len(skipped_invalid)}")


if __name__ == "__main__":
    main()
