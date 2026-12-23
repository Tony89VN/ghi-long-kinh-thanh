import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'presentation/shell/main_shell.dart';
import 'providers/app_providers.dart';

class GhiLongApp extends ConsumerWidget {
  const GhiLongApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);

    return MaterialApp(
      title: 'Ghi Lòng — Kinh Thánh 2010',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(settings.themeChoice),
      home: const MainShell(),
    );
  }
}
