import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/study_models.dart';
import '../../providers/app_state.dart';

Future<void> showStudyToolsSheet(
  BuildContext context, {
  int initialTab = 0,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: AppColors.border, width: 1),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.86,
      child: StudyToolsSheet(initialTab: initialTab),
    ),
  );
}

class StudyToolsSheet extends ConsumerStatefulWidget {
  final int initialTab;
  const StudyToolsSheet({super.key, this.initialTab = 0});

  @override
  ConsumerState<StudyToolsSheet> createState() => _StudyToolsSheetState();
}

class _StudyToolsSheetState extends ConsumerState<StudyToolsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _cardIndex = 0;
  bool _showBack = false;
  final Map<int, int> _selectedMcqAnswers = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(studyKitProvider.notifier).loadSavedForSession();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _triggerGenerate() {
    setState(() {
      _cardIndex = 0;
      _showBack = false;
      _selectedMcqAnswers.clear();
    });
    ref.read(studyKitProvider.notifier).generateFromSession();
  }

  @override
  Widget build(BuildContext context) {
    final pack = ref.watch(studyKitProvider);
    final loading = ref.watch(studyKitLoadingProvider);
    final err = ref.watch(studyKitErrorProvider);

    return Column(
      children: [
        const SizedBox(height: 10),
        Container(
          width: 36,
          height: 3.5,
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(9999),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('STUDY KIT · AGENT 4', style: AppText.eyebrow()),
                    const SizedBox(height: 3),
                    Text(
                      pack.topic.isNotEmpty ? pack.topic : 'Your session study kit',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (!loading && !pack.isEmpty)
                IconButton(
                  tooltip: 'Regenerate from latest files',
                  onPressed: _triggerGenerate,
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
                ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        if (err != null && err.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dotTerracotta.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.dotTerracotta.withValues(alpha: 0.4)),
            ),
            child: Text(
              err,
              style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
            ),
          ),
        TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          indicatorWeight: 1.8,
          labelColor: AppColors.ink,
          unselectedLabelColor: AppColors.textSecondary,
          labelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w400, fontSize: 14),
          dividerColor: AppColors.border,
          tabs: const [
            Tab(text: 'Flashcards'),
            Tab(text: 'Practice'),
            Tab(text: 'MCQs'),
          ],
        ),
        Expanded(
          child: Container(
            color: AppColors.canvas,
            child: loading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                          SizedBox(height: 16),
                          Text(
                            'Agent 4 is creating flashcards, practice problems, and MCQs from your uploaded files...',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                : pack.isEmpty
                    ? _buildEmptyState()
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildFlashcards(pack.flashcards),
                          _buildPractice(pack.practiceProblems),
                          _buildMcqs(pack.mcqs),
                        ],
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('NO STUDY KIT YET', style: AppText.eyebrow()),
              const SizedBox(height: 10),
              Text(
                'Generate custom flashcards, worked practice problems, and MCQs straight from the files and discussion in this chat.',
                textAlign: TextAlign.center,
                style: AppText.serifBody(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _triggerGenerate,
                child: const Text('Generate Study Kit'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlashcards(List<FlashcardItem> cards) {
    if (cards.isEmpty) {
      return _buildEmptyState();
    }
    final safeIdx = _cardIndex.clamp(0, cards.length - 1);
    final card = cards[safeIdx];
    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Text(
            'Card ${safeIdx + 1} of ${cards.length}  ·  Tap to flip',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _showBack = !_showBack),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: _showBack ? AppColors.well : AppColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _showBack ? AppColors.primary : AppColors.border,
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _showBack ? 'ANSWER' : 'QUESTION',
                      style: AppText.eyebrow(
                        color: _showBack ? AppColors.primary : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _showBack ? card.answer : card.question,
                      textAlign: TextAlign.center,
                      style: AppText.serifBody(fontSize: 20, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: safeIdx > 0
                      ? () => setState(() {
                            _cardIndex = safeIdx - 1;
                            _showBack = false;
                          })
                      : null,
                  child: const Text('Previous'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: safeIdx < cards.length - 1
                      ? () => setState(() {
                            _cardIndex = safeIdx + 1;
                            _showBack = false;
                          })
                      : null,
                  child: const Text('Next card'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPractice(List<PracticeProblemItem> problems) {
    if (problems.isEmpty) {
      return _buildEmptyState();
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: problems.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = problems[index];
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: ExpansionTile(
            shape: const Border(),
            tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            title: Text('PROBLEM ${index + 1}', style: AppText.eyebrow()),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                item.prompt,
                style: AppText.serifBody(fontSize: 15, height: 1.55),
              ),
            ),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.well,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('HINT', style: AppText.eyebrow(color: AppColors.dotTerracotta)),
                    const SizedBox(height: 4),
                    Text(
                      item.hint,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('SOLUTION', style: AppText.eyebrow(color: AppColors.primary)),
                    const SizedBox(height: 4),
                    Text(
                      item.solution,
                      style: AppText.serifBody(fontSize: 14, height: 1.55),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMcqs(List<McqItem> mcqs) {
    if (mcqs.isEmpty) {
      return _buildEmptyState();
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: mcqs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, qIndex) {
        final q = mcqs[qIndex];
        final picked = _selectedMcqAnswers[qIndex];
        final answered = picked != null;

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('QUESTION ${qIndex + 1}', style: AppText.eyebrow()),
              const SizedBox(height: 8),
              Text(
                q.question,
                style: AppText.serifBody(fontSize: 15.5, height: 1.45),
              ),
              const SizedBox(height: 14),
              ...List.generate(q.options.length, (optIndex) {
                final isPicked = picked == optIndex;
                final isCorrect = q.correctIndex == optIndex;

                Color borderColor = AppColors.border;
                Color bgColor = AppColors.surface;
                Color? dotColor;

                if (answered) {
                  if (isCorrect) {
                    borderColor = AppColors.primary;
                    bgColor = AppColors.well;
                    dotColor = AppColors.dotSage;
                  } else if (isPicked && !isCorrect) {
                    borderColor = AppColors.dotTerracotta;
                    bgColor = AppColors.dotTerracotta.withValues(alpha: 0.08);
                    dotColor = AppColors.dotTerracotta;
                  }
                }

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () {
                      setState(() => _selectedMcqAnswers[qIndex] = optIndex);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: dotColor ?? AppColors.border,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              q.options[optIndex],
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              if (answered)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    q.explanation,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
