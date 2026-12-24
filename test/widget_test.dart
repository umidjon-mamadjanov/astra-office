import 'package:flutter_test/flutter_test.dart';
import 'package:astra_office/app/astra_office_app.dart';

void main() {
  testWidgets('shows the Astra Office welcome screen', (tester) async {
    await tester.pumpWidget(const AstraOfficeApp());

    expect(find.text('Astra Office'), findsOneWidget);
    expect(find.text('Your virtual office starts here.'), findsOneWidget);
    expect(
      find.text('Connect one AI provider to activate your team.'),
      findsOneWidget,
    );
  });
}
