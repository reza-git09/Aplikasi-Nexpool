
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Splash screen sederhana untuk NEXPOOL.
///
/// Cara pakai di main.dart:
/// home: SplashPage(
///   preload: ApiService.init,
///   nextBuilder: (_) => const MainShell(),
/// ),
class SplashPage extends StatefulWidget {
  const SplashPage({
    super.key,
    required this.nextBuilder,
    this.preload,
    this.minDuration = const Duration(milliseconds: 2200),
    this.maxPreloadWait = const Duration(seconds: 6),
  });

  final WidgetBuilder nextBuilder;
  final Future<void> Function()? preload;
  final Duration minDuration;
  final Duration maxPreloadWait;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  static const Color _navy = Color(0xFF173F7A);
  static const Color _blue = Color(0xFF70B7FF);
  static const Color _background = Color(0xFF173F7A);

  late final AnimationController _progressController;
  late final Animation<double> _progress;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  @override
  void initState() {
    super.initState();

    _progressController = AnimationController(
      vsync: this,
      duration: widget.minDuration,
    )..forward();

    _progress = CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOut,
    );

    _fadeIn = CurvedAnimation(
      parent: _progressController,
      curve: const Interval(
        0.0,
        0.55,
        curve: Curves.easeOut,
      ),
    );

    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _progressController,
        curve: const Interval(
          0.0,
          0.65,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    _start();
  }

  Future<void> _start() async {
    final minWait = Future<void>.delayed(widget.minDuration);

    try {
      final work = widget.preload?.call();

      await Future.wait<void>([
        minWait,
        if (work != null) work.timeout(widget.maxPreloadWait),
      ]);
    } catch (e) {
      debugPrint('Splash preload dilewati: $e');
      await minWait;
    }

    if (!mounted) return;

    await Future<void>.delayed(
      const Duration(milliseconds: 150),
    );

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, animation, secondaryAnimation) =>
            widget.nextBuilder(context),
        transitionsBuilder:
            (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  // LOGO NEXPOOL
  Widget _buildLogo() {
    return Container(
      width: 116,
      height: 116,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFFE7EDF5),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/LOGO_NEXPOOL.png',
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(
            Icons.pool_rounded,
            size: 58,
            color: _navy,
          );
        },
      ),
    );
  }

  // LOADING BAR
  Widget _buildLoading() {
    return AnimatedBuilder(
      animation: _progress,
      builder: (context, child) {
        final value = _progress.value.clamp(0.0, 1.0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 210,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 4,
                  backgroundColor: Colors.white24,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(_blue),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              value >= 1
                  ? 'Siap digunakan'
                  : 'Menyiapkan aplikasi...',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
              ),
            ),
          ],
        );
      },
    );
  }

  // TAMPILAN UTAMA
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: _background,
        systemNavigationBarColor: _background,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fadeIn,
              child: SlideTransition(
                position: _slideUp,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildLogo(),

                    const SizedBox(height: 28),

                    const Text(
                      'NEXPOOL',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 29,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.5,
                      ),
                    ),

                    const SizedBox(height: 7),

                    const Text(
                      'SMART TOURISM SYSTEM',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                      ),
                    ),

                    const SizedBox(height: 52),

                    _buildLoading(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
