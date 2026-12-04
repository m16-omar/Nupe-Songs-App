import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/nupe_colors.dart';

/// Wraps a card with a 3D tilt that follows the mouse (web/desktop) or the
/// finger while pressed, plus a gold glow and a gentle bounce while its song
/// is playing. It never handles taps itself, so the child's onTap still works.
class TiltCard extends StatefulWidget {
  const TiltCard({super.key, required this.child, this.enabled = true, this.current = false, this.playing = false, this.radius = 20, this.maxTilt = 0.18});

  final Widget child;

  /// 3D effects on. When off, only a flat gold ring marks the current song.
  final bool enabled;

  /// This card's song is the one loaded in the player.
  final bool current;

  /// ...and it is playing right now.
  final bool playing;
  final double radius;
  final double maxTilt;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> with SingleTickerProviderStateMixin {
  Offset _tilt = Offset.zero; // -1..1
  bool _hover = false;
  bool _pressed = false;
  late final AnimationController _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    _syncBounce();
  }

  @override
  void didUpdateWidget(TiltCard old) {
    super.didUpdateWidget(old);
    _syncBounce();
  }

  void _syncBounce() {
    final want = widget.enabled && widget.current && widget.playing;
    if (want && !_bounce.isAnimating) {
      _bounce.repeat(reverse: true);
    } else if (!want && _bounce.isAnimating) {
      _bounce.animateTo(0, duration: const Duration(milliseconds: 250));
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _point(Offset local, Size size) {
    if (!widget.enabled || size.isEmpty) return;
    setState(() {
      _tilt = Offset((local.dx / size.width * 2 - 1).clamp(-1.0, 1.0), (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0));
    });
  }

  void _reset() => setState(() {
    _tilt = Offset.zero;
    _hover = false;
    _pressed = false;
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(widget.radius);
    final glow = widget.current
        ? [
            BoxShadow(
              color: NupeColors.goldBright.withValues(alpha: widget.playing ? 0.55 : 0.3),
              blurRadius: widget.playing ? 22 : 12,
              spreadRadius: -2,
            ),
          ]
        : const <BoxShadow>[];

    if (!widget.enabled) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: r,
          border: widget.current ? Border.all(color: NupeColors.goldBright, width: 1.5) : null,
        ),
        child: widget.child,
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth.isFinite ? c.maxWidth : 0, c.maxHeight.isFinite ? c.maxHeight : 0);
        return MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onHover: (e) => _point(e.localPosition, context.size ?? size),
          onExit: (_) => _reset(),
          child: Listener(
            onPointerDown: (e) {
              setState(() => _pressed = true);
              _point(e.localPosition, context.size ?? size);
            },
            onPointerUp: (_) => _reset(),
            onPointerCancel: (_) => _reset(),
            child: AnimatedBuilder(
              animation: _bounce,
              builder: (context, child) {
                final b = Curves.easeInOut.transform(_bounce.value);
                final lift = (_hover ? -6.0 : 0.0) - b * 5;
                final scale = _pressed ? 0.97 : (_hover ? 1.03 : 1.0) + b * 0.025;
                return TweenAnimationBuilder<Offset>(
                  tween: Tween(end: _tilt),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  builder: (context, t, child) => Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..translateByDouble(0.0, lift, 0.0, 1.0)
                      ..rotateX(-t.dy * widget.maxTilt)
                      ..rotateY(t.dx * widget.maxTilt)
                      ..scaleByDouble(scale, scale, 1.0, 1.0),
                    child: child,
                  ),
                  child: child,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(
                  borderRadius: r,
                  border: widget.current ? Border.all(color: NupeColors.goldBright.withValues(alpha: 0.9), width: 1.5) : null,
                  boxShadow: [
                    ...glow,
                    if (_hover) BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 14)),
                  ],
                ),
                child: Stack(
                  children: [
                    widget.child,
                    // Moving light sheen that follows the tilt.
                    if (_hover || _pressed)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ClipRRect(
                            borderRadius: r,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(_tilt.dx, _tilt.dy),
                                  radius: 0.9,
                                  colors: [Colors.white.withValues(alpha: 0.16), Colors.transparent],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (widget.current && widget.playing)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IgnorePointer(child: _EqBadge(animation: _bounce)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tiny gold "now playing" equaliser badge.
class _EqBadge extends StatelessWidget {
  const _EqBadge({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NupeColors.goldBright.withValues(alpha: 0.6)),
      ),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final v = animation.value;
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(3, (i) {
              final h = 4 + 8 * (0.5 + 0.5 * math.sin(v * math.pi * 2 * (1 + i * 0.6) + i * 1.7)).abs();
              return Container(
                width: 3,
                height: h,
                margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                decoration: BoxDecoration(color: NupeColors.goldSoft, borderRadius: BorderRadius.circular(1.5)),
              );
            }),
          );
        },
      ),
    );
  }
}
