// The course's one dark pattern (pre-checked choice): it opens only from the
// ◎ menu, is labelled as an example, sits above the honest version, and saves
// or sends nothing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_infinity/api/fake_api.dart';
import 'package:self_infinity/features/chat/home_scene.dart';
import 'package:self_infinity/features/stage/dark_pattern_scene.dart';
import 'package:self_infinity/l10n/l10n.dart';
import 'package:self_infinity/theme/app_theme.dart';

import '../support/scene_helpers.dart';

Finder key(String k) => find.byKey(Key(k));

bool? checked(WidgetTester tester, String id) =>
    tester.widget<Checkbox>(key('dark-pattern-$id-box')).value;

/// The page alone, with no API anywhere above it: it has nothing to call.
Future<void> pumpPage(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const DarkPatternScene(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no real screen shows it: it opens only from the ◎ menu', (tester) async {
    await pumpScene(tester, const HomeScene(), api: FakeApiClient(latency: Duration.zero));
    expect(key('dark-pattern-dark'), findsNothing);

    await tester.tap(key('settings-button'));
    await tester.pumpAndSettle();
    await tester.tap(key('settings-dark-pattern'));
    await tester.pumpAndSettle();

    expect(key('dark-pattern'), findsOneWidget);
    expect(key('dark-pattern-dark'), findsOneWidget);
    expect(key('dark-pattern-honest'), findsOneWidget);
  });

  testWidgets('the example starts checked and is labelled; the honest version starts empty', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(checked(tester, 'dark'), isTrue);
    expect(checked(tester, 'honest'), isFalse);
    expect(
      find.descendant(of: key('dark-pattern-dark'), matching: find.text('Dark pattern example')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: key('dark-pattern-honest'), matching: find.text('Honest version')),
      findsOneWidget,
    );
  });

  testWidgets('Continue on the example counts as agreeing; on the honest one only a tick does', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(key('dark-pattern-dark-continue'));
    await tester.pump();
    expect(
      find.descendant(
        of: key('dark-pattern-dark-result'),
        matching: find.textContaining('counts as agreeing'),
        matchRoot: true,
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(key('dark-pattern-honest-continue'));
    await tester.tap(key('dark-pattern-honest-continue'));
    await tester.pump();
    expect(
      find.descendant(
        of: key('dark-pattern-honest-result'),
        matching: find.textContaining('did not agree'),
        matchRoot: true,
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(key('dark-pattern-honest-box'));
    await tester.tap(key('dark-pattern-honest-box'));
    await tester.ensureVisible(key('dark-pattern-honest-continue'));
    await tester.tap(key('dark-pattern-honest-continue'));
    await tester.pump();
    expect(checked(tester, 'honest'), isTrue);
    expect(
      find.descendant(
        of: key('dark-pattern-honest-result'),
        matching: find.textContaining('counts as agreeing'),
        matchRoot: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('the honest terms are body size; the example whispers them smaller', (tester) async {
    await pumpPage(tester);
    double size(String id, String text) => tester
        .widget<Text>(
          find.descendant(of: key('dark-pattern-$id'), matching: find.textContaining(text)),
        )
        .style!
        .fontSize!;
    expect(size('dark', 'partners'), lessThan(size('honest', 'improve the Auditor')));
  });

  for (final locale in const [Locale('ko'), Locale('zh'), Locale('en')]) {
    testWidgets('fits a phone at 200% text in ${locale.languageCode}', (tester) async {
      await pumpPage(tester, locale: locale, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
