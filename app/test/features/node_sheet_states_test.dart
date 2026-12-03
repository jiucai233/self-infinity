// The audit part of a node sheet has four states (loading, error, empty,
// data) and never says "no audits" or "no score" before it knows.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_infinity/api/api_exception.dart';
import 'package:self_infinity/api/fake_api.dart';
import 'package:self_infinity/api/life_tree.dart';
import 'package:self_infinity/api/models.dart';
import 'package:self_infinity/features/map/node_sheet.dart';
import 'package:self_infinity/testing/test_app.dart';

import '../support/scene_helpers.dart';

/// Answers `getSkillOverview` when the test says so, and counts the asks.
class _GateApi extends FakeApiClient {
  _GateApi() : super(latency: Duration.zero);

  final List<int> asked = [];
  final List<Completer<SkillOverview>> gates = [];

  Future<SkillOverview> real(int id) => super.getSkillOverview(id);

  @override
  Future<SkillOverview> getSkillOverview(int skillId) {
    asked.add(skillId);
    final gate = Completer<SkillOverview>();
    gates.add(gate);
    return gate.future;
  }
}

Future<(_GateApi, LifeTree)> _world() async {
  final api = _GateApi();
  await api.generateCourse(const GenerateRequest(topic: 'math'));
  final course = (await api.listCourses()).single;
  final tree = LifeTree.build(
    goals: await api.listGoals(),
    maps: [await api.getCourseMap(course.id)],
    audits: await api.listAudits(),
    lessons: 0,
  );
  return (api, tree);
}

/// The one open skill (an audit can be played on it), or with [other] a
/// different one.
LifeNode _skill(LifeTree tree, {bool other = false}) =>
    tree.nodes.firstWhere((n) => n.skillId != null && n.isAvailable != other);

class _Host extends StatefulWidget {
  const _Host({required this.tree, required this.node, this.onOpen});

  final LifeTree tree;
  final ValueNotifier<LifeNode> node;
  final ValueChanged<int>? onOpen;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<LifeNode>(
    valueListenable: widget.node,
    builder: (context, node, _) => SizedBox(
      width: NodeSheet.width,
      child: NodeSheet(
        key: ValueKey(node.key),
        node: node,
        tree: widget.tree,
        onClose: () {},
        onOpenSkill: widget.onOpen ?? (_) {},
        onOutline: (_) {},
      ),
    ),
  );
}

Future<ValueNotifier<LifeNode>> _pump(
  WidgetTester tester,
  _GateApi api,
  LifeTree tree,
  LifeNode node, {
  ValueChanged<int>? onOpen,
}) async {
  final notifier = ValueNotifier(node);
  addTearDown(notifier.dispose);
  tester.view.physicalSize = wideScreen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Not pumpAndSettle: the loading bar never settles.
  await tester.pumpWidget(
    buildTestApp(
      api: api,
      child: SingleChildScrollView(child: _Host(tree: tree, node: notifier, onOpen: onOpen)),
    ),
  );
  await tester.pump();
  return notifier;
}

final _loading = find.byKey(const Key('node-sheet-loading'));
final _error = find.byKey(const Key('node-sheet-error'));
final _retry = find.byKey(const Key('node-sheet-retry'));
final _empty = find.byKey(const Key('node-sheet-no-audits'));

