import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../controllers/music_controller.dart';
import '../../../controllers/player_controller.dart';
import '../../../controllers/settings_controller.dart';
import '../../../core/theme/nupe_colors.dart';

/// Home hero: headline, Play popular / Shuffle all, a 3D ON/OFF pill, and a
/// floating 3D vinyl with music notes and glowing particles (when 3D is on).
class NupeHero extends StatelessWidget {
  const NupeHero({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final fx = settings.effects3dEnabled(context);
    final music = context.watch<MusicController>();
    final songs = music.songs;

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'NUPE SONGS',
          style: TextStyle(color: NupeColors.goldSoft, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 3.5),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            text: 'Heritage music, ',
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: ShaderMask(
                  shaderCallback: (r) => NupeColors.goldTextGradient.createShader(r),
                  child: const Text(
                    'felt in every beat',
                    style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1.08),
                  ),
                ),
              ),
            ],
          ),
          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1.08),
        ),
        const SizedBox(height: 10),
        Text(
          'Traditional rhythms and modern Nupe sounds — with lyrics you can sing along to.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _GoldButton(
              label: 'Play popular',
              icon: Icons.play_arrow_rounded,
              onTap: songs.isEmpty
                  ? null
                  : () {
                      final list = music.popularSongs;
                      context.read<PlayerController>().playSong(list.first, list);
                    },
            ),
            _GhostButton(
              label: 'Shuffle all',
              icon: Icons.shuffle_rounded,
              onTap: songs.isEmpty
                  ? null
                  : () {
                      final player = context.read<PlayerController>();
                      if (!player.isShuffle) player.toggleShuffle();
                      player.playSong(songs[math.Random().nextInt(songs.length)], songs);
                    },
            ),
          ],
        ),
      ],
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: NupeColors.goldBright.withValues(alpha: 0.22)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 30, offset: const Offset(0, 14))],
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D0B07), Color(0xFF0B2416), Color(0xFF050403)],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: [
          // Warm glows inside the card.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.7, 0.6),
                  radius: 1.0,
                  colors: [NupeColors.greenGlow.withValues(alpha: 0.35), Colors.transparent],
                ),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= 600;
              final stage = SizedBox(height: wide ? 300 : 210, child: fx ? const _VinylStage() : const _StaticVinyl());
              return Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
                child: wide
                    ? Row(
                        children: [
                          Expanded(child: text),
                          Expanded(child: stage),
                        ],
                      )
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [text, stage]),
              );
            },
          ),
          Positioned(
            top: 14,
            right: 14,
            child: _FxPill(on: fx, onTap: () => settings.setEffects3d(fx ? 'off' : 'on')),
          ),
        ],
      ),
    );
  }
}

