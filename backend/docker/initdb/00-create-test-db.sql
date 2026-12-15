-- Separate database used only by the integration tests (schema is (re)loaded by the tests
-- from src/main/resources/db/smartcafe_init.sql). The application itself uses "smartcafe".
CREATE DATABASE smartcafe_test OWNER smartcafe;
