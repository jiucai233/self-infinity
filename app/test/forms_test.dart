// The three forms that check what was typed (Form + TextFormField + validator):
// sign in / sign up, the new password, and a node's name. A wrong value says
// why under its own field and calls nothing; fixing it clears the message; a
// good one goes through.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_infinity/api/fake_api.dart';
import 'package:self_infinity/app/app.dart';
import 'package:self_infinity/app/app_state.dart';
import 'package:self_infinity/auth/auth_service.dart';
import 'package:self_infinity/features/auth/landing_page.dart';
import 'package:self_infinity/features/auth/set_password_scene.dart';
import 'package:self_infinity/features/skill/edit_node.dart';
import 'package:self_infinity/testing/fake_auth.dart';
import 'package:self_infinity/testing/fake_file_picker.dart';
import 'package:self_infinity/testing/fake_voice.dart';
import 'package:self_infinity/widgets/widgets.dart';

import 'support/scene_helpers.dart';

/// A fake that writes down what the forms asked of it.
class _Recording extends FakeAuthService {
  _Recording({super.accounts, super.confirmEmail});

  final List<String> calls = [];

  /// Set: every call waits for it.
  Completer<void>? gate;

  /// What saving a new password answers, when it fails.
  String? saveError;

  @override
  Future<AuthResult> signIn(String email, String password) async {
    calls.add('signIn');
    await gate?.future;
    return super.signIn(email, password);
  }

  @override
  Future<AuthResult> signUp(String email, String password) async {
    calls.add('signUp');
    await gate?.future;
    return super.signUp(email, password);
  }

  @override
  Future<AuthResult> updatePassword(String password) async {
    calls.add('updatePassword');
    await gate?.future;
    if (saveError case final e?) return AuthResult(error: e);
    return super.updatePassword(password);
  }
}

Finder key(String k) => find.byKey(Key(k));

/// The error text a field shows under itself.
Finder errorUnder(String fieldKey, String message) => find.descendant(
  of: key(fieldKey),
  matching: find.text(message),
);

Future<void> enter(WidgetTester tester, String k, String text) async {
  await tester.enterText(key(k), text);
  await tester.pump();
}

Future<void> tapKey(WidgetTester tester, String k) async {
  await tester.tap(key(k));
  await tester.pumpAndSettle();
}

Future<void> openSignIn(WidgetTester tester, AuthService auth, {Size size = wideScreen}) async {
  Avatar.animationsEnabled = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SelfInfinityApp(
      api: FakeApiClient(latency: Duration.zero),
      appState: AppState(),
      auth: auth,
      voice: FakeVoiceService(),
      filePicker: FakeFilePicker(),
      tour: false,
    ),
  );
  await tester.pumpAndSettle();
  tester.widget<LandingPage>(find.byType(LandingPage)).onSignIn();
  await tester.pumpAndSettle();
}

const _badEmail = 'Enter a valid email address.';
const _noPassword = 'Enter your password.';
const _short = 'Use at least 6 characters for your password.';
const _noName = 'Give it a name.';

