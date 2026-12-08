class Report {
  final String id; // UUID dari backend (/api/v1/reports/<uuid>/)
  final String reporterId;
  final String? reporterUsername;
  final String listingId;
  final String listingTitle;
  final String? listingImageUrl;
  final String
  reason; // Counterfeit, Misleading, Offensive, Prohibited Item, Other
  final String description;
  final String status; // Open, Reviewing, Resolved, Rejected
  final String? moderationNote;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Report({
    required this.id,
    this.reporterId = '',
    this.reporterUsername,
    required this.listingId,
    required this.listingTitle,
    this.listingImageUrl,
    required this.reason,
    required this.description,
    required this.status,
    this.moderationNote,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isOpen => status.toLowerCase() == 'open';

  factory Report.fromJson(Map<String, dynamic> json) {
    final listing = json['listing'];
    String lId = '';
    String lTitle = json['listing_title'] ?? 'Listing Pakaian';
    String? lImage = json['listing_image'];

    if (listing is Map<String, dynamic>) {
      lId = listing['id']?.toString() ?? '';
      lTitle = listing['title'] ?? lTitle;
      lImage = listing['image_url'] ?? listing['image'] ?? lImage;
    } else if (listing != null) {
      lId = listing.toString();
    }

    final reporter = json['reporter'];
    String rId = '';
    String? rUsername = json['reporter_username']?.toString();
    if (reporter is Map<String, dynamic>) {
      rId = reporter['id']?.toString() ?? '';
      rUsername = reporter['username']?.toString() ?? rUsername;
    } else if (reporter != null) {
      rId = reporter.toString();
    }

    return Report(
      id: json['id']?.toString() ?? '',
      reporterId: rId,
      reporterUsername: rUsername,
      listingId: lId,
      listingTitle: lTitle,
      listingImageUrl: lImage,
      reason: json['reason'] ?? 'Other',
      description: json['description'] ?? '',
      status: json['status'] ?? 'Open',
      moderationNote: json['moderation_note'],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at']) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'])
          : null,
    );
  }
}
