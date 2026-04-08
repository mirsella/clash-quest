from __future__ import annotations

import os
import shutil
import struct
import hashlib
from collections import Counter
from pathlib import Path

import texture2ddecoder  # type: ignore[import-not-found]
from PIL import Image


ROOT = Path("/home/mirsella/dev/apks")
OUT_ROOT = ROOT / "organized_assets"

LAK_ROOT = (
    ROOT / "extracted" / "like-a-king-1-1-23" / "raw" / "assets" / "www" / "resources"
)
CQ_BASE_ROOT = (
    ROOT
    / "extracted"
    / "com.supercell.clashquest_0.441.143-143"
    / "splits"
    / "base"
    / "assets"
)
CQ_PACK_ROOT = (
    ROOT
    / "extracted"
    / "com.supercell.clashquest_0.441.143-143"
    / "splits"
    / "split_googleplay_asset_pack"
    / "assets"
)
CQ_SC_EXTRACTED = (
    ROOT / "extracted" / "com.supercell.clashquest_0.441.143-143" / "sc_extracted"
)

KTX_EXT_TO_MODE = {
    36196: ("decode_etc1", "RGB"),
    37492: ("decode_etc2", "RGB"),
    37496: ("decode_etc2a8", "RGBA"),
}


def reset_dir(path: Path) -> None:
    if path.exists():
        shutil.rmtree(path)
    path.mkdir(parents=True, exist_ok=True)


def ensure_parent(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)


def hardlink_or_copy(src: Path, dst: Path) -> None:
    ensure_parent(dst)
    try:
        os.link(src, dst)
    except OSError:
        shutil.copy2(src, dst)


def copy_tree(src_root: Path, dst_root: Path, mapper) -> Counter:
    counts = Counter()
    for src in src_root.rglob("*"):
        if not src.is_file():
            continue
        dst = mapper(src_root, src, dst_root)
        if dst is None:
            continue
        hardlink_or_copy(src, dst)
        counts[dst.suffix.lower() or "<none>"] += 1
    return counts


def copy_tree_dedup(
    src_root: Path, dst_root: Path, mapper
) -> tuple[Counter, list[tuple[str, str]]]:
    counts = Counter()
    duplicates: list[tuple[str, str]] = []
    seen_hashes: dict[str, str] = {}
    for src in src_root.rglob("*"):
        if not src.is_file():
            continue
        dst = mapper(src_root, src, dst_root)
        if dst is None:
            continue
        digest = hashlib.sha256(src.read_bytes()).hexdigest()
        rel_src = str(src.relative_to(src_root))
        original = seen_hashes.get(digest)
        if original is not None:
            duplicates.append((original, rel_src))
            continue
        seen_hashes[digest] = rel_src
        hardlink_or_copy(src, dst)
        counts[dst.suffix.lower() or "<none>"] += 1
    return counts, duplicates


def lak_mapper(src_root: Path, src: Path, dst_root: Path) -> Path | None:
    rel = src.relative_to(src_root)
    parts = rel.parts
    if not parts:
        return None

    rel_str = rel.as_posix()
    if "/v07/" in f"/{rel_str}/" or "-v07" in rel.name:
        return None

    top = parts[0]
    if top == "sounds":
        return dst_root / "audio" / Path(*parts[1:])
    if top == "graph" and len(parts) > 1 and parts[1] == "animations":
        return dst_root / "spine" / Path(*parts[2:])
    if top == "graph" and len(parts) > 1 and parts[1] == "sheets":
        return dst_root / "spritesheets" / Path(*parts[2:])
    if top == "loader":
        return dst_root / "spritesheets" / "loader" / Path(*parts[1:])
    if top == "fonts":
        return dst_root / "fonts" / Path(*parts[1:])
    if top == "prices":
        return dst_root / "images" / "prices" / Path(*parts[1:])
    return dst_root / "images" / "misc" / rel


def glb_validation(src: Path) -> tuple[bool, str]:
    with src.open("rb") as fh:
        header = fh.read(20)
    if len(header) < 20:
        return False, "too short"

    magic, version, _length, _chunk_len, chunk_type = struct.unpack("<4sIIII", header)
    if magic != b"glTF":
        return False, f"bad magic {magic!r}"
    if version != 2:
        return False, f"version {version}"
    if chunk_type != 0x4E4F534A:
        return False, struct.pack("<I", chunk_type).decode("ascii", errors="replace")
    return True, "JSON"


