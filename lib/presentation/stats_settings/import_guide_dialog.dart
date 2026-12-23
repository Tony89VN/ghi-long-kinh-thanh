import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

class ImportGuideDialog extends StatelessWidget {
  const ImportGuideDialog({super.key});

  static const _jsonSample = '''[
  {
    "book": "Giăng",
    "chapter": 3,
    "verse": 16,
    "text": "Vì Đức Chúa Trời yêu thương thế gian..."
  }
]''';

  static const _csvSample = '''book,chapter,verse,text
Giăng,3,16,"Vì Đức Chúa Trời yêu thương thế gian..."
Thi-thiên,23,1,"Đức Giê-hô-va là Đấng chăn giữ tôi,"''';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AlertDialog(
      title: const Text('Định dạng file 66 sách'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Ứng dụng tự nhận diện cả tên sách có/không gạch nối (VD: Thi-thiên / Thi Thiên), viết tắt và mã USFM (GEN, PSA, JHN...).',
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 14),
            const Text(
              'Mẫu JSON:',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            _CodeBox(text: _jsonSample, palette: palette),
            const SizedBox(height: 14),
            const Text(
              'Mẫu CSV:',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            _CodeBox(text: _csvSample, palette: palette),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đã hiểu'),
        ),
      ],
    );
  }
}

class _CodeBox extends StatelessWidget {
  const _CodeBox({required this.text, required this.palette});

  final String text;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: SelectableText(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11.5,
          color: palette.textPrimary,
        ),
      ),
    );
  }
}
