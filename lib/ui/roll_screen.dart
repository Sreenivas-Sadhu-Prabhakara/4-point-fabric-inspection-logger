import 'package:flutter/material.dart';

import '../domain/four_point.dart';
import '../domain/lot_result.dart';
import '../domain/model.dart';
import '../domain/report.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'common.dart';
import 'roll_form.dart';
import 'theme.dart';

/// One roll on the frame: its running score and every defect logged on it.
class RollScreen extends StatelessWidget {
  const RollScreen({required this.lotId, required this.rollId, super.key});

  final String lotId;
  final String rollId;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final lot = store.book.lotById(lotId);
    final roll = lot?.rollById(rollId);
    if (lot == null || roll == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This roll was deleted.')),
      );
    }
    final r = lot.rules;
    final s = scoreRoll(roll, r);
    final checks = checkRoll(roll, lot);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final lu = r.lengthUnit;
    final su = r.sizeUnit;

    Future<void> delete() async {
      final ok = await confirm(
        context,
        title: 'Delete roll ${roll.rollNo}?',
        body:
            'The roll and its ${roll.defects.length} defects are removed '
            'from this inspection.',
        action: 'Delete',
      );
      if (!ok || !context.mounted) return;
      Navigator.pop(context);
      await store.apply((b) => b.removeRoll(lotId, rollId));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Roll ${roll.rollNo}'),
        actions: [
          IconButton(
            tooltip: 'Edit roll',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => RollForm(lotId: lotId, rollId: rollId),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete roll',
            icon: const Icon(Icons.delete_outline),
            onPressed: delete,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Log defect'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => DefectSheet(
            lotId: lotId,
            rollId: rollId,
            lastAtUm: roll.defects.isEmpty ? null : _lastAt(roll),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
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
                        child: Text(
                          '${formatLength(roll.lengthUm, lu.um)} ${lu.symbol}'
                          ' × ${formatLength(roll.widthUm, su.um)} '
                          '${su.symbol}',
                          style: text.titleMedium,
                        ),
                      ),
                      VerdictBadge.pass(s.pass, scheme),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      Figure('Defects', '${s.defectCount}'),
                      Figure('Points', '${s.points}'),
                      Figure(
                        r.basis.label,
                        formatCenti(s.scoreCenti),
                        color: AppTheme.passColor(s.pass, scheme),
                      ),
                      Figure('Limit', formatCenti(r.rollThresholdCenti)),
                    ],
                  ),
                  if (s.capped.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${s.rawPoints} points logged; ${s.rawPoints - s.points}'
                      ' not counted because no linear ${r.capWindow.name} '
                      'carries more than 4 '
                      '(${r.capWindow.symbol} ${[for (final c in s.capped) '${c.window}–${c.window + 1}'].join(', ')}).',
                      style: text.bodySmall,
                    ),
                  ],
                  if (checks.lengthDiffUm != null &&
                      checks.lengthDiffUm != 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Ticket ${formatLength(roll.ticketLengthUm, lu.um)} '
                      '${lu.symbol}: '
                      '${checks.lengthDiffUm! < 0 ? 'short' : 'over'} by '
                      '${formatLength(checks.lengthDiffUm!.abs(), lu.um)} '
                      '${lu.symbol}',
                    ),
                  ],
                  if (checks.widthShortUm != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Narrower than ordered by '
                      '${formatLength(checks.widthShortUm!, su.um)} '
                      '${su.symbol}',
                      style: TextStyle(
                        color: AppTheme.passColor(false, scheme),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (roll.defects.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No defects logged. Tap “Log defect” as you find each one; '
                'a clean roll scores 0.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final d in roll.defects)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                child: Text('${rawPoints(d, r.capWindow.um)}'),
              ),
              title: Text(
                '@ ${formatLength(d.atUm, lu.um)} ${lu.symbol} · ${d.type}',
              ),
              subtitle: Text(
                '${describeDefect(d, r)} · ${d.zone.label}'
                '${d.note.isEmpty ? '' : ' · ${d.note}'}',
              ),
              trailing: IconButton(
                tooltip: 'Remove defect',
                icon: const Icon(Icons.close),
                onPressed: () =>
                    store.apply((b) => b.removeDefect(lotId, rollId, d.id)),
              ),
            ),
        ],
      ),
    );
  }

  static int _lastAt(Roll roll) {
    var at = 0;
    for (final d in roll.defects) {
      final end = d.kind == DefectKind.running ? d.toUm : d.atUm;
      if (end > at) at = end;
    }
    return at;
  }
}

