import 'package:flutter/material.dart';

import '../domain/model.dart';
import 'app_scope.dart';
import 'common.dart';
import 'rules_editor.dart';

/// Company name for reports, default inspector, and the rules each new
/// inspection starts from.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Book _book = BookScope.read(context).book;
  late final _company = TextEditingController(text: _book.company);
  late final _inspector = TextEditingController(text: _book.inspector);
  late Rules? _rules = _book.defaults;

  @override
  void dispose() {
    _company.dispose();
    _inspector.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rules = _rules;
    if (rules == null) return;
    final error = await BookScope.read(context).apply(
      (b) => b.withSettings(
        defaults: rules,
        company: _company.text,
        inspector: _inspector.text,
      ),
    );
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  Future<void> _deleteAll() async {
    final store = BookScope.read(context);
    final ok = await confirm(
      context,
      title: 'Delete everything?',
      body:
          'Every inspection, roll and defect on this phone is removed. '
          'This cannot be undone.',
      action: 'Delete everything',
    );
    if (!ok) return;
    await store.deleteEverything();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _company,
            decoration: const InputDecoration(
              labelText: 'Company / QC unit (printed on reports)',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _inspector,
            decoration: const InputDecoration(
              labelText: 'Inspector (filled in on new inspections)',
            ),
          ),
          const SizedBox(height: 20),
          Text('Defaults for new inspections', style: text.titleLarge),
          Text(
            'Each inspection keeps its own copy, so changing these never '
            'regrades an old report.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          RulesEditor(
            initial: _book.defaults,
            onChanged: (r) => setState(() => _rules = r),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _rules == null ? null : _save,
            child: const Text('Save'),
          ),
          const SizedBox(height: 32),
          Text(
            'Everything stays on this phone: no account, no server, no '
            'sync. Share each report or CSV to keep a copy elsewhere.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _deleteAll,
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
  }
}
