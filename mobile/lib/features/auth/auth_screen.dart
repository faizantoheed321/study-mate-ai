import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_state.dart';
import '../chat/chat_screen.dart';
import '../onboarding/onboarding_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _keepSignedIn = true;
  bool _isSignUpMode = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showSnack('Enter both your email and password.');
      return;
    }

    setState(() => _isLoading = true);
    final service = ref.read(supabaseServiceProvider);
    try {
      if (_isSignUpMode) {
        final res = await service.signUpWithEmail(email, password);
        if (!mounted) return;
        if (res.session == null) {
          _showSnack('Check your email to confirm your account, then sign in.');
          setState(() {
            _isLoading = false;
            _isSignUpMode = false;
          });
          return;
        }
      } else {
        await service.signInWithEmail(email, password);
      }

      if (!mounted) return;
      await _routeAfterAuth(email);
    } on AuthException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (e) {
      if (mounted) _showSnack('Authentication failed: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _continueWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(supabaseServiceProvider).signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (e) {
      if (mounted) _showSnack('Could not start Google sign-in: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showSnack('Enter your email above first, then tap Forgotten it?');
      return;
    }
    try {
      await ref.read(supabaseServiceProvider).resetPassword(email);
      if (mounted) _showSnack('Password reset email sent to $email.');
    } on AuthException catch (e) {
      if (mounted) _showSnack(e.message);
    }
  }

  Future<void> _routeAfterAuth(String email) async {
    final service = ref.read(supabaseServiceProvider);
    ref.read(userProfileProvider.notifier).setAuthEmail(email);

    Widget next = const OnboardingScreen();
    try {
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
        next = const ChatScreen();
      }
    } catch (_) {
      next = const OnboardingScreen();
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, _, _) => next,
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('studymate', style: AppText.wordmark(fontSize: 26)),
                    const SizedBox(height: 22),
                    Text(
                      _isSignUpMode
                          ? 'Create your study space'
                          : 'Sign in to your study space',
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.5,
                        height: 1.15,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isSignUpMode
                          ? 'Set up your account to save notes, slides, and your tutor.'
                          : 'Everything is right where you left it.',
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Email',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(fontSize: 15, color: AppColors.ink),
                      decoration: const InputDecoration(
                        hintText: 'your@email.com',
                        fillColor: AppColors.surface,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Password',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                        if (!_isSignUpMode)
                          GestureDetector(
                            onTap: _forgotPassword,
                            child: const Text(
                              'Forgotten it?',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitEmail(),
                      style: const TextStyle(fontSize: 15, color: AppColors.ink),
                      decoration: InputDecoration(
                        hintText: _isSignUpMode ? 'At least 6 characters' : 'Password',
                        fillColor: AppColors.well,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () {
                            setState(() => _obscurePassword = !_obscurePassword);
                          },
                        ),
                      ),
                    ),
                    if (!_isSignUpMode) ...[
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () => setState(() => _keepSignedIn = !_keepSignedIn),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: Checkbox(
                                  value: _keepSignedIn,
                                  onChanged: (v) =>
                                      setState(() => _keepSignedIn = v ?? true),
                                ),
                              ),
                              const SizedBox(width: 9),
                              const Text(
                                'Keep me signed in on this device',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _submitEmail,
                      child: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isSignUpMode ? 'Create account' : 'Sign in'),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: _isLoading
                            ? null
                            : () => setState(() => _isSignUpMode = !_isSignUpMode),
                        child: Text(
                          _isSignUpMode
                              ? 'Already have an account? Sign in'
                              : 'New here? Create an account',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: AppColors.border)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'or',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                        const Expanded(child: Divider(color: AppColors.border)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _isLoading ? null : _continueWithGoogle,
                      icon: const _MinimalGoogleMark(),
                      label: const Text('Continue with Google'),
                    ),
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

class _MinimalGoogleMark extends StatelessWidget {
  const _MinimalGoogleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border),
      ),
      alignment: Alignment.center,
      child: const Text(
        'G',
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      ),
    );
  }
}
