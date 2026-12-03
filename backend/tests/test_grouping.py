"""Grouping the parts of a crowded node in place (contract #54): a level of groups goes between
the node and its parts, and nothing the parts have is lost."""

import json

import pytest
from sqlmodel import Session, select

from app.models import (
    AuditSession,
    AuditTurn,
    EdgeKind,
    LearnerPoint,
    NodeNote,
    Principle,
    SkillEdge,
    SkillNode,
    SkillStatus,
    TurnRole,
)
from app.routers import skills
from app.services import grouping
from tests.helpers import ScriptedProvider, generate, ids_by_slug, make_principle, set_status


@pytest.fixture
def crowded(client, client_engine):
    """The math course with eleven parts added under Functions (it has two): thirteen. One is
    cleared, one is half audited, one has a note, and one sits under Algebra too."""
    ids = ids_by_slug(generate(client))
    parent = ids["functions"]
    for n in range(1, 12):
        client.post(f"/api/skills/{parent}/children", json={"title": f"Part {n}"})
    with Session(client_engine) as session:
        own = {s.slug: s.id for s in session.exec(select(SkillNode)).all()}
        session.add(SkillEdge(from_id=own["algebra"], to_id=own["part-3"], kind=EdgeKind.contains, is_primary=False))
        session.add(SkillEdge(from_id=own["part-4"], to_id=own["part-5"], kind=EdgeKind.requires, reason="First."))
        session.add(SkillEdge(from_id=parent, to_id=own["part-6"], kind=EdgeKind.requires, reason="Odd but allowed."))
        session.add(NodeNote(skill_id=own["part-2"], content="my note"))
        session.add(LearnerPoint(skill_id=own["part-1"], title="A point"))
        lesson = make_principle(session, session.get(SkillNode, own["part-1"]), title="A lesson")
        session.add(AuditTurn(session_id=lesson.source_session_id, role=TurnRole.user, content="What I said."))
        session.add(AuditSession(skill_id=own["part-2"]))  # still open
        set_status(session, own["part-1"], SkillStatus.mastered)
    return parent, own


def use_grouper(monkeypatch, *answers) -> ScriptedProvider:
    provider = ScriptedProvider(grouper=[a if isinstance(a, str) else json.dumps(a) for a in answers])
    monkeypatch.setattr(skills, "get_provider", lambda agent=None: provider)
    return provider


def groups(*parts, titles=None) -> dict:
    return {
        "groups": [
            {"title": titles[i] if titles else f"Group {i + 1}", "description": f"D{i + 1}.", "parts": list(p)}
            for i, p in enumerate(parts)
        ]
    }


THREE = groups(range(1, 6), range(6, 10), range(10, 14))


def rows(engine) -> dict[str, list]:
    """Everything a node can have, as stored."""
    with Session(engine) as session:
        return {
            model.__name__: sorted((r.model_dump() for r in session.exec(select(model)).all()), key=lambda r: r["id"])
            for model in (AuditSession, AuditTurn, NodeNote, LearnerPoint, Principle)
        }


def kids(engine, parent) -> list[int]:
    with Session(engine) as session:
        return sorted(
            session.exec(
                select(SkillEdge.to_id).where(SkillEdge.from_id == parent, SkillEdge.kind == EdgeKind.contains)
            ).all()
        )


def snapshot(engine):
    with Session(engine) as session:
        nodes = {n.id: n.model_dump() for n in session.exec(select(SkillNode)).all()}
        edges = sorted((e.from_id, e.to_id, e.kind.value, e.is_primary) for e in session.exec(select(SkillEdge)).all())
    return nodes, edges


