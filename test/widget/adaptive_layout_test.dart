import 'dart:io';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/app.dart';
import 'package:ghi_long_kinh_thanh/core/theme/app_theme.dart';
import 'package:ghi_long_kinh_thanh/core/widgets/adaptive_two_pane.dart';
import 'package:ghi_long_kinh_thanh/data/database/app_database.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/catalog_repository.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/verse_repository.dart';
import 'package:ghi_long_kinh_thanh/domain/models/bible_book.dart';
import 'package:ghi_long_kinh_thanh/domain/models/catalog_verse.dart';
import 'package:ghi_long_kinh_thanh/presentation/library/bible_catalog_browser_screen.dart';
import 'package:ghi_long_kinh_thanh/presentation/practice/memorize_screen.dart';
import 'package:ghi_long_kinh_thanh/providers/app_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late SharedPreferences prefs;

  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('vi_VN');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final starterJson = await File('assets/data/rvv11_starter_verses.json')
        .readAsString();
    db = await AppDatabase.open(
      dbPath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      seedJsonOverride: starterJson,
    );
  });

  tearDownAll(() async {
    await db.close();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    required Size size,
    List<DisplayFeature> displayFeatures = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.displayFeatures = displayFeatures;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetDisplayFeatures();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          verseRepositoryProvider.overrideWithValue(VerseRepository(db)),
          catalogRepositoryProvider.overrideWithValue(CatalogRepository(db)),
        ],
        child: const GhiLongApp(),
      ),
    );

    for (int i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.text('Câu gốc hôm nay').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'iPhone compact layout uses NavigationBar and single-pane views',
    (tester) async {
      await pumpApp(tester, size: const Size(390, 844));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(
        find.byKey(const ValueKey('adaptive_two_pane_wide')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('adaptive_two_pane_hinge')),
        findsNothing,
      );

      await tester.tap(find.text('Thư viện'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('library_detail_pane')), findsNothing);

      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    },
  );

  testWidgets(
    'iPad landscape uses extended NavigationRail and master-detail LibraryScreen',
    (tester) async {
      await pumpApp(tester, size: const Size(1194, 834));

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isTrue);
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        find.byKey(const ValueKey('adaptive_two_pane_wide')),
        findsWidgets,
      );

      // Chuyển sang Thư viện: hiện 2 cột master-detail
      await tester.tap(find.text('Thư viện'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('library_detail_pane')), findsOneWidget);
      expect(find.text('Luyện tập ngay câu này'), findsOneWidget);

      // Tìm và chọn Phi-líp 4:13 trong danh sách -> cập nhật khung chi tiết bên phải
      await tester.enterText(find.byType(TextField), 'phi lip 4 13');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phi-líp 4:13').first);
      await tester.pumpAndSettle();

      // Không tự động push MemorizeScreen; vẫn ở LibraryScreen với khung chi tiết
      expect(find.byType(MemorizeScreen), findsNothing);
      expect(find.byKey(const ValueKey('library_detail_pane')), findsOneWidget);

      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      // Nhấn "Ẩn chữ" ở khung chi tiết để mở MemorizeScreen 2 cột
      await tester.ensureVisible(find.text('Ẩn chữ'));
      await tester.tap(find.text('Ẩn chữ'));
      await tester.pumpAndSettle();
      expect(find.byType(MemorizeScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('adaptive_two_pane_wide')),
        findsOneWidget,
      );
      expect(find.text('Phương pháp luyện tập'), findsOneWidget);
    },
  );

  testWidgets('Duo vertical hinge keeps content strictly clear of hinge seam', (
    tester,
  ) async {
    const hingeRect = Rect.fromLTWH(540, 0, 34, 705);
    const duoHinge = DisplayFeature(
      bounds: hingeRect,
      type: DisplayFeatureType.hinge,
      state: DisplayFeatureState.postureFlat,
    );

    await pumpApp(
      tester,
      size: const Size(1114, 705),
      displayFeatures: const [duoHinge],
    );

    // Duo spanned giữ NavigationRail thu gọn để chừa không gian cho khung trái
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isFalse);

    // Chuyển sang Thư viện và kiểm tra ranh giới bản lề
    await tester.tap(find.text('Thư viện'));
    await tester.pumpAndSettle();

    final spacerFinder = find.descendant(
      of: find.byKey(const ValueKey('adaptive_two_pane_hinge')),
      matching: find.byKey(const ValueKey('adaptive_hinge_spacer')),
    );
    expect(spacerFinder, findsWidgets);

    // Kiểm tra spacer trên tab hiện tại khớp chính xác vùng bản lề [540, 574]
    final spacers = tester.getRect(
      find.byKey(const ValueKey('adaptive_hinge_spacer')).first,
    );
    expect(spacers.left, closeTo(hingeRect.left, 0.5));
    expect(spacers.right, closeTo(hingeRect.right, 0.5));

    final detailRect = tester.getRect(
      find.byKey(const ValueKey('library_detail_pane')),
    );
    expect(detailRect.left, greaterThanOrEqualTo(hingeRect.right));

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets(
    'BibleCatalogBrowserScreen uses two-pane layout on iPad landscape',
    (tester) async {
      // Nạp tạm 1 câu mẫu vào bảng bible_catalog để kiểm tra bố cục 2 cột
      await tester.runAsync(() async {
        await db.insert(
          'bible_catalog',
          const CatalogVerse(
            bookCode: 'JHN',
            chapter: 3,
            verse: 16,
            text:
                'Vì Đức Chúa Trời yêu thương thế gian đến nỗi đã ban Con Một của Ngài.',
          ).toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });
      addTearDown(() async {
        await tester.runAsync(() => db.delete('bible_catalog'));
      });

      tester.view.physicalSize = const Size(1194, 834);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            verseRepositoryProvider.overrideWithValue(VerseRepository(db)),
            catalogRepositoryProvider.overrideWithValue(CatalogRepository(db)),
            booksProvider.overrideWith(
              (ref) async => const [
                BibleBook(
                  order: 43,
                  code: 'JHN',
                  name: 'Giăng',
                  shortName: 'Giăng',
                  aliases: ['Giăng', 'JHN', 'Jn'],
                  testament: Testament.nt,
                  chapterCount: 21,
                ),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.build(AppThemeChoice.light),
            home: const BibleCatalogBrowserScreen(),
          ),
        ),
      );

      for (int i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find.text('Giăng').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('adaptive_two_pane_wide')),
        findsOneWidget,
      );
      expect(
        find.text('Chọn một sách ở bên trái để xem danh sách chương và câu.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Giăng'));
      for (int i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find.text('Ch. 3').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('catalog_chapter_pane')),
        findsOneWidget,
      );
      expect(find.text('Ch. 3'), findsOneWidget);
    },
  );

  testWidgets('AdaptiveSinglePane avoids straddling a vertical hinge', (
    tester,
  ) async {
    const hingeRect = Rect.fromLTWH(540, 0, 34, 705);
    tester.view.physicalSize = const Size(1114, 705);
    tester.view.devicePixelRatio = 1.0;
    tester.view.displayFeatures = const [
      DisplayFeature(
        bounds: hingeRect,
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      ),
    ];
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetDisplayFeatures();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemeChoice.light),
        home: const Scaffold(
          body: AdaptiveSinglePane(
            child: Card(
              key: ValueKey('single_pane_card'),
              child: Text('Nội dung an toàn bên trái bản lề'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cardRect = tester.getRect(
      find.byKey(const ValueKey('single_pane_card')),
    );
    expect(cardRect.right, lessThanOrEqualTo(hingeRect.left));
  });
}