/// Logs one defect: what, how big, where along the roll and across it.
class DefectSheet extends StatefulWidget {
  const DefectSheet({
    required this.lotId,
    required this.rollId,
    this.lastAtUm,
    super.key,
  });

  final String lotId;
  final String rollId;

  /// Where the inspector last logged something; pre-fills the position.
  final int? lastAtUm;

  @override
  State<DefectSheet> createState() => _DefectSheetState();
}

class _DefectSheetState extends State<DefectSheet> {
  late final Lot _lot = BookScope.read(context).book.lotById(widget.lotId)!;
  late final LengthUnit _lu = _lot.rules.lengthUnit;
  late final SizeUnit _su = _lot.rules.sizeUnit;
  final _type = TextEditingController();
  late final _at = TextEditingController(
    text: widget.lastAtUm == null ? '' : formatLength(widget.lastAtUm!, _lu.um),
  );
  final _size = TextEditingController();
  final _to = TextEditingController();
  final _note = TextEditingController();
  DefectKind _kind = DefectKind.spot;
  Zone _zone = Zone.centre;

  @override
  void dispose() {
    for (final c in [_type, _at, _size, _to, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Defect? _draft(String id) {
    final at = parseLength(_at.text, _lu.um);
    if (at == null) return null;
    final running = _kind == DefectKind.running;
    final size = running ? 0 : parseLength(_size.text, _su.um);
    final to = running ? parseLength(_to.text, _lu.um) : 0;
    if (size == null || to == null) return null;
    return Defect(
      id: id,
      type: _type.text.trim(),
      kind: _kind,
      atUm: at,
      sizeUm: size,
      toUm: to,
      zone: _zone,
      note: _note.text.trim(),
    );
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final d = _draft(store.newId('def'));
    if (d == null) return;
    final error = await store.apply(
      (b) => b.addDefect(widget.lotId, widget.rollId, d),
    );
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final roll = _lot.rollById(widget.rollId)!;
    final d = _draft('preview');
    final problem = d == null ? null : defectProblem(d, roll.lengthUm);
    final points = d == null || problem != null
        ? null
        : rawPoints(d, _lot.rules.capWindow.um);
    void changed(String _) => setState(() {});
    const gap = SizedBox(height: 12);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Log defect on roll ${roll.rollNo}', style: text.titleLarge),
            gap,
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                for (final t in defectTypes)
                  ChoiceChip(
                    label: Text(t),
                    selected: _type.text == t,
                    onSelected: (_) => setState(() {
                      _type.text = t;
                      if (t == 'Hole' || t == 'Cut / tear') {
                        _kind = DefectKind.hole;
                      } else if (t == 'Shade variation' ||
                          t == 'Barre' ||
                          t == 'Crease mark') {
                        _kind = DefectKind.running;
                      }
                    }),
                  ),
              ],
            ),
            gap,
            TextField(
              controller: _type,
              decoration: const InputDecoration(
                labelText: 'Defect (pick above or type the buyer’s name)',
              ),
              onChanged: changed,
            ),
            gap,
            SegmentedButton<DefectKind>(
              segments: [
                for (final k in DefectKind.values)
                  ButtonSegment(value: k, label: Text(k.label)),
              ],
              selected: {_kind},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _kind = s.single),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: NumberField(
                    controller: _at,
                    label: _kind == DefectKind.running
                        ? 'From, ${_lu.symbol}'
                        : 'At, ${_lu.symbol} from start',
                    onChanged: changed,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _kind == DefectKind.running
                      ? NumberField(
                          controller: _to,
                          label: 'To, ${_lu.symbol}',
                          onChanged: changed,
                        )
                      : NumberField(
                          controller: _size,
                          label: _kind == DefectKind.hole
                              ? 'Diameter, ${_su.symbol}'
                              : 'Length, ${_su.symbol}',
                          onChanged: changed,
                        ),
                ),
              ],
            ),
            gap,
            SegmentedButton<Zone>(
              segments: [
                for (final z in Zone.values)
                  ButtonSegment(value: z, label: Text(z.label)),
              ],
              selected: {_zone},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _zone = s.single),
            ),
            gap,
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            gap,
            Text(
              points != null
                  ? '= $points point${points == 1 ? '' : 's'}'
                  : problem ?? 'Enter where it is and how big',
              style: text.titleMedium,
            ),
            gap,
            FilledButton(
              onPressed: points != null ? _save : null,
              child: const Text('Log it'),
            ),
          ],
        ),
      ),
    );
  }
}
