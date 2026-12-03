import 'package:flutter/widgets.dart';

import 'avatar.dart';

/// Whether the OS asks for less motion ("reduce motion" / "remove
/// animations"). Anything that slides, scales, scrolls by itself or loops
/// must stand still (or jump) when this is true; short colour changes and
/// fades may stay.
bool systemReducesMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// True when motion is off for any reason: the OS asks for it, or
/// [Avatar.animationsEnabled] is off (widget tests, screenshots).
bool motionReduced(BuildContext context) =>
    !Avatar.animationsEnabled || systemReducesMotion(context);

/// [normal], or [Duration.zero] when the OS asks for less motion.
Duration motionDuration(BuildContext context, Duration normal) =>
    systemReducesMotion(context) ? Duration.zero : normal;

/// Puts iOS's "Reduce Motion" into [MediaQueryData.disableAnimations], which
/// Flutter sets only for Android and the web (iOS has a flag of its own), so
/// that everything in the app reads one setting. Sits at the app's root.
class ReduceMotionScope extends StatefulWidget {
  const ReduceMotionScope({super.key, required this.child});

  final Widget child;

  @override
  State<ReduceMotionScope> createState() => _ReduceMotionScopeState();
}

class _ReduceMotionScopeState extends State<ReduceMotionScope> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final ios = View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion;
    return MediaQuery(
      data: media.copyWith(disableAnimations: media.disableAnimations || ios),
      child: widget.child,
    );
  }
}
