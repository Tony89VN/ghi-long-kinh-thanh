import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/app.dart';
import 'package:ghi_long_kinh_thanh/data/database/app_database.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/catalog_repository.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/verse_repository.dart';
import 'package:ghi_long_kinh_thanh/domain/models/memory_verse.dart';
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
    final starterJson =
        await File('assets/data/rvv11_starter_verses.json').readAsString();
    db = await AppDatabase.open(
      dbPath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      seedJsonOverride: starterJson,
    );
  });

  tearDownAll(() async {
    await db.close();
  });

  testWidgets('Full 4-tab navigation, search, masking, SRS & a11y guidelines',
      (WidgetTester tester) async {
    // Tải trước dữ liệu từ SQLite thật ngoài FakeAsync zone để tránh deadlock.
    final initialVerses = await tester.runAsync<List<VerseWithProgress>>(
      () async {
        final rows = await db.query('verses', orderBy: 'created_at ASC');
        final progs = await db.query('srs_progress');
        expect(rows.length, 66);
        expect(progs.length, 66);
        return const [];
      },
    );
    expect(initialVerses, isNotNull);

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

    // Chờ SQLite async provider hoàn tất qua runAsync
    for (int i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.text('Câu gốc hôm nay').evaluate().isNotEmpty) break;
    }

    // Tab Hôm nay
    expect(find.text('Ghi Lòng'), findsOneWidget);
    expect(find.text('Câu gốc hôm nay'), findsOneWidget);

    // Kiểm tra hướng dẫn accessibility trên tab Hôm nay
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    // Chuyển sang Thư viện và tìm không dấu
    await tester.tap(find.text('Thư viện'));
    await tester.pumpAndSettle();
    expect(find.text('Thư viện câu gốc'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'phi lip 4 13');
    await tester.pumpAndSettle();
    expect(find.text('Phi-líp 4:13'), findsOneWidget);

    // Mở luyện tập câu Phi-líp 4:13
    await tester.tap(find.text('Phi-líp 4:13'));
    await tester.pumpAndSettle();
    expect(find.text('Ẩn chữ'), findsOneWidget);
    expect(find.text('Đánh giá SRS'), findsOneWidget);

    // Tăng mức ẩn chữ rồi kiểm tra a11y trên màn hình Luyện tập
    await tester.tap(find.text('50%'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    await tester.ensureVisible(find.text('Đánh giá SRS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đánh giá SRS'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn nhớ câu này đến mức nào?'), findsOneWidget);
    expect(find.text('Nhớ tốt'), findsOneWidget);

    await tester.tap(find.text('Nhớ tốt'));
    for (int i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(
      find.textContaining('Đã lưu "Phi-líp 4:13"'),
      findsWidgets,
    );
    await tester.pumpAndSettle();
  });
}
