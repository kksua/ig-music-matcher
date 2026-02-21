import 'dart:math' as math;
import 'package:flutter/material.dart';

class LoadingScreen extends StatefulWidget {
  final String statusText;
  const LoadingScreen({super.key, this.statusText = "Matching your vibe..."});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(); // infinite loading loop
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFF3E2CF);

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              // 0 -> 1 progress looping
              final t = _c.value;

              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..scale(-1.0, 1.0),
                    child: Image.asset(
                      'assets/images/loading_cat.png',
                      width: 360,
                      fit: BoxFit.contain,
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Custom bar with moving "cat marker"
                  _CatProgressBar(progress: t),

                  const SizedBox(height: 18),

                  Text(
                    widget.statusText,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6A4A40),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CatProgressBar extends StatelessWidget {
  final double progress; // 0..1
  const _CatProgressBar({required this.progress});

  @override
  Widget build(BuildContext context) {
    // Tune these to match your style
    const barHeight = 18.0;
    const radius = 16.0;
    const border = Color(0xFFE6CBB7);
    const fill = Color(0xFFF3A6AF);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final fillW = w * progress;

        // The marker X position (clamped so it stays within the bar)
        final markerX = (w * progress).clamp(10.0, w - 10.0);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Bar background
            Container(
              height: barHeight,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.5),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: border, width: 1),
              ),
            ),

            // Bar fill
            Container(
              height: barHeight,
              width: fillW,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(radius),
              ),
            ),

            // A little "paw" marker that moves
            Positioned(
              left: markerX - 8,
              top: -10,
              child: Transform.rotate(
                angle: (progress * 2 * math.pi) * 0.02, // tiny wobble
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC57C63),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
