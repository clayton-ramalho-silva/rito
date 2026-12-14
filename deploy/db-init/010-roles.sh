#!/bin/sh

psql --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" --set ON_ERROR_STOP=1 <<'SQL'
\getenv rito_db_password RITO_DB_PASSWORD
CREATE ROLE rito_app NOLOGIN;
SELECT format('CREATE ROLE rito LOGIN PASSWORD %L BYPASSRLS', :'rito_db_password') \gexec
GRANT rito_app TO rito;
ALTER DATABASE rito OWNER TO rito;
SQL
