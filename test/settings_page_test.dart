import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:kairo/core/models/user_profile.dart';
import 'package:kairo/core/services/secret_store.dart';
import 'package:kairo/core/services/time_audit_service.dart';
import 'package:kairo/core/services/finance/money_settings.dart';
import 'package:kairo/features/finance/widgets/money_lock.dart';
import 'package:kairo/features/profile/key_page.dart';
import 'package:kairo/features/profile/profile_page.dart';
import 'package:kairo/main.dart' as app;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/pages.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows how each thing stands, and never a saved key', (t) async {
    fakeSecrets({SecretStore.groq: 'gsk_private', SecretStore.github: 'ghp_private'});
    await openPage(t, const ProfilePage(), size: const Size(412, 1500));
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Key saved'), findsOneWidget);
    expect(find.text('Not set up'), findsNWidgets(2));
    await shoot('settings');
    await tapOn(t, find.text('GitHub'));
    expect(find.text('A key is saved, encrypted on this phone'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    await closePage(t);
  });

  testWidgets('a key can be saved and replaced', (t) async {
    final saved = fakeSecrets();
    await openPage(t, const KeyPage(SecretStore.groq));
    await tapOn(t, find.text('Save key'));
    expect(find.text('Paste it here first'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'gsk_first');
    final field = t.widget<TextField>(find.byType(TextField));
    expect((field.obscureText, field.enableSuggestions, field.autocorrect), (true, false, false));
    await t.pump();
    await shoot('settings_key');
    await tapOn(t, find.text('Save key'));
    expect(saved[SecretStore.groq], 'gsk_first');
    expect(find.text('Replace key'), findsOneWidget);
    expect(find.text('gsk_first'), findsNothing);
    await closePage(t);
  });

  testWidgets('usual sleep and about you are saved', (t) async {
    fakeSecrets();
    await openPage(t, const ProfilePage(), size: const Size(412, 1500));
    await tapOn(t, find.text('Usual sleep'));
    await tapOn(t, find.byTooltip('More hours'));
    await tapOn(t, find.text('Save'));
    expect(find.text('7.5 hours a night'), findsOneWidget);
    expect(await t.runAsync(() => TimeAuditService().getSleepBaseline()), 7.5);
    await tapOn(t, find.text('About you'));
    await t.enterText(find.widgetWithText(TextField, 'What you do'), 'Gardener');
    await t.enterText(find.widgetWithText(TextField, 'Age'), 'old');
    await tapOn(t, find.text('Save'));
    expect(find.text('Enter your age in years'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Age'), '30');
    await tapOn(t, find.text('Save'));
    expect(find.text('Gardener, 30 years old'), findsOneWidget);
    expect((await t.runAsync(() => app.isar.userProfiles.where().findAll()))!.single.age, 30);
    await closePage(t);
  });

  testWidgets('with Money locked, a backup or restore needs the phone’s lock', (t) async {
    fakeSecrets();
    MoneySettings.current = const MoneySettings(locked: true);
    MoneyLock.isOpen = false;
    addTearDown(() => MoneySettings.current = const MoneySettings());
    var asked = 0;
    await openPage(t, ProfilePage(ask: () async {
      asked++;
      return UnlockResult.cancelled;
    }), size: const Size(412, 1500));
    await tapOn(t, find.text('Back up now'));
    expect(asked, 1);
    expect(find.textContaining('Money is locked'), findsOneWidget);
    await tapOn(t, find.text('Restore a backup'));
    expect(asked, 2);
    await closePage(t);
  });

  testWidgets('fits a small phone with large text', (t) async {
    fakeSecrets();
    await openPage(t, const ProfilePage(), size: smallPhone, textScale: 2);
    await shoot('settings_small');
    await scrollThrough(t);
    expect(t.takeException(), isNull);
    await closePage(t);
  });
}
