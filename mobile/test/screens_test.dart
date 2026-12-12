import 'package:dravya_setu/features/assistant/screens.dart';
import 'package:dravya_setu/features/identification/screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('identification presents the web plant-part choices', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: IdentifyScreen())),
      ),
    );

    expect(find.text('Plant part (optional)'), findsOneWidget);
    final selector = find.byType(DropdownButtonFormField<String?>);
    await tester.ensureVisible(selector);
    await tester.tap(selector);
    await tester.pumpAndSettle();

    for (final part in [
      'Not specified',
      'Leaf',
      'Flower',
      'Stem',
      'Root',
      'Bark',
      'Fruit',
      'Seed',
    ]) {
      expect(find.text(part), findsWidgets);
    }
  });

  testWidgets('workspace quick chat opens with web suggestions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) =>
                        QuickAssistantSheet(onOpenFullAssistant: () {}),
                  ),
                  child: const Text('Open chatbot'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open chatbot'));
    await tester.pumpAndSettle();

    expect(find.text('Knowledge assistant'), findsOneWidget);
    expect(find.text('Ask a question about medicinal plants.'), findsOneWidget);
    await tester.tap(find.text('What can you tell me about Tulasi?'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'What can you tell me about Tulasi?',
    );
  });
}