void main() {
  testWidgets('loading: a quiet bar, the rest is usable, nothing is claimed', (tester) async {
    final (api, tree) = await _world();
    final node = _skill(tree);
    int? opened;
    await _pump(tester, api, tree, node, onOpen: (id) => opened = id);

    expect(_loading, findsOneWidget);
    expect(find.text(node.label), findsWidgets);
    expect(find.text('No audits yet.'), findsNothing);
    expect(_empty, findsNothing);
    expect(_error, findsNothing);
    // Best and attempts are not known: no number, not even "—" or 0.
    expect(find.text('Best'), findsNothing);
    expect(find.text('—'), findsNothing);
    expect(find.text('Lessons'), findsOneWidget);

    await tester.tap(find.byKey(const Key('node-sheet-open')));
    expect(opened, node.skillId);

    // Rebuilds do not ask again.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(api.asked, [node.skillId]);
  });

  testWidgets('error: a message and Try again, which asks exactly once more', (tester) async {
    final (api, tree) = await _world();
    final node = _skill(tree);
    await _pump(tester, api, tree, node);

    api.gates.single.completeError(const ApiException(500, 'boom'));
    await tester.pump();
    await tester.pump();

    expect(_error, findsOneWidget);
    expect(_retry, findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(_loading, findsNothing);
    expect(_empty, findsNothing);
    expect(find.text('No audits yet.'), findsNothing);
    expect(find.text('Best'), findsNothing);
    // The title and the main button stay.
    expect(find.text(node.label), findsWidgets);
    expect(find.byKey(const Key('node-sheet-open')), findsOneWidget);
    // Rebuilding does not ask again.
    await tester.pump(const Duration(seconds: 1));
    expect(api.asked.length, 1);

    await tester.tap(_retry);
    await tester.pump();
    expect(api.asked.length, 2);
    // The old error is gone while the new ask runs.
    expect(_error, findsNothing);
    expect(_loading, findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(api.asked.length, 2);

    api.gates.last.complete(await api.real(node.skillId!));
    await tester.pump();
    await tester.pump();
    expect(_loading, findsNothing);
    expect(_error, findsNothing);
    expect(_empty, findsOneWidget);
    expect(api.asked.length, 2);
  });

  testWidgets('two taps on Try again before a frame are one ask', (tester) async {
    final (api, tree) = await _world();
    await _pump(tester, api, tree, _skill(tree));
    api.gates.single.completeError(const ApiException(500, 'boom'));
    await tester.pump();
    await tester.pump();
    await tester.tap(_retry);
    await tester.tap(_retry, warnIfMissed: false);
    await tester.pump();
    expect(api.asked.length, 2);
    // It can be asked again after that one fails too.
    api.gates.last.completeError(const ApiException(500, 'boom'));
    await tester.pump();
    await tester.pump();
    await tester.tap(_retry);
    await tester.pump();
    expect(api.asked.length, 3);
  });

  testWidgets('a screen reader hears that it loads, and the error', (tester) async {
    final semantics = tester.ensureSemantics();
    final (api, tree) = await _world();
    await _pump(tester, api, tree, _skill(tree));
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    api.gates.single.completeError(const ApiException(500, 'boom'));
    await tester.pump();
    await tester.pump();
    final said = tester.getSemantics(find.descendant(of: _error, matching: find.byType(Text)).first);
    expect(said.flagsCollection.isLiveRegion, isTrue);
    expect(said.label, isNotEmpty);
    semantics.dispose();
  });

  testWidgets('empty: no finished audits says so, with best "—" and 0 attempts', (tester) async {
    final (api, tree) = await _world();
    final node = _skill(tree);
    await _pump(tester, api, tree, node);
    api.gates.single.complete(await api.real(node.skillId!));
    await tester.pump();
    await tester.pump();

    expect(find.text('No audits yet.'), findsOneWidget);
    expect(find.text('Best'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    expect(_loading, findsNothing);
  });

  testWidgets('empty with an audit still open says it is in progress, not "none"', (tester) async {
    final (api, tree) = await _world();
    final node = _skill(tree);
    await api.startAudit(node.skillId!);
    await _pump(tester, api, tree, node);
    api.gates.single.complete(await api.real(node.skillId!));
    await tester.pump();
    await tester.pump();

    expect(find.text('No audits yet.'), findsNothing);
    expect(_empty, findsOneWidget);
    expect((tester.widget<Text>(_empty)).data, 'In progress');
  });

  testWidgets('data: finished audits, best and attempts', (tester) async {
    final (api, tree0) = await _world();
    final first = _skill(tree0).skillId!;
    await passAudit(api, first);
    final course = (await api.listCourses()).single;
    final tree = LifeTree.build(
      goals: await api.listGoals(),
      maps: [await api.getCourseMap(course.id)],
      audits: await api.listAudits(),
      lessons: 0,
    );
    final node = tree.bySkill(first)!;
    await _pump(tester, api, tree, node);
    final overview = await api.real(first);
    api.gates.single.complete(overview);
    await tester.pump();
    await tester.pump();

    expect(_loading, findsNothing);
    expect(_error, findsNothing);
    expect(_empty, findsNothing);
    expect(find.byKey(Key('audit-row-${overview.audits.first.id}')), findsOneWidget);
    expect(find.text('Best'), findsOneWidget);
    expect(find.text('Attempts'), findsOneWidget);
  });

  testWidgets('another node never shows the previous one, and a late answer is dropped', (
    tester,
  ) async {
    final (api, tree0) = await _world();
    final a = _skill(tree0).skillId!;
    await passAudit(api, a);
    final course = (await api.listCourses()).single;
    final tree = LifeTree.build(
      goals: await api.listGoals(),
      maps: [await api.getCourseMap(course.id)],
      audits: await api.listAudits(),
      lessons: 0,
    );
    final nodeA = tree.bySkill(a)!;
    final nodeB = _skill(tree, other: true);
    final notifier = await _pump(tester, api, tree, nodeA);
    final overviewA = await api.real(a);

    api.gates.last.complete(overviewA);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(Key('audit-row-${overviewA.audits.first.id}')), findsOneWidget);

    notifier.value = nodeB;
    await tester.pump();
    // B asks for itself and shows loading, not A's rows.
    expect(api.asked, [a, nodeB.skillId]);
    expect(_loading, findsOneWidget);
    expect(find.byKey(Key('audit-row-${overviewA.audits.first.id}')), findsNothing);

    // Back to A, whose new ask is pending; B's late answer (for a sheet that
    // is gone) must change nothing.
    notifier.value = nodeA;
    await tester.pump();
    expect(api.asked.length, 3);
    api.gates[1].complete(await api.real(nodeB.skillId!));
    await tester.pump();
    await tester.pump();
    expect(_loading, findsOneWidget);
    expect(_empty, findsNothing);
  });

  testWidgets('an answer after the sheet is gone does nothing', (tester) async {
    final (api, tree) = await _world();
    final node = _skill(tree);
    await _pump(tester, api, tree, node);
    await tester.pumpWidget(const SizedBox());
    api.gates.single.complete(await api.real(node.skillId!));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('after an error, the retry\'s answer is what shows', (tester) async {
    final (api, tree) = await _world();
    final node = _skill(tree);
    await _pump(tester, api, tree, node);
    api.gates.first.completeError(const ApiException(500, 'x'));
    await tester.pump();
    await tester.pump();
    await tester.tap(_retry);
    await tester.pump();
    api.gates.last.complete(await api.real(node.skillId!));
    await tester.pump();
    await tester.pump();
    expect(_empty, findsOneWidget);
    expect(_error, findsNothing);
  });

  testWidgets('a node without a skill keeps its look: no history, no ask', (tester) async {
    final (api, tree) = await _world();
    const goal = LifeNode(key: 'c99', kind: LifeKind.course, label: 'Many roots', courseId: 1);
    await _pump(tester, api, tree, goal);
    expect(api.asked, isEmpty);
    expect(_loading, findsNothing);
  });
}
