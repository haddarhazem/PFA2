import 'package:flutter/material.dart';

/// Press feedback for primary controls: scales to 0.97 while pressed
/// (ease-out, 120 ms) so the button visibly hears the finger, then springs
/// back. Wraps the child without taking its taps.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (!widget.enabled || _down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduce ? 0.97 : 1,
        duration: Duration(milliseconds: _down ? 120 : 200),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
