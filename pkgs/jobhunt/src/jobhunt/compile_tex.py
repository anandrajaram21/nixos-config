"""Compile a tailored resume with tectonic, when it is on PATH."""

from __future__ import annotations

import logging
import os
import shutil
import subprocess
from pathlib import Path

log = logging.getLogger("jobhunt.latex")


def write_and_compile(tex: str, dest_pdf: Path) -> tuple[Path, bool, str]:
    """Write the .tex next to the PDF. Return (tex_path, compiled, note)."""
    dest_pdf.parent.mkdir(parents=True, exist_ok=True)
    tex_path = dest_pdf.with_suffix(".tex")
    tex_path.write_text(tex)
    work = dest_pdf.parent / f"{dest_pdf.stem}-build"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir()
    source = work / "resume.tex"
    source.write_text(tex)
    binary = os.environ.get("JOBHUNT_TECTONIC", "tectonic")
    try:
        proc = subprocess.run(
            [binary, "--outdir", str(work), str(source)],
            check=False,
            capture_output=True,
            text=True,
            timeout=180,
        )
    except FileNotFoundError:
        note = f"{binary} was not found, so the resume was not compiled. The .tex file is attached instead."
        log.warning(note)
        return tex_path, False, note
    except subprocess.TimeoutExpired:
        note = "tectonic timed out. The .tex file is attached instead."
        log.warning(note)
        return tex_path, False, note
    if proc.returncode != 0:
        tail = (proc.stderr or proc.stdout or "").strip()[-1500:]
        note = "tectonic could not compile this resume. The .tex file is attached instead."
        log.warning("%s\n%s", note, tail)
        return tex_path, False, note
    produced = work / "resume.pdf"
    if not produced.is_file():
        note = "tectonic exited cleanly but did not write a PDF. The .tex file is attached instead."
        log.warning(note)
        return tex_path, False, note
    shutil.copyfile(produced, dest_pdf)
    shutil.rmtree(work, ignore_errors=True)
    return tex_path, True, ""
