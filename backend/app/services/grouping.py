"""Grouping the parts of a crowded node in place (contract #54).

A node with more than MAX_PARTS direct parts gets a level of groups between it and them. The
parts themselves are not touched: same rows, same audits, notes, points, statuses and requires
edges; only the contains edge from the node moves to the group. So a course broken down before
the limit existed can be tidied without deleting anything.
"""

from sqlmodel import Session, col, select

from app.agents.grouper import Grouper, PartGroup
from app.agents.planner import MAX_PARTS
from app.llm.base import LLMProvider
from app.models import Course, EdgeKind, SkillEdge, SkillNode, SkillStatus
from app.services.course_edit import EditRefused, free_slug
from app.services.course_generation import MAX_COURSE_NODES, CourseFull, CourseGenerationError
from app.services.tree import contains_children, open_next

ATTEMPTS = 2
MIN_SIZE = 2


def _largest(parts: int) -> int:
    """How many parts a group may have: MAX_PARTS, more only when MAX_PARTS groups would not hold them."""
    return max(MAX_PARTS, -(-parts // MAX_PARTS))


def problem(groups: list[PartGroup], titles: list[str], node_title: str) -> str | None:
    """Why these groups cannot be used, as a correction for the Grouper, or None."""
    placed = [p for g in groups for p in g.parts]
    if sorted(placed) != list(range(len(titles))):
        return f"every part from 1 to {len(titles)} must be in exactly one group"
    if not 2 <= len(groups) <= MAX_PARTS:
        return f"there must be two to {MAX_PARTS} groups"
    largest = _largest(len(titles))
    if any(not MIN_SIZE <= len(g.parts) <= largest for g in groups):
        return f"each group must have {MIN_SIZE} to {largest} parts"
    names = [g.title.casefold() for g in groups]
    taken = {t.casefold() for t in [*titles, node_title]}
    if not all(names) or len(set(names)) != len(names) or taken & set(names):
        return "each group needs a title of its own, not the title of the node or of a part"
    return None


def group_parts(session: Session, node: SkillNode, provider: LLMProvider) -> None:
    """Puts the parts of `node` into groups. Raises EditRefused (nothing to group),
    CourseFull or CourseGenerationError; nothing changes then."""
    parts = contains_children(session, node.id)
    if len(parts) <= MAX_PARTS:
        raise EditRefused(f"This node has {MAX_PARTS} parts or fewer: there is nothing to group.")
    total = len(session.exec(select(SkillNode.id).where(SkillNode.course_id == node.course_id)).all())
    if total + MAX_PARTS > MAX_COURSE_NODES:
        raise CourseFull(node.course_id)
    part_ids = [p.id for p in parts]
    titles = [p.title for p in parts]
    course = session.get(Course, node.course_id)
    grouper = Grouper(provider)

    correction: str | None = None
    for _ in range(ATTEMPTS):
        try:
            groups = grouper.group(
                course.topic if course else node.title,
                node.title,
                titles,
                max_parts=MAX_PARTS,
                min_size=MIN_SIZE,
                max_size=_largest(len(parts)),
                correction=correction,
            )
        except Exception as exc:
            raise CourseGenerationError("the grouper failed") from exc
        correction = problem(groups, titles, node.title)
        if correction is None:
            break
    else:
        raise CourseGenerationError(f"the grouper output stayed unusable: {correction}")

    # The answer took a while: another request may have changed the node's parts meanwhile.
    session.expire_all()
    if [p.id for p in contains_children(session, node.id)] != part_ids:
        raise EditRefused("The parts of this node changed meanwhile. Please try again.")
    for group in groups:
        row = SkillNode(
            course_id=node.course_id,
            slug=free_slug(session, node.course_id, group.title),
            title=group.title,
            description=group.description,
            status=SkillStatus.locked,
        )
        session.add(row)
        session.flush()
        session.add(SkillEdge(from_id=node.id, to_id=row.id, kind=EdgeKind.contains, is_primary=True))
        for edge in session.exec(
            select(SkillEdge).where(
                SkillEdge.from_id == node.id,
                SkillEdge.kind == EdgeKind.contains,
                col(SkillEdge.to_id).in_([part_ids[p] for p in group.parts]),
            )
        ).all():
            edge.from_id = row.id
            session.add(edge)
        session.flush()
    open_next(session, node.course_id)
    session.commit()
