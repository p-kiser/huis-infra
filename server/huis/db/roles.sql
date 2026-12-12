-- Database roles for huis. Run by the db-roles service (compose.yaml) on every deploy,
-- as the owner `huis`; safe to run again and again.
--
-- huis      owns the schema; superuser of the Postgres image. Used by `migrate` and backups.
-- huis_app  reads and writes rows, nothing else: no CREATE/ALTER/DROP, no superuser.
--           Used by the app and the scheduler, so a bug or an attacker in the app
--           can't change the schema, read files or run programs on the server.

\set ON_ERROR_STOP on
\getenv app_password APP_DB_PASSWORD

SELECT 'CREATE ROLE huis_app LOGIN'
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'huis_app')
\gexec

-- The next two statements contain the password in clear text (the SELECT that builds
-- the ALTER, and the ALTER itself). Keep them out of the server log, also if one fails
-- or logging is turned up later. Only for this session; huis is a superuser and may.
SET log_statement = 'none';
SET log_min_duration_statement = -1;
SET log_min_error_statement = 'panic';

-- Every run, so changing APP_DB_PASSWORD in .env takes effect on the next deploy.
SELECT format('ALTER ROLE huis_app WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD %L', :'app_password')
\gexec

GRANT CONNECT ON DATABASE huis TO huis_app;
GRANT USAGE ON SCHEMA public TO huis_app;

-- The tables that exist now ...
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO huis_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO huis_app;

-- ... and those that later migrations (run as huis) create.
ALTER DEFAULT PRIVILEGES FOR ROLE huis IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO huis_app;
ALTER DEFAULT PRIVILEGES FOR ROLE huis IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO huis_app;
