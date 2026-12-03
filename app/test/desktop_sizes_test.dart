// A desktop with a mouse keeps the sizes it was drawn with: the 48 px targets
// are for fingers. In a file of its own: the app's theme is made once, for the
// platform it first runs on.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_infinity/app/app.dart';
import 'package:self_infinity/app/app_state.dart';
import 'package:self_infinity/testing/fake_file_picker.dart';
import 'package:self_infinity/testing/fake_voice.dart';
import 'package:self_infinity/testing/test_app.dart';
import 'package:self_infinity/widgets/avatar.dart';

import 'support/scene_helpers.dart';

void main() {
  for (final (location, sizes) in [
    ('/', {'send': const Size(36, 36)}),
    ('/skill/6', {'skill-menu': const Size(32, 32)}),
    ('/audit/1', {'replay-menu': const Size(28, 28)}),
  ]) {
    testWidgets('$location keeps its sizes', (tester) async {
      Avatar.animationsEnabled = false;
      tester.view.physicalSize = wideScreen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = await seededFakeApi();
      await failAudit(api, 6);
      await tester.pumpWidget(
        SelfInfinityApp(
          api: api,
          appState: AppState(),
          voice: FakeVoiceService(),
          filePicker: FakeFilePicker(),
          initialLocation: location,
        ),
      );
      await tester.pumpAndSettle();
      for (final MapEntry(:key, value: size) in sizes.entries) {
        final button = find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byType(IconButton),
          matchRoot: true,
        );
        final at = button.evaluate().isEmpty ? find.byKey(Key(key)) : button;
        expect(tester.getSize(at), size, reason: key);
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows}));
  }
}
