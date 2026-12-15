
#!/bin/bash
set -e

create_database() {
    local db_name="$1"
    local db_password="$2"

    echo "Creating database: ${db_name}"

    psql \
      -v ON_ERROR_STOP=1 \
      --username "$POSTGRES_USER" \
      --dbname postgres \
      -v db_name="$db_name" \
      -v db_password="$db_password" <<'SQL'

CREATE ROLE :"db_name"
    LOGIN
    PASSWORD :'db_password';

CREATE DATABASE :"db_name"
    OWNER :"db_name";

SQL
}

create_database identity_db "$IDENTITY_DB_PASSWORD"
create_database care_db "$CARE_DB_PASSWORD"
create_database device_db "$DEVICE_DB_PASSWORD"
create_database monitoring_db "$MONITORING_DB_PASSWORD"
create_database event_db "$EVENT_DB_PASSWORD"
create_database notification_db "$NOTIFICATION_DB_PASSWORD"

echo "All databases created successfully!"
