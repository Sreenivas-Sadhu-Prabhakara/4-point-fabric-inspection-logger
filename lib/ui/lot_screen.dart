import 'package:flutter/material.dart';

import '../domain/lot_result.dart';
import '../domain/report.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'common.dart';
import 'lot_form.dart';
import 'roll_form.dart';
import 'roll_screen.dart';
import 'theme.dart';

/// One lot: its verdict, its rolls, and the report.
class LotScreen extends StatelessWidget {
  const LotScreen({required this.lotId, super.key});

  final String lotId;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final lot = store.book.lotById(lotId);
    if (lot == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This inspection was deleted.')),
      );
    }
    final res = evaluateLot(lot);
    final r = lot.rules;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final name = lot.orderRef.isEmpty ? lot.buyer : lot.orderRef;

    Future<void> delete() async {
      final ok = await confirm(
        context,
        title: 'Delete this inspection?',
        body:
            '${lot.title}: ${lot.rolls.length} rolls and every defect '
            'logged on them. Share the report first if you need it.',
        action: 'Delete',
      );
      if (!ok || !context.mounted) return;
      Navigator.pop(context);
      await store.apply((b) => b.removeLot(lotId));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(lot.title),
        actions: [
          IconButton(
            tooltip: 'Edit inspection',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => LotForm(lot: lot)),
            ),
          ),
          IconButton(
            tooltip: 'Delete inspection',
            icon: const Icon(Icons.delete_outline),
            onPressed: delete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Lot result', style: text.titleMedium),
                      ),
                      VerdictBadge(
                        res.verdict.label,
                        AppTheme.verdictColor(res.verdict, scheme),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final reason in res.reasons) Text(reason),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      Figure(
                        'Inspected',
                        res.required > 0
                            ? '${res.inspected} / ${res.required}'
                            : '${res.inspected}',
                      ),
                      Figure(
                        'Rejected',
                        '${res.rejected}',
                        color: res.rejected > 0
                            ? AppTheme.passColor(false, scheme)
                            : null,
                      ),
                      Figure(
                        'Average ${r.basis.short}',
                        formatCenti(res.avgScoreCenti),
                        color: res.avgWithin
                            ? null
                            : AppTheme.passColor(false, scheme),
                      ),
                      Figure(
                        'Length',
                        '${formatLength(res.lengthUm, r.lengthUnit.um)} '
                            '${r.lengthUnit.symbol}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Roll limit ${formatCenti(r.rollThresholdCenti)}'
                    '${r.lotThresholdCenti > 0 ? ' · lot limit ${formatCenti(r.lotThresholdCenti)}' : ''}'
                    ' · max 4 pts per linear ${r.capWindow.name}'
                    ' · sample ${r.samplePercent}%'
                    '${lot.rollsInLot > 0 ? ' of ${lot.rollsInLot} rolls' : ''}',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add roll'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => RollForm(lotId: lotId)),
            ),
          ),
          const SizedBox(height: 8),
          if (lot.rolls.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No rolls yet. Add the first roll on the inspection frame.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final roll in lot.rolls)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Roll ${roll.rollNo}'),
              subtitle: Text(
                '${formatLength(roll.lengthUm, r.lengthUnit.um)} '
                '${r.lengthUnit.symbol} × '
                '${formatLength(roll.widthUm, r.sizeUnit.um)} '
                '${r.sizeUnit.symbol} · ${roll.defects.length} defects · '
                '${res.scores[roll.id]!.points} pts',
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatCenti(res.scores[roll.id]!.scoreCenti),
                    style: text.titleMedium?.copyWith(
                      color: AppTheme.passColor(
                        res.scores[roll.id]!.pass,
                        scheme,
                      ),
                    ),
                  ),
                  Text(
                    res.scores[roll.id]!.pass ? 'PASS' : 'FAIL',
                    style: text.bodySmall,
                  ),
                ],
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => RollScreen(lotId: lotId, rollId: roll.id),
                ),
              ),
            ),
          if (res.byType.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Where the points come from', style: text.titleMedium),
            for (final t in res.byType.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text('${t.type} × ${t.count}')),
                    Text('${t.points} pts'),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 20),
          Text('Report', style: text.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.description_outlined),
            label: const Text('Share inspection report'),
            onPressed: () => shareText(
              context,
              lotReport(lot, company: store.book.company),
              '4-point inspection report – $name',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('Share rolls CSV'),
            onPressed: () =>
                shareText(context, rollsCsv(lot), 'Rolls – $name.csv'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.list_alt_outlined),
            label: const Text('Share defects CSV'),
            onPressed: () =>
                shareText(context, defectsCsv(lot), 'Defects – $name.csv'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
