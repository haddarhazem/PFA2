import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'invoice_status.dart';

/// The signature: an invoice's progress set like the iron studs on a
/// Sidi Bou Said door. Uploaded, read, verified.
///
/// A reached stud is solid iron; the next one pulses while the document is
/// being read; a failure shows the read stud as a bougainvillea ring.
class StudRow extends StatelessWidget {
  const StudRow({
    super.key,
    required this.stage,
    this.size = 8,
    this.reachedColor,
    this.emptyColor,
    this.failureColor,
  });

  static const int count = 3;

  final InvoiceStage stage;
  final double size;

  /// Overrides for drawing the row on cobalt (iron studs on the door).
  final Color? reachedColor;
  final Color? emptyColor;
  final Color? failureColor;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final reached = stage.studs;
    final iron = reachedColor ?? p.iron;
    final empty = emptyColor ?? p.studEmpty;
    final failure = failureColor ?? p.attention;

    return Semantics(
      label: 'Progress: ${stage.label}',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(count, (i) {
            final Widget stud;
            if (i < reached) {
              stud = _Stud(size: size, color: iron, filled: true);
            } else if (i == reached && stage.isWorking) {
              stud = _PulsingStud(size: size, color: iron);
            } else if (i == reached && stage.isFailure) {
              stud = _Stud(size: size, color: failure, filled: false);
            } else {
              stud = _Stud(size: size, color: empty, filled: true);
            }
            return Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : size * 0.75),
              child: stud,
            );
          }),
        ),
      ),
    );
  }
}

class _Stud extends StatelessWidget {
  const _Stud({required this.size, required this.color, required this.filled});

  final double size;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? color : Colors.transparent,
        border: filled ? null : Border.all(color: color, width: 1.5),
      ),
    );
  }
}

/// The stud in progress: breathes between empty and iron. Rests (half
/// filled, no motion) when the system asks to remove animations.
class _PulsingStud extends StatefulWidget {
  const _PulsingStud({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  State<_PulsingStud> createState() => _PulsingStudState();
}

class _PulsingStudState extends State<_PulsingStud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(
        begin: 0.2,
        end: 0.9,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: _Stud(size: widget.size, color: widget.color, filled: true),
    );
  }
}
