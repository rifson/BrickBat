# BrickBat guide

## Profiles

The front page shows the active profile and every profile in your `.databrickscfg`, each with whether you're logged in.

![The front page](screenshots/front-page.png)

**P** switches profile. By default, the one you pick also becomes the default for plain `databricks` commands.

![Switching profile](screenshots/switch-profile.png)

**N** adds a profile: paste the workspace URL, give it a short name, and sign in in the browser.

![Adding a profile](screenshots/new-profile.png)

**T** opens a terminal where every `databricks` command uses the active profile. Type `exit` to go back.

![A terminal for the dev profile](screenshots/terminal.png)

## Secrets

**S** on the front page opens Secrets. Show every scope in the workspace, search scope names in this workspace or every one you're logged in to, see and change one scope in every environment, create a scope, or open a favourite.

![The Secrets menu](screenshots/secrets-menu.png)

Filter a list of scopes by name, and open one by its number.

![Every scope in the workspace](screenshots/scope-list.png)

When a list is down to 20 scopes or fewer, you can look inside them: **V** shows the keys and access of all of them on one screen, **K** finds a key, and **P** checks someone's access. Search every environment you're logged in to and filter by name, and the list comes down to that scope in each environment, plus any other name that matches.

![A search in every environment, filtered by name](screenshots/scope-filter.png)

A scope shows its keys and who has access. Add, update or delete secrets, grant, change or remove access, or delete the scope. To give a secret a new value, press **A** and type its number in the list. **G** takes the number of an access entry the same way. Type a name instead to add a new key or principal. Secret values are never shown. For a multi-line value, like a JSON key, read it from a file.

![One scope](screenshots/scope.png)

## Several scopes at once

From a list of 20 scopes or fewer, **U** adds or updates one key in the scopes you pick, and **G** gives one user, group or service principal the same access in them. Pick them by their numbers in the list, or **A** for all. BrickBat first shows what changes in each scope, and changes nothing until you confirm.

![Adding a key in three environments](screenshots/scope-set.png)

When you type the value, it is asked once per scope, hidden, with the environment named above its prompt, so each environment can get its own value. To give every scope the same value, read it from a file.

## Favourites

Press **S** on a scope to save it as a favourite, and **S** again to remove it. Favourites are listed in the Secrets menu of their workspace, and **F** opens one.

They're kept on your PC in `%LOCALAPPDATA%\brickbat\favourites.txt`, one scope per line.

## One scope in every environment

Press **3** in the Secrets menu and type the scope's name, or press **E** on a scope. BrickBat looks it up in every workspace you're logged in to and shows the keys and access of each one on one screen. When the scope name contains an environment word, like the `dev` in `analytics.dev.secrets`, it swaps it for each of the others. The word can be set off by dots, underscores or dashes, so `ingest_dev` matches `ingest_prod` too.

![One scope in every environment](screenshots/compare.png)

Each scope gets a number, and each key has the same number in every environment. From here:

- **U** adds or updates one key. Type the key's number, or a new key name, then pick the scopes by number, or **A** for all.
- **G** gives one user, group or service principal the same access in the scopes you pick.
- **O** opens one of the scopes, and **R** reloads the screen.

So to give `api_key` a new value in dev, qa and prod: **S**, **3**, the scope name, **U**, the key's number, **A**, then type the value for each environment. After a change the screen reloads, so you can see the new update times.

## Tables

**D** on the front page opens Tables. Browse catalogs and schemas, search table names in one catalog or all of them, or open something by name. The name can be part of the path: `main` opens that catalog's schemas, `main.sales` the tables in that schema, and `main.sales.orders` the table itself.

In the list of catalogs or schemas, type a number to open one, or part of a name to search the list. When only one name matches, it opens straight away. `*` shows the whole list again, and going back from a schema or a table returns to the list as you left it.

A schema's tables are listed with their type and their two retention settings. Settings shown in grey are the defaults. Filter the list by name, open a table by its number, or press **R** to change the retention of some or all of the tables in the list.

![The tables in a schema, with their retention](screenshots/tables-list.png)

A table shows its type and format, owner, when it was created and last changed, where its files are, its comment, its columns and whether predictive optimization looks after it. Below that are its retention and whether it is append-only. The menu shows only what applies to it: retention and append-only on Delta tables, the history also on pipeline tables.

![One table](screenshots/table.png)

### Retention

A Delta table has two retention settings, both table properties:

- **History** (`delta.logRetentionDuration`, 30 days by default) is how far back the table's history goes, for time travel and `DESCRIBE HISTORY`.
- **Deleted files** (`delta.deletedFileRetentionDuration`, 7 days by default) is how long `VACUUM` keeps data files the table no longer uses.

Time travel needs both the history and the files, so it reaches back as far as the shorter one. Type a number of days for each, leave one blank to keep it, or type **D** to go back to the default. BrickBat shows what changes on each table and changes nothing until you confirm. It warns when deleted files would be kept for less than 7 days, or the history would be shorter than the deleted files.

Views, materialized views, streaming tables and tables that aren't Delta are left out. Pipelines manage their own tables, so set the properties in the pipeline.

### Append-only

**A** on a Delta table turns append-only on or off, with the table property `delta.appendOnly`. When it is on, rows can only be added: `UPDATE`, `DELETE` and `MERGE` that change or remove rows fail, and so does overwriting the table. `INSERT`, appends, `OPTIMIZE` and `VACUUM` still work. The table shows under **Writes** whether it is on, and the key says what pressing it does: **Turn append-only on** or **off**.

### Dropped tables

**4** in Tables finds dropped tables that can still be brought back. Type where the table was, as much of it as you know:

