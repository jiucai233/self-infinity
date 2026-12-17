// Accessibility of the phone's main flow: touch targets of 48 x 48, a label on
// every tappable thing, text contrast of 4.5:1, and no overflow at 200% text.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_infinity/api/fake_api.dart';
import 'package:self_infinity/api/life_tree.dart';
import 'package:self_infinity/api/models.dart';
import 'package:self_infinity/app/app.dart';
import 'package:self_infinity/app/app_state.dart';
import 'package:self_infinity/app/panel_layout.dart';
import 'package:self_infinity/features/audit/celebration_card.dart';
import 'package:self_infinity/features/audit/verdict_card.dart';
import 'package:self_infinity/features/auth/landing_page.dart';
import 'package:self_infinity/features/map/node_sheet.dart';
import 'package:self_infinity/l10n/app_language.dart';
import 'package:self_infinity/l10n/l10n.dart';
import 'package:self_infinity/testing/fake_auth.dart';
import 'package:self_infinity/testing/fake_file_picker.dart';
import 'package:self_infinity/testing/fake_voice.dart';
import 'package:self_infinity/testing/test_app.dart';
import 'package:self_infinity/upload/file_picker_service.dart';
import 'package:self_infinity/widgets/avatar.dart';
import 'package:self_infinity/widgets/life_constellation.dart';

const _sizes = {'360x780': Size(360, 780), '412x915': Size(412, 915)};

Future<FakeApiClient> _seed() async {
  final api = FakeApiClient(latency: Duration.zero);
  await api.generateCourse(const GenerateRequest(topic: 'math'));
  await passAudit(api, 6);
  await passAudit(api, 7);
  final failed = await failAudit(api, 5);
  await api.submitReflection(failed.sessionId, 'I just memorized the quadratic formula');
  await api.sendChat('What should I do today?');
  return api;
}

class _Scene {
  const _Scene(this.name, this.location, {this.act, this.auth = false, this.skip = const {}});
  final String name;
  final String location;
  final Future<void> Function(WidgetTester t)? act;
  final bool auth;

  /// Checks that cannot be asserted on this screen, with the reason (shown by
  /// the test as a printed note, never silent).
  final Map<String, String> skip;
}

Future<void> _pump(
  WidgetTester tester,
  _Scene scene,
  Size size, {
  double textScale = 1,
  bool full = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Avatar.animationsEnabled = false;
  final api = await _seed();
  if (full) {
    // What an account in use has: rules, main quests, a lasting fact.
    await api.updateProfile(rules: ['No phone in bed.', 'One audit a day.']);
    await api.createGoal('Pass the exam');
    await api.addLifeFact('Night shifts in December');
  }
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: SelfInfinityApp(
        api: api,
        appState: AppState(),
        auth: scene.auth ? FakeAuthService() : null,
        voice: FakeVoiceService(),
        filePicker: FakeFilePicker()
          ..next = PickedFile(name: 'Notes.txt', bytes: utf8.encode('Probability')),
        initialLocation: scene.location,
        locale: LocaleController(AppLanguage.en),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  if (scene.act != null) await scene.act!(tester);
}

SemanticsNode _semanticsRoot(WidgetTester tester) =>
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;

final _scenes = [
  const _Scene('home', '/'),
  _Scene(
    'home, after a message',
    '/',
    act: (t) async {
      await t.enterText(find.byKey(const Key('stage-input')), 'Hello there');
      await t.pump();
      await t.tap(find.byKey(const Key('send')));
      await t.pumpAndSettle();
    },
  ),
  const _Scene('life tree map', '/map'),
  _Scene(
    'life tree node sheet',
    '/map',
    act: (t) async {
      // Through the board itself: at 200% a card lies over the point.
      final sky = t.widget<LifeConstellation>(find.byType(LifeConstellation));
      sky.onSelect!(sky.tree.byKey('s5')!);
      await t.pumpAndSettle();
      expect(find.byType(NodeSheet), findsOneWidget);
    },
  ),
  _Scene(
    'life tree outline',
    '/map',
    skip: {
      // The outline is a zoomable, pannable graph (InteractiveViewer, scaled
      // 0.3 to 2.5, rows 44 apart before scaling): a row's size on screen is
      // the zoom's, so 48 x 48 is not a property the screen has.
      'tap targets': 'outline graph rows are scaled by the zoom',
    },
    act: (t) async {
      await t.tap(find.byKey(const Key('view-outline')));
      await t.pumpAndSettle();
    },
  ),
  const _Scene('skill page', '/skill/5'),
  const _Scene('audit', '/skill/9/audit'),
  const _Scene('me page', '/me'),
  const _Scene('life page', '/life'),
  const _Scene(
    'sign in',
    '/',
    auth: true,
  ),
  _Scene(
    'sign in form',
    '/',
    auth: true,
    act: (t) async {
      // Not by a tap: at 200% the button is off the screen.
      t.widget<LandingPage>(find.byType(LandingPage)).onSignIn();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('auth-submit')), findsOneWidget);
    },
  ),
];

