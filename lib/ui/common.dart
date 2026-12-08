import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'theme.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Copies [text] and says so.
Future<void> copyText(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showMessage(context, '$what copied');
}

/// Hands [text] to the system share sheet — the user picks the app (email,
/// WhatsApp, a printer app). This app sends nothing itself.
Future<void> shareText(
  BuildContext context,
  String text,
  String subject,
) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } on Exception {
    if (context.mounted) {
      await copyText(context, text, 'Sharing is not available here, so it was');
    }
  }
}

String today() {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${n.year}-${two(n.month)}-${two(n.day)}';
}

/// PASS / FAIL / any short verdict in its colour.
class VerdictBadge extends StatelessWidget {
  const VerdictBadge(this.label, this.color, {super.key});

  final String label;
  final Color color;

  factory VerdictBadge.pass(bool pass, ColorScheme scheme) =>
      VerdictBadge(pass ? 'PASS' : 'FAIL', AppTheme.passColor(pass, scheme));

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// A decimal field: `57.5`. [error] is shown under it when not null.
class NumberField extends StatelessWidget {
  const NumberField({
    required this.controller,
    required this.label,
    required this.onChanged,
    this.error,
    this.helper,
    this.autofocus = false,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final String? helper;
  final bool autofocus;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        helperText: helper,
        helperMaxLines: 3,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
    );
  }
}

/// A labelled figure in a summary card.
class Figure extends StatelessWidget {
  const Figure(this.label, this.value, {this.color, super.key});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        Text(value, style: text.titleLarge?.copyWith(color: color)),
      ],
    );
  }
}
