import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../models/study_models.dart';
import '../services/api_service.dart';
import '../services/supabase_service.dart';

final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService();
});

final institutionsProvider = FutureProvider<List<InstitutionItem>>((ref) async {
  return ref.read(supabaseServiceProvider).fetchInstitutions();
});

class ActiveSessionIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setSessionId(String? id) => state = id;
}

final activeSessionIdProvider =
    NotifierProvider<ActiveSessionIdNotifier, String?>(
  ActiveSessionIdNotifier.new,
);

class SessionFilesNotifier extends Notifier<List<AttachedFile>> {
  @override
  List<AttachedFile> build() => const [];

  void recordUploaded(List<AttachedFile> incoming) {
    final existingPaths = state.map((f) => f.storagePath ?? f.id).toSet();
    final added = incoming
        .where((f) => !existingPaths.contains(f.storagePath ?? f.id))
        .toList();
    if (added.isNotEmpty) {
      state = [...state, ...added];
    }
  }

  void clear() => state = const [];
}

final sessionFilesProvider =
    NotifierProvider<SessionFilesNotifier, List<AttachedFile>>(
  SessionFilesNotifier.new,
);

class UserProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() => const UserProfile();

  void setProfile(UserProfile profile) => state = profile;

  void setAuthEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(email: trimmed);
  }

  void updateProfile({
    String? name,
    String? educationLevel,
    String? institutionId,
    String? institution,
    String? program,
    List<String>? interests,
    bool? onboardingCompleted,
  }) {
    state = state.copyWith(
      name: name,
      educationLevel: educationLevel,
      institutionId: institutionId,
      institution: institution,
      program: program,
      interests: interests,
      onboardingCompleted: onboardingCompleted,
    );
  }
}

final userProfileProvider = NotifierProvider<UserProfileNotifier, UserProfile>(
  UserProfileNotifier.new,
);

class TutorPersonaNotifier extends Notifier<TutorPersona?> {
  @override
  TutorPersona? build() => null;

  void setPersona(TutorPersona? persona) => state = persona;

  TutorPersona assignFromProfile(UserProfile profile) {
    final program = profile.program.trim().isEmpty
        ? 'General Studies'
        : profile.program.trim();
    final institution = profile.institution.trim().isEmpty
        ? 'Pakistan Curriculum'
        : profile.institution.trim();
    final studentName = profile.name.trim().isEmpty
        ? 'there'
        : profile.name.trim().split(' ').first;

    final lower = program.toLowerCase();
    String styleTag = 'Step-by-step clarity';
    if (lower.contains('data') ||
        lower.contains('computer') ||
        lower.contains('software') ||
        lower.contains('ai') ||
        lower.contains('ics')) {
      styleTag = 'Systems & visual notes';
    } else if (lower.contains('med') ||
        lower.contains('bio') ||
        lower.contains('pharm')) {
      styleTag = 'Concept maps & recall';
    } else if (lower.contains('business') ||
        lower.contains('finance') ||
        lower.contains('econ') ||
        lower.contains('com')) {
      styleTag = 'Case-led & analytical';
    }

    final systemPrompt =
        'You are a dedicated $program master tutor calibrated for $institution (${profile.educationLevel}). '
        'Explain concepts in clear, simple English using structured examples and visual thinking.';

    final persona = TutorPersona(
      title: '$program tutor',
      specialty: program,
      institutionContext: institution,
      styleTag: styleTag,
      systemPrompt: systemPrompt,
      greeting:
          'Salam $studentName — your personal $program workspace is ready for $institution.\n\nAttach up to 10 files of any type (slides, PDFs, Word, Excel, code, or photos) or snap a camera photo. Ask in simple English; I will read every file completely and generate visual maps and study kits.',
    );

    state = persona;
    return persona;
  }
}

final tutorPersonaProvider =
    NotifierProvider<TutorPersonaNotifier, TutorPersona?>(
  TutorPersonaNotifier.new,
);

class AttachmentsNotifier extends Notifier<List<AttachedFile>> {
  @override
  List<AttachedFile> build() => const [];

  int addFiles(List<AttachedFile> incoming) {
    final remaining = AppConstants.maxAttachments - state.length;
    if (remaining <= 0) return incoming.length;
    final accepted = incoming.take(remaining).toList();
    state = [...state, ...accepted];
    return incoming.length - accepted.length;
  }

