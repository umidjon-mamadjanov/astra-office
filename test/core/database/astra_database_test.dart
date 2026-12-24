import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/features/agents/data/local_agent_repository.dart';
import 'package:astra_office/features/company/data/local_company_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AstraDatabase database;
  late LocalCompanyRepository companies;
  late LocalAgentRepository agents;

  setUp(() {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    companies = LocalCompanyRepository(database);
    agents = LocalAgentRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('persists a company and its agents', () async {
    final company = await companies.create(name: '  Astra Labs  ');
    final agent = await agents.create(
      companyId: company.id,
      name: 'Researcher',
      role: 'Research',
      instructions: '  Verify sources  ',
    );

    final storedCompanies = await companies.getAll();
    final storedAgents = await agents.getForCompany(company.id);

    expect(storedCompanies, hasLength(1));
    expect(storedCompanies.single.name, 'Astra Labs');
    expect(storedAgents, hasLength(1));
    expect(storedAgents.single.id, agent.id);
    expect(storedAgents.single.instructions, 'Verify sources');
    expect(storedAgents.single.status, 'idle');
  });

  test('deleting a company cascades to its agents', () async {
    final company = await companies.create(name: 'Astra Labs');
    await agents.create(
      companyId: company.id,
      name: 'Planner',
      role: 'Coordinator',
    );

    await companies.delete(company.id);

    expect(await companies.getAll(), isEmpty);
    expect(await agents.getForCompany(company.id), isEmpty);
  });

  test('rejects blank company and agent names', () async {
    await expectLater(companies.create(name: '   '), throwsArgumentError);

    final company = await companies.create(name: 'Astra Labs');
    await expectLater(
      agents.create(
        companyId: company.id,
        name: '  ',
        role: 'Developer',
      ),
      throwsArgumentError,
    );
  });
}