def test_the_parts_go_into_groups_and_every_part_is_still_there(client, client_engine, monkeypatch, crowded):
    parent, own = crowded
    before = kids(client_engine, parent)
    provider = use_grouper(monkeypatch, THREE)

    body = client.post(f"/api/skills/{parent}/group").json()

    top = kids(client_engine, parent)
    titles = {n["id"]: n["title"] for n in body["nodes"]}
    assert [titles[i] for i in top] == ["Group 1", "Group 2", "Group 3"]
    assert [kids(client_engine, g) for g in top] == [before[0:5], before[5:9], before[9:13]]
    assert len(body["nodes"]) == len(own) + 3
    assert [n["description"] for n in body["nodes"] if n["id"] in top] == ["D1.", "D2.", "D3."]
    assert all(e["is_primary"] for e in body["edges"] if e["kind"] == "contains" and e["to_id"] in top)
    assert len(provider.calls_for("grouper")) == 1
    (prompt,) = provider.system_prompts("grouper")
    assert "1. Linear Functions" in prompt and "13. Part 11" in prompt


def test_nothing_the_parts_have_changes(client, client_engine, monkeypatch, crowded):
    parent, own = crowded
    history, (nodes, edges) = rows(client_engine), snapshot(client_engine)
    assert all(history.values())  # there is something to lose of each kind
    use_grouper(monkeypatch, THREE)

    assert client.post(f"/api/skills/{parent}/group").status_code == 200

    assert rows(client_engine) == history
    after, after_edges = snapshot(client_engine)
    for node_id, node in nodes.items():
        same = {k: v for k, v in after[node_id].items() if k != "status"}
        assert same == {k: v for k, v in node.items() if k != "status"}
    assert after[own["part-1"]]["status"] == SkillStatus.mastered
    # Only the node's own contains edges moved: the second parent and the requires edges stay.
    own_parts = [e for e in edges if e[0] == parent and e[2] == "contains"]
    assert [e for e in edges if e not in own_parts] == [e for e in after_edges if e[0] in nodes and e[1] in nodes]
    moved = [e for e in after_edges if e[0] not in nodes]
    assert sorted(e[1:] for e in moved) == sorted(e[1:] for e in own_parts)


def test_the_groups_open_in_order_like_any_other_part(client, client_engine, monkeypatch, crowded):
    parent, own = crowded
    # Out of line on purpose: grouping puts the course's order right again.
    with Session(client_engine) as session:
        set_status(session, own["part-9"], SkillStatus.available)
    use_grouper(monkeypatch, THREE)

    body = client.post(f"/api/skills/{parent}/group").json()

    # One node open in the chapter, the first one not cleared; the groups wait for their parts.
    inside = set(kids(client_engine, parent)) | set(own.values())
    status = {n["title"]: n["status"] for n in body["nodes"] if n["id"] in inside}
    assert status["Linear Functions"] == "available"
    assert [status[f"Group {n}"] for n in (1, 2, 3)] == ["locked"] * 3
    assert status["Part 9"] == "locked"


@pytest.mark.parametrize(
    "bad",
    [
        groups(range(1, 6), range(6, 13)),  # one part left out
        groups(range(1, 7), range(6, 14)),  # one part twice
        groups(range(1, 8), range(8, 15)),  # a part that is not there
        groups(range(1, 14)),  # one group is no grouping
        groups(range(1, 13), [13]),  # a group too big, and one of one
        groups(range(1, 10), range(10, 14)),  # nine in a group
        groups(*[[2 * i + 1, 2 * i + 2] for i in range(5)], [11], [12], [13]),  # groups of one
        groups(range(1, 6), range(6, 14), titles=["Same", "same"]),
        groups(range(1, 6), range(6, 14), titles=["Functions", "Other"]),  # the node's own title
        groups(range(1, 6), range(6, 14), titles=["Part 3", "Other"]),  # a part's title
        groups(range(1, 6), range(6, 14), titles=["", "Other"]),
        {"groups": "none"},
        "not json",
    ],
)
def test_an_answer_that_would_lose_or_muddle_parts_changes_nothing(client, client_engine, monkeypatch, crowded, bad):
    parent, _own = crowded
    before = snapshot(client_engine)
    use_grouper(monkeypatch, bad)

    assert client.post(f"/api/skills/{parent}/group").status_code == 502
    assert snapshot(client_engine) == before


