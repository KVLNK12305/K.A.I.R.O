import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../Nav/smooth_page_route.dart';
import '../../core/services/assistant/assistant_service.dart';
import '../../core/services/assistant/knowledge_service.dart';
import '../../core/services/backup_export_service.dart';
import '../../core/services/google_api_service.dart';
import '../../core/services/home_widget_sync_service.dart';
import '../../core/services/ledger_service.dart';
import '../../core/services/secret_store.dart';
import '../../core/services/time_audit_service.dart';
import '../../core/services/wellbeing_service.dart';
import '../../core/services/workout_service.dart' show plainNumber;
import '../../main.dart';
import '../assistant/knowledge_page.dart';
import '../finance/widgets/money_lock.dart';
import '../finance/widgets/money_state.dart';
import '../finance/widgets/money_style.dart';
import '../workout/widgets/stepper_field.dart';
import 'key_page.dart';
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';

final _sleepBaselineProvider = FutureProvider<double>((_) => TimeAuditService().getSleepBaseline());

/// Settings: you, the assistant, connections, permissions and backup.
class ProfilePage extends ConsumerStatefulWidget {
  /// Confirms who is asking before a backup, when Money is locked.
  final Future<UnlockResult> Function() ask;
  const ProfilePage({super.key, this.ask = askPhoneLock});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  late final AppLifecycleListener _lifecycle;
  bool? _usage, _dnd;
  bool _busy = false, _connecting = false;

  @override
  void initState() {
    super.initState();
    // Permissions are granted in Android settings, so check again on return
    _lifecycle = AppLifecycleListener(onResume: _checkPermissions);
    _checkPermissions();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    final usage = await WellbeingService.checkUsagePermission();
    final dnd = await WellbeingService.checkDndPermission();
    if (mounted) {
      setState(() {
        _usage = usage;
        _dnd = dnd;
      });
    }
  }

  void _open(Widget page) => Navigator.push(context, SmoothPageRoute<void>(page: page));

  void _say(String text) {
    if (mounted) showMoneyMessage(context, text);
  }

  Future<void> _google(bool connected) async {
    if (connected &&
        !await confirmMoney(context,
            title: 'Disconnect Google?', note: 'Calendar events won’t be counted until you connect again.', action: 'Disconnect')) {
      return;
    }
    if (!mounted) return;
    setState(() => _connecting = true);
    final google = ref.read(googleConnectionProvider.notifier);
    if (connected) {
      await google.disconnect();
    } else if (!await google.connect()) {
      _say(GoogleApiService().problem ?? 'Couldn’t connect to Google. Try again.');
    }
    if (!mounted) return;
    setState(() => _connecting = false);
    ref.invalidate(weeklyLedgerProvider);
  }

  /// A backup holds every payment, so it is behind the same lock as Money.
  Future<bool> _allowedByLock() async {
    if (await confirmMoneyAccess(widget.ask)) return mounted;
    _say('Money is locked, so unlock with your phone’s PIN or fingerprint first');
    return false;
  }

