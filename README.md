# BrickBat

A menu for the Databricks CLI in the Windows terminal.

![BrickBat demo: BrickBat finds a scope in all the environments. Then it adds or updates one secret in dev, qa and the sandbox at the same time](docs/screenshots/demo.gif)

## Features

- [Profiles](#profiles)
- [Secrets](#secrets)
- [One scope in every environment](#one-scope-in-every-environment)
- [Tables and their retention](#tables-and-their-retention)
- [One table](#one-table)
- [Dropped tables](#dropped-tables)
- [Get started](#get-started)

### Profiles

- See the login status of all your profiles on one screen.
- Log in with your browser, log out, switch profiles or add a profile.
- Open a terminal where each `databricks` command uses the profile that you selected.

![Profiles: all the profiles and their login status. The user switches to qa, then opens a terminal where each databricks command uses qa](docs/screenshots/profiles.gif)

**Guide:** [profiles](docs/guide/profiles.md) · **Do it yourself:** [the CLI commands for profiles](docs/commands/profiles.md)

### Secrets

- Show, find, create and delete secret scopes.
- Add, update and delete secrets. BrickBat never shows the values.
- Give, change and remove access to a scope.
- Save a scope as a favourite, and open it with one key.

![Secrets: the user filters the scopes by name and opens one scope. The user types a new value for a secret, which BrickBat does not show, and saves the scope as a favourite](docs/screenshots/secrets.gif)

**Guide:** [secrets](docs/guide/secrets.md) · **Do it yourself:** [the CLI commands for secrets](docs/commands/secrets.md)

### One scope in every environment

- Compare one scope in dev, qa and prod on one screen.
- Add or update a secret in some or all of these scopes, in 3 steps: the secret, the scopes, the value.
- Give access in some or all of these scopes, in 3 steps: who gets access, the access level, the scopes.

![One scope in every environment: BrickBat finds analytics.dev.secrets in all the workspaces and shows them on one screen. Then the user gives a group READ access in dev and qa at the same time](docs/screenshots/compare.gif)

**Guide:** [one scope in every environment](docs/guide/every-environment.md) · **Do it yourself:** run [the CLI commands for secrets](docs/commands/secrets.md) one time for each profile

### Tables and their retention

- Browse catalogs and schemas, and find tables by name.
- See and change the retention of Delta tables, for one table or many tables at the same time.

![Tables: the user opens a schema. BrickBat shows its tables and their retention. Then the user changes the retention of all the Delta tables at the same time](docs/screenshots/tables.gif)

**Guide:** [tables and their retention](docs/guide/tables.md) · **Do it yourself:** [the SQL for tables and retention](docs/commands/tables.md)

### One table

- See the basics of a table: its type, owner, columns and the location of its files.
- Turn append-only on or off for a Delta table.
- See the history of a table: its files and size, and each operation on it, for example WRITE, OPTIMIZE and VACUUM.

![One table: the basics of a table. The user turns append-only on, then shows the history, with a filter for the changes to its properties](docs/screenshots/table.gif)

**Guide:** [one table](docs/guide/table.md) · **Do it yourself:** [the SQL for one table](docs/commands/table.md)

### Dropped tables

- Find dropped tables in a catalog or a schema, and recover a table.
- See and change how long Databricks keeps dropped tables, for a catalog or a schema.

![Dropped tables: the dropped tables of a schema. The user recovers one table. Then the user changes the time that Databricks keeps dropped tables from 7 days to 14 days](docs/screenshots/dropped-tables.gif)

**Guide:** [dropped tables](docs/guide/dropped-tables.md) · **Do it yourself:** [the SQL for dropped tables](docs/commands/dropped-tables.md)

## Get started

1. Download [`brickbat.bat`](brickbat.bat).
2. Double-click the file.

BrickBat runs on Windows 10 or 11, from any folder. It works with AWS, Azure and Google Cloud workspaces. If the Databricks CLI is not installed, BrickBat asks to install it.

The [guide](docs/guide/README.md) has screenshots and more information. To do the same tasks without BrickBat, use the [commands and SQL](docs/commands/README.md).

---

Unofficial, and not affiliated with Databricks, Inc. MIT [license](LICENSE).
