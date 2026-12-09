# Commands and SQL

This page shows the Databricks CLI commands and the SQL that BrickBat uses. Use them to do the same tasks without BrickBat.

- [Before you start](#before-you-start)
- [Profiles](#profiles)
- [Secrets](#secrets)
- [Tables and their retention](#tables-and-their-retention)
- [One table](#one-table)
- [Dropped tables](#dropped-tables)

## Before you start

Make sure that the Databricks CLI is installed:

```
databricks --version
```

If the command is not found, [install the Databricks CLI](https://docs.databricks.com/aws/en/dev-tools/cli/install).

- `-p dev` runs a command in the workspace of the profile `dev`. Without `-p`, the CLI uses the default profile.
- Run the SQL in the SQL editor of your workspace.
- Replace the example names with your names: the profile `dev`, the scope `analytics.dev.secrets`, the key `api_key`, the group `ml-engineers` and the table `main.sales.orders`.

## Profiles

### Show the profiles and their login status

```
databricks auth profiles
```

### Log in

```
databricks auth login --profile dev
```

### Add a profile

```
databricks auth login --host https://acme-dev.cloud.databricks.com --profile dev
```

### Log out

```
databricks auth logout --profile dev
```

### Make a profile the default

```
databricks auth switch --profile dev
```

### Use a profile in one terminal only

Command Prompt:

```
set DATABRICKS_CONFIG_PROFILE=dev
```

PowerShell:

```powershell
$env:DATABRICKS_CONFIG_PROFILE = "dev"
```

## Secrets

### Show the scopes

```
databricks secrets list-scopes -p dev
```

### Find scopes by name

```
databricks secrets list-scopes -p dev | findstr /i analytics
```

### Create a scope

```
databricks secrets create-scope analytics.dev.secrets -p dev
```

### Delete a scope

This also deletes all the secrets in the scope.

```
databricks secrets delete-scope analytics.dev.secrets -p dev
```

### Show the keys in a scope

```
databricks secrets list-secrets analytics.dev.secrets -p dev
```

### Add or update a secret

The CLI asks for the value.

```
databricks secrets put-secret analytics.dev.secrets api_key -p dev
```

### Delete a secret

```
databricks secrets delete-secret analytics.dev.secrets api_key -p dev
```

### Show the access to a scope

```
databricks secrets list-acls analytics.dev.secrets -p dev
```

### Give access to a scope

Use `READ`, `WRITE` or `MANAGE`. If the user or group has access already, remove the access first.

```
databricks secrets put-acl analytics.dev.secrets ml-engineers READ -p dev
```

### Remove the access to a scope

```
databricks secrets delete-acl analytics.dev.secrets ml-engineers -p dev
```

## Tables and their retention

### Show the catalogs, schemas and tables

```sql
SHOW CATALOGS;
SHOW SCHEMAS IN main;
SHOW TABLES IN main.sales;
```

### Find tables by name

`%` matches any text.

```sql
SELECT table_catalog, table_schema, table_name
FROM system.information_schema.tables
WHERE table_name ILIKE '%orders%';
```

### Show the retention of a table

```sql
SHOW TBLPROPERTIES main.sales.orders;
```

| Property | What it keeps | Default |
| --- | --- | --- |
| `delta.logRetentionDuration` | The history | 30 days |
| `delta.deletedFileRetentionDuration` | The deleted files | 7 days |

If a property is not in the result, the table uses the default.

### Change the retention of a table

Keep the deleted files for 7 days or more.

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES (
  'delta.logRetentionDuration' = 'interval 90 days',
  'delta.deletedFileRetentionDuration' = 'interval 14 days'
);
```

## One table

### Show the basics of a table

```sql
DESCRIBE TABLE EXTENDED main.sales.orders;
```

### Make a table append-only

On an append-only table, you can only add rows. To stop append-only, use `'false'`.

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES ('delta.appendOnly' = 'true');
```

### Show the size and the files of a table

```sql
DESCRIBE DETAIL main.sales.orders;
```

### Show the history of a table

```sql
DESCRIBE HISTORY main.sales.orders;
```

## Dropped tables

### Show the dropped tables in a schema

```sql
SHOW TABLES DROPPED IN main.sales;
```

### Recover a dropped table

```sql
UNDROP TABLE main.sales.orders;
```

If more dropped tables have the same name, use the `tableId` from `SHOW TABLES DROPPED`:

```sql
UNDROP TABLE WITH ID '<tableId>';
```

### Set how long dropped tables are kept

Use 7 to 30 days. The default is 7 days. For a catalog, use `ALTER CATALOG main`.

```sql
ALTER SCHEMA main.sales SET RETAIN DROPPED TO 14 DAYS;
```