  Future<void> _exportBackup(bool isMarkdown) async {
    if (!isMarkdown && !await _allowedByLock()) return;
    setState(() => _busy = true);
    try {
      final service = BackupExportService(isar);
      final content = isMarkdown ? await service.buildDossierMarkdown() : await service.buildBackupJson();
      final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
      final path = await FilePicker.saveFile(
        fileName: isMarkdown ? 'kairo_dossier_$stamp.md' : 'kairo_backup_$stamp.json',
        mimeType: isMarkdown ? 'text/markdown' : 'application/json',
        bytes: utf8.encode(content),
      );
      _say(path == null ? 'Nothing was exported' : 'Saved where you chose');
    } catch (e) {
      _say('Couldn’t export. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (!await _allowedByLock()) return;
    try {
      final picked = await FilePicker.pickFile();
      if (picked == null) return;
      final bytes = await picked.readAsBytes();

      final service = BackupExportService(isar);
      final backup = service.parse(utf8.decode(bytes));
      if (!mounted) return;

      final when = backup.exportedAt == null ? 'an unknown date' : DateFormat('d MMM yyyy, HH:mm').format(backup.exportedAt!);
      final confirmed = await confirmMoney(
        context,
        title: 'Replace everything on this phone?',
        note: 'The backup from $when has ${backup.recordCount} records. It will replace your current data, and this can’t be undone.',
        action: 'Replace my data',
      );
      if (!confirmed) return;

      await service.restore(backup);
      HomeWidgetSyncService.syncAllWidgets();
      appGeneration.value++;
    } on BackupFormatException catch (e) {
      _say(e.message);
    } catch (e) {
      _say('Couldn’t restore it. Your data is unchanged.');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(moneySettingsProvider); // Colours are read while building
    final profile = ref.watch(profileProvider);
    final sleep = ref.watch(_sleepBaselineProvider).value;
    final google = ref.watch(googleConnectionProvider);
    final keys = ref.watch(savedKeysProvider).value;
    final notes = ref.watch(knowledgeNotesProvider).value?.length;
    final groq = ref.watch(groqReadyProvider).value;
    final about = [if (profile.coreIdentity.isNotEmpty) profile.coreIdentity, if (profile.age > 0) '${profile.age} years old'].join(', ');
    String keyState(String name) => keys == null ? '' : (keys.contains(name) ? 'Key saved' : 'Not set up');
    return Scaffold(
      backgroundColor: Money.page,
      appBar: moneyAppBar('Settings'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const MoneyHeading('You', top: 0),
          MoneyGroup([
            _row(Icons.person_outline_rounded, 'About you', about.isEmpty ? 'Not filled in' : about,
                () => showMoneySheet<void>(context, title: 'About you', note: 'This stays on your phone.', child: const _AboutSheet())),
            _row(Icons.bedtime_outlined, 'Usual sleep', sleep == null ? '' : '${plainNumber(sleep)} hours a night',
                () => showMoneySheet<void>(context,
                    title: 'Usual sleep', note: 'Used for nights you haven’t logged.', child: _SleepSheet(sleep ?? 7))),
          ]),
          const MoneyHeading('Assistant'),
          MoneyGroup([
            _row(Icons.auto_awesome_outlined, 'Groq', groq == null ? '' : (groq ? 'Ready' : 'Needs a key'), () => _open(const KeyPage(SecretStore.groq))),
            _row(Icons.bookmarks_outlined, 'Your notes', switch (notes) { null => '', 0 => 'No notes yet', 1 => '1 note', final n => '$n notes' },
                () => _open(const KnowledgePage())),
          ]),
          const MoneyHeading('Connections'),
          MoneyGroup([
            _row(Icons.event_outlined, 'Google Calendar and Tasks', _connecting ? 'One moment' : (google ? 'Connected' : 'Not connected'),
                _connecting ? null : () => _google(google)),
            for (final (icon, name) in const [
              (Icons.code_rounded, SecretStore.github),
              (Icons.timer_outlined, SecretStore.wakatime),
              (Icons.checklist_rounded, SecretStore.msTodo),
            ])
              _row(icon, KeyInfo.all[name]!.title, keyState(name), () => _open(KeyPage(name))),
          ]),
          const MoneyHeading('Permissions'),
          MoneyGroup([
            _row(Icons.smartphone_rounded, 'Screen time', _allowed(_usage, 'Shows how long you use your phone'),
                () async => WellbeingService.requestUsagePermission()),
            _row(Icons.do_not_disturb_on_outlined, 'Do Not Disturb', _allowed(_dnd, 'Silences the phone while you focus'),
                () async => WellbeingService.requestDndPermission()),
          ]),
          const MoneyHeading('Backup'),
          Text('Your data is only on this phone, and uninstalling the app deletes it. A backup has everything except keys and wardrobe photos.',
              style: Money.caption),
          const SizedBox(height: 16),
          MoneyButton(_busy ? 'Saving' : 'Back up now', icon: Icons.save_alt_rounded, onPressed: _busy ? null : () => _exportBackup(false)),
          const SizedBox(height: 8),
          MoneyButton('Restore a backup', primary: false, onPressed: _busy ? null : _restoreBackup),
          const SizedBox(height: 8),
          MoneyButton('Save a readable summary', primary: false, onPressed: _busy ? null : () => _exportBackup(true)),
        ],
      ),
    );
  }

  static String _allowed(bool? granted, String why) => granted == null ? '' : (granted ? 'Allowed' : 'Off. $why');

  Widget _row(IconData icon, String title, String state, VoidCallback? onTap) => MoneyRow(
        leading: RoundIcon(icon, Money.raised),
        title: title,
        subtitle: state,
        trailing: Icon(Icons.chevron_right_rounded, color: Money.muted),
        onTap: onTap,
      );
}

class _AboutSheet extends ConsumerStatefulWidget {
  const _AboutSheet();

  @override
  ConsumerState<_AboutSheet> createState() => _AboutSheetState();
}

class _AboutSheetState extends ConsumerState<_AboutSheet> {
  late final _profile = ref.read(profileProvider);
  late final _identity = TextEditingController(text: _profile.coreIdentity);
  late final _age = TextEditingController(text: _profile.age > 0 ? '${_profile.age}' : '');
  late final _rate = TextEditingController(text: _profile.baseHourlyRate > 0 ? plainNumber(_profile.baseHourlyRate) : '');
  String? _ageError, _rateError;

  @override
  void dispose() {
    _identity.dispose();
    _age.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ageText = _age.text.trim(), rateText = _rate.text.trim();
    final age = ageText.isEmpty ? 0 : int.tryParse(ageText);
    final rate = rateText.isEmpty ? 0.0 : double.tryParse(rateText);
    setState(() {
      _ageError = age == null || age < 0 || age > 120 ? 'Enter your age in years' : null;
      _rateError = rate == null || !rate.isFinite || rate < 0 ? 'Enter an amount' : null;
    });
    if (_ageError != null || _rateError != null) return;
    await ref.read(profileProvider.notifier).updateDemographics(coreIdentity: _identity.text.trim(), age: age, baseHourlyRate: rate);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyField(controller: _identity, label: 'What you do', hint: 'Student and developer'),
          const SizedBox(height: 12),
          MoneyField(controller: _age, label: 'Age', error: _ageError, keyboard: TextInputType.number),
          const SizedBox(height: 12),
          MoneyField(
              controller: _rate, label: 'What an hour is worth to you', error: _rateError, keyboard: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 20),
          MoneyButton('Save', icon: Icons.check_rounded, onPressed: _save),
        ],
      );
}

class _SleepSheet extends ConsumerStatefulWidget {
  final double hours;
  const _SleepSheet(this.hours);

  @override
  ConsumerState<_SleepSheet> createState() => _SleepSheetState();
}

class _SleepSheetState extends ConsumerState<_SleepSheet> {
  late double _hours = widget.hours;

  Future<void> _save() async {
    await TimeAuditService().setSleepBaseline(_hours);
    if (!mounted) return;
    ref.invalidate(_sleepBaselineProvider);
    ref.invalidate(weeklyLedgerProvider);
    HomeWidgetSyncService.syncAllWidgets();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepperField(label: 'Hours', unit: 'hours a night', value: _hours, step: 0.5, min: 3, max: 12, whole: false, onChanged: (v) => setState(() => _hours = v)),
          const SizedBox(height: 20),
          MoneyButton('Save', icon: Icons.check_rounded, onPressed: _save),
        ],
      );
}
