#!/bin/sh
set -e
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "smartcafe_test" -f /docker-entrypoint-initdb.d/01-smartcafe_init.sql
