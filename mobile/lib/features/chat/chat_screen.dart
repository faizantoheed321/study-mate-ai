import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/study_models.dart';
import '../../providers/app_state.dart';
import '../auth/auth_screen.dart';
import '../common/editorial_widgets.dart';
import '../onboarding/onboarding_screen.dart';
import '../study_tools/study_tools_sheet.dart';
import 'widgets/diagram_card.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _promptController = TextEditingController();
  final _scrollController = ScrollController();
  final _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final persona = ref.read(tutorPersonaProvider);
      if (persona != null) {
        ref.read(chatMessagesProvider.notifier).seedWelcome(persona);
      }
    });
  }

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 140,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    });
  }

  String _mimeForExt(String ext) {
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'ppt':
        return 'application/vnd.ms-powerpoint';
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'txt':
        return 'text/plain';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickFiles() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.any,
      );
      if (picked.isEmpty) return;

      final mapped = <AttachedFile>[];
      for (final f in picked) {
        final bytes = await f.readAsBytes();
        final ext = f.name.split('.').last.toLowerCase();
        final isImage = ['png', 'jpg', 'jpeg', 'webp'].contains(ext);
        mapped.add(
          AttachedFile(
            id: 'f-${DateTime.now().microsecondsSinceEpoch}-${f.name}',
            name: f.name,
            sizeBytes: bytes.length,
            mimeType: _mimeForExt(ext),
            kind: isImage ? AttachmentKind.image : AttachmentKind.document,
            bytes: bytes,
          ),
        );
      }

      final skipped = ref.read(attachmentsProvider.notifier).addFiles(mapped);
      if (skipped > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Maximum ${AppConstants.maxAttachments} files allowed — skipped $skipped extra.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open file picker: $e')),
      );
    }
  }

  Future<void> _captureCameraPhoto() async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (photo == null) return;

      final bytes = await photo.readAsBytes();
      final skipped = ref.read(attachmentsProvider.notifier).addFiles([
        AttachedFile(
          id: 'cam-${DateTime.now().microsecondsSinceEpoch}',
          name: photo.name.isEmpty ? 'camera_note.jpg' : photo.name,
          sizeBytes: bytes.length,
          mimeType: 'image/jpeg',
          kind: AttachmentKind.camera,
          bytes: bytes,
        ),
      ]);
      if (skipped > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Maximum 10 attachments reached. Remove one first.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Camera is unavailable here — attach an image file instead.'),
        ),
      );
    }
  }

  Future<void> _send() async {
    final persona = ref.read(tutorPersonaProvider) ??
        const TutorPersona(
          title: 'General tutor',
          specialty: 'General Studies',
          institutionContext: 'Pakistan',
          styleTag: 'Step-by-step clarity',
          greeting: '',
        );

    final files = List<AttachedFile>.from(ref.read(attachmentsProvider));
    final text = _promptController.text;
    if (text.trim().isEmpty && files.isEmpty) return;

    _promptController.clear();
    ref.read(attachmentsProvider.notifier).clear();
    _scrollToBottom();

    await ref.read(chatMessagesProvider.notifier).sendUserPrompt(
          rawPrompt: text,
          files: files,
          persona: persona,
        );
    _scrollToBottom();
  }

  Future<void> _signOut() async {
    try {
      await ref.read(supabaseServiceProvider).signOut();
    } catch (_) {}
    ref.read(chatMessagesProvider.notifier).setMessages(const []);
    ref.read(attachmentsProvider.notifier).clear();
    ref.read(activeSessionIdProvider.notifier).setSessionId(null);
    ref.read(tutorPersonaProvider.notifier).setPersona(null);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final persona = ref.watch(tutorPersonaProvider);
    final messages = ref.watch(chatMessagesProvider);
    final attachments = ref.watch(attachmentsProvider);
    final isThinking = ref.watch(isThinkingProvider);
    final thinkingStage = ref.watch(thinkingStageProvider);
    ref.listen<String?>(lastSyncErrorProvider, (_, err) {
      if (err == null || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), duration: const Duration(seconds: 6)),
      );
      ref.read(lastSyncErrorProvider.notifier).setError(null);
    });

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        titleSpacing: 18,
        title: Row(
          children: [
            Text('studymate', style: AppText.wordmark(fontSize: 20)),
            const SizedBox(width: 12),
            Container(width: 1, height: 18, color: AppColors.border),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                persona?.title ?? 'Study workspace',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton(
              onPressed: () => showStudyToolsSheet(context),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: const StadiumBorder(
                  side: BorderSide(color: AppColors.border, width: 1),
                ),
                backgroundColor: AppColors.surface,
              ),
              child: const Text(
                'Study kit',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const OnboardingScreen()),
              );
            },
            icon: const Icon(
              Icons.tune_rounded,
              size: 19,
              color: AppColors.textSecondary,
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(
              Icons.logout_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
                  itemCount: messages.length + (isThinking ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (isThinking && index == messages.length) {
                      return _ThinkingCard(stage: thinkingStage);
                    }
                    return _MessageCard(
                      message: messages[index],
                      onOpenStudyTool: (tab) =>
                          showStudyToolsSheet(context, initialTab: tab),
                    );
                  },
                ),
              ),
              if (attachments.isNotEmpty)
                _AttachmentBar(
                  files: attachments,
                  onRemove: (id) =>
                      ref.read(attachmentsProvider.notifier).removeById(id),
                ),
              _ComposerBar(
                controller: _promptController,
                attachmentCount: attachments.length,
                isThinking: isThinking,
                onPickFiles: _pickFiles,
                onCaptureCamera: _captureCameraPhoto,
                onSend: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageCard extends StatefulWidget {
  final ChatMessage message;
  final void Function(int tab) onOpenStudyTool;

  const _MessageCard({
    required this.message,
    required this.onOpenStudyTool,
  });

  @override
  State<_MessageCard> createState() => _MessageCardState();
}

class _MessageCardState extends State<_MessageCard> {
  bool _showPolished = false;

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final isUser = msg.sender == MessageSender.user;

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 16, left: 48),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.well,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('YOU ASKED', style: AppText.eyebrow()),
              const SizedBox(height: 6),
              if (msg.attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: msg.attachments
                      .map((f) => EditorialChip(label: f.name))
                      .toList(),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                msg.text,
                style: AppText.serifBody(fontSize: 15, height: 1.55),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('WHAT STUDYMATE READS BACK', style: AppText.eyebrow()),
              const Spacer(),
              if (msg.polishedPrompt != null)
                InkWell(
                  onTap: () => setState(() => _showPolished = !_showPolished),
                  borderRadius: BorderRadius.circular(9999),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      _showPolished ? 'Hide refined prompt' : 'View refined prompt',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (_showPolished && msg.polishedPrompt != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.well,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: Text(
                msg.polishedPrompt!,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          MarkdownBody(
            data: msg.text,
            styleSheet: MarkdownStyleSheet(
              p: AppText.serifBody(fontSize: 15, height: 1.62),
              listBullet: const TextStyle(color: AppColors.primary),
              strong: AppText.serifBody(
                fontSize: 15,
                height: 1.62,
                weight: FontWeight.w700,
              ),
              code: const TextStyle(
                backgroundColor: AppColors.well,
                color: AppColors.primary,
                fontSize: 13.5,
              ),
            ),
          ),
          if (msg.hasDiagram)
            DiagramCard(
              title: msg.diagramTitle ?? 'Concept map',
              imageBase64: msg.diagramImageBase64,
              nodes: msg.diagramNodes,
            ),
          if (msg.showStudySuggestions) ...[
            const SizedBox(height: 16),
            const Divider(color: AppColors.border),
            const SizedBox(height: 14),
            Text('CONTINUE PRACTICING', style: AppText.eyebrow()),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                EditorialChip(
                  label: 'Flashcards',
                  dotColor: AppColors.dotTerracotta,
                  onTap: () => widget.onOpenStudyTool(0),
                ),
                EditorialChip(
                  label: 'Practice problems',
                  dotColor: AppColors.dotPlum,
                  onTap: () => widget.onOpenStudyTool(1),
                ),
                EditorialChip(
                  label: 'MCQs',
                  dotColor: AppColors.dotBlue,
                  onTap: () => widget.onOpenStudyTool(2),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ThinkingCard extends StatelessWidget {
  final String stage;
  const _ThinkingCard({required this.stage});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: AppColors.primary,
              backgroundColor: AppColors.border,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            stage,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentBar extends StatelessWidget {
  final List<AttachedFile> files;
  final void Function(String id) onRemove;

  const _AttachmentBar({required this.files, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${files.length} OF ${AppConstants.maxAttachments} ATTACHED',
            style: AppText.eyebrow(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: files
                .map(
                  (f) => Container(
                    padding: const EdgeInsets.fromLTRB(11, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: AppColors.chip,
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: f.kind == AttachmentKind.camera
                                ? AppColors.dotTerracotta
                                : f.kind == AttachmentKind.image
                                    ? AppColors.dotPlum
                                    : AppColors.dotBlue,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: Text(
                            f.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        GestureDetector(
                          onTap: () => onRemove(f.id),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _ComposerBar extends StatelessWidget {
  final TextEditingController controller;
  final int attachmentCount;
  final bool isThinking;
  final VoidCallback onPickFiles;
  final VoidCallback onCaptureCamera;
  final VoidCallback onSend;

  const _ComposerBar({
    required this.controller,
    required this.attachmentCount,
    required this.isThinking,
    required this.onPickFiles,
    required this.onCaptureCamera,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final full = attachmentCount >= AppConstants.maxAttachments;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: const BoxDecoration(
          color: AppColors.canvas,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: full
                    ? 'Max ${AppConstants.maxAttachments} files reached'
                    : 'Attach slides or PDF ($attachmentCount/${AppConstants.maxAttachments})',
                onPressed: full || isThinking ? null : onPickFiles,
                icon: const Icon(Icons.attach_file_rounded, size: 19),
                color: AppColors.textSecondary,
              ),
              IconButton(
                tooltip: 'Snap note with camera',
                onPressed: full || isThinking ? null : onCaptureCamera,
                icon: const Icon(Icons.photo_camera_outlined, size: 19),
                color: AppColors.textSecondary,
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) {
                    if (!isThinking) onSend();
                  },
                  style: const TextStyle(fontSize: 14.5, color: AppColors.ink),
                  decoration: const InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    hintText: 'Ask in simple English...',
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: isThinking ? null : onSend,
                borderRadius: BorderRadius.circular(9999),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isThinking ? AppColors.border : AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_upward_rounded,
                    size: 19,
                    color: Colors.white,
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