  void removeById(String id) {
    state = state.where((f) => f.id != id).toList();
  }

  void clear() => state = const [];
}

final attachmentsProvider =
    NotifierProvider<AttachmentsNotifier, List<AttachedFile>>(
  AttachmentsNotifier.new,
);

class ThinkingStateNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setThinking(bool value) => state = value;
}

final isThinkingProvider = NotifierProvider<ThinkingStateNotifier, bool>(
  ThinkingStateNotifier.new,
);

class ThinkingStageNotifier extends Notifier<String> {
  @override
  String build() => 'Refining your question...';

  void setStage(String stage) => state = stage;
}

final thinkingStageProvider = NotifierProvider<ThinkingStageNotifier, String>(
  ThinkingStageNotifier.new,
);

class LastSyncErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setError(String? error) => state = error;
}

final lastSyncErrorProvider = NotifierProvider<LastSyncErrorNotifier, String?>(
  LastSyncErrorNotifier.new,
);

class ChatMessagesNotifier extends Notifier<List<ChatMessage>> {
  @override
  List<ChatMessage> build() => const [];

  void setMessages(List<ChatMessage> messages) => state = messages;

  void seedWelcome(TutorPersona persona) {
    if (state.isNotEmpty) return;
    state = [
      ChatMessage(
        id: 'welcome-${DateTime.now().millisecondsSinceEpoch}',
        sender: MessageSender.assistant,
        text: persona.greeting,
        timestamp: DateTime.now(),
      ),
    ];
  }

  void resetWithWelcome(TutorPersona persona) {
    state = [
      ChatMessage(
        id: 'welcome-${DateTime.now().millisecondsSinceEpoch}',
        sender: MessageSender.assistant,
        text: persona.greeting,
        timestamp: DateTime.now(),
      ),
    ];
  }

  void addMessage(ChatMessage msg) => state = [...state, msg];

  Future<void> sendUserPrompt({
    required String rawPrompt,
    required List<AttachedFile> files,
    required TutorPersona persona,
  }) async {
    final trimmed = rawPrompt.trim();
    if (trimmed.isEmpty && files.isEmpty) return;

    final userText = trimmed.isEmpty
        ? 'Please explain every attached file completely in simple English.'
        : trimmed;

    final service = ref.read(supabaseServiceProvider);
    final thinking = ref.read(isThinkingProvider.notifier);
    final stage = ref.read(thinkingStageProvider.notifier);

    thinking.setThinking(true);
    List<AttachedFile> uploadedFiles = files;

    String? sessionId = ref.read(activeSessionIdProvider);
    try {
      sessionId ??= await service.ensureActiveSession(title: persona.specialty);
      if (sessionId != null) {
        ref.read(activeSessionIdProvider.notifier).setSessionId(sessionId);
      }

      if (files.isNotEmpty && sessionId != null && service.currentUser != null) {
        stage.setStage('Uploading ${files.length} ${files.length == 1 ? 'file' : 'files'}...');
        uploadedFiles = await service.uploadFilesParallel(
          sessionId: sessionId,
          files: files,
        );
        ref.read(sessionFilesProvider.notifier).recordUploaded(uploadedFiles);
      }
    } catch (e) {
      debugPrint('Supabase session/upload error: $e');
      ref.read(lastSyncErrorProvider.notifier).setError('Upload/session error: $e');
    }

    if (!ref.mounted) return;

    addMessage(
      ChatMessage(
        id: 'u-${DateTime.now().microsecondsSinceEpoch}',
        sender: MessageSender.user,
        text: userText,
        attachments: List<AttachedFile>.from(uploadedFiles),
        timestamp: DateTime.now(),
      ),
    );

    if (sessionId != null && service.currentUser != null) {
      try {
        await service.saveMessage(
          sessionId: sessionId,
          sender: MessageSender.user,
          rawText: userText,
          attachmentIds: uploadedFiles
              .where((f) => f.storagePath != null)
              .map((f) => f.id)
              .toList(),
        );
      } catch (e) {
        debugPrint('saveMessage error: $e');
        ref.read(lastSyncErrorProvider.notifier).setError('Message save error: $e');
      }
    }

    stage.setStage('Agents 2, 3 & 4: Reading every file & preparing explanation...');
    try {
      if (sessionId == null) {
        throw Exception('No active study session found. Please sign in again.');
      }
      final reply = await ApiService().sendChatLive(
        sessionId: sessionId,
        rawPrompt: userText,
        uploadedFiles: uploadedFiles,
        persona: persona,
      );
      if (!ref.mounted) return;
      addMessage(
        ChatMessage(
          id: 'a-${DateTime.now().microsecondsSinceEpoch}',
          sender: MessageSender.assistant,
          text: reply.answer,
          polishedPrompt: reply.polishedPrompt,
          hasDiagram: reply.hasDiagramHint,
          diagramTitle: reply.diagramTitle,
          diagramImageBase64: reply.diagramImageBase64,
          diagramUrl: reply.diagramUrl,
          diagramNodes: reply.diagramNodes,
          showStudySuggestions: true,
          timestamp: DateTime.now(),
        ),
      );
    } catch (e) {
      debugPrint('Live /chat error: $e');
      if (ref.mounted) {
        ref.read(lastSyncErrorProvider.notifier).setError(
              'Backend not reachable — start FastAPI on port 8000 ($e)',
            );
      }
    }

    thinking.setThinking(false);
  }
}