- a catalog, like `main`, to look in every schema of it
- a schema, like `main.sales`
- a schema and a name, like `main.sales.orders`, to see only the tables in `main.sales` with `orders` in their name

**U** in a list of tables, or on a table you have open, shows the dropped tables of that schema.

![The dropped tables in a schema](screenshots/dropped-tables.png)

Each table is shown with its type, when it was dropped and its owner, the last one dropped first. **F** filters the list by name. Databricks lists only the tables you may bring back: all of them when you own the schema or its catalog or have MANAGE on the schema, otherwise only your own.

**U** brings one back, under its old name. BrickBat uses `UNDROP TABLE WITH ID`, so the table you picked comes back even when more tables of that name were dropped. Primary and foreign keys don't come back; add them again with `ALTER TABLE ... ADD CONSTRAINT`. Once it is back, **O** opens it.

If a table of that name is there now, the dropped one can't come back under its name. **N** gives the current table a new name you type, then brings the dropped one back, so jobs, queries and views that use the name read the table that came back. If the rename works but the table can't be brought back, BrickBat offers to give the current table its old name again.

A catalog with more schemas than `LOOKUP_LIMIT` asks for part of a schema name first, since each schema takes one SQL statement. BrickBat reads up to `DROPPED_LIMIT` dropped tables per schema.

Bringing a table back needs you to own the table or have MANAGE on it, with CREATE TABLE on the schema, or to own the schema or its catalog. An external table also needs CREATE EXTERNAL TABLE on its external location. A materialized view or streaming table comes back only when a pipeline that still exists created it.

#### How long dropped tables are kept

A dropped managed table can be brought back with `UNDROP TABLE` for 7 days, unless that is changed for its catalog or its schema. **K** in the dropped tables sets it for their catalog or schema. Type 7 to 30 days, or 0 to turn `UNDROP` off: the files of a table dropped after that are deleted within 48 hours.

- A schema's own setting wins over its catalog's. Setting a catalog leaves its schemas with a setting of their own as they are.
- The new time counts for tables dropped from now on. Tables dropped before keep the time they had, so a longer time can't save a table that is about to go.
- The same time counts for volumes dropped in the catalog or schema, which come back with `UNDROP VOLUME`.
- BrickBat can't read the current setting, so it isn't shown.

BrickBat runs `ALTER CATALOG ... SET RETAIN DROPPED TO n DAYS` or `ALTER SCHEMA ...` on the SQL warehouse, with `0 HOURS` to turn it off. It needs you to own the catalog, or have MANAGE on it; for a schema, ownership or MANAGE on the schema or its catalog works too. This is in public preview in Databricks: where it isn't available yet, the warehouse answers with an error and nothing changes.

### History and files

**H** on a table shows how many files it has now and their size, and its newest versions: when, who, what operation, and that operation's parameters and metrics, like the rows written or the files `VACUUM` deleted. **F** filters by operation, for example `VACUUM` or `TBLPROPERTIES`, and **V** shows everything about one version.

![The history of a table](screenshots/table-history.png)

### The SQL warehouse

Browsing and searching use the Unity Catalog API. Changing retention or append-only runs `ALTER TABLE`, finding and bringing back dropped tables `SHOW TABLES DROPPED` and `UNDROP`, the time they are kept `ALTER CATALOG` or `ALTER SCHEMA`, and the history runs `DESCRIBE DETAIL` and `DESCRIBE HISTORY`, so those need a SQL warehouse. BrickBat asks for one the first time and remembers it per workspace; **W** in Tables picks another. A stopped warehouse starts for the statement, and BrickBat waits up to five minutes.

You need CAN USE on the warehouse. Changing a table's retention or append-only needs you to own the table or have MANAGE on it, and reading its history needs SELECT.

## Settings

A few settings are at the top of `brickbat.bat`, each with a comment:

- `SYNC_CLI_DEFAULT=1` makes the profile you switch to the CLI default too. Set it to `0` to leave the CLI default alone.
- `LOOKUP_LIMIT=20` is how short a list must be before BrickBat offers to look inside its scopes, and how many schemas of a catalog it looks in for dropped tables. At most 50.
- `ENV_WORDS` lists the environment words used when comparing a scope.
- `HISTORY_LIMIT=30` is how many of a table's newest versions the history shows. At most 200.
- `DROPPED_LIMIT=100` is how many dropped tables BrickBat reads per schema. At most 500.

Set the environment variable `NO_COLOR=1` to turn colours off.

## Good to know

- **Secret values** are never shown or kept by BrickBat. A typed value is hidden by the CLI, and BrickBat empties the clipboard after it is saved (clipboard history in Win+V keeps its own copy). A value from a file is sent exactly as saved, so BrickBat warns first if the file ends with a line break, starts with a byte-order mark or is UTF-16.
- **The profile decides the workspace.** `DATABRICKS_HOST`, `DATABRICKS_TOKEN` and similar variables set in Windows are ignored, so changes always go to the environment shown. A scope opened from another environment says so at the top.
- **Check someone's access** finds entries for that exact user, group or service principal, not access they get through a group.
- **Permissions:** seeing a scope's access needs MANAGE on it, and seeing its keys needs READ.
- **Token profiles:** Log in signs in with OAuth in the browser, so a profile that used a personal access token switches to OAuth.
- **Azure Key Vault-backed scopes:** add and delete their secrets in the Key Vault. You can still manage who has access here.
- **Files:** your last profile, your favourites and the SQL warehouse picked per workspace are kept in `%LOCALAPPDATA%\brickbat`. CLI output (names, never secret values) goes to `%TEMP%` and is deleted when you quit with **Q**.
