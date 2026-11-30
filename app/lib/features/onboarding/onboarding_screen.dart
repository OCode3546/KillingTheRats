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
                    'Step ${steps.indexOf(_step) + 1} of ${steps.length}',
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
        Text('Welcome to KillingTheRats', style: context.text.headlineMedium),
        const SizedBox(height: Space.l),
        point(Icons.radar, 'Scan files, folders or your whole computer for known malware with the ClamAV engine.'),
        point(Icons.shield_outlined, 'Watch your Downloads and Desktop and check new files as they arrive.'),
        point(
          Icons.inventory_2_outlined,
          'Lock threats away in quarantine, where they can’t run. Restore them any time.',
        ),
        point(
          Icons.handshake_outlined,
          'Works alongside ${Platform.isMacOS ? 'XProtect' : 'Microsoft Defender'}; keep that turned on.',
        ),
        const SizedBox(height: Space.l),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: onNext, child: const Text('Continue')),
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

    final Widget body;
    if (ready) {
      body = InfoBanner(
        icon: Icons.check_circle,
        message: 'Virus definitions are ready (version ${sig.value!.version}).',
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
            update.progress ?? (update.running ? 'Contacting the ClamAV mirror…' : 'Loading the signatures…'),
            style: context.text.bodySmall,
          ),
        ],
      );
    } else {
      body = InfoBanner(
        icon: Icons.error_outline,
        message: update.lastError ?? 'The virus definitions could not be downloaded.',
        background: context.status.dangerContainer,
        foreground: context.theme.brightness == Brightness.dark ? context.status.danger : context.colors.onSurface,
        action: TextButton(
          onPressed: () => ref.read(updateControllerProvider.notifier).check(manual: true),
          child: const Text('Retry'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Downloading virus definitions…', style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(
          'KillingTheRats needs ClamAV’s signature database (about 250 MB) to recognise malware. '
          'It is downloaded once and then kept up to date in the background.',
          style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: Space.xl),
        body,
        const SizedBox(height: Space.xl),
        Row(
          children: [
            if (!ready) TextButton(onPressed: onNext, child: const Text('Skip for now')) else const SizedBox.shrink(),
            const Spacer(),
            FilledButton(onPressed: ready ? onNext : null, child: const Text('Continue')),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Allow Full Disk Access', style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(
          'macOS protects folders like Mail, Messages, Safari and other apps’ data. To scan them, '
          'KillingTheRats needs Full Disk Access:',
          style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: Space.l),
        for (final (i, step) in [
          'Click “Open System Settings”.',
          'Turn on KillingTheRats in the list (add it with + if it isn’t there).',
          'Come back here and click Finish.',
        ].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: Text('${i + 1}. $step', style: context.text.bodyLarge),
          ),
        const SizedBox(height: Space.m),
        Text(
          'You can skip this; scans then report the folders they couldn’t read.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: Space.xl),
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.end,
          overflowSpacing: Space.m,
          children: [
            OutlinedButton.icon(
              onPressed: () => ref.read(openFullDiskAccessProvider)(),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Open System Settings'),
            ),
            FilledButton(onPressed: onNext, child: const Text('Continue')),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Watch your folders', style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(
          'Real-time protection checks new and changed files in these folders within seconds, even when '
          'this window is closed. Downloads and Desktop are where most malware arrives.',
          style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: Space.l),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Real-time protection'),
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
              tooltip: 'Stop watching $f',
              icon: const Icon(Icons.close, size: 18),
              onPressed: folders.length <= 1
                  ? null
                  : () => ctrl.update((s) => s.copyWith(watchedFolders: [...folders]..remove(f))),
            ),
          ),
        TextButton.icon(
          onPressed: () async {
            final dir = await ref.read(folderPickerProvider)('Watch this folder');
            if (dir != null && !folders.contains(dir)) {
              await ctrl.update((s) => s.copyWith(watchedFolders: [...folders, dir]));
            }
          },
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add folder…'),
        ),
        const SizedBox(height: Space.xl),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: onNext, child: const Text('Continue')),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Run your first scan', style: context.text.headlineMedium),
        const SizedBox(height: Space.m),
        Text(
          'A Quick Scan checks Downloads, Desktop, Documents and the places programs use to start with your '
          'computer. It usually takes a few minutes, and you can keep working meanwhile.',
          style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: Space.xl),
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.end,
          overflowSpacing: Space.m,
          children: [
            TextButton(onPressed: onSkip, child: const Text('Go to the dashboard')),
            FilledButton.icon(
              onPressed: onScan,
              icon: const Icon(Icons.radar, size: 18),
              label: const Text('Run Quick Scan'),
            ),
          ],
        ),
      ],
    );
  }
}
