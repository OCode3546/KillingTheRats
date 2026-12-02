import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../models/scan_models.dart';
import '../scan/start_scan.dart';
import '../settings/settings_controller.dart';
import '../settings/settings_screen.dart' show folderPickerProvider;
import '../updates/update_controller.dart';
import '../../l10n/generated/app_localizations.dart';

/// Opens System Settings → Privacy & Security → Full Disk Access (macOS).
final openFullDiskAccessProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await Process.run('open', ['x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles']);
  },
);

/// Whether to show the Full Disk Access step; overridden in tests.
final isMacOSProvider = Provider<bool>((ref) => Platform.isMacOS);

enum _Step { welcome, signatures, diskAccess, folders, firstScan }

/// First run (Phase 10): what the app does → download signatures → (macOS)
/// Full Disk Access → choose watched folders → first Quick Scan.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _Step _step = _Step.welcome;

  List<_Step> get _steps => [
    _Step.welcome,
    _Step.signatures,
    if (ref.read(isMacOSProvider)) _Step.diskAccess,
    _Step.folders,
    _Step.firstScan,
  ];

  void _next() {
    final steps = _steps;
    final i = steps.indexOf(_step);
    setState(() {
      _step = steps[i + 1];
      if (_step == _Step.signatures) {
        final sig = ref.read(signatureInfoProvider);
        if (!sig.hasValue || sig.hasError) ref.read(updateControllerProvider.notifier).check(manual: true);
      }
    });
  }

  Future<void> _finish({bool quickScan = false}) async {
    await ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingDone: true));
    if (!mounted) return;
    if (quickScan) {
      startScan(context, ref, ScanType.quick);
    } else {
      context.go(Routes.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l.onbStep(steps.indexOf(_step) + 1, steps.length),
                    style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: Space.s),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: (steps.indexOf(_step) + 1) / steps.length,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: Space.l),
                switch (_step) {
                  _Step.welcome => _Welcome(onNext: _next),
                  _Step.signatures => _Signatures(onNext: _next),
                  _Step.diskAccess => _DiskAccess(onNext: _next),
                  _Step.folders => _Folders(onNext: _next),
                  _Step.firstScan => _FirstScan(onScan: () => _finish(quickScan: true), onSkip: _finish),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onNext});
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.colors.primary),
          const SizedBox(width: Space.m),
          Expanded(child: Text(text, style: context.text.bodyLarge)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.onbWelcome, style: context.text.headlineMedium),
        const SizedBox(height: Space.l),
        point(Icons.radar, l.onbPointScan),
        point(Icons.shield_outlined, l.onbPointWatch),
        point(Icons.inventory_2_outlined, l.onbPointQuarantine),
        point(Icons.handshake_outlined, l.onbPointAlongside(Platform.isMacOS ? 'XProtect' : 'Microsoft Defender')),
        const SizedBox(height: Space.l),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: onNext, child: Text(l.onbContinue)),
        ),
      ],
    );
  }
}

class _Signatures extends ConsumerWidget {
  const _Signatures({required this.onNext});
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(updateControllerProvider);
    final sig = ref.watch(signatureInfoProvider);
    final ready = sig.hasValue && !sig.hasError;
    final l = AppLocalizations.of(context);

    final Widget body;
    if (ready) {
      body = InfoBanner(
        icon: Icons.check_circle,
        message: l.onbSignaturesReady(sig.value!.version),
        background: context.status.safeContainer,
        foreground: context.theme.brightness == Brightness.dark ? context.status.safe : context.colors.onSurface,
      );
    } else if (update.running || sig.isLoading) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: Space.s),
          MiddleEllipsisText(
            update.progress ?? (update.running ? l.onbContactingMirror : l.onbLoadingSignatures),
            style: context.text.bodySmall,
          ),
        ],
      );
    } else {
      body = InfoBanner(
        icon: Icons.error_outline,
        message: update.lastError ?? l.onbDownloadFailed,
        background: context.status.dangerContainer,
        foreground: context.theme.brightness == Brightness.dark ? context.status.danger : context.colors.onSurface,
        action: TextButton(
          onPressed: () => ref.read(updateControllerProvider.notifier).check(manual: true),
          child: Text(l.retry),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.onbDownloadingTitle, style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(l.onbDownloadingBody, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Space.xl),
        body,
        const SizedBox(height: Space.xl),
        Row(
          children: [
            if (!ready) TextButton(onPressed: onNext, child: Text(l.onbSkipForNow)) else const SizedBox.shrink(),
            const Spacer(),
            FilledButton(onPressed: ready ? onNext : null, child: Text(l.onbContinue)),
          ],
        ),
      ],
    );
  }
}

class _DiskAccess extends ConsumerWidget {
  const _DiskAccess({required this.onNext});
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.onbFdaTitle, style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(l.onbFdaBody, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Space.l),
        for (final (i, step) in [l.onbFdaStep1, l.onbFdaStep2, l.onbFdaStep3].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: Text('${i + 1}. $step', style: context.text.bodyLarge),
          ),
        const SizedBox(height: Space.m),
        Text(l.onbFdaSkip, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Space.xl),
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.end,
          overflowSpacing: Space.m,
          children: [
            OutlinedButton.icon(
              onPressed: () => ref.read(openFullDiskAccessProvider)(),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l.onbOpenSystemSettings),
            ),
            FilledButton(onPressed: onNext, child: Text(l.onbContinue)),
          ],
        ),
      ],
    );
  }
}

/// Which folders real-time protection watches.
class _Folders extends ConsumerWidget {
  const _Folders({required this.onNext});
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final folders = ref.watch(watchedFoldersProvider);
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.onbFoldersTitle, style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(l.onbFoldersBody, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Space.l),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.protectionTitle),
          value: s.protectionEnabled,
          onChanged: (v) => ctrl.update((s) => s.copyWith(protectionEnabled: v)),
        ),
        for (final f in folders)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.folder_outlined),
            title: MiddleEllipsisText(f, style: context.text.bodyMedium),
            trailing: IconButton(
              tooltip: l.protectionStopWatching(f),
              icon: const Icon(Icons.close, size: 18),
              onPressed: folders.length <= 1
                  ? null
                  : () => ctrl.update((s) => s.copyWith(watchedFolders: [...folders]..remove(f))),
            ),
          ),
        TextButton.icon(
          onPressed: () async {
            final dir = await ref.read(folderPickerProvider)(l.protectionPickFolder);
            if (dir != null && !folders.contains(dir)) {
              await ctrl.update((s) => s.copyWith(watchedFolders: [...folders, dir]));
            }
          },
          icon: const Icon(Icons.add, size: 18),
          label: Text(l.protectionAddFolder),
        ),
        const SizedBox(height: Space.xl),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: onNext, child: Text(l.onbContinue)),
        ),
      ],
    );
  }
}

/// Offer the first Quick Scan.
class _FirstScan extends StatelessWidget {
  const _FirstScan({required this.onScan, required this.onSkip});
  final VoidCallback onScan;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.onbFirstScanTitle, style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(l.onbFirstScanBody, style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Space.xl),
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.end,
          overflowSpacing: Space.m,
          children: [
            TextButton(onPressed: onSkip, child: Text(l.onbGoToDashboard)),
            FilledButton.icon(
              onPressed: onScan,
              icon: const Icon(Icons.radar, size: 18),
              label: Text(l.onbRunQuickScan),
            ),
          ],
        ),
      ],
    );
  }
}
