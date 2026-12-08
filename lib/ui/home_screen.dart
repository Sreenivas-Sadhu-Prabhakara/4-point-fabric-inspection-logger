import 'package:flutter/material.dart';

import '../domain/lot_result.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'common.dart';
import 'lot_form.dart';
import 'lot_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';

/// Every inspection on this phone, newest first.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fabric inspection'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New inspection'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const LotForm()),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (!store.isPersistent)
            _Notice(
              'This device gave the app no storage: inspections will be '
              'lost when it closes. Share each report before you leave.',
              scheme,
            ),
          if (store.saveError != null) _Notice(store.saveError!, scheme),
          if (book.lots.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Text('No inspections yet.', style: text.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    'Open one per buyer order or delivery, then add each roll '
                    'as it goes over the frame and log its defects. Points '
                    'per 100 sq yd and pass/fail are worked out as you go.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (final lot in book.lots)
            Builder(
              builder: (context) {
                final res = evaluateLot(lot);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(lot.title),
                  subtitle: Text(
                    '${lot.date}'
                    '${lot.fabric.isEmpty ? '' : ' · ${lot.fabric}'}\n'
                    '${res.inspected}'
                    '${res.required > 0 ? '/${res.required}' : ''} rolls · '
                    'avg ${formatCenti(res.avgScoreCenti)} '
                    '${lot.rules.basis.short}',
                  ),
                  isThreeLine: true,
                  trailing: VerdictBadge(
                    res.verdict.label,
                    AppTheme.verdictColor(res.verdict, scheme),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => LotScreen(lotId: lot.id),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, this.scheme);

  final String message;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
      ),
    );
  }
}
