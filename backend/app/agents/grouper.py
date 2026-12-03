"""Grouper：给一个挂了太多部分的节点分组。

只分组：不加、不删、不改、不合并任何一个部分，所以审计记录和进度都不受影响。模型只回组名和
编号；编号对不对、分得够不够由 services/grouping.py 检查。
"""

import json
import logging
from dataclasses import dataclass

from app.llm.base import LLMProvider, Message, agent_tag, complete_with_json_retry

logger = logging.getLogger(__name__)

MAX_TITLE = 48
MAX_DESCRIPTION = 400

SYSTEM_PROMPT = (
    agent_tag("grouper")
    + """
A course is a tree of nodes. One node has too many direct parts to take in
at a glance. Put its parts into groups, the sections a textbook chapter on
it would have.

Course: {course}
Node: {title}
Its parts, in order:
{parts}

- Two to {max_parts} groups, in the order one would learn them.
- Each group has {min_size} to {max_size} parts that belong together by
  subject, never by generic phase (introduction / advanced / other).
- Every part goes into exactly one group, by its number. You cannot add,
  drop, rename or join parts.
- title: the group's subject in at most 40 characters, not the title of the
  node or of a part. description: one sentence on what it groups.
- Titles and descriptions in English.

Output only JSON:
{{"groups": [{{"title": "...", "description": "...", "parts": [1, 2]}}]}}
"""
)


@dataclass
class PartGroup:
    title: str
    description: str
    parts: list[int]  # places in the list of parts, from 0


def _one_line(value) -> str:
    return " ".join(str(value or "").split())


class Grouper:
    def __init__(self, provider: LLMProvider):
        self._provider = provider

    def group(
        self,
        course: str,
        title: str,
        parts: list[str],
        *,
        max_parts: int,
        min_size: int,
        max_size: int,
        correction: str | None = None,
    ) -> list[PartGroup]:
        """The groups the model gives, as given; [] when the answer has no usable shape."""
        messages: list[Message] = [
            {
                "role": "system",
                "content": SYSTEM_PROMPT.format(
                    course=_one_line(course),
                    title=_one_line(title),
                    parts="\n".join(f"{i}. {_one_line(p)}" for i, p in enumerate(parts, start=1)),
                    max_parts=max_parts,
                    min_size=min_size,
                    max_size=max_size,
                ),
            },
            {"role": "user", "content": f"Your last answer cannot be used: {correction}." if correction else "Group them."},
        ]
        logger.info("grouper.group() calling provider=%s parts=%d", self._provider.name, len(parts))
        raw = complete_with_json_retry(self._provider, messages)
        try:
            data = json.loads(raw)
        except (json.JSONDecodeError, TypeError):
            return []
        groups = data.get("groups") if isinstance(data, dict) else None
        return [
            PartGroup(
                title=_one_line(g.get("title"))[:MAX_TITLE].strip(),
                description=_one_line(g.get("description"))[:MAX_DESCRIPTION].strip(),
                parts=[n - 1 for n in g["parts"] if isinstance(n, int) and not isinstance(n, bool)],
            )
            for g in (groups if isinstance(groups, list) else [])
            if isinstance(g, dict) and isinstance(g.get("parts"), list)
        ]
