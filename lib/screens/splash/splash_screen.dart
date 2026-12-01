import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/auth_navigation.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/aquago_mark.dart';
import '../auth/login_screen.dart';
import '../onboarding/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _ripple;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _textFade;
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    _logoFade = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0, 0.6, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(
      begin: 0.8,
      end: 1,
    ).animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack));
    _textFade = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0.5, 1, curve: Curves.easeOut),
    );

    // After the animation settles, decide where to go.
    _navigationTimer = Timer(
      const Duration(milliseconds: 2800),
      _resolveNavigation,
    );
  }

  Future<void> _resolveNavigation() async {
    if (!mounted) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      // No session — show onboarding for first-time, or login directly.
      _navigate(const OnboardingScreen());
      return;
    }

    // Session exists — fetch role from Firestore.
    try {
      final profile = await UserService.instance.getUserProfile(user.uid);
      if (!mounted) return;

      if (profile == null) {
        // Profile missing (edge case) — force re-login.
        await AuthService.instance.signOut();
        _navigate(const LoginScreen());
        return;
      }
      if (!profile.active) {
        await AuthService.instance.signOut();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This account has been deactivated. Contact the station owner.',
            ),
          ),
        );
        _navigate(const LoginScreen());
        return;
      }

      await openProfileSession(context, profile);
    } catch (_) {
      // Firestore offline or error — fall through to login.
      if (mounted) _navigate(const LoginScreen());
    }
  }

  void _navigate(Widget destination) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => destination,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _entrance.dispose();
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 300,
                  height: 300,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedBuilder(
                        animation: _ripple,
                        builder: (context, _) => Stack(
                          alignment: Alignment.center,
                          children: [
                            for (var i = 0; i < 3; i++)
                              _ring((_ripple.value + i / 3) % 1),
                          ],
                        ),
                      ),
                      FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: const AquaGoMark(size: 104, onDark: true),
                        ),
                      ),
                    ],
                  ),
                ),
                FadeTransition(
                  opacity: _textFade,
                  child: Column(
                    children: [
                      Text(
                        AppStrings.appName,
                        style: textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        AppStrings.tagline,
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.onPrimarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 56,
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(double t) {
    final size = 130 + t * 170;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Color.fromRGBO(255, 255, 255, (1 - t) * 0.3),
          width: 1.5,
        ),
      ),
    );
  }
}