void main() {
  group('AuthService per-field rules', () {
    testWidgets('validate is the two fields in a row', (tester) async {
      await pumpScene(tester, const SizedBox(), api: FakeApiClient(latency: Duration.zero));
      expect(AuthService.validateEmail('a@b.co'), isNull);
      expect(AuthService.validateEmail(' @b'), _badEmail);
      expect(AuthService.validateEmail(null), _badEmail);
      expect(AuthService.validatePassword('abc'), isNull);
      expect(AuthService.validatePassword('abc', newPassword: true), _short);
      expect(AuthService.validatePassword(''), _noPassword);
      expect(AuthService.validate('bad', ''), _badEmail);
      expect(AuthService.validate('a@b.co', ''), _noPassword);
      expect(AuthService.validate('a@b.co', '123', newPassword: true), _short);
      expect(AuthService.validate('a@b.co', '123'), isNull);
    });
  });

  group('sign in', () {
    testWidgets('each wrong field says why under itself and calls nothing; fixing clears it', (
      tester,
    ) async {
      final auth = _Recording(accounts: {'me@x.io': 'secret1'});
      await openSignIn(tester, auth);

      // Nothing shouts before the first submit.
      await enter(tester, 'auth-email', 'nope');
      expect(find.text(_badEmail), findsNothing);

      await tapKey(tester, 'auth-submit');
      expect(errorUnder('auth-email', _badEmail), findsOneWidget);
      expect(errorUnder('auth-password', _noPassword), findsOneWidget);
      expect(auth.calls, isEmpty);

      await enter(tester, 'auth-email', 'me@x.io');
      expect(find.text(_badEmail), findsNothing);
      expect(errorUnder('auth-password', _noPassword), findsOneWidget);
      await enter(tester, 'auth-password', 'secret1');
      expect(find.text(_noPassword), findsNothing);
      expect(auth.calls, isEmpty);

      await tapKey(tester, 'auth-submit');
      expect(auth.calls, ['signIn']);
      expect(auth.signedIn, isTrue);
    });

    testWidgets('sign in takes a short password; sign up does not, and says so under it', (
      tester,
    ) async {
      final auth = _Recording(accounts: {'me@x.io': '123'});
      await openSignIn(tester, auth);
      await enter(tester, 'auth-email', 'me@x.io');
      await enter(tester, 'auth-password', '123');
      await tapKey(tester, 'auth-submit');
      expect(auth.calls, ['signIn']);
      expect(auth.signedIn, isTrue);

      final other = _Recording();
      await tester.pumpWidget(const SizedBox());
      await openSignIn(tester, other);
      await tapKey(tester, 'auth-switch');
      await enter(tester, 'auth-email', 'new@x.io');
      await enter(tester, 'auth-password', '123');
      await tapKey(tester, 'auth-submit');
      expect(errorUnder('auth-password', _short), findsOneWidget);
      expect(find.text(_badEmail), findsNothing);
      expect(other.calls, isEmpty);

      await enter(tester, 'auth-password', '123456');
      expect(find.text(_short), findsNothing);
      await tapKey(tester, 'auth-submit');
      expect(other.calls, ['signUp']);
    });

    testWidgets('a server error still shows in its own place, not under a field', (tester) async {
      final auth = _Recording(accounts: {'me@x.io': 'right-one'});
      await openSignIn(tester, auth);
      await enter(tester, 'auth-email', 'me@x.io');
      await enter(tester, 'auth-password', 'wrong-one');
      await tapKey(tester, 'auth-submit');
      expect(tester.widget<Text>(key('auth-error')).data, 'Wrong email or password.');
      expect(auth.calls, ['signIn']);
    });
  });

  group('sign in, the corners', () {
    /// How many of the two field errors show.
    int errors() =>
        find.text(_badEmail).evaluate().length + find.text(_noPassword).evaluate().length;

    Future<void> fixBoth(WidgetTester tester) async {
      await enter(tester, 'auth-email', 'me@x.io');
      await enter(tester, 'auth-password', 'secret1');
    }

    testWidgets('while it asks, taps and Enter do not ask again', (tester) async {
      final auth = _Recording(accounts: {'me@x.io': 'secret1'})..gate = Completer<void>();
      await openSignIn(tester, auth);
      await fixBoth(tester);
      await tester.tap(key('auth-submit'));
      await tester.tap(key('auth-submit'));
      await tester.showKeyboard(key('auth-password'));
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(tester.widget<FilledButton>(key('auth-submit')).onPressed, isNull);
      expect(auth.calls, ['signIn']);
      auth.gate!.complete();
      await tester.pumpAndSettle();
      expect(auth.signedIn, isTrue);
    });

    testWidgets('Enter goes from the email to the password, then submits', (tester) async {
      final auth = _Recording(accounts: {'me@x.io': 'secret1'});
      await openSignIn(tester, auth);
      await fixBoth(tester);
      await tester.showKeyboard(key('auth-email'));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(auth.calls, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(auth.calls, ['signIn']);
    });

    testWidgets('a bad email link starts the form over: old errors do not stay', (tester) async {
      final auth = _Recording();
      await openSignIn(tester, auth);
      await tapKey(tester, 'auth-submit');
      expect(errors(), 2);
      auth.failLink('That link has expired.');
      await tester.pumpAndSettle();
      expect(errors(), 0);
      expect(tester.widget<Text>(key('auth-error')).data, 'That link has expired.');
      await fixBoth(tester);
      expect(errors(), 0);
    });

    testWidgets('there and back inside the fade: no old errors, and the password takes keys', (
      tester,
    ) async {
      final auth = _Recording(accounts: {'me@x.io': 'secret1'});
      await openSignIn(tester, auth);
      await tapKey(tester, 'auth-submit');
      await tester.tap(key('auth-switch'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(key('auth-switch').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(key('auth-title')).data, 'Welcome back');
      expect(errors(), 0);
      await fixBoth(tester);
      await tester.tap(key('auth-password'));
      await tester.pump();
      final field = find.descendant(of: key('auth-password'), matching: find.byType(TextField));
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tapKey(tester, 'auth-submit');
      expect(auth.calls, ['signIn']);
    });

    testWidgets('an old server error goes when the next submit finds a bad field', (tester) async {
      final auth = _Recording(accounts: {'me@x.io': 'right-one'});
      await openSignIn(tester, auth);
      await fixBoth(tester);
      await tapKey(tester, 'auth-submit');
      expect(key('auth-error'), findsOneWidget);
      await enter(tester, 'auth-email', 'nope');
      await tapKey(tester, 'auth-submit');
      expect(key('auth-error'), findsNothing);
      expect(errorUnder('auth-email', _badEmail), findsOneWidget);
    });

    testWidgets('Enter again while the form fades to the inbox page does nothing', (tester) async {
      final auth = _Recording(confirmEmail: true)..gate = Completer<void>();
      await openSignIn(tester, auth);
      await tapKey(tester, 'auth-switch');
      await fixBoth(tester);
      await tester.showKeyboard(key('auth-password'));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.tap(key('auth-password'));
      await tester.pump();
      auth.gate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(key('check-inbox'), findsOneWidget);
      if (tester.testTextInput.hasAnyClients) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(auth.calls, ['signUp']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('a screen reader hears an error once, not on every letter', (tester) async {
      final said = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (m) async {
        if (m is Map && m['type'] == 'announce') said.add((m['data'] as Map)['message'] as String);
        return null;
      });
      addTearDown(
        () => messenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, null),
      );
      await openSignIn(tester, _Recording());
      await tapKey(tester, 'auth-submit');
      await tester.pump(const Duration(seconds: 2));
      said.clear();
      for (final typed in ['s', 'se', 'sec']) {
        await enter(tester, 'auth-password', typed);
      }
      await tester.pump(const Duration(seconds: 2));
      expect(said, isEmpty);
    });
  });

  testWidgets('an error is never cut: a phone with bigger text shows all of it', (
    tester,
  ) async {
    // The test font is about twice as wide as the app's: this is 200% and more in the app.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openSignIn(tester, _Recording(), size: const Size(360, 640));
    await tester.ensureVisible(key('auth-switch'));
    await tapKey(tester, 'auth-switch');
    await enter(tester, 'auth-password', '123');
    await tester.ensureVisible(key('auth-submit'));
    await tapKey(tester, 'auth-submit');
    for (final (field, message) in [('auth-email', _badEmail), ('auth-password', _short)]) {
      final text = errorUnder(field, message);
      expect(text, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: message);
    }
    expect(tester.takeException(), isNull);
  });

  group('set a new password', () {
    Future<_Recording> open(WidgetTester tester) async {
      final auth = _Recording(accounts: {'me@x.io': 'secret1'});
      await auth.signIn('me@x.io', 'secret1');
      auth.calls.clear();
      await pumpScene(
        tester,
        const SetPasswordScene(),
        api: FakeApiClient(latency: Duration.zero),
        auth: auth,
      );
      return auth;
    }

    testWidgets('a short one says why under the field and calls nothing; fixing clears it', (
      tester,
    ) async {
      final auth = await open(tester);
      await enter(tester, 'new-password', '123');
      expect(find.text(_short), findsNothing); // not while typing the first time

      await tapKey(tester, 'save-password');
      expect(errorUnder('new-password', _short), findsOneWidget);
      expect(auth.calls, isEmpty);

      await enter(tester, 'new-password', '');
      expect(errorUnder('new-password', _noPassword), findsOneWidget);
      await enter(tester, 'new-password', 'brand-new');
      expect(find.text(_short), findsNothing);
      expect(find.text(_noPassword), findsNothing);

      await tapKey(tester, 'save-password');
      expect(auth.calls, ['updatePassword']);
    });

    testWidgets('spaces count as typed; while it saves, taps and Enter do not save again', (
      tester,
    ) async {
      final auth = await open(tester);
      auth.gate = Completer<void>();
      await enter(tester, 'new-password', '      ');
      await tester.tap(key('save-password'));
      await tester.tap(key('save-password'));
      await tester.pump();
      expect(tester.widget<FilledButton>(key('save-password')).onPressed, isNull);
      expect(auth.calls, ['updatePassword']);
      auth.gate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets("Enter saves; the server's answer shows, and goes on the next bad submit", (
      tester,
    ) async {
      final auth = await open(tester);
      auth.saveError = 'Same as before.';
      await enter(tester, 'new-password', 'abcdef');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(auth.calls, ['updatePassword']);
      expect(tester.widget<Text>(key('set-password-error')).data, 'Same as before.');
      await enter(tester, 'new-password', 'abc');
      await tapKey(tester, 'save-password');
      expect(key('set-password-error'), findsNothing);
      expect(errorUnder('new-password', _short), findsOneWidget);
    });
  });

  group('a node\'s name', () {
    Future<void> open(WidgetTester tester) async {
      await pumpScene(
        tester,
        Builder(
          builder: (context) => TextButton(
            key: const Key('open'),
            onPressed: () => askNodeText(context, dialogTitle: 'Edit'),
            child: const Text('open'),
          ),
        ),
        api: FakeApiClient(latency: Duration.zero),
      );
      await tapKey(tester, 'open');
      expect(key('node-text-dialog'), findsOneWidget);
    }

    testWidgets('empty or spaces say why under the name and keep the dialog; fixing clears it', (
      tester,
    ) async {
      await open(tester);
      await tapKey(tester, 'node-text-save');
      expect(errorUnder('node-title', _noName), findsOneWidget);
      expect(key('node-text-dialog'), findsOneWidget);

      await enter(tester, 'node-title', '   ');
      await tapKey(tester, 'node-text-save');
      expect(errorUnder('node-title', _noName), findsOneWidget);
      expect(key('node-text-dialog'), findsOneWidget);

      await enter(tester, 'node-title', ' The Discriminant ');
      expect(find.text(_noName), findsNothing);
      await tapKey(tester, 'node-text-save');
      expect(key('node-text-dialog'), findsNothing);
    });

    testWidgets('the error stays clear of the next field and its label', (tester) async {
      await open(tester);
      // With something in it, its label floats over its top edge.
      await enter(tester, 'node-description', 'Lines');
      await tapKey(tester, 'node-text-save');
      final error = tester.getRect(find.text(_noName));
      final label = tester.getRect(
        find.descendant(of: key('node-description'), matching: find.text('What it covers')).first,
      );
      expect(label.top - error.bottom, greaterThanOrEqualTo(4), reason: '$error $label');
    });

    testWidgets('nothing shouts before the first save; a good name comes back trimmed', (
      tester,
    ) async {
      NodeText? got;
      await pumpScene(
        tester,
        Builder(
          builder: (context) => TextButton(
            key: const Key('open'),
            onPressed: () async => got = await askNodeText(context, dialogTitle: 'Edit'),
            child: const Text('open'),
          ),
        ),
        api: FakeApiClient(latency: Duration.zero),
      );
      await tapKey(tester, 'open');
      await enter(tester, 'node-title', '   ');
      expect(find.text(_noName), findsNothing);
      await enter(tester, 'node-title', ' Roots ');
      await enter(tester, 'node-description', ' where it crosses ');
      await tapKey(tester, 'node-text-save');
      expect(got, (title: 'Roots', description: 'where it crosses'));
    });
  });
}
