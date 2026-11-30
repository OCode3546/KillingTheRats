import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/scan_models.dart';
import '../dashboard/dashboard_status.dart';
import 'scan_controller.dart';
import 'start_scan.dart';

class ScanScreen extends ConsumerWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(dashboardStatusProvider);
    final scanning = ref.watch(scanControllerProvider.select((s) => s.isScanning));
    final targets = ref.watch(scanTargetsProvider);
    final blocked =
        status.kind == DashboardStatusKind.signaturesMissing || status.kind == DashboardStatusKind.engineError;

    return PageFrame(
      title: 'Scan',
      subtitle: 'Choose what to check for malware',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (blocked) ...[
            InfoBanner(
              icon: Icons.error_outline,
              message: status.kind == DashboardStatusKind.signaturesMissing
                  ? 'Virus signatures are missing, so scans can’t run yet. See the Dashboard for how to fix this.'
                  : 'The scanner could not be started: ${status.message ?? 'unknown error'}',
              background: context.status.dangerContainer,
              foreground: context.theme.brightness == Brightness.dark
                  ? context.status.danger
                  : context.colors.onSurface,
              action: TextButton(onPressed: () => context.go(Routes.dashboard), child: const Text('Open Dashboard')),
            ),
            const SizedBox(height: Space.l),
          ],
          if (scanning) ...[
            InfoBanner(
              icon: Icons.radar,
              message: 'A scan is running.',
              background: context.colors.secondaryContainer,
              foreground: context.colors.onSecondaryContainer,
              action: TextButton(onPressed: () => context.go(Routes.scanProgress), child: const Text('View progress')),
            ),
            const SizedBox(height: Space.l),
          ],
          _ScanOption(
            key: const Key('scan-quick'),
            icon: Icons.bolt,
            title: 'Quick scan',
            description:
                'Checks the places malware usually lands or hides: downloads, desktop, documents and '
                'programs that start automatically. Takes a few minutes.',
            details: targets.quick(),
            actionLabel: 'Start Quick Scan',
            enabled: !blocked && !scanning,
            onStart: () => startScan(context, ref, ScanType.quick),
            primary: true,
          ),
          const SizedBox(height: Space.l),
          _ScanOption(
            key: const Key('scan-full'),
            icon: Icons.storage,
            title: 'Full scan',
            description:
                'Checks every file on your computer, including inside archives. '
                'Can take an hour or more; you can keep working meanwhile.',
            details: targets.full(),
            actionLabel: 'Start Full Scan',
            enabled: !blocked && !scanning,
            onStart: () => startScan(context, ref, ScanType.full),
          ),
          const SizedBox(height: Space.l),
          _CustomScanCard(enabled: !blocked && !scanning),
        ],
      ),
    );
  }
}

class _ScanOption extends StatelessWidget {
  const _ScanOption({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.details,
    required this.actionLabel,
    required this.enabled,
    required this.onStart,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final List<String> details;
  final String actionLabel;
  final bool enabled;
  final VoidCallback onStart;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final button = primary
        ? FilledButton(onPressed: enabled ? onStart : null, child: Text(actionLabel))
        : OutlinedButton(onPressed: enabled ? onStart : null, child: Text(actionLabel));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OptionIcon(icon: icon),
            const SizedBox(width: Space.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleLarge),
                  const SizedBox(height: Space.xs),
                  Text(description, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: Space.m),
                    Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [for (final d in details) _PathChip(path: d)],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: Space.l),
            button,
          ],
        ),
      ),
    );
  }
}

class _OptionIcon extends StatelessWidget {
  const _OptionIcon({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    decoration: BoxDecoration(color: context.colors.primaryContainer, borderRadius: BorderRadius.circular(12)),
    child: Icon(icon, color: context.colors.onPrimaryContainer),
  );
}

class _PathChip extends StatelessWidget {
  const _PathChip({required this.path, this.onRemove});
  final String path;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 360),
      padding: EdgeInsets.fromLTRB(Space.m, Space.xs + 1, onRemove == null ? Space.m : Space.xs, Space.xs + 1),
      decoration: BoxDecoration(color: context.colors.surfaceContainerHigh, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.folder_outlined, size: 14, color: context.colors.onSurfaceVariant),
          const SizedBox(width: Space.xs + 2),
          Flexible(
            child: Text(path, style: context.text.bodySmall, overflow: TextOverflow.ellipsis, maxLines: 1),
          ),
          if (onRemove != null)
            InkWell(
              onTap: onRemove,
              customBorder: const CircleBorder(),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.close, size: 14, semanticLabel: 'Remove $path'),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomScanCard extends ConsumerStatefulWidget {
  const _CustomScanCard({required this.enabled});
  final bool enabled;

  @override
  ConsumerState<_CustomScanCard> createState() => _CustomScanCardState();
}

class _CustomScanCardState extends ConsumerState<_CustomScanCard> {
  final _paths = <String>[];
  bool _dragging = false;

  void _add(Iterable<String> paths) {
    setState(() {
      for (final p in paths) {
        if (p.isNotEmpty && !_paths.contains(p)) _paths.add(p);
      }
    });
  }

  Future<void> _pickFolder() async {
    final dir = await getDirectoryPath(confirmButtonText: 'Scan this folder');
    if (dir != null) _add([dir]);
  }

  Future<void> _pickFiles() async {
    final files = await openFiles(confirmButtonText: 'Scan');
    _add(files.map((f) => f.path));
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _dragging ? context.colors.primary : context.colors.outlineVariant;
    return DropTarget(
      enable: widget.enabled,
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (details) {
        setState(() => _dragging = false);
        _add(details.files.map((f) => f.path));
      },
      child: Card(
        key: const Key('scan-custom'),
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _OptionIcon(icon: Icons.folder_open),
              const SizedBox(width: Space.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Custom scan', style: context.text.titleLarge),
                    const SizedBox(height: Space.xs),
                    Text(
                      'Pick folders or files, or drag them onto this card.',
                      style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: Space.m),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: double.infinity,
                      padding: const EdgeInsets.all(Space.l),
                      decoration: BoxDecoration(
                        color: _dragging ? context.colors.primaryContainer.withValues(alpha: 0.4) : null,
                        borderRadius: BorderRadius.circular(Radii.control),
                        border: Border.all(color: borderColor, width: _dragging ? 2 : 1),
                      ),
                      child: _paths.isEmpty
                          ? Row(
                              children: [
                                Icon(Icons.file_download_outlined, color: context.colors.onSurfaceVariant),
                                const SizedBox(width: Space.s),
                                Text(
                                  _dragging ? 'Drop to add' : 'Drop files or folders here',
                                  style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                                ),
                              ],
                            )
                          : Wrap(
                              spacing: Space.s,
                              runSpacing: Space.s,
                              children: [
                                for (final p in _paths)
                                  _PathChip(path: p, onRemove: () => setState(() => _paths.remove(p))),
                              ],
                            ),
                    ),
                    const SizedBox(height: Space.m),
                    Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [
                        TextButton.icon(
                          onPressed: widget.enabled ? _pickFolder : null,
                          icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                          label: const Text('Choose folder…'),
                        ),
                        TextButton.icon(
                          onPressed: widget.enabled ? _pickFiles : null,
                          icon: const Icon(Icons.description_outlined, size: 18),
                          label: const Text('Choose files…'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.l),
              OutlinedButton(
                onPressed: widget.enabled && _paths.isNotEmpty
                    ? () => startScan(context, ref, ScanType.custom, customPaths: List.of(_paths))
                    : null,
                child: const Text('Start Custom Scan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
