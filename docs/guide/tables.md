# Tables

On the front page, press **D** to open Tables.

| Key | Action |
| --- | --- |
| **1** | Browse the catalogs and schemas. |
| **2** | Find tables by name, in one catalog or in all catalogs. |
| **3** | Open a catalog, a schema or a table by its name. |
| **4** | Find dropped tables. See [Dropped tables](dropped-tables.md). |
| **W** | Select the SQL warehouse. |

## Browse

In a list of catalogs or schemas, type the number of an item to open it. To search the list, type part of a name. If only one name matches, BrickBat opens it. To show the full list again, type `*`.

## Open by name

Press **3**, then type all or part of the path:

- `main` opens the schemas of the catalog `main`.
- `main.sales` opens the tables of the schema `main.sales`.
- `main.sales.orders` opens the table.

## Lists of tables

A list shows each table with its type and its two retention settings. Grey values are the defaults.

![The tables in a schema, with their retention](../screenshots/tables-list.png)

| Key | Action |
| --- | --- |
| **O** | Open a table. |
| **F** | Filter the list by name. |
| **R** | Change the retention of some or all of the tables. |
| **V** | Read the retention of the tables that show `?`. Only for 20 tables or fewer. |
| **U** | Show the dropped tables of the schema. Only in the list of a schema. |

A `?` shows that BrickBat did not read the retention yet. This occurs in search results. To read it, press **V** or open the table.

## Retention

A Delta table has two retention settings:

| Setting | Property | Default | What it keeps |
| --- | --- | --- | --- |
| History | `delta.logRetentionDuration` | 30 days | The history, for time travel and `DESCRIBE HISTORY`. |
| Deleted files | `delta.deletedFileRetentionDuration` | 7 days | The files that the table does not use now. After this time, `VACUUM` deletes them. |

Time travel needs the history and the files. Thus, time travel goes back only as far as the shorter setting.

## Change the retention

1. On a table or in a list of tables, press **R**.
2. Type the days for **History** and for **Deleted files**. To keep a value, leave it blank. To use the default again, type **D**.
3. In a list, type the numbers of the tables, or type **A** for all.
4. BrickBat shows the change on each table. Confirm the change.

BrickBat warns you if the deleted files are kept for less than 7 days. It also warns you if the history is shorter than the deleted files.

BrickBat does not change views, materialized views, streaming tables or tables that are not Delta. For a table of a pipeline, set the properties in the pipeline.

## The SQL warehouse

Changes to tables, the history and the dropped tables need a SQL warehouse. Browse and search do not need one.

BrickBat asks for a warehouse the first time. It keeps your choice for each workspace. To select a different warehouse, press **W** in Tables.

If the warehouse is stopped, it starts for the statement. BrickBat waits up to five minutes. You need CAN USE on the warehouse.

**Do it yourself:** [the SQL for tables and retention](../commands/tables.md)
