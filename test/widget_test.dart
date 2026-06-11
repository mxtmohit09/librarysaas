import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:library_app/main.dart';

void main() {
  testWidgets('App renders login screen correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: LibraryApp(),
      ),
    );

    // Verify that app title and welcome back text is present
    expect(find.text('LIBRASpace'), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Log In'), findsWidgets);
  });
}
