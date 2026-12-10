import 'package:flutter/material.dart';

abstract final class AgroVidaMotion {
  static const state = Duration(milliseconds: 120);
  static const enter = Duration(milliseconds: 220);
  static const exit = Duration(milliseconds: 150);
  static const curve = Cubic(0.2, 0, 0, 1);

  static Duration duration(BuildContext context, Duration normal) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

  static AnimationStyle surface(BuildContext context) => AnimationStyle(
    duration: duration(context, enter),
    reverseDuration: duration(context, exit),
    curve: curve,
  );

  static Widget reveal(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.022),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      );
}

class AgroVidaPageTransitions extends PageTransitionsBuilder {
  const AgroVidaPageTransitions();

  @override
  Duration get transitionDuration => AgroVidaMotion.enter;

  @override
  Duration get reverseTransitionDuration => AgroVidaMotion.exit;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AgroVidaMotion.reveal(
      child,
      animation.drive(CurveTween(curve: AgroVidaMotion.curve)),
    );
  }
}

class AgroVidaEntrance extends StatelessWidget {
  const AgroVidaEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AgroVidaMotion.duration(context, AgroVidaMotion.enter),
    curve: AgroVidaMotion.curve,
    child: child,
    builder: (context, progress, child) => Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, (1 - progress) * 8),
        child: child,
      ),
    ),
  );
}
