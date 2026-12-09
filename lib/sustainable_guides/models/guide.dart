class GuideCategory {
  final String label;
  final String? apiValue;

  const GuideCategory({required this.label, this.apiValue});

  static const all = GuideCategory(label: 'Semua');

  static const List<GuideCategory> filterOptions = [
    all,
    GuideCategory(label: 'Perawatan', apiValue: 'PERAWATAN'),
    GuideCategory(label: 'Perbaikan', apiValue: 'PERBAIKAN'),
    GuideCategory(label: 'Reuse', apiValue: 'REUSE'),
    GuideCategory(label: 'Slow Fashion', apiValue: 'SLOW_FASHION'),
    GuideCategory(label: 'Conscious Shopping', apiValue: 'CONSCIOUS_SHOPPING'),
  ];

  static List<GuideCategory> get formOptions =>
      filterOptions.where((item) => item.apiValue != null).toList();

  static String labelFor(String code) {
    for (final item in filterOptions) {
      if (item.apiValue == code) return item.label;
    }
    return code;
  }
}

class Guide {
  final int? id;
  final int? author;
  final String authorName;
  final int? approvedBy;
  final String moderatorName;
  final String category;
  final String categoryDisplay;
  final String title;
  final String ringkasan;
  final String konten;
  final String contentHtml;
  final String tableOfContents;
  final String imageUrl;
  final int readingTime;
  final String status;
  final String statusDisplay;
  final bool isPublished;
  final bool isScheduled;
  final String? rejectedNotes;
  final DateTime? dateSubmitted;
  final DateTime? datePublished;

  const Guide({
    this.id,
    this.author,
    this.authorName = 'Tim Pakelagi',
    this.approvedBy,
    this.moderatorName = '-',
    required this.category,
    this.categoryDisplay = '',
    required this.title,
    required this.ringkasan,
    required this.konten,
    this.contentHtml = '',
    this.tableOfContents = '',
    this.imageUrl = '',
    this.readingTime = 1,
    this.status = 'PENDING',
    this.statusDisplay = 'Pending',
    this.isPublished = false,
    this.isScheduled = false,
    this.rejectedNotes,
    this.dateSubmitted,
    this.datePublished,
  });

  factory Guide.fromJson(Map<String, dynamic> json) {
    final categoryCode = json['category']?.toString() ?? 'PERAWATAN';
    return Guide(
      id: (json['id'] as num?)?.toInt(),
      author: (json['author'] as num?)?.toInt(),
      authorName: _nonEmpty(json['author_name']) ?? 'Tim Pakelagi',
      approvedBy: (json['approved_by'] as num?)?.toInt(),
      moderatorName: _nonEmpty(json['moderator_name']) ?? '-',
      category: categoryCode,
      categoryDisplay:
          _nonEmpty(json['category_display']) ??
          GuideCategory.labelFor(categoryCode),
      title: json['title']?.toString() ?? '',
      ringkasan: json['ringkasan']?.toString() ?? '',
      konten: json['konten']?.toString() ?? '',
      contentHtml: json['content_html']?.toString() ?? '',
      tableOfContents: json['table_of_contents']?.toString() ?? '',
      imageUrl: json['image_url']?.toString() ?? '',
      readingTime: (json['reading_time'] as num?)?.toInt() ?? 1,
      status: json['status']?.toString() ?? 'PENDING',
      statusDisplay: json['status_display']?.toString() ?? 'Pending',
      isPublished: json['is_published'] == true,
      isScheduled: json['is_scheduled'] == true,
      rejectedNotes: _nonEmpty(json['rejected_notes']),
      dateSubmitted: _parseDate(json['date_submitted']),
      datePublished: _parseDate(json['date_published']),
    );
  }

  String get displayCategory => categoryDisplay.isNotEmpty
      ? categoryDisplay
      : GuideCategory.labelFor(category);

  String get readTimeLabel => '$readingTime menit baca';

  Map<String, dynamic> toPayload() => {
    'category': category,
    'title': title.trim(),
    'ringkasan': ringkasan.trim(),
    'konten': konten.trim(),
    'image_url': imageUrl.trim(),
  };

  static String? _nonEmpty(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }
}

class MySubmissionsResponse {
  const MySubmissionsResponse({
    required this.count,
    required this.pendingCount,
    required this.results,
  });

  factory MySubmissionsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return MySubmissionsResponse(
      count: (json['count'] as num?)?.toInt() ?? raw.length,
      pendingCount: (json['pending_count'] as num?)?.toInt() ?? 0,
      results: raw
          .whereType()
          .map((item) => Guide.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  final int count;
  final int pendingCount;
  final List<Guide> results;
}
