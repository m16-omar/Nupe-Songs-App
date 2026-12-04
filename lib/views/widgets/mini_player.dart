import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../controllers/settings_controller.dart';
import '../../core/theme/nupe_colors.dart';
import '../../models/song_model.dart';
import 'fx/visualizer_bars.dart';

class MiniPlayer extends StatelessWidget {
  final SongModel song;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onPlayPauseTap;
  final VoidCallback onNextTap;
  final VoidCallback? onPreviousTap;
  final double progress; // Value between 0.0 and 1.0

  const MiniPlayer({
    super.key,
    required this.song,
    required this.isPlaying,
    required this.onTap,
    required this.onPlayPauseTap,
    required this.onNextTap,
    this.onPreviousTap,
    required this.progress,
  });

  // Brand Colors
  static const Color nupeBlue = Color(0xFFC9962B);
  static const Color nupeGreen = Color(0xFF389F38);
  static const Color nupeRed = Color(0xFFE52A1A);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : const Color(0xFF17140D);
    final subtitleColor = isDark ? Colors.white.withValues(alpha: 0.45) : const Color(0xFF6F6656);
    final playerBgColor = isDark ? const Color(0xFF120F0B).withValues(alpha: 0.72) : Colors.white.withValues(alpha: 0.8);
    final fx = context.watch<SettingsController>().effects3dEnabled(context);
    final borderColor = NupeColors.goldBright.withValues(alpha: isDark ? 0.28 : 0.35);
    final coverBgColor = isDark ? const Color(0xFF221D15) : const Color(0xFFF3EEE3);
    final noCoverIconColor = isDark ? Colors.white30 : Colors.black26;
    final controlIconColor = isDark ? Colors.white70 : const Color(0xFF33374B);
    final progressTrackColor = isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.08);

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
          child: Container(
            decoration: BoxDecoration(
              color: playerBgColor,
              // Glass: soft top highlight over a gold-tinted tint.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: isDark ? 0.07 : 0.5),
                  playerBgColor,
                  NupeColors.greenDeep.withValues(alpha: isDark ? 0.28 : 0.06),
                ],
                stops: const [0, 0.45, 1],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 1.0),
              boxShadow: [
                if (isPlaying) BoxShadow(color: NupeColors.goldBright.withValues(alpha: 0.18), blurRadius: 24, spreadRadius: -4),
                BoxShadow(
                  color: isDark ? Colors.black.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.06),
                  blurRadius: 20,
                  spreadRadius: 2,
                  offset: isDark ? Offset.zero : const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    // Visualizer along the bottom, behind the controls.
                    Positioned(
                      left: 70,
                      right: 14,
                      bottom: 0,
                      child: VisualizerBars(bars: 28, height: fx ? 22 : 12, depth: fx, opacity: isDark ? 0.32 : 0.4),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          // Cover Artwork
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 44,
                              height: 44,
                              color: coverBgColor,
                              child: song.artworkPath != null
                                  ? (song.artworkPath!.startsWith('http')
                                        ? Image.network(
                                            song.artworkPath!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) => Icon(Icons.music_note, color: noCoverIconColor),
                                          )
                                        : Image.asset(
                                            song.artworkPath!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) => Icon(Icons.music_note, color: noCoverIconColor),
                                          ))
                                  : Icon(Icons.music_note, color: noCoverIconColor),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Track Details
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: textColor, fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: subtitleColor, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          // Controls Row on the Right
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Previous button
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(Icons.skip_previous_rounded, color: controlIconColor, size: 24),
                                onPressed: onPreviousTap,
                              ),
                              const SizedBox(width: 12),
                              // Filled circular Play/Pause button
                              GestureDetector(
                                onTap: onPlayPauseTap,
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: NupeColors.goldGradient,
                                    boxShadow: [
                                      BoxShadow(
                                        color: NupeColors.goldBright.withValues(alpha: 0.5),
                                        blurRadius: 14,
                                        spreadRadius: -3,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: NupeColors.ink, size: 22),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Next button
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(Icons.skip_next_rounded, color: controlIconColor, size: 24),
                                onPressed: onNextTap,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Custom Slim Slider progress line (bottom)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: 2.0,
                      width: double.infinity,
                      decoration: BoxDecoration(color: progressTrackColor, borderRadius: BorderRadius.circular(1)),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(1),
                            gradient: const LinearGradient(colors: [NupeColors.greenGlow, NupeColors.goldBright, NupeColors.goldSoft]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
