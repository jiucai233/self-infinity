// With the OS's "reduce motion" / "remove animations" on, nothing slides or
// fades between scenes (either way), and the mascot and the loops stand still.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:self_infinity/api/fake_api.dart';
import 'package:self_infinity/app/app.dart';
import 'package:self_infinity/app/app_state.dart';
import 'package:self_infinity/app/router.dart';
import 'package:self_infinity/features/audit/celebration_card.dart';
import 'package:self_infinity/features/chat/home_scene.dart';
import 'package:self_infinity/features/life/life_scene.dart';
import 'package:self_infinity/features/skill/node_card.dart';
import 'package:self_infinity/testing/fake_file_picker.dart';
import 'package:self_infinity/testing/fake_voice.dart';
import 'package:self_infinity/testing/test_app.dart';
import 'package:self_infinity/widgets/widgets.dart';

import 'support/scene_helpers.dart';

Future<void> _pumpApp(WidgetTester tester, {required bool reduce}) async {
  // The tests' default is "no animations": these must run with them on.
  Avatar.animationsEnabled = true;
  addTearDown(() => Avatar.animationsEnabled = false);
  tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
    disableAnimations: reduce,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  tester.view.physicalSize = wideScreen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FakeApiClient api = await seededFakeApi();
  await tester.pumpWidget(
    SelfInfinityApp(
      api: api,
      appState: AppState(),
      voice: FakeVoiceService(),
      filePicker: FakeFilePicker(),
    ),
  );
  // Settle what is allowed to run (the first frames), a few at a time: with
  // motion on, the mascot loops for ever.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

BuildContext _routerContext(WidgetTester tester) => tester.element(find.byType(Scaffold).first);

/// The transitions a scene sits in: its fades and slides, as they are now.
({double opacity, Offset offset}) _transitionOf(WidgetTester tester, Type scene) {
  var opacity = 1.0;
  var offset = Offset.zero;
  for (final f in tester.widgetList<FadeTransition>(
    find.ancestor(of: find.byType(scene), matching: find.byType(FadeTransition)),
  )) {
    opacity *= f.opacity.value;
  }
  for (final s in tester.widgetList<SlideTransition>(
    find.ancestor(of: find.byType(scene), matching: find.byType(SlideTransition)),
  )) {
    offset += s.position.value;
  }
  return (opacity: opacity, offset: offset);
}

/// Goes to [location]; the router needs one frame to hand over the page, the
/// next builds it.
Future<void> _go(WidgetTester tester, String location) async {
  _routerContext(tester).go(location);
  await tester.pump();
  await tester.pump();
}

void main() {
  for (final forward in [true, false]) {
    final way = forward ? 'forwards' : 'backwards';

    testWidgets('reduce motion on: a scene change $way is instant, nothing runs', (tester) async {
      await _pumpApp(tester, reduce: true);
      if (!forward) await _go(tester, AppRoutes.life);
      final target = forward ? LifeScene : HomeScene;
      await _go(tester, forward ? AppRoutes.life : AppRoutes.home);
      expect(find.byType(target), findsOneWidget);
      final t = _transitionOf(tester, target);
      expect(t.opacity, 1);
      expect(t.offset, Offset.zero);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduce motion off: a scene change $way fades and slides', (tester) async {
      await _pumpApp(tester, reduce: false);
      if (!forward) {
        await _go(tester, AppRoutes.life);
        await tester.pump(const Duration(milliseconds: 500));
      }
      final target = forward ? LifeScene : HomeScene;
      await _go(tester, forward ? AppRoutes.life : AppRoutes.home);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(target), findsOneWidget);
      final t = _transitionOf(tester, target);
      expect(t.opacity, lessThan(1));
      expect(t.offset.dy, forward ? greaterThan(0) : lessThan(0));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_transitionOf(tester, target).opacity, 1);
      expect(_transitionOf(tester, target).offset, Offset.zero);
    });
  }

  testWidgets('reduce motion on: nothing on the home stage loops', (tester) async {
    await _pumpApp(tester, reduce: true);
    expect(find.byType(HomeScene), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduce motion off: the home stage has something running (the test can tell)', (
    tester,
  ) async {
    await _pumpApp(tester, reduce: false);
    expect(find.byType(HomeScene), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
  });

  // The loops, on their own, under a MediaQuery that says "remove animations".
  for (final (name, make) in <(String, Widget Function())>[
    ('the mascot', () => const Avatar(agent: 'auditor', size: 120)),
    ('the thinking shimmer', () => const ThinkingShimmer(width: 120)),
    ('the voice wave', () => const VoiceWave(level: 0.5, active: true)),
  ]) {
    for (final reduce in [true, false]) {
      testWidgets('$name ${reduce ? 'stands still' : 'loops'} when reduce motion is $reduce', (
        tester,
      ) async {
        Avatar.animationsEnabled = true;
        addTearDown(() => Avatar.animationsEnabled = false);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(child: make()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.hasRunningAnimations, !reduce);
      });
    }
  }

  void setting(WidgetTester tester, FakeAccessibilityFeatures features) {
    Avatar.animationsEnabled = true;
    addTearDown(() => Avatar.animationsEnabled = false);
    tester.platformDispatcher.accessibilityFeaturesTestValue = features;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  const on = FakeAccessibilityFeatures(disableAnimations: true);
  const off = FakeAccessibilityFeatures();

  group("iOS's own setting", () {
    testWidgets('counts like the others, and is followed while the app runs', (tester) async {
      setting(tester, const FakeAccessibilityFeatures(reduceMotion: true));
      bool? seen;
      await tester.pumpWidget(
        ReduceMotionScope(
          child: Builder(
            builder: (context) {
              seen = systemReducesMotion(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen, isTrue);
      tester.platformDispatcher.accessibilityFeaturesTestValue = off;
      await tester.pump();
      expect(seen, isFalse);
      tester.platformDispatcher.accessibilityFeaturesTestValue = on;
      await tester.pump();
      expect(seen, isTrue);
    });

    testWidgets('reaches the whole app', (tester) async {
      await _pumpApp(tester, reduce: false);
      expect(tester.hasRunningAnimations, isTrue);
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        reduceMotion: true,
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('the celebration card', () {
    Future<void> show(WidgetTester tester) => tester.pumpWidget(
      buildTestApp(
        child: CelebrationCard(
          score: 88,
          animate: true, // buildTestApp turns the app's own switch off
          xp: 20,
          onClose: () {},
          onContinue: () {},
          onOpenSkill: (_) {},
        ),
      ),
    );
    double opacity(WidgetTester tester) => tester
        .widget<Opacity>(
          find.descendant(of: find.byType(CelebrationCard), matching: find.byType(Opacity)).first,
        )
        .opacity;

    testWidgets('is all there at once under reduce motion, and stays when it is turned off', (
      tester,
    ) async {
      setting(tester, on);
      await show(tester);
      await tester.pump();
      expect(opacity(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
      tester.platformDispatcher.accessibilityFeaturesTestValue = off;
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(opacity(tester), 1);
    });

    testWidgets('pops in without it', (tester) async {
      setting(tester, off);
      await show(tester);
      await tester.pump(const Duration(milliseconds: 40));
      expect(opacity(tester), lessThan(1));
      await tester.pump(const Duration(seconds: 2));
      expect(opacity(tester), 1);
    });
  });

  for (final (name, features) in [('on', on), ('off', off)]) {
    testWidgets("a node's details open and close with no error, reduce motion $name", (tester) async {
      setting(tester, features);
      final api = await seededFakeApi();
      final overview = await api.getSkillOverview(6);
      await tester.pumpWidget(
        buildTestApp(
          child: SingleChildScrollView(
            child: SkillNodeBlock(overview: overview, line: 'x', onLearn: () {}),
          ),
        ),
      );
      final closed = tester.getSize(find.byType(AnimatedSize)).height;
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(const Key('skill-details')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(tester.takeException(), isNull);
        final soon = tester.getSize(find.byType(AnimatedSize)).height;
        await tester.pump(const Duration(milliseconds: 400));
        final after = tester.getSize(find.byType(AnimatedSize)).height;
        expect(tester.takeException(), isNull);
        expect(after, i == 0 ? greaterThan(closed) : closed);
        expect(soon, features == on ? after : isNot(after)); // at once, or still on its way
      }
    });
  }

  testWidgets('the home sky turns again once reduce motion is turned off', (tester) async {
    await _pumpApp(tester, reduce: true);
    expect(tester.hasRunningAnimations, isFalse);
    tester.platformDispatcher.accessibilityFeaturesTestValue = off;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final sky = tester.state<LifeConstellationState>(find.byType(LifeConstellation));
    var frames = 0;
    sky.frames.addListener(() => frames++);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(frames, greaterThan(0));
    // And once more: stopped by the setting, not only never started.
    tester.platformDispatcher.accessibilityFeaturesTestValue = on;
    await tester.pump();
    tester.platformDispatcher.accessibilityFeaturesTestValue = off;
    await tester.pump();
    frames = 0;
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(frames, greaterThan(0));
  });
}
