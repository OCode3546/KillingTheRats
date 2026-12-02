import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/startup_models.dart';
import '../detection/detection_controller.dart';
import '../detection/virustotal_dialog.dart';
import '../onboarding/onboarding_screen.dart' show isMacOSProvider;
import 'startup_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels.dart';

class StartupScreen extends ConsumerStatefulWidget {
  const StartupScreen({super.key});

  @override
  ConsumerState<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends ConsumerState<StartupScreen> {
  bool _showSystem = false;

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(startupServiceProvider);
    final s = ref.watch(startupControllerProvider);
    final ctrl = ref.read(startupControllerProvider.notifier);
    final isMac = ref.watch(isMacOSProvider);
    final vt = ref.watch(virusTotalClientProvider) != null;
    final l = AppLocalizations.of(context);

    if (!service.isSupported) {
      return PageFrame(
        title: l.startupTitle,
        child: EmptyState(
          icon: Icons.rocket_launch_outlined,
          title: l.startupUnsupported,
          message: l.startupUnsupportedMessage,
        ),
      );
    }

    final all = s.all;
    final hidden = all.where((i) => i.isSystem).length;
    final shown = _showSystem ? all : all.where((i) => !i.isSystem).toList();
    final suspicious = s.suspiciousCount;

    return PageFrame(
      title: l.startupTitle,
      subtitle: s.loaded
          ? '${l.startupCount(all.length)}${suspicious == 0 ? '' : ' · ${l.startupSuspiciousCount(suspicious)}'}'
          : l.startupSubtitle,
      actions: [
        if (isMac)
          OutlinedButton.icon(
            onPressed: s.loginItemsLoading ? null : ctrl.loadLoginItems,
            icon: const Icon(Icons.login, size: 18),
            label: Text(s.loginItemsLoaded ? l.startupLoginChecked : l.startupCheckLogin),
          ),
        IconButton(tooltip: l.refresh, onPressed: s.loading ? null : ctrl.refresh, icon: const Icon(Icons.refresh)),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.error != null) ...[
            InfoBanner(
              icon: Icons.error_outline,
              message: l.startupListError('${s.error}'),
              background: context.status.dangerContainer,
              foreground: context.colors.onSurface,
            ),
            const SizedBox(height: Space.l),
          ],
          if (suspicious > 0) ...[
            InfoBanner(
              icon: Icons.warning_amber_rounded,
              message: l.startupSuspiciousBanner(suspicious),
              background: context.status.warningContainer,
              foreground: context.colors.onSurface,
            ),
            const SizedBox(height: Space.l),
          ],
          if (s.loginError != null) ...[
            InfoBanner(
              icon: Icons.lock_outline,
              message: s.loginError!,
              background: context.status.warningContainer,
              foreground: context.colors.onSurface,
            ),
            const SizedBox(height: Space.l),
          ],
          if (s.actionError != null) ...[
            InfoBanner(
              icon: Icons.error_outline,
              message: s.actionError!,
              background: context.status.dangerContainer,
              foreground: context.colors.onSurface,
            ),
            const SizedBox(height: Space.l),
          ],
          if (hidden > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text(l.startupShowSystem(isMac ? 'Apple' : 'Microsoft', hidden)),
                selected: _showSystem,
                onSelected: (v) => setState(() => _showSystem = v),
              ),
            ),
          if (hidden > 0) const SizedBox(height: Space.m),
          if (s.loading && !s.loaded)
            const Padding(
              padding: EdgeInsets.all(Space.xxl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (shown.isEmpty && s.error == null)
            Card(
              child: EmptyState(
                icon: Icons.rocket_launch_outlined,
                title: l.startupNothing,
                message: l.startupNothingMessage,
              ),
            )
          else if (shown.isNotEmpty)
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
                    _StartupRow(
                      item: shown[i],
                      busy: s.busy.contains(shown[i].key),
                      canToggle: ctrl.canToggle(shown[i]),
                      virusTotal: vt,
                      onToggle: (v) => ctrl.setEnabled(shown[i], v),
                      onScan: () async {
                        final started = await ctrl.scan(shown[i]);
                        if (!context.mounted) return;
                        if (started) {
                          context.go(Routes.scanProgress);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.scanAlreadyRunning)));
                        }
                      },
                      onVirusTotal: () => showVirusTotalDialog(context, ref, shown[i].program!),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StartupRow extends StatelessWidget {
  const _StartupRow({
    required this.item,
    required this.busy,
    required this.canToggle,
    required this.virusTotal,
    required this.onToggle,
    required this.onScan,
    required this.onVirusTotal,
  });

  final StartupItem item;
  final bool busy;
  final bool canToggle;
  final bool virusTotal;
  final ValueChanged<bool> onToggle;
  final VoidCallback onScan;
  final VoidCallback onVirusTotal;

  @override
  Widget build(BuildContext context) {
    final i = item;
    final l = AppLocalizations.of(context);
    final (icon, color) = i.suspicious
        ? (Icons.warning_amber_rounded, context.status.warning)
        : i.signature.isTrusted
        ? (Icons.verified_outlined, context.status.safe)
        : (Icons.help_outline, context.colors.onSurfaceVariant);
    final reasons = [
      for (final f in i.flags)
        if (f != StartupFlag.unsigned && f != StartupFlag.adhoc) f.localized(l),
    ];
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final canScan = i.program != null && i.programExists;

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.s, Space.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, color: color, semanticLabel: i.suspicious ? l.suspicious : null),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(i.name, style: context.text.titleSmall),
                    _Tag(i.kind.localized(l)),
                    if (i.systemWide) _Tag(l.startupAllUsers),
                    if (!i.enabled) _Tag(l.off),
                    if (i.suspicious) _Tag(l.suspicious, color: context.status.warning),
                  ],
                ),
                const SizedBox(height: 2),
                MiddleEllipsisText(i.command ?? i.program ?? i.location, style: muted),
                const SizedBox(height: 2),
                Text(_signatureLine(l, i), style: muted?.copyWith(color: i.signature.isTrusted ? null : color)),
                for (final r in reasons) Text('• $r', style: muted),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(Space.m),
              child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            PopupMenuButton<String>(
              tooltip: l.startupActionsFor(i.name),
              onSelected: (v) {
                switch (v) {
                  case 'scan':
                    onScan();
                  case 'vt':
                    onVirusTotal();
                  case 'off':
                    onToggle(false);
                  case 'on':
                    onToggle(true);
                  case 'copy':
                    Clipboard.setData(ClipboardData(text: i.location));
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'scan', enabled: canScan, child: Text(l.startupScanProgram)),
                if (virusTotal) PopupMenuItem(value: 'vt', enabled: canScan, child: Text(l.checkVirusTotal)),
                if (i.enabled)
                  PopupMenuItem(
                    value: 'off',
                    enabled: canToggle,
                    child: Text(canToggle ? l.startupTurnOff : l.startupTurnOffAdmin),
                  )
                else
                  PopupMenuItem(value: 'on', enabled: canToggle, child: Text(l.startupTurnOn)),
                PopupMenuItem(value: 'copy', child: Text(l.startupCopyLocation)),
              ],
            ),
        ],
      ),
    );
  }

  static String _signatureLine(AppLocalizations l, StartupItem i) {
    if (i.program == null) return l.sigProgramUnknown;
    if (!i.programExists) return l.sigProgramMissing;
    return switch (i.signature) {
      SignatureState.system || SignatureState.signed => l.sigSignedBy(i.signer ?? l.sigKnownDeveloper),
      SignatureState.invalid => l.sigInvalid,
      SignatureState.adhoc => l.sigAdhoc,
      SignatureState.unsigned => l.sigUnsigned,
      SignatureState.unknown => l.sigUnknown,
    };
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: c.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: context.text.labelSmall?.copyWith(color: c)),
    );
  }
}
