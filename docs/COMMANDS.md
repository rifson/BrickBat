# Commands and SQL

BrickBat uses the Databricks CLI and SQL statements. This page shows the commands and the SQL for each feature. Use them to do the same tasks yourself, without BrickBat.

The [guide](GUIDE.md) shows the screens of BrickBat.

- [Before you start](#before-you-start)
- [Profiles](#profiles)
- [Secrets](#secrets)
- [One scope in every environment](#one-scope-in-every-environment)
- [Tables and their retention](#tables-and-their-retention)
- [One table](#one-table)
- [Dropped tables](#dropped-tables)
- [Run SQL from the CLI](#run-sql-from-the-cli)

## Before you start

### Install the Databricks CLI

Install the CLI with winget:

```
winget install --id Databricks.DatabricksCLI -e
```

Update the CLI to the newest version:

```
winget upgrade --id Databricks.DatabricksCLI -e
```

Show the version of the CLI:

```
databricks --version
```

### Select a profile

A profile contains the URL of a workspace and your login for it. The CLI keeps the profiles in the file `%USERPROFILE%\.databrickscfg`.

Add `-p` and the name of a profile to a command. The command then runs in the workspace of that profile. A command without `-p` uses the default profile.

### Where to run SQL

You can run the SQL statements in these places:

- The SQL editor in your workspace
- A notebook in your workspace
- The CLI. Refer to [Run SQL from the CLI](#run-sql-from-the-cli).

The SQL editor and the CLI use a SQL warehouse. You must have the CAN USE permission on the SQL warehouse.

If a name contains characters other than letters, digits and `_`, put each part of the name in backticks. For example: ``` `my-catalog`.`sales`.`orders` ```.

### The names in the examples

The examples use these names. Replace them with your names.

| Name | What it is |
| --- | --- |
| `dev`, `qa` and `prod` | Profiles, one for each environment |
| `https://acme-dev.cloud.databricks.com` | The URL of a workspace |
| `analytics.dev.secrets` | A scope |
| `api_key` | The key of a secret |
| `ml-engineers` | A group |
| `main.sales.orders` | A table: the catalog `main`, the schema `sales` and the table `orders` |

### Command Prompt and PowerShell

You can use the commands in Command Prompt and in PowerShell. If a command is different in PowerShell, this page shows the two versions.

In a `.bat` file, write `%%` in place of each `%`.

## Profiles

### Show the profiles and their login status

```
databricks auth profiles
```

The `Valid` column shows `YES` if the login for the profile is valid. The default profile has `(Default)` after its name.

### Log in

If the login of a profile is not valid, log in again:

```
databricks auth login --profile dev
```

The browser opens. Complete the login in the browser.

### Add a profile

```
databricks auth login --host https://acme-dev.cloud.databricks.com --profile dev
```

The browser opens. After the login, the CLI adds the profile `dev` to the file `.databrickscfg`.

### Log out

This command removes the saved login of the profile. The profile stays in the file `.databrickscfg`.

```
databricks auth logout --profile dev
```

The CLI asks you to confirm. To log out without the question, add `--auto-approve`.

To also remove the profile from the file `.databrickscfg`, add `--delete`:

```
databricks auth logout --profile dev --delete
```

> [!NOTE]
> `auth logout` operates only on profiles that you added with `auth login`. A profile with a personal access token does not have a saved login.

### Make a profile the default

```
databricks auth switch --profile qa
```

Commands without `-p` then use the profile `qa`. The CLI writes this setting in the file `.databrickscfg`.

> [!NOTE]
> The environment variable `DATABRICKS_CONFIG_PROFILE` has priority over the default profile. If this variable is set in Windows, commands without `-p` use its profile.

### Use one profile in a terminal

Set the environment variable `DATABRICKS_CONFIG_PROFILE`. All `databricks` commands in that terminal then use the profile.

Command Prompt:

```
set DATABRICKS_CONFIG_PROFILE=qa
```

PowerShell:

```powershell
$env:DATABRICKS_CONFIG_PROFILE = "qa"
```

The variable stays until you close the terminal.

### Show the details of a profile

```
databricks auth describe --profile qa
```

The output shows the workspace and how the CLI logs in to it.

Show your user in the workspace:

```
databricks current-user me -p qa
```

## Secrets

A scope contains secrets. Each secret has a key and a value.

### Show the scopes

```
databricks secrets list-scopes -p dev
```

To show only the scopes with a word in their name, add `findstr`:

```
databricks secrets list-scopes -p dev | findstr /i analytics
```

### Create a scope

```
databricks secrets create-scope analytics.dev.secrets -p dev
```

You have MANAGE on the new scope. A scope name can contain letters, digits, `-`, `_` and `.`. The maximum length is 128 characters.

To give MANAGE to all users of the workspace, add `--initial-manage-principal users`:

```
databricks secrets create-scope analytics.dev.secrets -p dev --initial-manage-principal users
```

Use this option only if your workspace cannot give access to each user.

To create a scope that uses Azure Key Vault, use the workspace. Open this page in the browser: `https://<workspace-url>#secrets/createScope`

### Delete a scope

> [!CAUTION]
> This command deletes the scope and all its secrets. You cannot recover them.

```
databricks secrets delete-scope analytics.dev.secrets -p dev
```

### Show the keys in a scope

```
databricks secrets list-secrets analytics.dev.secrets -p dev
```

The output shows the keys, but not the values. You must have READ on the scope.

### Add or update a secret

> [!CAUTION]
> Do not give the value with `--string-value`. The value then stays in the command history. Other programs can also read it in the list of processes.

1. Run this command:

   ```
   databricks secrets put-secret analytics.dev.secrets api_key -p dev --log-level error
   ```

2. When the CLI asks for the value, type or paste the value.
3. Press Enter.

If the key exists, the new value replaces the old value. You must have WRITE or MANAGE on the scope.

`--log-level error` stops debug logs. A debug log can show the value.

> [!NOTE]
> - The CLI reads one line only. For a value with more lines, use a file.
> - The CLI hides the value. But it shows the value in Git Bash, or if `NO_COLOR` is set, or if `TERM` is `dumb`.
> - The CLI can lose pasted characters that need AltGr on your keyboard, for example `~` on a Danish keyboard. For these values, use a file.
> - For a scope that uses Azure Key Vault, add, update and delete the secrets in the Key Vault.

### Add a secret from a file

Use a file for a value with more than one line, for example a JSON key.

Command Prompt:

```
databricks secrets put-secret analytics.dev.secrets service_account -p dev --log-level error < key.json
```

PowerShell does not have the `<` redirect. Use `cmd /c`:

```powershell
cmd /c "databricks secrets put-secret analytics.dev.secrets service_account -p dev --log-level error < key.json"
```

The CLI sends the file exactly as it is saved:

- A line break at the end of the file becomes part of the secret. This is correct for JSON or PEM, but not for a password or a token.
- A byte order mark at the start of the file becomes part of the secret.
- A UTF-16 file gives a UTF-16 secret. Save the file as UTF-8 before you send it.

Delete the file after you use it.

### Delete a secret

> [!CAUTION]
> You cannot recover a deleted secret.

```
databricks secrets delete-secret analytics.dev.secrets api_key -p dev
```

### Show the access to a scope

```
databricks secrets list-acls analytics.dev.secrets -p dev
```

You must have MANAGE on the scope.

To show the access of one user or group, add `findstr`:

```
databricks secrets list-acls analytics.dev.secrets -p dev | findstr /i ml-engineers
```

The output shows only the entries for that name. It does not show the access that a user has through a group.

### Give access to a scope

```
databricks secrets put-acl analytics.dev.secrets ml-engineers READ -p dev
```

You can give access to a user, a group or a service principal. Give one of these permissions:

- `READ`: Read the secrets and show the keys.
- `WRITE`: Do the same as READ. Also add, update and delete secrets.
- `MANAGE`: Do the same as WRITE. Also change the access to the scope.

You must have MANAGE on the scope.

### Change the access to a scope

> [!CAUTION]
> Do not change an entry with MANAGE in these conditions:
> - You have MANAGE only through this entry. After `delete-acl`, you do not have MANAGE. Then `put-acl` fails.
> - It is the last MANAGE entry of the scope. After the change, only a workspace admin can change the access.

If the principal has access, `put-acl` fails with `RESOURCE_ALREADY_EXISTS`. Remove the old access first. Then give the new access:

```
databricks secrets delete-acl analytics.dev.secrets ml-engineers -p dev
databricks secrets put-acl analytics.dev.secrets ml-engineers WRITE -p dev
```

### Remove the access to a scope

> [!CAUTION]
> Do not remove the last MANAGE entry. After that, only a workspace admin can change the access to the scope.

```
databricks secrets delete-acl analytics.dev.secrets ml-engineers -p dev
```

### Favourite scopes

Favourites are a feature of BrickBat only. BrickBat keeps them in the file `%LOCALAPPDATA%\brickbat\favourites.txt`. The CLI does not have favourites.

## One scope in every environment

A `for` loop runs a command one time for each profile. In the examples, the name of each scope contains the name of its environment: `analytics.dev.secrets`, `analytics.qa.secrets` and `analytics.prod.secrets`.

Make sure that the login of each profile is valid. Refer to [Show the profiles and their login status](#show-the-profiles-and-their-login-status).

### Show the keys and the access in each environment

Command Prompt:

```
for %p in (dev qa prod) do databricks secrets list-secrets analytics.%p.secrets -p %p
for %p in (dev qa prod) do databricks secrets list-acls analytics.%p.secrets -p %p
```

PowerShell:

```powershell
foreach ($p in 'dev', 'qa', 'prod') { "--- $p"; databricks secrets list-secrets "analytics.$p.secrets" -p $p }
foreach ($p in 'dev', 'qa', 'prod') { "--- $p"; databricks secrets list-acls "analytics.$p.secrets" -p $p }
```

Command Prompt shows each command before it runs. In PowerShell, the line `--- dev` shows the profile.

### Add or update a secret in each environment

To give each environment its own value, run `put-secret` in a loop. The CLI asks for the value one time for each profile.

Command Prompt:

```
for %p in (dev qa prod) do databricks secrets put-secret analytics.%p.secrets api_key -p %p --log-level error
```

PowerShell:

```powershell
foreach ($p in 'dev', 'qa', 'prod') { "--- $p"; databricks secrets put-secret "analytics.$p.secrets" api_key -p $p --log-level error }
```

To give all environments the same value, put the value in a file. Then send the file to each scope.

Command Prompt:

```
for %p in (dev qa prod) do databricks secrets put-secret analytics.%p.secrets api_key -p %p --log-level error < value.txt
```

PowerShell:

```powershell
foreach ($p in 'dev', 'qa', 'prod') { cmd /c "databricks secrets put-secret analytics.$p.secrets api_key -p $p --log-level error < value.txt" }
```

The rules for the file are in [Add a secret from a file](#add-a-secret-from-a-file).

### Give a group the same access in each environment

Command Prompt:

```
for %p in (dev qa prod) do databricks secrets put-acl analytics.%p.secrets ml-engineers READ -p %p
```

PowerShell:

```powershell
foreach ($p in 'dev', 'qa', 'prod') { databricks secrets put-acl "analytics.$p.secrets" ml-engineers READ -p $p }
```

If the group has access to a scope, `put-acl` fails for that scope. Refer to [Change the access to a scope](#change-the-access-to-a-scope).

## Tables and their retention

### Show the catalogs, schemas and tables

CLI:

```
databricks catalogs list -p dev
databricks schemas list main -p dev
databricks tables list main sales -p dev --omit-columns
```

SQL:

```sql
SHOW CATALOGS;
SHOW SCHEMAS IN main;
SHOW TABLES IN main.sales;
```

### Find tables by name

In one catalog, with the CLI:

```
databricks tables list-summaries main --table-name-pattern "%orders%" -p dev
```

To find tables in all catalogs with the CLI, run the command one time for each catalog.

In all catalogs, with SQL:

```sql
SELECT table_catalog, table_schema, table_name, table_type
FROM system.information_schema.tables
WHERE table_name LIKE '%orders%'
ORDER BY table_catalog, table_schema, table_name;
```

- `%` in the pattern matches any text.
- Unity Catalog keeps names in lower case. Write the pattern in lower case.
- The SQL result shows only the tables that you have access to.

> [!NOTE]
> In Command Prompt, a pattern such as `%temp%` changes to the value of the variable `temp`. For these patterns, use PowerShell.

### Show the retention of a table

A Delta table has two retention settings. The two settings are table properties.

| Setting | Property | Default |
| --- | --- | --- |
| History | `delta.logRetentionDuration` | 30 days |
| Deleted files | `delta.deletedFileRetentionDuration` | 7 days |

- The history sets how far back time travel and `DESCRIBE HISTORY` go.
- The deleted files setting sets how long `VACUUM` keeps data files that the table does not use now.

Show the properties of a table:

```sql
SHOW TBLPROPERTIES main.sales.orders;
```

If a property is not in the result, the table uses the default.

To show the properties of all tables in a schema, use the CLI with `-o json`:

```
databricks tables list main sales -p dev --omit-columns -o json
```

### Change the retention of a table

> [!CAUTION]
> - Keep deleted files for 7 days or more. If the time is shorter, `VACUUM` can delete files that long queries or slow writes still use.
> - Time travel goes back only as far as the shorter of the two settings.
> - If you make the history shorter, a longer setting later does not recover the old history.

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES (
  'delta.logRetentionDuration' = 'interval 90 days',
  'delta.deletedFileRetentionDuration' = 'interval 14 days'
);
```

To set the two settings back to their defaults:

```sql
ALTER TABLE main.sales.orders UNSET TBLPROPERTIES IF EXISTS (
  'delta.logRetentionDuration',
  'delta.deletedFileRetentionDuration'
);
```

You must own the table or have MANAGE on it.

Use these statements only on Delta tables. Do not use them on views, materialized views or streaming tables. A pipeline manages its tables, so set the properties in the pipeline.

### Change the retention of all tables in a schema

1. Find the Delta tables in the schema:

   ```sql
   SELECT table_name
   FROM main.information_schema.tables
   WHERE table_schema = 'sales'
     AND table_type IN ('MANAGED', 'EXTERNAL')
     AND data_source_format = 'DELTA'
   ORDER BY table_name;
   ```

2. Run the `ALTER TABLE` statement from [Change the retention of a table](#change-the-retention-of-a-table) for each table in the result.

## One table

### Show the basics of a table

CLI:

```
databricks tables get main.sales.orders -p dev
```

SQL:

```sql
DESCRIBE TABLE EXTENDED main.sales.orders;
```

The result shows the type, the owner, the columns, the location of the files and more.

To see the table in Catalog Explorer, open this page in the browser: `https://<workspace-url>/explore/data/main/sales/orders`

### Make a table append-only

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES ('delta.appendOnly' = 'true');
```

When append-only is on, `UPDATE`, `DELETE` and `MERGE` fail if they change or remove rows. An overwrite of the table also fails. You can still use `INSERT`, `OPTIMIZE` and `VACUUM`.

To stop append-only, set the property to `false`:

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES ('delta.appendOnly' = 'false');
```

You must own the table or have MANAGE on it.

### Show the history of a table

```sql
DESCRIBE DETAIL main.sales.orders;
DESCRIBE HISTORY main.sales.orders LIMIT 30;
```

- `DESCRIBE DETAIL` shows the number of files (`numFiles`), their size in bytes (`sizeInBytes`) and the time of the last change (`lastModified`).
- `DESCRIBE HISTORY` shows the newest versions first. Each row has `version`, `timestamp`, `userName`, `operation`, `operationParameters` and `operationMetrics`.

You must have SELECT on the table. Delta tables, materialized views and streaming tables have a history.

## Dropped tables

By default, you can recover a dropped table for 7 days with `UNDROP`. You can change this time for a catalog or a schema.

> [!NOTE]
> `SHOW TABLES DROPPED` and `RETAIN DROPPED` are in Public Preview. If your workspace does not have them yet, the statements fail.

### Find the dropped tables in a schema

```sql
SHOW TABLES DROPPED IN main.sales LIMIT 100;
```

Each row has the `tableId`, the `tableType`, the time of the drop (`deletedAt`) and the `owner` of the table.

The result shows only the tables that you can recover. If you own the schema or its catalog, or have MANAGE on the schema, you see all of them. If not, you see only the tables that you own.

To find the dropped tables in a catalog, run the statement for each schema. `SHOW SCHEMAS IN main;` shows the schemas.

### Recover a dropped table

Recover a dropped table with its name:

```sql
UNDROP TABLE main.sales.orders;
```

If more dropped tables have the same name, use the `tableId` from `SHOW TABLES DROPPED`:

```sql
UNDROP TABLE WITH ID '<tableId>';
```

For a materialized view, use this statement:

```sql
UNDROP MATERIALIZED VIEW WITH ID '<tableId>';
```

`UNDROP` does not recover primary keys and foreign keys. Add them again with `ALTER TABLE ... ADD CONSTRAINT`.

To recover a table, one of these must be true:

- You own the table or have MANAGE on it. Also, you have CREATE TABLE and USE SCHEMA on the schema, and USE CATALOG on the catalog.
- You own the schema and have USE CATALOG on the catalog.
- You own the catalog or the metastore.

An external table also needs CREATE EXTERNAL TABLE on its external location. You can recover a materialized view or a streaming table only if its pipeline still exists.

### Recover a table when a table with its name exists

1. Rename the table that has the name now:

   ```sql
   ALTER TABLE main.sales.orders RENAME TO main.sales.orders_new;
   ```

2. Recover the dropped table with its `tableId`:

   ```sql
   UNDROP TABLE WITH ID '<tableId>';
   ```

Jobs, queries and views that use the name `main.sales.orders` then read the recovered table.

If step 2 fails, give the renamed table its old name again:

```sql
ALTER TABLE main.sales.orders_new RENAME TO main.sales.orders;
```

### Set how long dropped tables are kept

For a schema:

```sql
ALTER SCHEMA main.sales SET RETAIN DROPPED TO 14 DAYS;
```

For a catalog:

```sql
ALTER CATALOG main SET RETAIN DROPPED TO 14 DAYS;
```

Use a value from 7 to 30 days. The default is 7 days.

> [!CAUTION]
> With `0 HOURS`, you cannot recover tables dropped after the change. Databricks deletes their files in 48 hours or less.

```sql
ALTER SCHEMA main.sales SET RETAIN DROPPED TO 0 HOURS;
```

- The setting of a schema has priority over the setting of its catalog.
- The new time applies only to tables dropped after the change. Tables dropped before the change keep their old time.
- The same time applies to dropped volumes. Recover a volume with `UNDROP VOLUME`.

For a catalog, you must own the catalog or have MANAGE on it. For a schema, you must own the schema or its catalog, or have MANAGE on one of them.

## Run SQL from the CLI

BrickBat sends SQL to a SQL warehouse with the Statement Execution API. You can do the same with `databricks api`.

1. Find the ID of a SQL warehouse:

   ```
   databricks warehouses list -p dev
   ```

2. Make a file with the name `statement.json`. Put the ID of your SQL warehouse and one statement in it:

   ```json
   {
     "warehouse_id": "<warehouse-id>",
     "statement": "DESCRIBE HISTORY main.sales.orders LIMIT 30",
     "wait_timeout": "30s",
     "on_wait_timeout": "CONTINUE"
   }
   ```

   In the statement, write `\"` for each `"`, and `\\` for each `\`.

3. Send the statement:

   ```
   databricks api post /api/2.0/sql/statements --json "@statement.json" -p dev
   ```

   Keep the quotes around `"@statement.json"`. Without them, PowerShell reads `@` as a special character.

4. Look at `status.state` in the answer:

   - `SUCCEEDED`: The rows are in `result.data_array`. The columns are in `manifest.schema.columns`.
   - `FAILED`: The error is in `status.error.message`.
   - `PENDING` or `RUNNING`: The statement is not complete. Wait some seconds. Then ask for the answer again with the `statement_id`:

     ```
     databricks api get /api/2.0/sql/statements/<statement-id> -p dev
     ```

5. To stop a statement that runs too long, cancel it:

   ```
   databricks api post /api/2.0/sql/statements/<statement-id>/cancel -p dev
   ```

> [!NOTE]
> The API waits up to 30 seconds for the answer. After that time, the statement continues to run. A stopped SQL warehouse starts for the statement. This can take some minutes.
