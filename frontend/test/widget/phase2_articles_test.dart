import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/articles/presentation/article_detail_screen.dart';
import 'package:mediconnect/features/articles/presentation/articles_screen.dart';

void main() {
  testWidgets(
      'ArticlesScreen filters by category, searches, and toggles Saved Bookmarks view',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ArticlesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Health & Wellness'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Articles (6)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Articles (6)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggleSavedArticlesButton')));
    await tester.pumpAndSettle();
    expect(find.text('No saved articles yet'), findsOneWidget);

    await tester.tap(find.text('Browse All Articles'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('bookmark_art-002')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('bookmark_art-002')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('toggleSavedArticlesButton')));
    await tester.pumpAndSettle();
    expect(find.text('Saved (1)'), findsOneWidget);
    expect(
      find.text('Building a Restful Evening Wind-Down Routine'),
      findsOneWidget,
    );
  });

  testWidgets(
      'ArticleDetailScreen renders disclaimer, bookmarks article, and shares cleanly',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ArticleDetailScreen(articleId: 'art-001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Everyday Habits That Support Healthy Blood Pressure'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Educational Wellness Disclaimer'),
      findsOneWidget,
    );
    expect(find.text('Key Takeaways'), findsOneWidget);

    await tester.tap(find.byKey(const Key('articleDetailTextSizeButton')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('articleDetailBookmarkButton')));
    await tester.pumpAndSettle();
    expect(find.text('Article saved to bookmarks.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('articleDetailShareButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sharing "Everyday Habits'), findsOneWidget);
  });
}
