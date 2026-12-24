import 'dart:convert';
import 'package:http/http.dart' as http;

import '../core/supabase_client.dart';
import '../models/study_models.dart';

class BackendChatReply {
  final String polishedPrompt;
  final String answer;
  final List<String> filesUsed;
  final bool hasDiagramHint;
  final String? diagramTitle;
  final String? diagramImageBase64;
  final String? diagramUrl;
  final List<DiagramNodeItem> diagramNodes;

  const BackendChatReply({
    required this.polishedPrompt,
    required this.answer,
    required this.filesUsed,
    required this.hasDiagramHint,
    this.diagramTitle,
    this.diagramImageBase64,
    this.diagramUrl,
    this.diagramNodes = const [],
  });
}

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  Map<String, String> _authHeaders() {
    final token = AppSupabase.client.auth.currentSession?.accessToken ?? '';
    return {
      'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// Agent 1: Calls FastAPI /onboarding/assign-persona
  Future<TutorPersona?> assignPersonaLive(UserProfile profile) async {
    final uri = Uri.parse('$baseUrl/onboarding/assign-persona');
    final resp = await http
        .post(
          uri,
          headers: _authHeaders(),
          body: jsonEncode({
            'name': profile.name,
            'education_level': profile.educationLevel,
            'institution': profile.institution,
            'program': profile.program,
            'interests': profile.interests,
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (resp.statusCode != 200) {
      throw Exception('Backend /onboarding/assign-persona (${resp.statusCode}): ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return TutorPersona(
      title: (data['title'] as String?) ?? '${profile.program} tutor',
      specialty: (data['specialty'] as String?) ?? profile.program,
      institutionContext: (data['institution_context'] as String?) ?? profile.institution,
      styleTag: (data['style_tag'] as String?) ?? 'Step-by-step clarity',
      systemPrompt: (data['system_prompt'] as String?) ?? '',
      greeting: (data['greeting'] as String?) ?? '',
    );
  }

  /// Agent 2 + Agent 3 + Agent 4 diagram: Calls FastAPI /chat with real uploaded file references.
  Future<BackendChatReply> sendChatLive({
    required String sessionId,
    required String rawPrompt,
    required List<AttachedFile> uploadedFiles,
    required TutorPersona persona,
  }) async {
    final uri = Uri.parse('$baseUrl/chat');
    final filesPayload = uploadedFiles
        .where((f) => f.storagePath != null && f.storagePath!.isNotEmpty)
        .map((f) => {
              'id': f.id,
              'file_name': f.name,
              'mime_type': f.mimeType,
              'storage_path': f.storagePath,
              'kind': f.kind == AttachmentKind.camera
                  ? 'camera'
                  : f.kind == AttachmentKind.image
                      ? 'image'
                      : 'document',
            })
        .toList();

    final resp = await http
        .post(
          uri,
          headers: _authHeaders(),
          body: jsonEncode({
            'session_id': sessionId,
            'raw_prompt': rawPrompt,
            'files': filesPayload,
            'persona_specialty': persona.specialty,
            'persona_institution': persona.institutionContext,
            'persona_system_prompt': persona.systemPrompt,
            'generate_diagram': true,
          }),
        )
        .timeout(const Duration(seconds: 120));

    if (resp.statusCode != 200) {
      throw Exception('Backend /chat (${resp.statusCode}): ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawNodes = (data['diagram_nodes'] as List<dynamic>? ?? []);
    final nodes = rawNodes
        .whereType<Map<String, dynamic>>()
        .map((n) => DiagramNodeItem(
              label: (n['label'] as String?) ?? '',
              subtitle: (n['subtitle'] as String?) ?? '',
            ))
        .where((n) => n.label.isNotEmpty)
        .toList();

    return BackendChatReply(
      polishedPrompt: (data['polished_prompt'] as String?) ?? rawPrompt,
      answer: (data['answer'] as String?) ?? '',
      filesUsed: (data['files_used'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      hasDiagramHint: (data['has_diagram_hint'] as bool?) ?? false,
      diagramTitle: data['diagram_title'] as String?,
      diagramImageBase64: data['diagram_image_base64'] as String?,
      diagramUrl: data['diagram_url'] as String?,
      diagramNodes: nodes,
    );
  }

  StudyPack _parseStudyPack(Map<String, dynamic> data) {
    final flashcards = (data['flashcards'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((fc) => FlashcardItem(
              question: (fc['question'] as String?) ?? '',
              answer: (fc['answer'] as String?) ?? '',
            ))
        .where((fc) => fc.question.isNotEmpty && fc.answer.isNotEmpty)
        .toList();

    final practice = (data['practice_problems'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((pp) => PracticeProblemItem(
              prompt: (pp['prompt'] as String?) ?? '',
              hint: (pp['hint'] as String?) ?? '',
              solution: (pp['solution'] as String?) ?? '',
            ))
        .where((pp) => pp.prompt.isNotEmpty && pp.solution.isNotEmpty)
        .toList();

    final mcqs = (data['mcqs'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((m) {
          final opts = (m['options'] as List<dynamic>? ?? [])
              .map((o) => o.toString())
              .toList();
          final idx = (m['correct_index'] as num?)?.toInt() ?? 0;
          return McqItem(
            question: (m['question'] as String?) ?? '',
            options: opts,
            correctIndex: opts.isEmpty ? 0 : idx.clamp(0, opts.length - 1),
            explanation: (m['explanation'] as String?) ?? '',
          );
        })
        .where((m) => m.question.isNotEmpty && m.options.length >= 2)
        .toList();

    return StudyPack(
      topic: (data['topic'] as String?) ?? '',
      flashcards: flashcards,
      practiceProblems: practice,
      mcqs: mcqs,
    );
  }

  /// Agent 4: Fetch saved study_items for a session from Supabase via FastAPI.
  Future<StudyPack> fetchStudyKitLive(String sessionId) async {
    final uri = Uri.parse('$baseUrl/study-kit/$sessionId');
    final resp = await http
        .get(uri, headers: _authHeaders())
        .timeout(const Duration(seconds: 25));

    if (resp.statusCode != 200) {
      throw Exception('GET /study-kit failed (${resp.statusCode}): ${resp.body}');
    }
    return _parseStudyPack(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  /// Agent 4: Generate fresh Flashcards, Practice Problems & MCQs from the real session files & chat.
  Future<StudyPack> generateStudyKitLive({
    required String sessionId,
    required List<AttachedFile> uploadedFiles,
    required String recentChatContext,
    TutorPersona? persona,
    String? topic,
  }) async {
    final uri = Uri.parse('$baseUrl/study-kit/generate');
    final filesPayload = uploadedFiles
        .where((f) => f.storagePath != null && f.storagePath!.isNotEmpty)
        .map((f) => {
              'id': f.id,
              'file_name': f.name,
              'mime_type': f.mimeType,
              'storage_path': f.storagePath,
              'kind': f.kind == AttachmentKind.camera
                  ? 'camera'
                  : f.kind == AttachmentKind.image
                      ? 'image'
                      : 'document',
            })
        .toList();

    final resp = await http
        .post(
          uri,
          headers: _authHeaders(),
          body: jsonEncode({
            'session_id': sessionId,
            'topic': topic ?? persona?.specialty ?? '',
            'files': filesPayload,
            'recent_chat_context': recentChatContext,
            'persona_specialty': persona?.specialty,
            'persona_institution': persona?.institutionContext,
          }),
        )
        .timeout(const Duration(seconds: 90));

    if (resp.statusCode != 200) {
      throw Exception('POST /study-kit/generate failed (${resp.statusCode}): ${resp.body}');
    }
    return _parseStudyPack(jsonDecode(resp.body) as Map<String, dynamic>);
  }
}
