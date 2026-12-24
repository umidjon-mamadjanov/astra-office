import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

class AstraDatabase extends GeneratedDatabase {
  AstraDatabase() : super(driftDatabase(name: 'astra_office'));

  AstraDatabase.forTesting(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (_) async {
          await customStatement('''
            CREATE TABLE companies (
              id TEXT NOT NULL PRIMARY KEY,
              name TEXT NOT NULL CHECK (length(trim(name)) > 0),
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');

          await customStatement('''
            CREATE TABLE provider_connections (
              id TEXT NOT NULL PRIMARY KEY,
              display_name TEXT NOT NULL,
              adapter_type TEXT NOT NULL,
              base_url TEXT,
              secret_ref TEXT,
              enabled INTEGER NOT NULL DEFAULT 1
                CHECK (enabled IN (0, 1)),
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');

          await customStatement('''
            CREATE TABLE model_profiles (
              id TEXT NOT NULL PRIMARY KEY,
              connection_id TEXT NOT NULL,
              display_name TEXT NOT NULL,
              model_id TEXT NOT NULL,
              capabilities_json TEXT NOT NULL DEFAULT '[]',
              enabled INTEGER NOT NULL DEFAULT 1
                CHECK (enabled IN (0, 1)),
              created_at INTEGER NOT NULL,
              FOREIGN KEY (connection_id)
                REFERENCES provider_connections(id) ON DELETE CASCADE
            )
          ''');

          await customStatement('''
            CREATE TABLE agents (
              id TEXT NOT NULL PRIMARY KEY,
              company_id TEXT NOT NULL,
              name TEXT NOT NULL CHECK (length(trim(name)) > 0),
              role TEXT NOT NULL,
              instructions TEXT NOT NULL DEFAULT '',
              status TEXT NOT NULL DEFAULT 'idle'
                CHECK (status IN (
                  'idle', 'planning', 'working', 'waiting',
                  'reviewing', 'completed', 'failed', 'paused'
                )),
              connection_id TEXT,
              model_profile_id TEXT,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              FOREIGN KEY (company_id)
                REFERENCES companies(id) ON DELETE CASCADE,
              FOREIGN KEY (connection_id)
                REFERENCES provider_connections(id) ON DELETE SET NULL,
              FOREIGN KEY (model_profile_id)
                REFERENCES model_profiles(id) ON DELETE SET NULL
            )
          ''');

          await customStatement('''
            CREATE TABLE projects (
              id TEXT NOT NULL PRIMARY KEY,
              company_id TEXT NOT NULL,
              name TEXT NOT NULL CHECK (length(trim(name)) > 0),
              description TEXT NOT NULL DEFAULT '',
              status TEXT NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'archived', 'completed')),
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              FOREIGN KEY (company_id)
                REFERENCES companies(id) ON DELETE CASCADE
            )
          ''');

          await customStatement('''
            CREATE TABLE tasks (
              id TEXT NOT NULL PRIMARY KEY,
              project_id TEXT NOT NULL,
              title TEXT NOT NULL CHECK (length(trim(title)) > 0),
              description TEXT NOT NULL DEFAULT '',
              status TEXT NOT NULL DEFAULT 'pending'
                CHECK (status IN (
                  'draft', 'pending', 'assigned', 'running', 'blocked',
                  'needs_review', 'completed', 'failed', 'cancelled'
                )),
              priority TEXT NOT NULL DEFAULT 'normal'
                CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
              assigned_agent_id TEXT,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              FOREIGN KEY (project_id)
                REFERENCES projects(id) ON DELETE CASCADE,
              FOREIGN KEY (assigned_agent_id)
                REFERENCES agents(id) ON DELETE SET NULL
            )
          ''');

          await customStatement('''
            CREATE TABLE task_dependencies (
              task_id TEXT NOT NULL,
              depends_on_task_id TEXT NOT NULL,
              PRIMARY KEY (task_id, depends_on_task_id),
              CHECK (task_id <> depends_on_task_id),
              FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE CASCADE,
              FOREIGN KEY (depends_on_task_id)
                REFERENCES tasks(id) ON DELETE CASCADE
            )
          ''');

          await customStatement('''
            CREATE TABLE execution_runs (
              id TEXT NOT NULL PRIMARY KEY,
              company_id TEXT NOT NULL,
              goal TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'planned'
                CHECK (status IN (
                  'planned', 'running', 'waiting_approval', 'completed',
                  'failed', 'cancelled'
                )),
              started_at INTEGER,
              finished_at INTEGER,
              created_at INTEGER NOT NULL,
              FOREIGN KEY (company_id)
                REFERENCES companies(id) ON DELETE CASCADE
            )
          ''');

          await customStatement('''
            CREATE TABLE agent_messages (
              id TEXT NOT NULL PRIMARY KEY,
              run_id TEXT NOT NULL,
              task_id TEXT,
              sender_agent_id TEXT NOT NULL,
              recipient_agent_id TEXT,
              message_type TEXT NOT NULL,
              payload_json TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              FOREIGN KEY (run_id)
                REFERENCES execution_runs(id) ON DELETE CASCADE,
              FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE SET NULL,
              FOREIGN KEY (sender_agent_id)
                REFERENCES agents(id) ON DELETE CASCADE,
              FOREIGN KEY (recipient_agent_id)
                REFERENCES agents(id) ON DELETE SET NULL
            )
          ''');

          await customStatement('''
            CREATE TABLE approvals (
              id TEXT NOT NULL PRIMARY KEY,
              run_id TEXT NOT NULL,
              task_id TEXT,
              action_type TEXT NOT NULL,
              payload_json TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending', 'approved', 'rejected')),
              created_at INTEGER NOT NULL,
              decided_at INTEGER,
              FOREIGN KEY (run_id)
                REFERENCES execution_runs(id) ON DELETE CASCADE,
              FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE SET NULL
            )
          ''');

          await customStatement(
            'CREATE INDEX idx_agents_company ON agents(company_id)',
          );
          await customStatement(
            'CREATE INDEX idx_projects_company ON projects(company_id)',
          );
          await customStatement(
            'CREATE INDEX idx_tasks_project_status ON tasks(project_id, status)',
          );
          await customStatement(
            'CREATE INDEX idx_messages_run_created ON agent_messages(run_id, created_at)',
          );
          await customStatement(
            'CREATE INDEX idx_approvals_run_status ON approvals(run_id, status)',
          );
        },
        beforeOpen: (_) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
