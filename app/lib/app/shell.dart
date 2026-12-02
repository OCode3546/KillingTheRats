import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/dashboard/dashboard_status.dart';
import '../features/protection/protection_controller.dart';
import '../features/scan/scan_controller.dart';
import '../services/agent/agent_supervisor.dart';
import '../l10n/generated/app_localizations.dart';
import 'providers.dart';
import 'routes.dart';
import 'theme.dart';

class _NavItem {
  const _NavItem(this.label, this.icon, this.selectedIcon, this.route);
  final String Function(AppLocalizations l) label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

String _navDashboard(AppLocalizations l) => l.navDashboard;
String _navScan(AppLocalizations l) => l.navScan;
String _navProtection(AppLocalizations l) => l.navProtection;
String _navStartup(AppLocalizations l) => l.navStartup;
String _navQuarantine(AppLocalizations l) => l.navQuarantine;
String _navHistory(AppLocalizations l) => l.navHistory;
String _navSettings(AppLocalizations l) => l.navSettings;

const _items = [
  _NavItem(_navDashboard, Icons.space_dashboard_outlined, Icons.space_dashboard, Routes.dashboard),
  _NavItem(_navScan, Icons.radar_outlined, Icons.radar, Routes.scan),
  _NavItem(_navProtection, Icons.shield_outlined, Icons.shield, Routes.protection),
  _NavItem(_navStartup, Icons.rocket_launch_outlined, Icons.rocket_launch, Routes.startup),
  _NavItem(_navQuarantine, Icons.inventory_2_outlined, Icons.inventory_2, Routes.quarantine),
  _NavItem(_navHistory, Icons.history_outlined, Icons.history, Routes.history),
  _NavItem(_navSettings, Icons.settings_outlined, Icons.settings, Routes.settings),
];

/// Left sidebar + content area.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keyboard navigation (Phase 10): Cmd (macOS) / Ctrl + 1…7 opens a section.
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
    ];
    return CallbackShortcuts(
      bindings: {
        for (var i = 0; i < _items.length; i++)
          SingleActivator(digits[i], meta: mac, control: !mac): () => context.go(_items[i].route),
      },
      child: Focus(autofocus: true, child: _scaffold(context)),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Sidebar(location: location),
          VerticalDivider(width: 1, color: context.colors.outlineVariant.withValues(alpha: 0.5)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AgentBanner(),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.location});

  final String location;

  bool _isSelected(_NavItem item) =>
      item.route == Routes.dashboard ? location == Routes.dashboard : location.startsWith(item.route);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scanning = ref.watch(scanControllerProvider.select((s) => s.isScanning));
    final pending = ref.watch(scanControllerProvider.select((s) => s.pendingThreats));
    final protection = ref.watch(protectionControllerProvider.select((s) => s.phase));

    return Container(
      width: 232,
      color: context.colors.surfaceContainerLow,
      padding: const EdgeInsets.fromLTRB(Space.m, Space.xl, Space.m, Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Brand(),
          const SizedBox(height: Space.xxl),
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: _NavTile(
                item: item,
                selected: _isSelected(item),
                trailing: switch (item.route) {
                  Routes.scan when scanning => const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  Routes.scan when pending > 0 => _Badge(count: pending),
                  Routes.protection => _ProtectionDot(phase: protection),
                  _ => null,
                },
                onTap: () {
                  if (item.route == Routes.scan && scanning) {
                    context.go(Routes.scanProgress);
                  } else {
                    context.go(item.route);
                  }
                },
              ),
            ),
          const Spacer(),
          const _EngineFooter(),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: context.colors.primary, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.shield, color: context.colors.onPrimary, size: 22),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(
              'KillingTheRats',
              style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.item, required this.selected, required this.onTap, this.trailing});

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? context.colors.onSecondaryContainer : context.colors.onSurfaceVariant;
    final label = item.label(AppLocalizations.of(context));
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? context.colors.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.control),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.m - 2),
            child: Row(
              children: [
                Icon(selected ? item.selectedIcon : item.icon, size: 20, color: fg),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    label,
                    style: context.text.labelLarge?.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: context.status.danger, borderRadius: BorderRadius.circular(999)),
      child: Text(
        '$count',
        style: context.text.labelSmall?.copyWith(color: context.status.onDanger, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ProtectionDot extends StatelessWidget {
  const _ProtectionDot({required this.phase});
  final ProtectionPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (color, label) = switch (phase) {
      ProtectionPhase.on => (context.status.safe, l.protDotOn),
      ProtectionPhase.starting || ProtectionPhase.waiting => (context.colors.onSurfaceVariant, l.protDotStarting),
      ProtectionPhase.paused => (context.status.warning, l.protDotPaused),
      ProtectionPhase.error => (context.status.danger, l.protDotError),
      ProtectionPhase.off => (context.colors.outline, l.protDotOff),
    };
    return Semantics(
      label: l.protDot(label),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// Small engine/signature status at the bottom of the sidebar.
class _EngineFooter extends ConsumerWidget {
  const _EngineFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(dashboardStatusProvider);
    final l = AppLocalizations.of(context);
    final (color, text) = switch (status.kind) {
      DashboardStatusKind.loading => (context.colors.onSurfaceVariant, l.footerLoading),
      DashboardStatusKind.signaturesMissing => (context.status.danger, l.footerMissing),
      DashboardStatusKind.engineError => (context.status.danger, l.statusEngineErrorTitle),
      DashboardStatusKind.outOfDate => (context.status.warning, l.statusOutOfDateTitle),
      _ => (context.status.safe, l.footerVersion(status.signatures?.version ?? '')),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: Space.s),
          Expanded(
            child: Text(
              text,
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Restarting protection…" while hs-agent is being restarted (Phase 8).
class AgentBanner extends ConsumerWidget {
  const AgentBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(agentStatusProvider).value;
    if (status == null || status.state == AgentState.ready || status.state == AgentState.starting) {
      return const SizedBox.shrink();
    }
    final failed = status.state == AgentState.failed;
    final bg = failed ? context.status.danger : context.status.warning;
    final fg = failed ? context.status.onDanger : context.status.onWarning;
    final l = AppLocalizations.of(context);
    final text = failed ? l.agentFailed(status.message ?? 'the scanner could not be started') : l.agentRestarting;
    return Semantics(
      liveRegion: true,
      container: true,
      label: text,
      excludeSemantics: true,
      child: Material(
        color: bg,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.s),
          child: Row(
            children: [
              if (failed)
                Icon(Icons.error_outline, size: 18, color: fg)
              else
                SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: fg)),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(
                  text,
                  style: context.text.bodyMedium?.copyWith(color: fg, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