def test_a_bad_answer_is_asked_again_with_the_reason(client, client_engine, monkeypatch, crowded):
    parent, _own = crowded
    provider = use_grouper(monkeypatch, groups(range(1, 6), range(6, 13)), THREE)

    assert client.post(f"/api/skills/{parent}/group").status_code == 200
    assert len(kids(client_engine, parent)) == 3
    first, second = (m[-1]["content"] for m in provider.calls_for("grouper"))
    assert "exactly one group" not in first and "every part from 1 to 13" in second


def test_a_failing_model_changes_nothing(client, client_engine, monkeypatch, crowded):
    parent, _own = crowded
    before = snapshot(client_engine)

    def boom(_messages):
        raise RuntimeError("down")

    provider = ScriptedProvider(grouper=boom)
    monkeypatch.setattr(skills, "get_provider", lambda agent=None: provider)

    assert client.post(f"/api/skills/{parent}/group").status_code == 502
    assert snapshot(client_engine) == before


def test_parts_that_changed_while_the_model_answered_are_left_alone(client, client_engine, monkeypatch, crowded):
    parent, _own = crowded

    def answer(_messages):
        client.post(f"/api/skills/{parent}/children", json={"title": "Late part"})
        return json.dumps(THREE)

    provider = ScriptedProvider(grouper=answer)
    monkeypatch.setattr(skills, "get_provider", lambda agent=None: provider)

    assert client.post(f"/api/skills/{parent}/group").status_code == 400
    assert len(kids(client_engine, parent)) == 14


def test_more_than_eight_groups_are_no_help(client, client_engine, monkeypatch, crowded):
    parent, _own = crowded
    for n in range(12, 17):
        client.post(f"/api/skills/{parent}/children", json={"title": f"Part {n}"})
    before = snapshot(client_engine)
    use_grouper(monkeypatch, groups(*[[2 * i + 1, 2 * i + 2] for i in range(9)]))  # nine pairs

    assert client.post(f"/api/skills/{parent}/group").status_code == 502
    assert snapshot(client_engine) == before


def test_eight_parts_or_fewer_are_not_grouped_and_the_model_is_not_asked(client, monkeypatch):
    ids = ids_by_slug(generate(client))
    provider = use_grouper(monkeypatch, THREE)
    for n in range(6):
        client.post(f"/api/skills/{ids['functions']}/children", json={"title": f"Part {n}"})

    assert client.post(f"/api/skills/{ids['functions']}/group").status_code == 400  # exactly eight
    assert client.post(f"/api/skills/{ids['discriminant']}/group").status_code == 400  # a leaf
    assert client.post("/api/skills/999/group").status_code == 404
    assert provider.calls_for("grouper") == []


def test_a_full_course_is_refused(client, client_engine, monkeypatch, crowded):
    parent, own = crowded
    provider = use_grouper(monkeypatch, THREE)
    monkeypatch.setattr(grouping, "MAX_COURSE_NODES", len(own) + 7)

    assert client.post(f"/api/skills/{parent}/group").status_code == 409
    assert provider.calls_for("grouper") == []


def test_the_mock_groups_any_number_of_parts(client, client_engine, crowded):
    parent, _own = crowded

    assert client.post(f"/api/skills/{parent}/group").status_code == 200
    assert [len(kids(client_engine, g)) for g in kids(client_engine, parent)] == [8, 5]


@pytest.mark.parametrize(("parts", "largest"), [(9, 8), (24, 8), (64, 8), (65, 9), (100, 13)])
def test_a_group_may_be_bigger_only_when_eight_groups_would_not_do(parts, largest):
    assert grouping._largest(parts) == largest
