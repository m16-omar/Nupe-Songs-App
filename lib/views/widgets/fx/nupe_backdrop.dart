import 'package:flutter/material.dart';
import '../../../core/theme/nupe_colors.dart';

/// Page background with depth: warm black → deep green, with soft gold and
/// green orbs. The orbs drift slowly only when [animate] is true (3D on).
/// Gradients only — no blur filters — so it is cheap on phones.
class NupeBackdrop extends StatefulWidget {
  const NupeBackdrop({super.key, required this.animate});

  final bool animate;

  @override
  State<NupeBackdrop> createState() => _NupeBackdropState();
}

class _NupeBackdropState extends State<NupeBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(NupeBackdrop old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.animate && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? NupeColors.black : const Color(0xFFFAF7F1);
    final goldOrb = NupeColors.goldBright.withValues(alpha: dark ? 0.20 : 0.18);
    final greenOrb = NupeColors.greenGlow.withValues(alpha: dark ? 0.26 : 0.12);
    final amberOrb = const Color(0xFF96461A).withValues(alpha: dark ? 0.14 : 0.08);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return DecoratedBox(
            decoration: BoxDecoration(color: base),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _orb(Alignment(1.1 - t * 0.25, -1.05 + t * 0.15), 1.25, goldOrb),
                _orb(Alignment(-1.1 + t * 0.2, 1.1 - t * 0.2), 1.5, greenOrb),
                _orb(Alignment(0.2 - t * 0.3, 0.1 + t * 0.2), 0.9, amberOrb),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _orb(Alignment at, double size, Color color) {
    return LayoutBuilder(
      builder: (context, c) {
        final d = c.biggest.shortestSide * size;
        return Align(
          alignment: at,
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)], stops: const [0, 1]),
            ),
          ),
        );
      },
    );
  }
}