final chatMessagesProvider =
    NotifierProvider<ChatMessagesNotifier, List<ChatMessage>>(
  ChatMessagesNotifier.new,
);

// ---------------------------------------------------------------------------
// Phase 4: Live Study Kit (Agent 4 -> Supabase study_items)
// ---------------------------------------------------------------------------

class StudyKitLoadingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setLoading(bool v) => state = v;
}

final studyKitLoadingProvider =
    NotifierProvider<StudyKitLoadingNotifier, bool>(
  StudyKitLoadingNotifier.new,
);

class StudyKitErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setError(String? err) => state = err;
}

final studyKitErrorProvider =
    NotifierProvider<StudyKitErrorNotifier, String?>(
  StudyKitErrorNotifier.new,
);

class StudyKitNotifier extends Notifier<StudyPack> {
  @override
  StudyPack build() => const StudyPack(
        topic: '',
        flashcards: [],
        practiceProblems: [],
        mcqs: [],
      );

  Future<void> loadSavedForSession() async {
    final sessionId = ref.read(activeSessionIdProvider);
    if (sessionId == null) return;
    ref.read(studyKitErrorProvider.notifier).setError(null);
    try {
      final pack = await ApiService().fetchStudyKitLive(sessionId);
      if (ref.mounted && !pack.isEmpty) {
        state = pack;
      }
    } catch (e) {
      debugPrint('fetchStudyKitLive error: $e');
    }
  }

  Future<void> generateFromSession() async {
    final sessionId = ref.read(activeSessionIdProvider);
    if (sessionId == null) {
      ref.read(studyKitErrorProvider.notifier).setError(
            'Ask a question or attach a file first to start a study session.',
          );
      return;
    }

    final persona = ref.read(tutorPersonaProvider);
    final files = ref.read(sessionFilesProvider);
    final messages = ref.read(chatMessagesProvider);
    final chatCtx = messages
        .where((m) => m.text.trim().isNotEmpty)
        .take(12)
        .map((m) => '${m.sender == MessageSender.user ? 'Student' : 'Tutor'}: ${m.text}')
        .join('\n\n');

    ref.read(studyKitLoadingProvider.notifier).setLoading(true);
    ref.read(studyKitErrorProvider.notifier).setError(null);
    try {
      final pack = await ApiService().generateStudyKitLive(
        sessionId: sessionId,
        uploadedFiles: files,
        recentChatContext: chatCtx,
        persona: persona,
      );
      if (ref.mounted) {
        state = pack;
      }
    } catch (e) {
      debugPrint('generateStudyKitLive error: $e');
      if (ref.mounted) {
        ref.read(studyKitErrorProvider.notifier).setError(
              'Could not generate study kit: $e',
            );
      }
    } finally {
      if (ref.mounted) {
        ref.read(studyKitLoadingProvider.notifier).setLoading(false);
      }
    }
  }
}

final studyKitProvider = NotifierProvider<StudyKitNotifier, StudyPack>(
  StudyKitNotifier.new,
);
