import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../services/virustotal.dart';
import 'detection_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';

/// Hashes [path] locally and asks VirusTotal about the hash (never the file).
Future<void> showVirusTotalDialog(BuildContext context, WidgetRef ref, String path) {
  final client = ref.read(virusTotalClientProvider);
  final hasher = ref.read(fileHasherProvider);
  return showDialog<void>(
    context: context,
    builder: (context) => _VirusTotalDialog(path: path, client: client, hasher: hasher),
  );
}

class _VirusTotalDialog extends StatefulWidget {
  const _VirusTotalDialog({required this.path, required this.client, required this.hasher});
  final String path;
  final VirusTotalClient? client;
  final Future<String> Function(String path) hasher;

  @override
  State<_VirusTotalDialog> createState() => _VirusTotalDialogState();
}

class _VirusTotalDialogState extends State<_VirusTotalDialog> {
  String? _sha;
  VtReport? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final client = widget.client;
    if (client == null) {
      setState(() => _error = currentL10n().vtNotConfigured);
      return;
    }
    try {
      final sha = await widget.hasher(widget.path);
      if (!mounted) return;
      setState(() => _sha = sha);
      final r = await client.lookup(sha);
      if (mounted) setState(() => _report = r);
    } catch (e) {
      if (mounted) setState(() => _error = e is VirusTotalException ? e.message : currentL10n().vtFailed('$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    final flagged = r != null && (r.malicious > 0 || r.suspicious > 0);
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text('VirusTotal: ${p.basename(widget.path)}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null)
              Text(_error!, style: TextStyle(color: context.status.danger))
            else if (r == null)
              Row(
                children: [
                  const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: Space.m),
                  Text(_sha == null ? l.vtHashing : l.vtAsking),
                ],
              )
            else
              Row(
                children: [
                  Icon(
                    flagged ? Icons.gpp_bad_outlined : Icons.verified_user_outlined,
                    color: flagged ? context.status.danger : context.status.safe,
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(child: Text(_summary(l, r), style: context.text.bodyLarge)),
                ],
              ),
            if (_sha != null) ...[
              const SizedBox(height: Space.l),
              Text('SHA-256', style: context.text.labelMedium),
              SelectableText(_sha!, style: context.text.bodySmall?.copyWith(fontFamily: 'monospace')),
            ],
            const SizedBox(height: Space.l),
            Text(l.vtPrivacy, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          ],
        ),
      ),
      actions: [
        if (r != null && r.found)
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: r.permalink.toString())),
            child: Text(l.vtCopyLink),
          ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
      ],
    );
  }

  static String _summary(AppLocalizations l, VtReport r) {
    if (!r.found) return l.vtNeverSeen;
    if (r.malicious == 0 && r.suspicious == 0) return l.vtClean(r.engines);
    return r.label == null ? l.vtFlagged(r.malicious, r.engines) : l.vtFlaggedAs(r.malicious, r.engines, r.label!);
  }
}
