import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/voice_draft.dart';
import 'package:vikneshrajd/voice_page.dart';

class FakeVoice implements VoiceBackend {
  FakeVoice({this.available = true});
  final bool available;
  int starts = 0;

  @override
  Future<VoiceStatus> status() async =>
      VoiceStatus(available: available, en: available);
  @override
  Future<VoiceStatus> download(String mode) => status();
  @override
  Future<VoiceStatus> clear() => status();
  @override
  Future<bool> start(String mode) async {
    starts++;
    return true;
  }

  @override
  Future<VoiceResult> finish() async =>
      const VoiceResult('Paid ₹25 for bus', 'en');
  @override
  Future<void> cancel() async {}
}

void main() {
  testWidgets('Unavailable engine cannot record', (tester) async {
    final backend = FakeVoice(available: false);
    await tester.pumpWidget(MaterialApp(home: VoicePage(backend: backend)));
    await tester.pumpAndSettle();
    final button = find.ancestor(
      of: find.text('Record voice'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(backend.starts, 0);
  });

  testWidgets('Record, transcribe, edit and return only a draft', (
    tester,
  ) async {
    final backend = FakeVoice();
    VoiceDraft? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<VoiceDraft>(
                    MaterialPageRoute(
                      builder: (_) => VoicePage(backend: backend),
                    ),
                  );
                },
                child: const Text('Open voice'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open voice'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Record voice'));
    await tester.tap(find.text('Record voice'));
    await tester.pumpAndSettle();
    expect(backend.starts, 1);
    await tester.ensureVisible(find.text('Stop & transcribe'));
    await tester.tap(find.text('Stop & transcribe'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    final field = find.byType(TextField);
    await tester.scrollUntilVisible(
      field,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, 'Paid ₹26.50 for bus');
    await tester.pumpAndSettle();
    final review = find.text('Review as ledger entry');
    await tester.scrollUntilVisible(
      review,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(result?.amount, '26.50');
    expect(result?.category, 'Transport');
  });
}
