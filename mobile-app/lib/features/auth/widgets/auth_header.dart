import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:invoice_scanner/core/theme/app_colors.dart';

/// The cobalt band that opens every sign-in screen: the product name as the
/// headline, then one plain sentence about what this screen does.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.subtitle, this.showBack = false});

  final String subtitle;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        width: double.infinity,
        color: p.cobalt,
        padding: EdgeInsets.fromLTRB(24, top + (showBack ? 4 : 28), 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showBack)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  tooltip: 'Back',
                  style: IconButton.styleFrom(foregroundColor: p.onCobalt),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                  icon: const Icon(Icons.arrow_back),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Invoice Scanner',
                  style: text.headlineMedium?.copyWith(color: p.onCobalt),
                ),
                const SizedBox(width: 12),
                _Mark(color: p.onCobalt),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: text.bodyLarge?.copyWith(color: p.onCobaltMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three studs in a row: the app's mark, drawn rather than imported.
class _Mark extends StatelessWidget {
  const _Mark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 7,
              height: 7,
              margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: i == 2 ? 0.45 : 1),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Question? Action" line under an auth form.
class AuthSwitchLine extends StatelessWidget {
  const AuthSwitchLine({
    super.key,
    required this.question,
    required this.action,
    required this.onPressed,
  });

  final String question;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(question, style: TextStyle(color: p.inkMuted)),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }
}
