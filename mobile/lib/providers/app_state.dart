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
          'Salam $studentName — your personal $program workspace is ready for $institution.\n\nAttach up to 10 slides, PDFs, or notes, or snap a photo with your camera. Ask in plain, everyday English; I will quietly refine your prompt and explain things calmly and clearly.',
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
        ? 'Please explain these attached files in simple English.'
        : trimmed;

    final service = ref.read(supabaseServiceProvider);
    final thinking = ref.read(isThinkingProvider.notifier);
    final stage = ref.read(thinkingStageProvider.notifier);

    thinking.setThinking(true);
    List<AttachedFile> uploadedFiles = files;

    // 1. Ensure session & upload files in parallel to Supabase Storage (Phase 2).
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
      }
    } catch (e) {
      debugPrint('Supabase session/upload error: $e');
      final msg = 'Upload/session error: $e';
      ref.read(lastSyncErrorProvider.notifier).setError(msg);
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

    stage.setStage('Agent 2 & 3: Polishing prompt & reading your files...');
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

final studyPackProvider = Provider<StudyPack>((ref) {
  return const StudyPack(
    topic: 'Database normalization & keys',
    flashcards: [
      FlashcardItem(
        question: 'What is a Primary Key?',
        answer:
            'A column (or combination) that uniquely identifies every row in a table and cannot be NULL.',
      ),
      FlashcardItem(
        question: 'What rule defines First Normal Form (1NF)?',
        answer:
            'Every cell must hold a single atomic value — no repeating groups or comma-separated lists.',
      ),
      FlashcardItem(
        question: 'How does a Foreign Key connect two tables?',
        answer:
            'It stores a value matching the Primary Key of another table, keeping references consistent.',
      ),
      FlashcardItem(
        question: 'Why do update anomalies happen?',
        answer:
            'When the same fact is duplicated in multiple rows, updating one copy leaves stale data elsewhere.',
      ),
    ],
    practiceProblems: [
      PracticeProblemItem(
        prompt:
            'A table stores (StudentID, StudentName, Courses="DB, AI, OS"). Convert it to 1NF.',
        hint: 'Look at the Courses column — it stores multiple values in one cell.',
        solution:
            'Split into one row per student-course pair, or separate into Students(StudentID, StudentName) and Enrollments(StudentID, CourseName).',
      ),
      PracticeProblemItem(
        prompt:
            'In Enrollments(StudentID, CourseID, CourseInstructor), explain why it violates 2NF.',
        hint: 'Does CourseInstructor depend on StudentID too, or only CourseID?',
        solution:
            'CourseInstructor depends only on CourseID (part of the composite key). Move it to Courses(CourseID, CourseInstructor).',
      ),
    ],
    mcqs: [
      McqItem(
        question: 'Which normal form eliminates transitive dependencies?',
        options: ['1NF', '2NF', '3NF', '0NF'],
        correctIndex: 2,
        explanation:
            'Third Normal Form (3NF) ensures non-key attributes depend only on the primary key, not on other non-key attributes.',
      ),
      McqItem(
        question: 'Can a Foreign Key contain duplicate values?',
        options: [
          'No, never',
          'Yes, in a one-to-many relationship',
          'Only when it is also a Primary Key',
          'Only inside 1NF tables',
        ],
        correctIndex: 1,
        explanation:
            'Multiple child rows (like Enrollments) can reference the same parent row (like one Student).',
      ),
      McqItem(
        question: 'Which property is required for every Primary Key?',
        options: [
          'It must be text',
          'It allows NULL values',
          'It uniquely identifies each row',
          'It must always auto-increment',
        ],
        correctIndex: 2,
        explanation:
            'Uniqueness and NOT NULL are the two core requirements of a Primary Key.',
      ),
    ],
  );
});
