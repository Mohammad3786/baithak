import 'package:baithak/main.dart';
import 'package:baithak/storage/baithak_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Baithak home renders four game cards and toggles Hindi',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = BaithakStore();
    await store.init();

    await tester.pumpWidget(BaithakApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('Baithak'), findsOneWidget);
    expect(find.text('Ludo'), findsOneWidget);
    expect(find.text('Carrom'), findsOneWidget);
    expect(find.text('Chess'), findsOneWidget);
    expect(find.text('Snakes & Ladders'), findsOneWidget);

    // Toggle to Hindi directly from the Home header.
    await tester.tap(find.text('हिं'));
    await tester.pumpAndSettle();

    expect(find.text('बैठक'), findsOneWidget);
    expect(find.text('लूडो'), findsOneWidget);
    expect(find.text('कैरम'), findsOneWidget);
    expect(find.text('शतरंज'), findsOneWidget);
    expect(find.text('साँप-सीढ़ी'), findsOneWidget);
  });
}