class _FxPill extends StatelessWidget {
  const _FxPill({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: on,
      label: on ? 'Turn 3D effects off' : 'Turn 3D effects on',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.view_in_ar_rounded, size: 14, color: Colors.white.withValues(alpha: 0.85)),
              const SizedBox(width: 6),
              Text(
                on ? '3D ON' : '3D OFF',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.icon, this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            gradient: NupeColors.goldGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: NupeColors.goldBright.withValues(alpha: 0.55), blurRadius: 22, offset: const Offset(0, 8), spreadRadius: -6)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: NupeColors.ink, size: 20),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(color: NupeColors.ink, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.label, required this.icon, this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ------------------------------ 3D vinyl stage ------------------------------ */

class _VinylStage extends StatefulWidget {
  const _VinylStage();

  @override
  State<_VinylStage> createState() => _VinylStageState();
}

class _VinylStageState extends State<_VinylStage> with SingleTickerProviderStateMixin {
  late final AnimationController _ticker = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  final _clock = Stopwatch()..start();
  double _spin = 0;
  double _speed = 0.35;
  double _last = 0;
  // Pointer/drag tilt target (-1..1) and smoothed value.
  Offset _target = Offset.zero;
  Offset _tilt = Offset.zero;
  late final List<_Particle> _particles = _Particle.make(110, 7);
  late final List<_Note> _notes = _Note.make(6, 11);

  @override
  void initState() {
    super.initState();
    _ticker.addListener(_tick);
  }

  void _tick() {
    final t = _clock.elapsedMilliseconds / 1000.0;
    final dt = (t - _last).clamp(0.0, 0.05);
    _last = t;
    final playing = context.read<PlayerController>().isPlaying;
    _speed += ((playing ? 1.6 : 0.35) - _speed) * math.min(1, dt * 2);
    _spin += _speed * dt;
    _tilt = Offset.lerp(_tilt, _target, math.min(1, dt * 3))!;
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _point(Offset local, Size size) {
    setState(() {
      _target = Offset((local.dx / size.width * 2 - 1).clamp(-1.0, 1.0), (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = _clock.elapsedMilliseconds / 1000.0;
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final disc = math.min(size.width * 0.78, size.height * 1.25);
        return MouseRegion(
          onHover: (e) => _point(e.localPosition, size),
          onExit: (_) => setState(() => _target = Offset.zero),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => _point(d.localPosition, size),
            onPanEnd: (_) => setState(() => _target = Offset.zero),
            child: RepaintBoundary(
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _ParticlesPainter(_particles, t, _tilt))),
                  // Warm halo (fake bloom).
                  Container(
                    width: disc * 1.25,
                    height: disc * 0.9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [NupeColors.goldBright.withValues(alpha: 0.28), Colors.transparent]),
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(_tilt.dx * 10, math.sin(t * 0.9) * 6),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateX(0.95 + _tilt.dy * 0.3)
                        ..rotateY(_tilt.dx * 0.35)
                        ..rotateZ(-0.18),
                      child: SizedBox(
                        width: disc,
                        height: disc,
                        child: CustomPaint(painter: _VinylPainter(_spin)),
                      ),
                    ),
                  ),
                  Positioned.fill(child: CustomPaint(painter: _NotesPainter(_notes, t))),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Same vinyl, not animated per-frame: tilted disc that rotates slowly (3D off).
class _StaticVinyl extends StatefulWidget {
  const _StaticVinyl();

  @override
  State<_StaticVinyl> createState() => _StaticVinylState();
}

class _StaticVinylState extends State<_StaticVinyl> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void initState() {
    super.initState();
    if (!(MediaQueryData.fromView(WidgetsBinding.instance.platformDispatcher.views.first).disableAnimations)) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final disc = math.min(c.maxWidth * 0.7, c.maxHeight * 1.15);
        return Center(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(0.5)
              ..rotateZ(-0.14),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => SizedBox(
                  width: disc,
                  height: disc,
                  child: CustomPaint(painter: _VinylPainter(_c.value * math.pi * 2)),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _VinylPainter extends CustomPainter {
  _VinylPainter(this.angle);
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // Body + gold rim.
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF0A0908));
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = NupeColors.goldBright,
    );
    // Grooves.
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (var rr = r - 5; rr > r * 0.42; rr -= 2.6) {
      final v = (22 + ((rr * 7.3) % 12)).toInt();
      groove.color = Color.fromARGB(255, v + 8, v + 6, v);
      canvas.drawCircle(c, rr, groove);
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    // Light sheens that rotate with the record.
    final sheen = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          const Color(0xFFFFE6AA).withValues(alpha: 0.16),
          Colors.transparent,
          Colors.transparent,
          const Color(0xFFFFE6AA).withValues(alpha: 0.11),
          Colors.transparent,
        ],
        stops: const [0.0, 0.08, 0.16, 0.5, 0.58, 0.66],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.drawCircle(Offset.zero, r - 2, sheen);

    // Label: deep green with a gold triangle (Nupe geometric) border.
    final lr = r * 0.4;
    canvas.drawCircle(
      Offset.zero,
      lr,
      Paint()..shader = const RadialGradient(colors: [Color(0xFF1C7A45), Color(0xFF0B3F24)]).createShader(Rect.fromCircle(center: Offset.zero, radius: lr)),
    );
    final tooth = Path();
    const teeth = 30;
    for (var i = 0; i < teeth; i++) {
      final a0 = i / teeth * math.pi * 2;
      final a1 = (i + 0.5) / teeth * math.pi * 2;
      final a2 = (i + 1) / teeth * math.pi * 2;
      tooth
        ..moveTo(math.cos(a0) * lr, math.sin(a0) * lr)
        ..lineTo(math.cos(a1) * lr * 0.84, math.sin(a1) * lr * 0.84)
        ..lineTo(math.cos(a2) * lr, math.sin(a2) * lr)
        ..close();
    }
    canvas.drawPath(tooth, Paint()..color = NupeColors.goldBright);
    canvas.drawCircle(
      Offset.zero,
      lr * 0.62,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = NupeColors.goldSoft,
    );
    final tp = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(
            text: 'NUPE\n',
            style: TextStyle(color: NupeColors.goldSoft, fontSize: lr * 0.24, fontWeight: FontWeight.w900, letterSpacing: 1),
          ),
          TextSpan(
            text: 'SONGS',
            style: TextStyle(color: NupeColors.goldSoft, fontSize: lr * 0.14, fontWeight: FontWeight.w700, letterSpacing: 2),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.drawCircle(Offset.zero, r * 0.025, Paint()..color = const Color(0xFF050404));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VinylPainter old) => old.angle != angle;
}

/* ---------------------------- Notes & particles ---------------------------- */

class _Particle {
  _Particle(this.x, this.y, this.size, this.speed, this.gold, this.phase);
  final double x, y, size, speed, phase;
  final bool gold;

  static List<_Particle> make(int n, int seed) {
    final r = math.Random(seed);
    return List.generate(
      n,
      (_) => _Particle(r.nextDouble(), r.nextDouble(), 0.6 + r.nextDouble() * 1.8, 0.01 + r.nextDouble() * 0.03, r.nextDouble() < 0.75, r.nextDouble() * 6.28),
    );
  }
}

class _ParticlesPainter extends CustomPainter {
  _ParticlesPainter(this.ps, this.t, this.tilt);
  final List<_Particle> ps;
  final double t;
  final Offset tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint();
    for (final p in ps) {
      final y = ((p.y - t * p.speed) % 1) * size.height;
      final x = p.x * size.width + math.sin(t * 0.6 + p.phase) * 8 - tilt.dx * 12 * p.size;
      final a = (0.35 + 0.65 * (math.sin(t * 1.4 + p.phase) * 0.5 + 0.5));
      gold.color = (p.gold ? NupeColors.goldSoft : const Color(0xFF4FD18A)).withValues(alpha: a * 0.8);
      canvas.drawCircle(Offset(x, y), p.size, gold);
      if (p.size > 1.9) {
        canvas.drawCircle(Offset(x, y), p.size * 3, Paint()..color = gold.color.withValues(alpha: a * 0.12));
      }
    }
  }

  @override
  bool shouldRepaint(_ParticlesPainter old) => old.t != t || old.tilt != tilt;
}

class _Note {
  _Note(this.x, this.speed, this.offset, this.sway, this.scale, this.glyph);
  final double x, speed, offset, sway, scale;
  final String glyph;

  static List<_Note> make(int n, int seed) {
    final r = math.Random(seed);
    const glyphs = ['♪', '♫', '♩', '♬'];
    return List.generate(
      n,
      (i) => _Note(
        (i + 0.5) / n + (r.nextDouble() - 0.5) * 0.08,
        0.05 + r.nextDouble() * 0.05,
        r.nextDouble(),
        10 + r.nextDouble() * 14,
        0.8 + r.nextDouble() * 0.6,
        glyphs[r.nextInt(glyphs.length)],
      ),
    );
  }
}

class _NotesPainter extends CustomPainter {
  _NotesPainter(this.notes, this.t);
  final List<_Note> notes;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final n in notes) {
      final life = (t * n.speed + n.offset) % 1; // 0 bottom → 1 top
      final fade = math.min(1.0, math.min(life * 5, (1 - life) * 5));
      if (fade <= 0) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: n.glyph,
          style: TextStyle(
            fontSize: 20 * n.scale,
            foreground: Paint()
              ..shader = const LinearGradient(colors: [Color(0xFFF7DD8F), NupeColors.goldDeep]).createShader(Rect.fromLTWH(0, 0, 20 * n.scale, 24 * n.scale))
              ..color = NupeColors.goldBright.withValues(alpha: fade),
            shadows: [Shadow(color: NupeColors.goldBright.withValues(alpha: 0.6 * fade), blurRadius: 8)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = n.x * size.width + math.sin(t * 0.8 + n.offset * 6) * n.sway;
      final y = size.height * (1.05 - life * 1.1);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.sin(t * 0.7 + n.offset * 6) * 0.35);
      canvas.scale(fade.clamp(0.2, 1.0));
      // Fade via a layer so the gradient shader keeps its alpha.
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: fade));
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_NotesPainter old) => old.t != t;
}
