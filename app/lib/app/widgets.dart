import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'theme.dart';

/// Page scaffold for the content area: title, optional subtitle and actions,
/// scrollable body constrained to a comfortable reading width.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.child,
    this.scrollable = true,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: context.text.headlineSmall)),
              if (subtitle != null) ...[
                const SizedBox(height: Space.xs),
                Text(subtitle!, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              ],
            ],
          ),
        ),
        ...actions.expand((a) => [const SizedBox(width: Space.s), a]),
      ],
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: scrollable ? MainAxisSize.min : MainAxisSize.max,
      children: [
        header,
        const SizedBox(height: Space.xl),
        if (scrollable) child else Expanded(child: child),
      ],
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: scrollable
            ? SingleChildScrollView(padding: const EdgeInsets.all(Space.xxl), child: body)
            : Padding(padding: const EdgeInsets.all(Space.xxl), child: body),
      ),
    );
  }
}

/// Centered icon + message + optional action, for empty and error states.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.color,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.primary;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: c.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, size: 36, color: c),
              ),
              const SizedBox(height: Space.l),
              Text(title, style: context.text.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: Space.s),
              Text(
                message,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              if (action != null) ...[const SizedBox(height: Space.xl), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Coloured banner for inline warnings ("12 files couldn't be read").
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.background,
    required this.foreground,
    this.action,
  });

  final IconData icon;
  final String message;
  final Color background;
  final Color foreground;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(Radii.control)),
      child: Row(
        children: [
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(message, style: context.text.bodyMedium?.copyWith(color: foreground)),
          ),
          if (action != null) ...[const SizedBox(width: Space.m), action!],
        ],
      ),
    );
  }
}

/// Label + big number, used in scan summaries.
class Metric extends StatelessWidget {
  const Metric({super.key, required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Space.xs),
        Text(
          value,
          style: context.text.headlineSmall?.copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}

/// Single-line path that keeps both ends visible ("/Users/me/…/file.zip").
class MiddleEllipsisText extends StatelessWidget {
  const MiddleEllipsisText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = style ?? DefaultTextStyle.of(context).style;
        final charWidth = (s.fontSize ?? 14) * 0.56;
        final max = constraints.maxWidth.isFinite ? (constraints.maxWidth / charWidth).floor() : text.length;
        return Tooltip(
          message: text,
          child: Text(ellipsizeMiddle(text, max), style: s, maxLines: 1, overflow: TextOverflow.clip, softWrap: false),
        );
      },
    );
  }
}
