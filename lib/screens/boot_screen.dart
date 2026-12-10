import 'package:flutter/material.dart';

import '../ui/kit.dart';
import 'home_screen.dart';

/// Short animated start screen. It plays while the app wakes up.
class BootScreen extends StatefulWidget {
  const BootScreen({super.key});

  @override
  State<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends State<BootScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1900), _openHome);
  }

  void _openHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionsBuilder: (_, Animation<double> a, __, Widget child) {
          return FadeTransition(opacity: a, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> pop = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.7, curve: Curves.elasticOut),
    );
    final Animation<double> fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    final Animation<double> bar = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1.0, curve: Curves.easeInOut),
    );

    return Scaffold(
      body: PageBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              FadeTransition(
                opacity: fade,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.55, end: 1.0).animate(pop),
                  child: Container(
                    width: 116,
                    height: 116,
                    decoration: BoxDecoration(
                      gradient: Palette.accent,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Palette.electric.withValues(alpha: 0.55),
                          blurRadius: 40,
                          spreadRadius: 4,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.auto_awesome, color: Colors.white, size: 52),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FadeTransition(
                opacity: fade,
                child: const Text(
                  'FrameCode',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                ),
              ),
              const SizedBox(height: 6),
              FadeTransition(
                opacity: fade,
                child: Text(
                  'Draw it. Code it. Play it.',
                  style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.55)),
                ),
              ),
              const SizedBox(height: 34),
              SizedBox(
                width: 168,
                height: 5,
                child: AnimatedBuilder(
                  animation: bar,
                  builder: (BuildContext context, Widget? child) {
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: bar.value,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: Palette.hot,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
