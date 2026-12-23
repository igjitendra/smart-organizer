import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/widgets/express_expandable_section.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';

void main() {
  testWidgets('ExpressSheetScaffold keeps Save pinned and Expandable toggles', (
    tester,
  ) async {
    var saved = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPalette.emerald),
        home: Scaffold(
          body: ExpressSheetScaffold(
            title: 'Test Sheet',
            subtitle: 'Optional subtitle',
            primaryLabel: 'Save',
            errorText: 'Missing field',
            onPrimaryPressed: () => saved = true,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < 12; i++)
                  SizedBox(height: 56, child: Text('Field $i')),
                const ExpressExpandableSection(
                  title: 'More Specs & Options',
                  summary: 'Dimensions, Rate, Barcode',
                  icon: LucideIcons.slidersHorizontal,
                  child: Text('Hidden Dimension Input'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Pinned CTA must be immediately visible and tappable without scrolling body
    expect(find.text('Test Sheet'), findsOneWidget);
    expect(find.text('Optional subtitle'), findsOneWidget);
    expect(find.text('Missing field'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.text('Save'));
    expect(saved, isTrue);

    // Collapsed section hides child until header tapped
    expect(find.text('More Specs & Options'), findsOneWidget);
    expect(find.text('Dimensions, Rate, Barcode'), findsOneWidget);
    expect(find.text('Hidden Dimension Input'), findsNothing);
    await tester.ensureVisible(find.text('More Specs & Options'));
    await tester.tap(find.text('More Specs & Options'));
    await tester.pumpAndSettle();
    expect(find.text('Hidden Dimension Input'), findsOneWidget);
  });

  testWidgets(
    'ExpressSheetScaffold supports secondary action and busy primary state',
    (tester) async {
      var secondaryTapped = false;
      var primaryTapped = false;

      Widget buildSheet({required bool busy}) => MaterialApp(
        theme: AppTheme.light(AppPalette.emerald),
        home: Scaffold(
          body: ExpressSheetScaffold(
            title: 'Busy Sheet',
            primaryLabel: 'Apply',
            primaryBusy: busy,
            onPrimaryPressed: () => primaryTapped = true,
            secondaryLabel: 'Clear',
            onSecondaryPressed: () => secondaryTapped = true,
            child: const ExpressExpandableSection(
              title: 'Expanded Section',
              initiallyExpanded: true,
              child: Text('Visible Immediately'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildSheet(busy: false));
      expect(find.text('Visible Immediately'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      expect(secondaryTapped, isTrue);

      secondaryTapped = false;
      await tester.pumpWidget(buildSheet(busy: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Apply'));
      await tester.tap(find.text('Clear'));
      expect(primaryTapped, isFalse);
      expect(secondaryTapped, isFalse);
    },
  );
}
