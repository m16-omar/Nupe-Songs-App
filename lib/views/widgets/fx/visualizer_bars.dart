import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../controllers/player_controller.dart';
import '../../../core/theme/nupe_colors.dart';

/// 3D audio visualizer bars. They follow the song's playback clock (play,
/// pause and seeking) and fall when the music stops. The audio itself is not
/// re-routed for analysis, so background/lock-screen playback is untouched.
class VisualizerBars extends StatefulWidget {
  const VisualizerBars({super.key, this.bars = 20, this.height = 28, this.depth = true, this.opacity = 1});

  final int bars;
  final double height;

  /// Tilted, extruded "3D" look (off = flat bars, for 3D-off mode).
  final bool depth;
  final double opacity;

  @override
  State<VisualizerBars> createState() => _VisualizerBarsState();
}

class _VisualizerBarsState extends State<VisualizerBars> with SingleTickerProviderStateMixin {
  late final AnimationController _ticker = AnimationController(vsync: this, duration: const Duration(seconds: 1));
  late List<double> _levels = List.filled(widget.bars, 0.06);
  final _clock = Stopwatch();
  Duration _base = Duration.zero;
  PlayerController? _player;
  Duration? _lastPos;
  bool? _lastPlaying;

  @override
  void initState() {
    super.initState();
    _ticker.addListener(_step);
  }

  @override
  void didUpdateWidget(VisualizerBars old) {
    super.didUpdateWidget(old);
    if (old.bars != widget.bars) _levels = List.filled(widget.bars, 0.06);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = context.read<PlayerController>();
    if (!identical(p, _player)) {
      _player?.removeListener(_onPlayer);
      _player = p..addListener(_onPlayer);
      _onPlayer();
    }
  }

  /// Only re-sync when playback actually moved, started or stopped.
  void _onPlayer() {
    final p = _player;
    if (p == null) return;
    if (p.position == _lastPos && p.isPlaying == _lastPlaying) return;
    _lastPos = p.position;
    _lastPlaying = p.isPlaying;
    _sync(p);
  }

  void _sync(PlayerController p) {
    // Re-anchor our smooth clock to the player's position (it updates in steps).
    _base = p.position;
    _clock
      ..reset()
      ..start();
    if (p.isPlaying) {
      if (!_ticker.isAnimating) _ticker.repeat();
    } else {
      _clock.stop();
      if (!_ticker.isAnimating) _ticker.repeat(); // let the bars fall, then stop in _step
    }
  }

  void _step() {
    final playing = _player?.isPlaying ?? false;
    final t = (_base + _clock.elapsed).inMilliseconds / 1000.0;
    final beatPos = t * 104 / 60; // ~104 BPM pulse
    final pulse = math.pow(1 - (beatPos - beatPos.floorToDouble()), 3).toDouble();
    final half = math.pow(1 - ((beatPos * 2) % 1), 4).toDouble() * 0.35;
    var moving = false;
    for (var i = 0; i < _levels.length; i++) {
      final r = (math.sin(i * 12.9898) * 43758.5453) % 1;
      final rr = r.abs();
      final beat = 0.75 - (i % 12) * 0.035;
      final shimmer = 0.25 + rr * 0.3;
      final target = playing
          ? math.min(
              1.0,
              0.12 +
                  beat * pulse * 0.62 +
                  half * shimmer +
                  (math.sin(t * (1.3 + rr * 2.6) * 3.1 + rr * 6.28) * 0.5 + 0.5) * shimmer * 0.55 +
                  (math.sin(t * 7.3 + i * 0.9) * 0.5 + 0.5) * 0.12,
            )
          : 0.06;
      final k = target > _levels[i] ? 0.55 : 0.14;
      _levels[i] += (target - _levels[i]) * k;
      if ((target - _levels[i]).abs() > 0.004) moving = true;
    }
    if (!playing && !moving) _ticker.stop();
    setState(() {});
  }

  @override
  void dispose() {
    _player?.removeListener(_onPlayer);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bars = CustomPaint(size: Size.fromHeight(widget.height), painter: _BarsPainter(_levels, widget.depth));
    Widget child = widget.depth
        ? Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.004)
              ..rotateX(0.38),
            child: bars,
          )
        : bars;
    if (widget.opacity < 1) child = Opacity(opacity: widget.opacity, child: child);
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(height: widget.height, child: child),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.levels, this.depth) : _snapshot = List.of(levels);

  final List<double> levels;
  final bool depth;
  final List<double> _snapshot;

  @override
  void paint(Canvas canvas, Size size) {
    final n = levels.length;
    if (n == 0) return;
    const gap = 2.0;
    final w = (size.width - gap * (n - 1)) / n;
    final body = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [NupeColors.greenGlow, Color(0xFF6FBF5A), NupeColors.goldSoft],
        stops: [0, 0.55, 1],
      ).createShader(Offset.zero & size);
    final side = Paint()..color = Colors.black.withValues(alpha: 0.35);
    final cap = Paint()..color = const Color(0xFFFFF5D2).withValues(alpha: 0.9);
    final glow = Paint()
      ..color = NupeColors.goldBright.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (var i = 0; i < n; i++) {
      final h = (levels[i].clamp(0.04, 1.0)) * size.height;
      final x = i * (w + gap);
      final rect = RRect.fromRectAndCorners(Rect.fromLTWH(x, size.height - h, w, h), topLeft: const Radius.circular(2), topRight: const Radius.circular(2));
      if (depth) {
        canvas.drawRRect(rect.shift(const Offset(0, 0)), glow);
        canvas.drawRect(Rect.fromLTWH(x + w, size.height - h + 1.5, 1.6, h - 1.5), side);
      }
      canvas.drawRRect(rect, body);
      if (depth) canvas.drawRect(Rect.fromLTWH(x, size.height - h, w, 1.6), cap);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) {
    for (var i = 0; i < _snapshot.length; i++) {
      if (i >= old._snapshot.length || old._snapshot[i] != _snapshot[i]) return true;
    }
    return old.depth != depth;
  }
}