void main() {
  setUpAll(() => PanelLayout.leftStartsFolded = true);
  tearDownAll(() => PanelLayout.leftStartsFolded = false);

  for (final size in _sizes.entries) {
    for (final scene in _scenes) {
      final tag = '${scene.name} at ${size.key}';
      testWidgets('tap targets: $tag', skip: scene.skip.containsKey('tap targets'), (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, scene, size.value);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        handle.dispose();
      });
      testWidgets('labels: $tag', skip: scene.skip.containsKey('labels'), (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, scene, size.value);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
      testWidgets('contrast: $tag', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, scene, size.value);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  }

  // Flutter's rule leaves out whatever touches the edge of a scroll area, which is
  // every full-width row. Here the screen is tall enough for nothing to scroll, and
  // every tappable thing counts.
  final tall = [
    const _Scene('me page', '/me'),
    const _Scene('skill page', '/skill/6'),
    _Scene(
      'skill page, details',
      '/skill/6',
      act: (t) async {
        await t.tap(find.byKey(const Key('skill-details')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('skill-details-body')), findsOneWidget);
      },
    ),
    const _Scene('life page', '/life'),
    const _Scene('replay', '/audit/1'),
    _Scene(
      'home with a file',
      '/',
      act: (t) async {
        await t.tap(find.byKey(const Key('upload')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('attachment-remove-1')), findsOneWidget);
      },
    ),
  ];
  for (final scene in tall) {
    testWidgets('every target is 48: ${scene.name}', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, scene, const Size(360, 3000), full: true);
      final small = <String>[];
      void walk(SemanticsNode node) {
        final data = node.getSemanticsData();
        if (!node.isMergedIntoParent &&
            !data.flagsCollection.isHidden &&
            (data.hasAction(SemanticsAction.tap) || data.hasAction(SemanticsAction.longPress))) {
          final size = node.rect.size;
          if (size.width < 48 - 0.01 || size.height < 48 - 0.01) {
            small.add('"${data.label}${data.value} ${data.tooltip}" $size');
          }
        }
        node.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      walk(_semanticsRoot(tester));
      expect(small, isEmpty, reason: small.join('\n'));
      handle.dispose();
    });
  }

  // Buttons the scenes above do not reach, each by its own size.
  void expect48(WidgetTester tester, Finder finder) {
    final size = tester.getSize(finder.first);
    expect(size.width, greaterThanOrEqualTo(48), reason: '$finder');
    expect(size.height, greaterThanOrEqualTo(48), reason: '$finder');
  }

  Finder key(String k) => find.byKey(Key(k));

  testWidgets('48: removing a rule, sending, the menu of a replay', (tester) async {
    await _pump(tester, const _Scene('me', '/me'), const Size(360, 3000), full: true);
    expect48(tester, key('rule-remove-0'));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const _Scene('home', '/'), _sizes['360x780']!);
    await tester.enterText(key('stage-input'), 'Hello');
    await tester.pump();
    expect48(tester, key('send'));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const _Scene('replay of a miss', '/audit/3'), const Size(360, 3000));
    expect48(tester, key('replay-menu'));
  });

  testWidgets('48: an old audit under Details, the quest of a course', (tester) async {
    await _pump(tester, const _Scene('node', '/skill/6'), const Size(360, 3000));
    await tester.tap(key('skill-details'));
    await tester.pumpAndSettle();
    expect48(tester, key('audit-row-1'));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const _Scene('map', '/map'), const Size(360, 1600), full: true);
    final sky = tester.widget<LifeConstellation>(find.byType(LifeConstellation));
    sky.onSelect!(sky.tree.nodes.firstWhere((n) => n.kind == LifeKind.course));
    await tester.pumpAndSettle();
    expect48(tester, key('course-goal-menu'));
  });

  testWidgets('48: the verdict, the celebration', (tester) async {
    const verdict = VerdictResult(passed: false, score: 40, gaps: ['Why it holds.']);
    await tester.pumpWidget(
      buildTestApp(
        child: SingleChildScrollView(child: VerdictCard(verdict: verdict, onBack: () {}, onTooHard: () {})),
      ),
    );
    expect48(tester, key('verdict-more'));
    await tester.pumpWidget(
      buildTestApp(
        child: CelebrationCard(
          score: 88,
          unlocked: const [UnlockedNode(id: 7, title: 'Next')],
          onClose: () {},
          onContinue: () {},
          onOpenSkill: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect48(tester, key('unlocked-7'));
  });

  // The audit scene above does not reach a verdict; its card, with the AI
  // notice at the bottom, on a phone at 200% in each language.
  for (final language in AppLanguage.values) {
    testWidgets('200% text, no overflow, contrast: the verdict card in ${language.name}', (tester) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = _sizes['360x780']!;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const verdict = VerdictResult(
        passed: false,
        score: 40,
        comment: 'Say why it holds.',
        gaps: ['Why it holds.', 'Where it starts.', 'What it is not.'],
      );
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: _sizes['360x780']!, textScaler: const TextScaler.linear(2)),
          child: buildTestApp(
            language: language,
            child: SingleChildScrollView(
              child: VerdictCard(verdict: verdict, onBack: () {}, onLesson: () {}, onDetails: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(key('verdict-ai-notice'), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }

  testWidgets('a long pass on a phone still shows its buttons', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      buildTestApp(
        child: Center(
          child: CelebrationCard(
            score: 88,
            stars: 2,
            xp: 48,
            levelBefore: 1,
            levelAfter: 2,
            scores: const [45, 62, 88],
            firstAnswer: 'It is a line. ' * 8,
            thisAnswer: 'It has a slope and a start. ' * 8,
            identity: 'I am the type of person who explains it before I memorize it.',
            unlocked: const [UnlockedNode(id: 7, title: 'Next')],
            onClose: () {},
            onContinue: () {},
            onOpenSkill: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final card = tester.getRect(key('celebration-card'));
    for (final k in ['celebration-close', 'celebration-continue']) {
      expect(card.contains(tester.getRect(key(k)).bottomCenter), isTrue, reason: k);
      expect(key(k).hitTestable(), findsOneWidget, reason: k);
    }
  });

  testWidgets('48: the links of the front page menu', (tester) async {
    await _pump(tester, const _Scene('sign in', '/', auth: true), _sizes['360x780']!);
    await tester.tap(key('landing-menu'));
    await tester.pumpAndSettle();
    final links = find.descendant(
      of: key('landing-mobile-menu'),
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_HoverText'),
    );
    expect(links, findsAtLeastNWidgets(4));
    for (var i = 0; i < links.evaluate().length; i++) {
      expect(tester.getSize(links.at(i)).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('a file can be taken back by name of the action', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, tall.last, _sizes['360x780']!);
    final removing = tester.getSemantics(key('attachment-remove-1')).getSemanticsData();
    expect(removing.label, 'Delete');
    handle.dispose();
  });

  for (final size in _sizes.entries) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the zoom bar covers nothing, ${size.key} x$scale', (tester) async {
        await _pump(tester, const _Scene('home', '/'), size.value, textScale: scale);
        if (find.byKey(const Key('night-zoom')).evaluate().isEmpty) {
          expect(scale, 2.0); // no room for it on this panel; two fingers zoom
          return;
        }
        final bar = tester.getRect(find.byKey(const Key('night-zoom')));
        for (final key in ['greeting-bubble', 'night-legend-toggle', 'orb-picks']) {
          final other = tester.getRect(find.byKey(Key(key)));
          expect(bar.overlaps(other), isFalse, reason: '$key $other, zoom bar $bar');
        }
        // `+` is above `-`.
        expect(
          tester.getCenter(find.byKey(const Key('zoom-in'))).dy,
          lessThan(tester.getCenter(find.byKey(const Key('zoom-out'))).dy),
        );
      });
    }
  }

  testWidgets('a mark stands level with the text of its row', (tester) async {
    await _pump(tester, const _Scene('me', '/me'), const Size(360, 3000), full: true);
    final flag = find.byIcon(Icons.flag_outlined).first;
    final title = find.text('Pass the exam').first;
    expect(tester.getCenter(flag).dy, closeTo(tester.getCenter(title).dy, 2));
  });

  for (final key in ['view-outline', 'view-constellation']) {
    testWidgets('a finger anywhere in the 48 of $key switches the view', (tester) async {
      for (final dy in [1.0, 24.0, 47.0]) {
        await _pump(tester, const _Scene('map', '/map'), _sizes['360x780']!);
        if (key == 'view-constellation') {
          await tester.tap(find.byKey(const Key('view-outline')));
          await tester.pumpAndSettle();
        }
        final box = tester.getRect(find.byKey(Key(key)));
        expect(box.height, greaterThanOrEqualTo(48));
        await tester.tapAt(box.topCenter + Offset(0, dy));
        await tester.pumpAndSettle();
        expect(
          find.byType(LifeConstellation),
          key == 'view-outline' ? findsNothing : findsOneWidget,
          reason: 'at $dy',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('the life tree is a picture for a screen reader, not a button', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const _Scene('map', '/map'), _sizes['360x780']!);
    final picture = find.bySemanticsLabel(RegExp('^Your life tree, as a picture'));
    expect(picture, findsOneWidget);
    expect(tester.getSemantics(picture).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('with the sign-in form open, a screen reader is only in the form', (tester) async {
    final handle = tester.ensureSemantics();
    final form = _scenes.firstWhere((s) => s.name == 'sign in form');
    await _pump(tester, const _Scene('sign in', '/', auth: true), _sizes['360x780']!);
    // What is read, in the tree itself (a finder may see a node that is gone).
    List<String> read() {
      final said = <String>[];
      void walk(SemanticsNode node) {
        final data = node.getSemanticsData();
        said.add(data.label.isEmpty ? data.tooltip : data.label);
        node.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      walk(_semanticsRoot(tester));
      return said;
    }

    expect(read(), contains('Get started'));
    await form.act!(tester);
    expect(read(), isNot(contains('Get started')));
    expect(read().where((t) => t == 'Close'), hasLength(1)); // the form's own, not the scrim
    expect(read(), contains('Welcome back'));
    // And it is all there again once the form closes.
    await tester.tap(find.byKey(const Key('auth-close')));
    await tester.pumpAndSettle();
    expect(read(), contains('Get started'));
    handle.dispose();
  });

  for (final scene in _scenes) {
    testWidgets('200% text, no overflow: ${scene.name}', skip: scene.skip.containsKey('200%'), (
      tester,
    ) async {
      await _pump(tester, scene, _sizes['360x780']!, textScale: 2);
      // The text of the error, so a failure says which widget overflowed.
      final error = tester.takeException();
      if (error is FlutterError) debugPrint(error.toStringDeep(minLevel: DiagnosticLevel.hidden));
      expect(
        error is FlutterError
            ? error.toStringDeep(minLevel: DiagnosticLevel.hidden)
            : '${error ?? ''}',
        isEmpty,
      );
    });
  }
}
