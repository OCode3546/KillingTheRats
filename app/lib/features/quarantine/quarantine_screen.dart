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

/// Asks where to put a restored file; overridden in tests.
final restoreLocationPickerProvider = Provider<Future<String?> Function(String suggestedPath)>(
  (ref) => (suggested) async {
    final loc = await getSaveLocation(
      initialDirectory: p.dirname(suggested),
      suggestedName: p.basename(suggested),
      confirmButtonText: 'Restore here',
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
    try {
      await service.restore(item);
      _snack('${p.basename(item.originalPath)} was restored.');
    } on RestoreDestinationException catch (e) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Choose where to restore'),
          content: Text(
            e.conflict == RestoreConflict.fileExists
                ? 'There is already a file at\n${e.path}\n\nPick another name or folder for the restored file.'
                : 'The original folder no longer exists:\n${p.dirname(e.path)}\n\nPick a folder for the restored file.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Choose…')),
          ],
        ),
      );
      if (ok != true) return;
      final dest = await ref.read(restoreLocationPickerProvider)(item.originalPath);
      if (dest == null) return;
      await service.restore(item, destination: dest);
      _snack('${p.basename(item.originalPath)} was restored to $dest.');
    }
  });

  Future<void> _delete(QuarantineItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: Text(
          '“${p.basename(item.originalPath)}” (${item.threatName}) will be removed from quarantine and '
          'deleted for good. This can’t be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.status.danger,
              foregroundColor: context.status.onDanger,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete permanently'),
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

    return PageFrame(
      title: 'Quarantine',
      subtitle: 'Files here are encoded and locked away, so they can’t run. Restore them if they are safe.',
      child: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Card(
          child: EmptyState(icon: Icons.error_outline, title: 'Couldn’t read the quarantine list', message: '$e'),
        ),
        data: (list) => list.isEmpty
            ? Card(
                child: EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Quarantine is empty',
                  message: 'When a scan finds a threat, choose Quarantine to lock it away here.',
                  action: OutlinedButton(onPressed: () => context.go(Routes.scan), child: const Text('Run a scan')),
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
                  '${item.threatName} · ${formatBytes(item.size)} · quarantined ${formatRelative(item.quarantinedAt, now)}',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                Tooltip(
                  message: 'SHA-256 ${item.sha256}',
                  child: MiddleEllipsisText(
                    'From ${p.dirname(item.originalPath)}',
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
          OutlinedButton(onPressed: busy ? null : onRestore, child: const Text('Restore')),
          const SizedBox(width: Space.s),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.status.danger),
            onPressed: busy ? null : onDelete,
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
  }
}
