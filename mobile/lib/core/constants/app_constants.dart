class AppConstants {
  static const int maxAttachments = 10;

  static const List<String> educationLevels = [
    'School',
    'College',
    'University',
    'Other',
  ];

  /// Fallback directory used only if offline before Supabase responds.
  static const List<String> pakistanInstitutions = [
    'University of Management and Technology (UMT), Lahore',
    'Lahore University of Management Sciences (LUMS), Lahore',
    'National University of Sciences and Technology (NUST), Islamabad',
    'FAST-NUCES, Lahore',
    'University of Engineering and Technology (UET), Lahore',
    'University of the Punjab (PU), Lahore',
    'COMSATS University Islamabad, Islamabad',
    'Government College University (GCU), Lahore',
    'Punjab Group of Colleges (PGC), Pakistan',
    'KIPS College, Pakistan',
    'Beaconhouse School System, Pakistan',
    'Lahore Grammar School (LGS), Lahore',
    'The City School, Pakistan',
  ];

  static const Map<String, List<String>> coursesByLevel = {
    'School': [
      'Mathematics',
      'Physics',
      'Chemistry',
      'Biology',
      'Computer Science',
      'English',
      'Urdu',
    ],
    'College': [
      'FSc Pre-Engineering',
      'FSc Pre-Medical',
      'ICS (Computer Science)',
      'I.Com (Commerce)',
      'FA Humanities',
      'A-Levels Sciences',
    ],
    'University': [
      'BS Data Science',
      'BS Computer Science',
      'BS Software Engineering',
      'BS Artificial Intelligence',
      'BS Cyber Security',
      'BBA / Business Administration',
      'MBBS / Medicine',
    ],
    'Other': [
      'MDCAT Prep',
      'ECAT / NET Prep',
      'CSS / PMS Prep',
      'IELTS / TOEFL Prep',
      'Self-Study Programming',
    ],
  };

  static const List<String> interestTags = [
    'Databases & SQL',
    'Machine Learning',
    'Algorithms & DSA',
    'Web & Mobile Dev',
    'Exam Prep',
    'Visual Diagrams',
    'Math & Proofs',
    'Clear Writing',
    'Past Paper Practice',
    'Quick Flashcards',
  ];
}
