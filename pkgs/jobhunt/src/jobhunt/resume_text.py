"""Turn a LaTeX resume into plain text for the embedding and the prompt."""

from __future__ import annotations

import re


def latex_to_text(source: str) -> str:
    lines = []
    for line in source.splitlines():
        if line.lstrip().startswith("%"):
            continue
        lines.append(re.sub(r"(?<!\\)%.*", "", line))
    text = "\n".join(lines)
    text = re.sub(r"\\href\{([^{}]*)\}\{([^{}]*)\}", r"\2 (\1)", text)
    text = re.sub(r"\\(?:url|path)\{([^{}]*)\}", r"\1", text)
    for _ in range(6):
        updated = re.sub(
            r"\\(?:textbf|textit|emph|underline|mbox|textrm|texttt|textsc)\{([^{}]*)\}",
            r"\1",
            text,
        )
        if updated == text:
            break
        text = updated
    text = re.sub(
        r"\\(?:section|subsection|subsubsection)\*?\{([^{}]*)\}",
        r"\n\1\n",
        text,
    )
    text = re.sub(r"\\item\b", "\n- ", text)
    text = re.sub(r"\\[a-zA-Z]+\*?(?:\[[^\]]*\])?", " ", text)
    text = text.replace("{", " ").replace("}", " ")
    text = (
        text.replace("~", " ")
        .replace("\\&", "&")
        .replace("\\%", "%")
        .replace("\\_", "_")
        .replace("\\\\", "\n")
    )
    text = re.sub(r"[ \t]+\n", "\n", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    text = re.sub(r"[ \t]{2,}", " ", text)
    return text.strip()
