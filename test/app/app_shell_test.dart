import 'package:astra_office/app/astra_office_app.dart';
import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/features/company/data/local_company_repository.dart';
import 'package:astra_office/features/projects/data/local_project_repository.dart';
import 'package:astra_office/features/agents/data/local_agent_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AstraDatabase createTestDatabase() {
  return AstraDatabase.forTesting(NativeDatabase.memory());
}

void main() {
  testWidgets('shows the office workspace on launch', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();

    expect(find.text('Astra Office'), findsOneWidget);
    expect(find.text('Your workspace'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('uses a navigation rail on medium layouts', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('uses extended rail on wide layouts', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();

    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.extended, isTrue);
  });

  testWidgets('switches pages on navigation selection', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks').last);
    await tester.pumpAndSettle();

    expect(
      find.text('Create a company in Office before creating projects.'),
      findsOneWidget,
    );
  });

  testWidgets('creates and displays a company in the office', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New company'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Astra Labs');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Astra Labs'), findsOneWidget);
  });

  testWidgets('creates a project and a task', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    final company = await LocalCompanyRepository(
      database,
    ).create(name: 'Astra Labs');
    await LocalAgentRepository(
      database,
    ).create(companyId: company.id, name: 'Planner', role: 'Planning');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Website');
    await tester.enterText(find.byType(TextField).at(1), 'Company website');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Website'), findsOneWidget);
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Build homepage');
    await tester.enterText(find.byType(TextField).at(1), 'Create first page');
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Planner').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Build homepage'), findsOneWidget);
    expect(find.textContaining('Planner'), findsOneWidget);
  });


  testWidgets('opens execution history from the Tasks workspace', (
    tester,
  ) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    final company = await LocalCompanyRepository(
      database,
    ).create(name: 'Astra Labs');
    await LocalProjectRepository(
      database,
    ).create(companyId: company.id, name: 'Website');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run history'));
    await tester.pumpAndSettle();

    expect(
      find.text('No execution runs yet. Run an assigned task to begin.'),
      findsOneWidget,
    );
  });

  testWidgets('creates and displays an AI agent', (tester) async {
    final database = createTestDatabase();
    addTearDown(database.close);
    final companies = LocalCompanyRepository(database);
    await companies.create(name: 'Astra Labs');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(AstraOfficeApp(database: database));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agents').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New agent'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Researcher');
    await tester.enterText(fields.at(1), 'Research');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Researcher'), findsOneWidget);
    expect(find.textContaining('Research · No model assigned'), findsOneWidget);
  });
}
