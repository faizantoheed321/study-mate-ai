import 'dart:typed_data';

class InstitutionItem {
  final String? id;
  final String name;
  final String city;
  final String type;

  const InstitutionItem({
    this.id,
    required this.name,
    this.city = 'Pakistan',
    this.type = 'University',
  });

  String get displayLabel =>
      city.isEmpty || name.contains(city) ? name : '$name, $city';
}

class UserProfile {
  final String name;
  final String email;
  final String educationLevel;
  final String? institutionId;
  final String institution;
  final String program;
  final List<String> interests;
  final bool onboardingCompleted;

  const UserProfile({
    this.name = '',
    this.email = '',
    this.educationLevel = 'University',
    this.institutionId,
    this.institution = '',
    this.program = '',
    this.interests = const [],
    this.onboardingCompleted = false,
  });

  UserProfile copyWith({
    String? name,
    String? email,
    String? educationLevel,
    String? institutionId,
    String? institution,
    String? program,
    List<String>? interests,
    bool? onboardingCompleted,
  }) {
    return UserProfile(
      name: name ?? this.name,
      email: email ?? this.email,
      educationLevel: educationLevel ?? this.educationLevel,
      institutionId: institutionId ?? this.institutionId,
      institution: institution ?? this.institution,
      program: program ?? this.program,
      interests: interests ?? this.interests,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }
}

class TutorPersona {
  final String title;
  final String specialty;
  final String institutionContext;
  final String styleTag;
  final String systemPrompt;
  final String greeting;

  const TutorPersona({
    required this.title,
    required this.specialty,
    required this.institutionContext,
    required this.styleTag,
    this.systemPrompt = '',
    required this.greeting,
  });
}

enum AttachmentKind { document, image, camera }

class AttachedFile {
  final String id;
  final String name;
  final int sizeBytes;
  final String mimeType;
  final AttachmentKind kind;
  final Uint8List? bytes;
  final String? storagePath;

  const AttachedFile({
    required this.id,
    required this.name,
    required this.sizeBytes,
    this.mimeType = 'application/octet-stream',
    required this.kind,
    this.bytes,
    this.storagePath,
  });

  AttachedFile copyWith({String? storagePath, int? sizeBytes, Uint8List? bytes}) {
    return AttachedFile(
      id: id,
      name: name,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      mimeType: mimeType,
      kind: kind,
      bytes: bytes ?? this.bytes,
      storagePath: storagePath ?? this.storagePath,
    );
  }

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

class DiagramNodeItem {
  final String label;
  final String subtitle;

  const DiagramNodeItem({required this.label, this.subtitle = ''});
}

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

  bool get isEmpty =>
      flashcards.isEmpty && practiceProblems.isEmpty && mcqs.isEmpty;
}

class ChatMessage {
  final String id;
  final MessageSender sender;
  final String text;
  final String? polishedPrompt;
  final List<AttachedFile> attachments;
  final bool hasDiagram;
  final String? diagramTitle;
  final String? diagramImageBase64;
  final String? diagramUrl;
  final List<DiagramNodeItem> diagramNodes;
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
    this.diagramImageBase64,
    this.diagramUrl,
    this.diagramNodes = const [],
    this.showStudySuggestions = false,
    required this.timestamp,
  });
}
