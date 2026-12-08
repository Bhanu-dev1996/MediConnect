class HealthArticle {
  const HealthArticle({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.content,
    required this.authorName,
    required this.readingTimeMinutes,
    required this.publishedAt,
    this.isFeatured = false,
    this.isBookmarked = false,
  });

  final String id;
  final String category;
  final String title;
  final String summary;
  final String content;
  final String authorName;
  final int readingTimeMinutes;
  final DateTime publishedAt;
  final bool isFeatured;
  final bool isBookmarked;

  HealthArticle copyWith({bool? isBookmarked}) {
    return HealthArticle(
      id: id,
      category: category,
      title: title,
      summary: summary,
      content: content,
      authorName: authorName,
      readingTimeMinutes: readingTimeMinutes,
      publishedAt: publishedAt,
      isFeatured: isFeatured,
      isBookmarked: isBookmarked ?? this.isBookmarked,
    );
  }
}
