import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';
import '../core/supabase_client.dart';
import '../models/study_models.dart';

class SupabaseService {
  SupabaseClient get _db => AppSupabase.client;

  User? get currentUser => _db.auth.currentUser;

  // -------------------------------------------------------------------------
  // Auth
  // -------------------------------------------------------------------------
  Future<AuthResponse> signInWithEmail(String email, String password) {
    return _db.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUpWithEmail(String email, String password) {
    return _db.auth.signUp(
      email: email.trim(),
      password: password,
    );
  }

  Future<bool> signInWithGoogle() {
    return _db.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? Uri.base.origin : 'com.studymate.ai://login-callback',
    );
  }

  Future<void> resetPassword(String email) {
    return _db.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> signOut() => _db.auth.signOut();

  // -------------------------------------------------------------------------
  // Public Directories (Pakistan Institutions & Courses)
  // -------------------------------------------------------------------------
  Future<List<InstitutionItem>> fetchInstitutions() async {
    try {
      final rows = await _db
          .from('institutions')
          .select('id, name, city, type')
          .order('type', ascending: true)
          .order('name', ascending: true);

      if (rows.isNotEmpty) {
        return rows
            .map(
              (r) => InstitutionItem(
                id: r['id'] as String?,
                name: (r['name'] as String?) ?? '',
                city: (r['city'] as String?) ?? 'Pakistan',
                type: (r['type'] as String?) ?? 'University',
              ),
            )
            .where((item) => item.name.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // Fallback to local starter list if offline or table empty.
    }
    return AppConstants.pakistanInstitutions
        .map((n) => InstitutionItem(name: n, city: '', type: 'Institution'))
        .toList();
  }

  Future<List<String>> fetchCourses(String educationLevel) async {
    try {
      final rows = await _db
          .from('courses')
          .select('name')
          .eq('education_level', educationLevel)
          .order('name', ascending: true);

      if (rows.isNotEmpty) {
        return rows
            .map((r) => (r['name'] as String?) ?? '')
            .where((n) => n.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // Fallback to local course list.
    }
    return AppConstants.coursesByLevel[educationLevel] ??
        AppConstants.coursesByLevel['Other']!;
  }

  // -------------------------------------------------------------------------
  // Profile & AI Persona
  // -------------------------------------------------------------------------
  Future<UserProfile?> fetchMyProfile() async {
    final user = currentUser;
    if (user == null) return null;

    final row = await _db
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) return null;

    final rawInterests = row['interests'];
    final interests = rawInterests is List
        ? rawInterests.map((e) => e.toString()).toList()
        : <String>[];

    return UserProfile(
      name: (row['full_name'] as String?) ?? '',
      email: (row['email'] as String?) ?? (user.email ?? ''),
      educationLevel: (row['education_level'] as String?) ?? 'University',
      institutionId: row['institution_id'] as String?,
      institution: (row['institution_name'] as String?) ?? '',
      program: (row['program'] as String?) ?? '',
      interests: interests,
      onboardingCompleted: (row['onboarding_completed'] as bool?) ?? false,
    );
  }

  Future<void> saveMyProfile(UserProfile profile) async {
    final user = currentUser;
    if (user == null) return;

    await _db.from('profiles').upsert({
      'id': user.id,
      'email': user.email ?? profile.email,
      'full_name': profile.name,
      'education_level': profile.educationLevel,
      'institution_id': profile.institutionId,
      'institution_name': profile.institution,
      'program': profile.program,
      'interests': profile.interests,
      'onboarding_completed': true,
    });
  }

  Future<TutorPersona?> fetchMyPersona() async {
    final user = currentUser;
    if (user == null) return null;

    final row = await _db
        .from('ai_personas')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    if (row == null) return null;

    return TutorPersona(
      title: (row['title'] as String?) ?? 'Study tutor',
      specialty: (row['specialty'] as String?) ?? 'General Studies',
      institutionContext: (row['institution_context'] as String?) ?? '',
      styleTag: (row['style_tag'] as String?) ?? 'Step-by-step clarity',
      systemPrompt: (row['system_prompt'] as String?) ?? '',
      greeting: (row['greeting'] as String?) ?? '',
    );
  }

  Future<void> saveMyPersona(TutorPersona persona) async {
    final user = currentUser;
    if (user == null) return;

    await _db.from('ai_personas').upsert({
      'user_id': user.id,
      'title': persona.title,
      'specialty': persona.specialty,
      'institution_context': persona.institutionContext,
      'style_tag': persona.styleTag,
      'system_prompt': persona.systemPrompt,
      'greeting': persona.greeting,
    }, onConflict: 'user_id');
  }

  // -------------------------------------------------------------------------
  // Study Sessions, Parallel Compressed File Uploads & Messages
  // -------------------------------------------------------------------------
  Future<String?> ensureActiveSession({String title = 'Study session'}) async {
    final user = currentUser;
    if (user == null) return null;

    final existing = await _db
        .from('study_sessions')
        .select('id')
        .eq('user_id', user.id)
        .order('updated_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (existing != null && existing['id'] != null) {
      return existing['id'] as String;
    }

    final created = await _db
        .from('study_sessions')
        .insert({'user_id': user.id, 'title': title})
        .select('id')
        .single();
    return created['id'] as String;
  }

  /// Compresses image bytes on native mobile when supported and uploads to
  /// private `study-uploads` bucket in parallel (up to 10 files).
  Future<List<AttachedFile>> uploadFilesParallel({
    required String sessionId,
    required List<AttachedFile> files,
  }) async {
    final user = currentUser;
    if (user == null || files.isEmpty) return files;

    final futures = files.map((file) async {
      final rawBytes = file.bytes;
      if (rawBytes == null || rawBytes.isEmpty) return file;

      Uint8List uploadBytes = rawBytes;
      if (!kIsWeb &&
          (file.kind == AttachmentKind.image ||
              file.kind == AttachmentKind.camera)) {
        try {
          final compressed = await FlutterImageCompress.compressWithList(
            rawBytes,
            quality: 75,
            minWidth: 1400,
            minHeight: 1400,
          );
          if (compressed.isNotEmpty) {
            uploadBytes = Uint8List.fromList(compressed);
          }
        } catch (_) {
          // Keep original bytes if compression fails on current platform.
        }
      }

      final safeName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final storagePath =
          '${user.id}/$sessionId/${DateTime.now().millisecondsSinceEpoch}_$safeName';

      await _db.storage.from('study-uploads').uploadBinary(
            storagePath,
            uploadBytes,
            fileOptions: FileOptions(
              contentType: file.mimeType,
              upsert: false,
            ),
          );

      final kindStr = file.kind == AttachmentKind.camera
          ? 'camera'
          : file.kind == AttachmentKind.image
              ? 'image'
              : 'document';

      final inserted = await _db
          .from('study_files')
          .insert({
            'session_id': sessionId,
            'user_id': user.id,
            'file_name': file.name,
            'mime_type': file.mimeType,
            'size_bytes': uploadBytes.length,
            'storage_path': storagePath,
            'kind': kindStr,
            'parse_status': 'uploaded',
          })
          .select('id')
          .single();

      return AttachedFile(
        id: inserted['id'] as String,
        name: file.name,
        sizeBytes: uploadBytes.length,
        mimeType: file.mimeType,
        kind: file.kind,
        storagePath: storagePath,
      );
    });

    return Future.wait(futures);
  }

  Future<void> saveMessage({
    required String sessionId,
    required MessageSender sender,
    required String rawText,
    String? polishedPrompt,
    String? diagramTitle,
    List<String> attachmentIds = const [],
  }) async {
    final user = currentUser;
    if (user == null) return;

    await _db.from('chat_messages').insert({
      'session_id': sessionId,
      'user_id': user.id,
      'sender': sender == MessageSender.user ? 'user' : 'assistant',
      'raw_text': rawText,
      'polished_prompt': polishedPrompt,
      'diagram_title': diagramTitle,
      'attachment_ids': attachmentIds,
    });
  }

  Future<List<ChatMessage>> fetchSessionMessages(String sessionId) async {
    final rows = await _db
        .from('chat_messages')
        .select()
        .eq('session_id', sessionId)
        .order('created_at', ascending: true);

    return rows.map((r) {
      final senderStr = (r['sender'] as String?) ?? 'assistant';
      final isAssistant = senderStr == 'assistant';
      final diagramTitle = r['diagram_title'] as String?;
      return ChatMessage(
        id: (r['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
        sender: isAssistant ? MessageSender.assistant : MessageSender.user,
        text: (r['raw_text'] as String?) ?? '',
        polishedPrompt: r['polished_prompt'] as String?,
        hasDiagram: diagramTitle != null && diagramTitle.isNotEmpty,
        diagramTitle: diagramTitle,
        showStudySuggestions: isAssistant && r['polished_prompt'] != null,
        timestamp: DateTime.tryParse((r['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );
    }).toList();
  }
}
