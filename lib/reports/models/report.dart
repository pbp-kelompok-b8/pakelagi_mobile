class Report {
  final String id; // UUID dari backend (/api/v1/reports/<uuid>/)
  final String listingId;
  final String listingTitle;
  final String? listingImageUrl;
  final String
  reason; // Counterfeit, Misleading, Offensive, Prohibited Item, Other
  final String description;
  final String status; // Open, Reviewing, Resolved, Rejected
  final String? moderationNote;
  final DateTime createdAt;

  Report({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    this.listingImageUrl,
    required this.reason,
    required this.description,
    required this.status,
    this.moderationNote,
    required this.createdAt,
  });

  bool get isOpen => status.toLowerCase() == 'open';

  factory Report.fromJson(Map<String, dynamic> json) {
    // Menangani kemungkinan listing berupa objek nested atau ID/string terpisah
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

    return Report(
      id: json['id']?.toString() ?? '',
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
    );
  }
}