def cq_mapper(src_root: Path, src: Path, dst_root: Path) -> Path | None:
    rel = src.relative_to(src_root)
    ext = src.suffix.lower()
    source_name = "base" if src_root == CQ_BASE_ROOT else "asset_pack"

    if ext == ".glb":
        is_valid, tag = glb_validation(src)
        bucket = "glb_standard_valid" if is_valid else f"glb_nonstandard_{tag}"
        return dst_root / "models" / bucket / rel.name
    if ext == ".ktx":
        return dst_root / "textures" / "ktx_original" / source_name / rel.name
    if ext == ".sc":
        return dst_root / "supercell_sc" / "original" / source_name / rel.name
    if ext == ".meta":
        return dst_root / "metadata" / source_name / rel
    if ext in {".ogg", ".wav"}:
        if rel.parts[0] == "music":
            return dst_root / "audio" / "music" / rel.name
        if rel.parts[0] == "sfx":
            return dst_root / "audio" / "sfx" / rel.name
        return dst_root / "audio" / "misc" / rel.name
    if ext == ".mp4":
        return dst_root / "video" / rel.name
    if ext in {".ttf", ".otf", ".fnt"}:
        return dst_root / "fonts" / rel
    if ext == ".png":
        if rel.parts[0] in {"font", "titan"}:
            return dst_root / "fonts" / rel
        return dst_root / "images" / rel
    if ext in {".csv", ".json", ".strings"}:
        return dst_root / "data" / rel
    if ext in {".fsh", ".vsh"}:
        return dst_root / "shaders" / rel.name
    if ext in {".properties"} or ext == "":
        return dst_root / "metadata" / source_name / rel
    return dst_root / "special" / source_name / rel


def copy_sc_extracted(dst_root: Path) -> Counter:
    counts = Counter()
    target_root = dst_root / "supercell_sc" / "extracted"
    for src in CQ_SC_EXTRACTED.rglob("*"):
        if not src.is_file():
            continue
        dst = target_root / src.relative_to(CQ_SC_EXTRACTED)
        hardlink_or_copy(src, dst)
        counts[dst.suffix.lower() or "<none>"] += 1
    return counts


def decode_ktx_level0(src: Path) -> tuple[bytes, str, int, int]:
    with src.open("rb") as fh:
        data = fh.read()

    if data[:12] != b"\xabKTX 11\xbb\r\n\x1a\n":
        raise ValueError("unsupported KTX identifier")

    (
        endianness,
        gl_type,
        _gl_type_size,
        gl_format,
        gl_internal,
        _gl_base,
        width,
        height,
        _depth,
        _array,
        _faces,
        _mips,
        kv_size,
    ) = struct.unpack("<13I", data[12:64])
    if endianness != 0x04030201:
        raise ValueError("unsupported endianness")
    if gl_type != 0 or gl_format != 0:
        raise ValueError("expected compressed KTX texture")

    decoder_info = KTX_EXT_TO_MODE.get(gl_internal)
    if decoder_info is None:
        raise ValueError(f"unsupported glInternalformat {gl_internal}")
    decoder_name, mode = decoder_info

    offset = 64 + kv_size
    image_size = struct.unpack("<I", data[offset : offset + 4])[0]
    offset += 4
    level0 = data[offset : offset + image_size]
    decoder = getattr(texture2ddecoder, decoder_name)
    rgba = decoder(level0, width, height)
    return rgba, mode, width, height


def convert_ktx_previews(dst_root: Path) -> Counter:
    counts = Counter()
    for src_root, source_name in ((CQ_BASE_ROOT, "base"), (CQ_PACK_ROOT, "asset_pack")):
        sc3d_root = src_root / "sc3d"
        for src in sc3d_root.glob("*.ktx"):
            try:
                raw, mode, width, height = decode_ktx_level0(src)
            except Exception as exc:
                print(f"warn: skip ktx {src}: {exc}")
                continue
            dst = (
                dst_root
                / "textures"
                / "png_from_ktx"
                / source_name
                / f"{src.stem}.ktx2.png"
            )
            ensure_parent(dst)
            Image.frombytes(mode, (width, height), raw).save(dst)
            counts[dst.suffix.lower() or "<none>"] += 1
    return counts


