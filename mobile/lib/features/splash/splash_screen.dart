import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_state.dart';
import '../auth/auth_screen.dart';
import '../chat/chat_screen.dart';
import '../common/editorial_widgets.dart';
import '../onboarding/onboarding_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();

    _navTimer = Timer(const Duration(milliseconds: 2100), _routeNext);
  }

  Future<void> _routeNext() async {
    if (!mounted) return;
    Widget target = const AuthScreen();

    try {
      final user = AppSupabase.currentUser;
      if (user != null) {
        final service = ref.read(supabaseServiceProvider);
        final profile = await service.fetchMyProfile();
        if (profile != null && profile.onboardingCompleted) {
          ref.read(userProfileProvider.notifier).setProfile(profile);
          final persona = await service.fetchMyPersona();
          if (persona != null) {
            ref.read(tutorPersonaProvider.notifier).setPersona(persona);
          } else {
            ref.read(tutorPersonaProvider.notifier).assignFromProfile(profile);
          }
          final sessionId = await service.ensureActiveSession(
            title: profile.program.isEmpty ? 'Study session' : profile.program,
          );
          if (sessionId != null) {
            ref.read(activeSessionIdProvider.notifier).setSessionId(sessionId);
            final history = await service.fetchSessionMessages(sessionId);
            if (history.isNotEmpty) {
              ref.read(chatMessagesProvider.notifier).setMessages(history);
            }
          }
          target = const ChatScreen();
        } else {
          if (profile != null) {
            ref.read(userProfileProvider.notifier).setProfile(profile);
          }
          target = const OnboardingScreen();
        }
      }
    } catch (_) {
      target = const AuthScreen();
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, _, _) => target,
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('studymate', style: AppText.wordmark(fontSize: 34)),
              const SizedBox(height: 24),
              const MinimalOpenBookMark(size: 88),
              const SizedBox(height: 22),
              Text(
                'A calm AI space for studying',
                style: AppText.serifBody(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 36),
              SizedBox(
                width: 84,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9999),
                  child: const LinearProgressIndicator(
                    minHeight: 2.5,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
