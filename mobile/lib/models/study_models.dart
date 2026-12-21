import 'dart:typed_data';

class UserProfile {
  final String name;
  final String email;
  final String educationLevel;
  final String institution;
  final String program;
  final List<String> interests;

  const UserProfile({
    this.name = '',
    this.email = '',
    this.educationLevel = 'University',
    this.institution = '',
    this.program = '',
    this.interests = const [],
  });

  UserProfile copyWith({
    String? name,
    String? email,
    String? educationLevel,
    String? institution,
    String? program,
    List<String>? interests,
  }) {
    return UserProfile(
      name: name ?? this.name,
      email: email ?? this.email,
      educationLevel: educationLevel ?? this.educationLevel,
      institution: institution ?? this.institution,
      program: program ?? this.program,
      interests: interests ?? this.interests,
    );
  }
}

class TutorPersona {
  final String title;
  final String specialty;
  final String institutionContext;
  final String styleTag;
  final String greeting;

  const TutorPersona({
    required this.title,
    required this.specialty,
    required this.institutionContext,
    required this.styleTag,
    required this.greeting,
  });
}

enum AttachmentKind { document, image, camera }

class AttachedFile {
  final String id;
  final String name;
  final int sizeBytes;
  final AttachmentKind kind;
  final Uint8List? previewBytes;

  const AttachedFile({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.kind,
    this.previewBytes,
  });

  String get formattedSize {
    if (sizeBytes <= 0) return 'ready';
    if (sizeBytes < 1024) return '${sizeBytes}B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

enum MessageSender { user, assistant }

class FlashcardItem {
  final String question;
  final String answer;

  const FlashcardItem({required this.question, required this.answer});
}

class PracticeProblemItem {
  final String prompt;
  final String hint;
  final String solution;

  const PracticeProblemItem({
    required this.prompt,
    required this.hint,
    required this.solution,
  });
}

class McqItem {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const McqItem({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

class StudyPack {
  final String topic;
  final List<FlashcardItem> flashcards;
  final List<PracticeProblemItem> practiceProblems;
  final List<McqItem> mcqs;

  const StudyPack({
    required this.topic,
    required this.flashcards,
    required this.practiceProblems,
    required this.mcqs,
  });
}

class ChatMessage {
  final String id;
  final MessageSender sender;
  final String text;
  final String? polishedPrompt;
  final List<AttachedFile> attachments;
  final bool hasDiagram;
  final String? diagramTitle;
  final bool showStudySuggestions;
  final DateTime timestamp;

  const ChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    this.polishedPrompt,
    this.attachments = const [],
    this.hasDiagram = false,
    this.diagramTitle,
    this.showStudySuggestions = false,
    required this.timestamp,
  });
}
