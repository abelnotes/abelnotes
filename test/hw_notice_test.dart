import 'package:abelnotes/ui/primitives/hw_button.dart';
import 'package:abelnotes/ui/primitives/hw_notice.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [1000.0, 390.0]) {
    testWidgets('texts share a column, at $width px', (t) async {
      t.view.physicalSize = Size(width, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final body = 'What to do about it. ' * 12;
      await t.pumpWidget(MaterialApp(
        home: HwThemeScope(
          palette: hwPaletteFor(HwThemeVariant.paper),
          variant: HwThemeVariant.paper,
          child: Scaffold(
            body: Column(children: [
              HwNotice(
                icon: const Icon(Icons.lock, size: 16),
                texts: [HwNoticeText('First', body)],
                action: HwButton(
                    label: 'Done',
                    style: HwButtonStyle.outline,
                    onPressed: () {}),
              ),
              const HwNotice(
                icon: SizedBox.square(dimension: 14),
                texts: [HwNoticeText('Second', 'Hint'), HwNoticeText('Third')],
              ),
            ]),
          ),
        ),
      ));
      final left = t.getTopLeft(find.text('First')).dx;
      for (final s in [body, 'Second', 'Hint', 'Third']) {
        expect(t.getTopLeft(find.text(s)).dx, left, reason: s);
      }
      final button = t.getRect(find.byType(HwButton));
      final text = t.getRect(find.text(body));
      if (width < 600) {
        expect(button.left, left);
        expect(button.top, greaterThan(text.bottom));
      } else {
        expect(button.left, greaterThan(text.right));
      }
      expect(t.takeException(), isNull);
    });
  }
}