def write_glb_report(dst_root: Path) -> None:
    model_root = CQ_BASE_ROOT / "sc3d"
    valid = []
    invalid = []
    chunk_counts = Counter()
    for src in sorted(model_root.glob("*.glb")):
        is_valid, tag = glb_validation(src)
        if is_valid:
            valid.append(src.name)
        else:
            invalid.append((src.name, tag))
            chunk_counts[tag] += 1

    report = dst_root / "models" / "glb_validation_report.txt"
    ensure_parent(report)
    with report.open("w", encoding="ascii", errors="replace") as fh:
        fh.write("Clash Quest GLB validation\n")
        fh.write("==========================\n\n")
        fh.write(f"Total .glb files: {len(valid) + len(invalid)}\n")
        fh.write(f"Standard GLB v2 files: {len(valid)}\n")
        fh.write(f"Non-standard GLB-like files: {len(invalid)}\n\n")
        if chunk_counts:
            fh.write("Non-standard first chunk tags\n")
            fh.write("-----------------------------\n")
            for tag, count in sorted(chunk_counts.items()):
                fh.write(f"{tag}: {count}\n")
            fh.write("\n")
        fh.write("Standard GLB files that imported in Blender\n")
        fh.write("------------------------------------------\n")
        for name in valid:
            fh.write(f"{name}\n")
        fh.write("\n")
        fh.write("Non-standard files\n")
        fh.write("------------------\n")
        for name, tag in invalid:
            fh.write(f"{name}\t{tag}\n")


def write_summary(dst_root: Path, summaries: dict[str, Counter]) -> None:
    summary = dst_root / "SUMMARY.txt"
    with summary.open("w", encoding="ascii", errors="replace") as fh:
        fh.write("Organized APK assets\n")
        fh.write("====================\n\n")
        for section, counts in summaries.items():
            fh.write(f"{section}\n")
            fh.write(f"{'-' * len(section)}\n")
            for ext, count in sorted(counts.items()):
                fh.write(f"{ext}: {count}\n")
            fh.write("\n")


def write_lak_dedup_report(dst_root: Path, duplicates: list[tuple[str, str]]) -> None:
    report = dst_root / "like-a-king-1-1-23" / "DEDUPLICATED.txt"
    ensure_parent(report)
    with report.open("w", encoding="ascii", errors="replace") as fh:
        fh.write("Like A King deduplicated files\n")
        fh.write("=============================\n\n")
        fh.write("`v07` assets were excluded entirely.\n\n")
        fh.write(f"Skipped exact duplicate files after that: {len(duplicates)}\n\n")
        for kept, skipped in duplicates:
            fh.write(f"kept\t{kept}\n")
            fh.write(f"skip\t{skipped}\n\n")


def main() -> None:
    reset_dir(OUT_ROOT)

    lak_out = OUT_ROOT / "like-a-king-1-1-23"
    cq_out = OUT_ROOT / "com.supercell.clashquest_0.441.143-143"
    lak_out.mkdir(parents=True, exist_ok=True)
    cq_out.mkdir(parents=True, exist_ok=True)

    lak_counts, lak_duplicates = copy_tree_dedup(LAK_ROOT, lak_out, lak_mapper)

    summaries = {
        "Like A King organized assets": lak_counts,
        "Clash Quest base assets": copy_tree(CQ_BASE_ROOT, cq_out, cq_mapper),
        "Clash Quest asset pack assets": copy_tree(CQ_PACK_ROOT, cq_out, cq_mapper),
        "Clash Quest extracted SC previews": copy_sc_extracted(cq_out),
        "Clash Quest KTX preview PNGs": convert_ktx_previews(cq_out),
    }
    write_glb_report(cq_out)
    write_lak_dedup_report(OUT_ROOT, lak_duplicates)
    write_summary(OUT_ROOT, summaries)
    print(f"organized assets written to {OUT_ROOT}")


if __name__ == "__main__":
    main()
