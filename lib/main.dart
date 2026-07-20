import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'constants/app_theme.dart';
import 'constants/app_colors.dart';
import 'screens/login_screen.dart';
import 'screens/portal/portal_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BloodBuddyDesktopApp());
}

class BloodBuddyDesktopApp extends StatelessWidget {
  const BloodBuddyDesktopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BloodBuddy - Organization Portal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}

/// Checks for existing auth token and routes accordingly.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _showSplash = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('authToken');
    if (mounted) {
      setState(() {
        _isAuthenticated = token != null && token.isNotEmpty;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return AnimatedSplash(
        onComplete: () {
          if (mounted) setState(() => _showSplash = false);
        },
      );
    }
    return _isAuthenticated ? const PortalShell() : const LoginScreen();
  }
}

class AnimatedSplash extends StatefulWidget {
  const AnimatedSplash({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<AnimatedSplash> createState() => _AnimatedSplashState();
}

class _AnimatedSplashState extends State<AnimatedSplash>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted) widget.onComplete();
        });
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1616),
      body: GestureDetector(
        onTap: widget.onComplete,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final progress = _controller.value;

            final sunProgress =
                Curves.easeOutQuad.transform((progress / 0.7).clamp(0.0, 1.0));

            // Phase 1 (0.0-0.5): Logo spreads from tiny to big at center
            final growT = ((progress) / 0.5).clamp(0.0, 1.0);
            final logoScale = Curves.elasticOut.transform(growT);

            // Phase 2 (0.5-0.8): Text appears beside logo
            final shiftT = ((progress - 0.45) / 0.35).clamp(0.0, 1.0);
            final logoOffset = Curves.easeOutCubic.transform(shiftT) * -20;

            final textSlideT = ((progress - 0.5) / 0.3).clamp(0.0, 1.0);
            final textSlide =
                (1 - Curves.easeOutCubic.transform(textSlideT)) * -30;

            final textOpacityT = ((progress - 0.5) / 0.2).clamp(0.0, 1.0);
            final textOpacity = Curves.easeIn.transform(textOpacityT);

            return Stack(
              children: [
                Positioned.fill(
                  child: Container(color: const Color(0xFF1E1616)),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SunRisePainter(
                      progress: sunProgress,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Center(
                  child: Transform.translate(
                    offset: Offset(logoOffset, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: logoScale.clamp(0.0, 1.0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Transform.translate(
                          offset: Offset(textSlide, 0),
                          child: Opacity(
                            opacity: textOpacity,
                            child: const Text(
                              'BloodBuddy',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SunRisePainter extends CustomPainter {
  const _SunRisePainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.sqrt(size.width * size.width + size.height * size.height) * 0.6;
    final radius = progress * maxRadius;

    if (radius <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0),
        radius: 1.0,
        colors: [
          color.withValues(alpha: 0.5 * progress),
          color.withValues(alpha: 0.2 * progress),
          color.withValues(alpha: 0.05 * progress),
          Colors.transparent,
        ],
        stops: const [0.0, 0.25, 0.5, 1.0],
      ).createShader(rect);

    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _SunRisePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
