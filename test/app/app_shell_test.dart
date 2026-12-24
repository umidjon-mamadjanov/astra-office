import 'package:astra_office/app/astra_office_app.dart';
import 'package:astra_office/app/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows the office workspace on launch', (tester) async {
    await tester.view.setPhysicalSize(const Size(390, 844));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AstraOfficeApp());

    expect(find.text('Astra Office'), findsOneWidget);
    expect(find.text('Your virtual office starts here.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('uses a navigation rail on medium layouts', (tester) async {
    await tester.view.setPhysicalSize(const Size(700, 900));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AstraOfficeApp());

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('switches workspace when a destination is selected',
      (tester) async {
    await tester.view.setPhysicalSize(const Size(390, 844));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AstraOfficeApp());
    await tester.tap(find.text('Tasks').last);
    await tester.pumpAndSettle();

    expect(find.text('Project tasks and execution history will appear here.'),
        findsOneWidget);
  });

  testWidgets('app shell can be mounted independently', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AppShell()),
    );

    expect(find.text('Astra Office'), findsOneWidget);
  });
}
