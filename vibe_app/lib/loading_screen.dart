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
    )..repeat();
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
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: CircularProgressIndicator(
                      value: null,
                      strokeWidth: 5,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF3A6AF)),
                      backgroundColor: Colors.white.withOpacity(0.5),
                    ),
                  ),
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
