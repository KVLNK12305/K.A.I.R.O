import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/providers/github_provider.dart';
import '../../core/providers/wakatime_provider.dart';
import '../../core/services/ai_service.dart';
import '../../core/services/assistant/assistant_service.dart';
import '../../core/services/secret_store.dart';
import '../finance/widgets/money_motion.dart';
import '../finance/widgets/money_style.dart';

/// Which keys are saved. The keys themselves never reach the screen.
final savedKeysProvider = FutureProvider<Set<String>>((_) async => {
      for (final name in SecretStore.all)
        if ((await SecretStore.read(name)).isNotEmpty) name,
    });

class KeyInfo {
  final String title, label, about;
  const KeyInfo(this.title, this.label, this.about);

  static const all = {
    SecretStore.groq: KeyInfo('Groq', 'API key',
        'Answers your questions and writes the weekly review and topic. Make a key at console.groq.com, under API Keys. It only gets what a question needs, and never your money, bank messages or contacts.'),
    SecretStore.github: KeyInfo('GitHub', 'Access token', 'Shows your pull requests and reads project files. A read-only token is enough.'),
    SecretStore.wakatime: KeyInfo('WakaTime', 'API key', 'Shows how long you coded today. Find the key in your WakaTime account settings.'),
    SecretStore.msTodo: KeyInfo('Microsoft To Do', 'Access token', 'Copies items from a list named “K.A.I.R.O. — NEEDS” into Needs.'),
  };
}

/// Add, replace, test or remove one key.
class KeyPage extends ConsumerStatefulWidget {
  final String name;
  const KeyPage(this.name, {super.key});

  @override
  ConsumerState<KeyPage> createState() => _KeyPageState();
}

class _KeyPageState extends ConsumerState<KeyPage> {
  final _key = TextEditingController();
  bool _busy = false;
  String? _error;
  (bool ok, String text)? _result;

  KeyInfo get _info => KeyInfo.all[widget.name]!;
  bool get _groq => widget.name == SecretStore.groq;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  void _changed() {
    ref.invalidate(savedKeysProvider);
    ref.invalidate(groqReadyProvider);
    if (widget.name == SecretStore.github) ref.invalidate(githubPRsProvider);
    if (widget.name == SecretStore.wakatime) ref.invalidate(wakatimeProvider);
  }

  Future<void> _write(String value, String done) async {
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    (bool, String) result;
    try {
      await SecretStore.write(widget.name, value);
      _key.clear();
      result = (true, done);
    } catch (_) {
      result = (false, 'Your phone couldn’t save this safely, so nothing was changed. Try again.');
    }
    if (!mounted) return;
    _changed();
    setState(() {
      _busy = false;
      _result = result;
    });
  }

  Future<void> _save() async {
    final value = _key.text.trim();
    if (value.isEmpty || value.contains(RegExp(r'\s'))) {
      setState(() => _error = value.isEmpty ? 'Paste it here first' : 'It can’t have spaces in it');
      return;
    }
    await _write(value, 'Saved');
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _result = null;
    });
    final typed = _key.text.trim();
    final problem = await ref.read(aiServiceProvider).testKey(typed.isNotEmpty ? typed : await SecretStore.read(widget.name));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = (problem == null, problem ?? 'It works, using ${AiService.model}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedKeysProvider).value?.contains(widget.name) ?? false;
    return Scaffold(
      backgroundColor: Money.page,
      appBar: moneyAppBar(_info.title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(_info.about, style: Money.caption),
          const SizedBox(height: 20),
          Row(children: [
            Icon(saved ? Icons.check_circle_rounded : Icons.circle_outlined, size: 20, color: saved ? Money.received : Money.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(saved ? 'A key is saved, encrypted on this phone' : 'No key saved', style: Money.button)),
          ]),
          const SizedBox(height: 16),
          MoneyField(
            controller: _key,
            label: saved ? 'New key' : _info.label,
            error: _error,
            keyboard: TextInputType.visiblePassword, // Keeps the keyboard from learning it
            onChanged: (_) => setState(() => _error = null),
          ),
          if (_result case (final ok, final text)?) ...[
            const SizedBox(height: 12),
            Semantics(liveRegion: true, child: Text(text, style: Money.caption.copyWith(color: ok ? Money.received : Money.problem))),
          ],
          const SizedBox(height: 20),
          MoneyButton(saved ? 'Replace key' : 'Save key', onPressed: _busy ? null : _save),
          if (_groq && (saved || _key.text.trim().isNotEmpty)) ...[
            const SizedBox(height: 8),
            MoneyButton(_busy ? 'Checking' : 'Test', icon: Icons.bolt_rounded, primary: false, onPressed: _busy ? null : _test),
          ],
          if (saved) ...[
            const SizedBox(height: 8),
            HoldToDelete(
              onDelete: _busy ? null : () => _write('', 'Removed from this phone'),
              question: 'Remove this key?',
              note: 'It is removed from this phone only. To turn it off everywhere, delete it at ${_info.title} too.',
            ),
          ],
        ],
      ),
    );
  }
}
