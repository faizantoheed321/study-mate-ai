import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/study_models.dart';
import '../../providers/app_state.dart';
import '../common/editorial_widgets.dart';
import 'tutor_assignment_screen.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  final _institutionSearchController = TextEditingController();
  final _customInstitutionController = TextEditingController();
  final _customCourseController = TextEditingController();

  int _step = 0;
  String _selectedLevel = 'University';
  InstitutionItem? _selectedInstitution;
  bool _isOtherInstitution = false;
  String _selectedCourse = '';
  bool _isOtherCourse = false;
  final Set<String> _selectedInterests = {};
  List<String> _coursesForLevel =
      AppConstants.coursesByLevel['University'] ?? [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(userProfileProvider);
    if (existing.name.isNotEmpty) _nameController.text = existing.name;
    _selectedLevel = existing.educationLevel;
    _loadCourses(_selectedLevel);
  }

  Future<void> _loadCourses(String level) async {
    final loaded = await ref.read(supabaseServiceProvider).fetchCourses(level);
    if (!mounted) return;
    setState(() => _coursesForLevel = loaded);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _institutionSearchController.dispose();
    _customInstitutionController.dispose();
    _customCourseController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step == 0 && _nameController.text.trim().isEmpty) {
      _showSnack('Please enter your name to continue.');
      return;
    }
    if (_step == 1) {
      final hasInst = _isOtherInstitution
          ? _customInstitutionController.text.trim().isNotEmpty
          : _selectedInstitution != null;
      if (!hasInst) {
        _showSnack('Pick your school, college, or university (or choose Other).');
        return;
      }
    }
    if (_step == 2) {
      final course = _isOtherCourse
          ? _customCourseController.text.trim()
          : _selectedCourse.trim();
      if (course.isEmpty) {
        _showSnack('Choose a course/program or type your own under Other.');
        return;
      }
      _finish();
      return;
    }

    setState(() => _step += 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _prevStep() {
    if (_step == 0) return;
    setState(() => _step -= 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finish() async {
    setState(() => _saving = true);

    final instName = _isOtherInstitution
        ? _customInstitutionController.text.trim()
        : (_selectedInstitution?.displayLabel ?? '');
    final instId = _isOtherInstitution ? null : _selectedInstitution?.id;
    final program = _isOtherCourse
        ? _customCourseController.text.trim()
        : _selectedCourse.trim();

    ref.read(userProfileProvider.notifier).updateProfile(
          name: _nameController.text.trim(),
          educationLevel: _selectedLevel,
          institutionId: instId,
          institution: instName,
          program: program,
          interests: _selectedInterests.toList(),
          onboardingCompleted: true,
        );

    final updatedProfile = ref.read(userProfileProvider);
    try {
      await ref.read(supabaseServiceProvider).saveMyProfile(updatedProfile);
    } catch (e) {
      debugPrint('saveMyProfile error: $e');
      if (mounted) {
        setState(() => _saving = false);
        _showSnack('Profile save failed: $e');
        return;
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, _, _) => const TutorAssignmentScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Container(
                padding: const EdgeInsets.fromLTRB(26, 22, 26, 26),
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
                        if (_step > 0)
                          IconButton(
                            onPressed: _prevStep,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 20,
                              color: AppColors.ink,
                            ),
                            visualDensity: VisualDensity.compact,
                          )
                        else
                          Text('studymate', style: AppText.wordmark(fontSize: 19)),
                        const Spacer(),
                        Text(
                          'STEP ${_step + 1} OF 3',
                          style: AppText.eyebrow(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: List.generate(3, (i) {
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                            decoration: BoxDecoration(
                              color: i <= _step
                                  ? AppColors.primary
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 410,
                      child: PageView(
                        controller: _pageController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _buildStepOne(),
                          _buildStepTwo(),
                          _buildStepThree(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _saving ? null : _nextStep,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_step == 2 ? 'Assign my AI tutor' : 'Continue'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepOne() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PROFILE', style: AppText.eyebrow()),
          const SizedBox(height: 8),
          const Text(
            'A quick note about you',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              height: 1.12,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'We use this to pair you with an AI tutor who knows your level and curriculum.',
            style: TextStyle(
              fontSize: 14.5,
              height: 1.55,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Full name',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 7),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g. Faizan Toheed',
              fillColor: AppColors.well,
            ),
          ),
          const SizedBox(height: 24),
          Text('EDUCATION LEVEL', style: AppText.eyebrow()),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: AppConstants.educationLevels.map((level) {
              final dot = level == 'School'
                  ? AppColors.dotTerracotta
                  : level == 'College'
                      ? AppColors.dotPlum
                      : level == 'University'
                          ? AppColors.dotBlue
                          : AppColors.dotSage;
              return EditorialChip(
                label: level,
                dotColor: dot,
                selected: _selectedLevel == level,
                onTap: () {
                  setState(() {
                    _selectedLevel = level;
                    _selectedCourse = '';
                    _isOtherCourse = false;
                  });
                  _loadCourses(level);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildStepTwo() {
    final query = _institutionSearchController.text.trim().toLowerCase();
    final institutionsAsync = ref.watch(institutionsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('PAKISTAN DIRECTORY', style: AppText.eyebrow()),
        const SizedBox(height: 8),
        const Text(
          'Where do you study?',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            height: 1.12,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Search schools, colleges, or universities — or choose Other to enter yours.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _institutionSearchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search UMT, LUMS, NUST, PGC, Beaconhouse...',
            fillColor: AppColors.well,
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 19,
              color: AppColors.textMuted,
            ),
            suffixIcon: query.isNotEmpty
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: AppColors.textMuted,
                    ),
                    onPressed: () {
                      _institutionSearchController.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: institutionsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            error: (_, _) => const Center(
              child: Text(
                'Could not load directory. Tap Other below to type yours.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ),
            data: (items) {
              final filtered = items
                  .where(
                    (i) =>
                        query.isEmpty ||
                        i.displayLabel.toLowerCase().contains(query) ||
                        i.type.toLowerCase().contains(query),
                  )
                  .toList();

              return ListView(
                children: [
                  _InstitutionRow(
                    label: 'Other — type my institution manually',
                    meta: 'Custom',
                    selected: _isOtherInstitution,
                    onTap: () {
                      setState(() {
                        _isOtherInstitution = true;
                        _selectedInstitution = null;
                      });
                    },
                  ),
                  if (_isOtherInstitution) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _customInstitutionController,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Institution name & city',
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  ...filtered.map(
                    (inst) => _InstitutionRow(
                      label: inst.displayLabel,
                      meta: inst.type,
                      selected: !_isOtherInstitution &&
                          _selectedInstitution?.displayLabel ==
                              inst.displayLabel,
                      onTap: () {
                        setState(() {
                          _isOtherInstitution = false;
                          _selectedInstitution = inst;
                        });
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStepThree() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('FOCUS & COURSES', style: AppText.eyebrow()),
          const SizedBox(height: 8),
          const Text(
            'What are you studying?',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              height: 1.12,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Showing options for $_selectedLevel. Tap Other if your program is missing.',
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._coursesForLevel.map(
                (c) => EditorialChip(
                  label: c,
                  selected: !_isOtherCourse && _selectedCourse == c,
                  onTap: () {
                    setState(() {
                      _isOtherCourse = false;
                      _selectedCourse = c;
                    });
                  },
                ),
              ),
              EditorialChip(
                label: 'Other',
                dotColor: AppColors.dotTerracotta,
                selected: _isOtherCourse,
                onTap: () {
                  setState(() {
                    _isOtherCourse = true;
                    _selectedCourse = '';
                  });
                },
              ),
            ],
          ),
          if (_isOtherCourse) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _customCourseController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g. BS Bioinformatics, BS Aviation',
                fillColor: AppColors.well,
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text('INTERESTS', style: AppText.eyebrow()),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AppConstants.interestTags.asMap().entries.map((entry) {
              final i = entry.key;
              final tag = entry.value;
              final dot = [
                AppColors.dotTerracotta,
                AppColors.dotPlum,
                AppColors.dotBlue,
                AppColors.dotSage,
              ][i % 4];
              final sel = _selectedInterests.contains(tag);
              return EditorialChip(
                label: tag,
                dotColor: dot,
                selected: sel,
                onTap: () {
                  setState(() {
                    if (sel) {
                      _selectedInterests.remove(tag);
                    } else {
                      _selectedInterests.add(tag);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _InstitutionRow extends StatelessWidget {
  final String label;
  final String meta;
  final bool selected;
  final VoidCallback onTap;

  const _InstitutionRow({
    required this.label,
    required this.meta,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.well : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.border,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                meta,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
