# BrickBat

A menu for the Databricks CLI in the Windows terminal.

![BrickBat demo: searching every environment for a scope, then adding or updating one key in dev, qa and the sandbox at once](docs/screenshots/demo.gif)

## Features

- [Profiles](#profiles)
- [Secrets](#secrets)
- [One scope in every environment](#one-scope-in-every-environment)
- [Tables and their retention](#tables-and-their-retention)
- [One table](#one-table)
- [Dropped tables](#dropped-tables)
- [Get started](#get-started)

### Profiles

- Login status of every profile at a glance
- Log in through the browser, log out, switch or add a profile
- A terminal where every `databricks` command uses the profile you picked

![Profiles: every profile with its login status, switching to qa, then a terminal where every databricks command uses qa](docs/screenshots/profiles.gif)

**Guide:** [profiles](docs/guide/profiles.md) · **Do it yourself:** [the CLI commands for profiles](docs/commands/profiles.md)

### Secrets

- Browse, search, create and delete secret scopes
- Add, update and delete secrets, without ever showing their values
- Grant, change and remove access to a scope
- Favourite scopes, a key press away

![Secrets: every scope in the workspace filtered by name, then one scope opened, a key given a new value typed hidden, and the scope saved as a favourite](docs/screenshots/secrets.gif)

**Guide:** [secrets](docs/guide/secrets.md) · **Do it yourself:** [the CLI commands for secrets](docs/commands/secrets.md)

### One scope in every environment

- See one scope in dev, qa and prod side by side, and update a key in all of them from there
- Update one key or one person's access in several scopes at once, like dev, qa and prod

![One scope in every environment: analytics.dev.secrets looked up in every workspace and shown side by side, then a group given READ in dev and qa at once](docs/screenshots/compare.gif)

**Guide:** [one scope in every environment](docs/guide/every-environment.md) · **Do it yourself:** run [the CLI commands for secrets](docs/commands/secrets.md) one time for each profile

### Tables and their retention

- Browse catalogs and schemas, and search tables by name
- See and change a Delta table's retention, for one table or a whole schema at once

![Tables: browsing to a schema, its tables listed with their retention, then the retention of every Delta table in it changed at once](docs/screenshots/tables.gif)

**Guide:** [tables and their retention](docs/guide/tables.md) · **Do it yourself:** [the SQL for tables and retention](docs/commands/tables.md)

### One table

- See the basics of a table: its type, owner, columns and where its files are
- Make a Delta table append-only, or turn that off again
- A table's history: its files and size, and every action on it, like writes, OPTIMIZE and VACUUM

![One table: its basics, then made append-only, then its history, filtered to the changes to its properties](docs/screenshots/table.gif)

**Guide:** [one table](docs/guide/table.md) · **Do it yourself:** [the SQL for one table](docs/commands/table.md)

### Dropped tables

- Find dropped tables where you think they were, and bring one back
- See and set how long dropped tables are kept, for a catalog or a schema

![Dropped tables: the tables dropped from a schema, one brought back, then the 7 days the schema keeps dropped tables now, changed to 14 days](docs/screenshots/dropped-tables.gif)

**Guide:** [dropped tables](docs/guide/dropped-tables.md) · **Do it yourself:** [the SQL for dropped tables](docs/commands/dropped-tables.md)

## Get started

Download [`brickbat.bat`](brickbat.bat) and double-click it. It runs on Windows 10 or 11 from any folder, works with AWS, Azure and Google Cloud workspaces, and offers to install the Databricks CLI if you don't have it.

Screenshots and details are in the [guide](docs/guide/README.md). To do the same without BrickBat, use the CLI commands and SQL in [Commands and SQL](docs/commands/README.md).

---

Unofficial, and not affiliated with Databricks, Inc. MIT [license](LICENSE).
