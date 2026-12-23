import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/study_models.dart';
import '../../providers/app_state.dart';
import '../../services/api_service.dart';
import '../chat/chat_screen.dart';
import '../common/editorial_widgets.dart';

class TutorAssignmentScreen extends ConsumerStatefulWidget {
  const TutorAssignmentScreen({super.key});

  @override
  ConsumerState<TutorAssignmentScreen> createState() =>
      _TutorAssignmentScreenState();
}

class _TutorAssignmentScreenState extends ConsumerState<TutorAssignmentScreen> {
  TutorPersona? _persona;
  bool _ready = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1400), _assignAndSave);
  }

  Future<void> _assignAndSave() async {
    if (!mounted) return;
    final profile = ref.read(userProfileProvider);
    TutorPersona persona;
    try {
      final live = await ApiService().assignPersonaLive(profile);
      persona = live ?? ref.read(tutorPersonaProvider.notifier).assignFromProfile(profile);
      ref.read(tutorPersonaProvider.notifier).setPersona(persona);
    } catch (e) {
      debugPrint('Agent 1 backend unavailable, using local persona fallback: $e');
      persona = ref.read(tutorPersonaProvider.notifier).assignFromProfile(profile);
    }
    ref.read(chatMessagesProvider.notifier).resetWithWelcome(persona);

    try {
      final service = ref.read(supabaseServiceProvider);
      await service.saveMyPersona(persona);
      final sessionId = await service.ensureActiveSession(
        title: persona.specialty,
      );
      if (sessionId != null) {
        ref.read(activeSessionIdProvider.notifier).setSessionId(sessionId);
      }
    } catch (e) {
      debugPrint('saveMyPersona / ensureActiveSession error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tutor save failed: $e')),
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _persona = persona;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _openChat() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, _, _) => const ChatScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                child: _ready && _persona != null
                    ? _buildReadyCard(_persona!)
                    : _buildMatchingCard(profile),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMatchingCard(UserProfile profile) {
    return Container(
      key: const ValueKey('matching'),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 38),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
              backgroundColor: AppColors.border,
            ),
          ),
          const SizedBox(height: 24),
          Text('ASSIGNING TUTOR', style: AppText.eyebrow()),
          const SizedBox(height: 10),
          const Text(
            'Setting up your specialist',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Saving your profile & matching ${profile.program} context for ${profile.institution}.',
            textAlign: TextAlign.center,
            style: AppText.serifBody(
              fontSize: 14.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadyCard(TutorPersona persona) {
    return Container(
      key: const ValueKey('ready'),
      padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('YOUR STUDY SPACE', style: AppText.eyebrow()),
              const Spacer(),
              const MinimalOpenBookMark(size: 36),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            persona.title,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              height: 1.15,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            persona.institutionContext,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.well,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              persona.greeting,
              style: AppText.serifBody(fontSize: 14.5, height: 1.6),
            ),
          ),
          const SizedBox(height: 18),
          Text('WHAT IT HANDLES', style: AppText.eyebrow()),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              EditorialChip(
                label: persona.styleTag,
                dotColor: AppColors.dotSage,
              ),
              const EditorialChip(
                label: 'Prompt polishing',
                dotColor: AppColors.dotTerracotta,
              ),
              const EditorialChip(
                label: '10 slides + camera',
                dotColor: AppColors.dotPlum,
              ),
              const EditorialChip(
                label: 'Diagrams & MCQs',
                dotColor: AppColors.dotBlue,
              ),
            ],
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _openChat,
            child: const Text('Open study chat'),
          ),
        ],
      ),
    );
  }
}
