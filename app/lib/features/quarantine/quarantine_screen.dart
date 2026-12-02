import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/history_models.dart';
import '../../services/scanner_service.dart';
import '../history/history_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';

/// Asks where to put a restored file; overridden in tests.
final restoreLocationPickerProvider = Provider<Future<String?> Function(String suggestedPath)>(
  (ref) => (suggested) async {
    final loc = await getSaveLocation(
      initialDirectory: p.dirname(suggested),
      suggestedName: p.basename(suggested),
      confirmButtonText: currentL10n().quarantineRestoreHere,
    );
    return loc?.path;
  },
);

class QuarantineScreen extends ConsumerStatefulWidget {
  const QuarantineScreen({super.key});

  @override
  ConsumerState<QuarantineScreen> createState() => _QuarantineScreenState();
}

class _QuarantineScreenState extends ConsumerState<QuarantineScreen> {
  final _busy = <int>{};
  final _errors = <int, String>{};

  Future<void> _guard(QuarantineItem item, Future<void> Function() action) async {
    setState(() {
      _busy.add(item.id);
      _errors.remove(item.id);
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _errors[item.id] = e.toString());
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  Future<void> _restore(QuarantineItem item) => _guard(item, () async {
    final service = ref.read(quarantineServiceProvider);
    final l = AppLocalizations.of(context);
    try {
      await service.restore(item);
      _snack(l.quarantineRestored(p.basename(item.originalPath)));
    } on RestoreDestinationException catch (e) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l.quarantineChooseWhere),
          content: Text(
            e.conflict == RestoreConflict.fileExists
                ? l.quarantineFileExists(e.path)
                : l.quarantineFolderGone(p.dirname(e.path)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.choose)),
          ],
        ),
      );
      if (ok != true) return;
      final dest = await ref.read(restoreLocationPickerProvider)(item.originalPath);
      if (dest == null) return;
      await service.restore(item, destination: dest);
      _snack(l.quarantineRestoredTo(p.basename(item.originalPath), dest));
    }
  });

  Future<void> _delete(QuarantineItem item) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.quarantineDeleteTitle),
        content: Text(l.quarantineDeleteBody(p.basename(item.originalPath), item.threatName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.status.danger,
              foregroundColor: context.status.onDanger,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.deletePermanently),
          ),
        ],
      ),
    );
    if (ok == true) await _guard(item, () => ref.read(quarantineServiceProvider).deletePermanently(item));
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(quarantineItemsProvider);
    final now = ref.watch(clockProvider)();
    final l = AppLocalizations.of(context);

    return PageFrame(
      title: l.quarantineTitle,
      subtitle: l.quarantineSubtitle,
      child: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Card(
          child: EmptyState(icon: Icons.error_outline, title: l.quarantineReadError, message: '$e'),
        ),
        data: (list) => list.isEmpty
            ? Card(
                child: EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: l.quarantineEmpty,
                  message: l.quarantineEmptyMessage,
                  action: OutlinedButton(onPressed: () => context.go(Routes.scan), child: Text(l.runAScan)),
                ),
              )
            : Card(
                child: Column(
                  children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
                      _ItemRow(
                        item: list[i],
                        now: now,
                        busy: _busy.contains(list[i].id),
                        error: _errors[list[i].id],
                        onRestore: () => _restore(list[i]),
                        onDelete: () => _delete(list[i]),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.now,
    required this.busy,
    required this.error,
    required this.onRestore,
    required this.onDelete,
  });

  final QuarantineItem item;
  final DateTime now;
  final bool busy;
  final String? error;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.m, Space.m),
      child: Row(
        children: [
          Icon(Icons.inventory_2, color: context.status.safe),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.basename(item.originalPath), style: context.text.titleSmall, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  '${item.threatName} · ${formatBytes(item.size)} · ${l.quarantinedAgo(formatRelative(item.quarantinedAt, now))}',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                Tooltip(
                  message: 'SHA-256 ${item.sha256}',
                  child: MiddleEllipsisText(
                    l.quarantineFrom(p.dirname(item.originalPath)),
                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.xs),
                    child: Text(error!, style: context.text.bodySmall?.copyWith(color: context.status.danger)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          if (busy) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: Space.s),
          OutlinedButton(onPressed: busy ? null : onRestore, child: Text(l.restore)),
          const SizedBox(width: Space.s),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.status.danger),
            onPressed: busy ? null : onDelete,
            child: Text(l.deletePermanently),
          ),
        ],
      ),
    );
  }
}
