import 'package:flutter_test/flutter_test.dart';

import 'package:astra_office/app/app.dart';

void main() {
  testWidgets('shows the Astra Office foundation screen', (tester) async {
    await tester.pumpWidget(const AstraOfficeApp());

    expect(find.text('Astra Office'), findsOneWidget);
    expect(find.text('Your virtual company starts here.'), findsOneWidget);
    expect(find.text('Create company'), findsOneWidget);
  });
}
