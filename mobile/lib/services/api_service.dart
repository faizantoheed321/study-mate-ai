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

  const BackendChatReply({
    required this.polishedPrompt,
    required this.answer,
    required this.filesUsed,
    required this.hasDiagramHint,
    this.diagramTitle,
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

  /// Agent 2 + Agent 3: Calls FastAPI /chat with real uploaded file references.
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
          }),
        )
        .timeout(const Duration(seconds: 90));

    if (resp.statusCode != 200) {
      throw Exception('Backend /chat (${resp.statusCode}): ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return BackendChatReply(
      polishedPrompt: (data['polished_prompt'] as String?) ?? rawPrompt,
      answer: (data['answer'] as String?) ?? '',
      filesUsed: (data['files_used'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      hasDiagramHint: (data['has_diagram_hint'] as bool?) ?? false,
      diagramTitle: data['diagram_title'] as String?,
    );
  }
}
