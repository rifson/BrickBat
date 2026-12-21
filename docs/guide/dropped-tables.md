# Dropped tables

You can recover a dropped table with `UNDROP` for 7 days. A catalog or a schema can set a different time.

## Find dropped tables

In Tables, press **4**. Then type where the table was:

- a catalog, like `main`, to look in all its schemas
- a schema, like `main.sales`
- a schema and a name, like `main.sales.orders`, to show only the tables with `orders` in their name

You can also press **U** in a list of tables, or on a table.

![The dropped tables in a schema](../screenshots/dropped-tables.png)

The list shows each table with its type, when it was dropped and its owner. The table that was dropped last is at the top.

| Key | Action |
| --- | --- |
| **U** | Recover a table. |
| **F** | Filter the list by name. |
| **K** | See or change how long Databricks keeps dropped tables. |
| **R** | Read the list again. |

BrickBat shows only the dropped tables that you can recover. If you own the schema or its catalog, or have MANAGE on the schema, you see all of them. If not, you see only your tables.

## Recover a table

Press **U**, then type the number of the table. The table comes back with its old name. Then press **O** to open it.

BrickBat uses `UNDROP TABLE WITH ID`. Thus, you recover the correct table, also if more tables with that name were dropped.

Primary keys and foreign keys do not come back. Add them again with `ALTER TABLE ... ADD CONSTRAINT`.

## If the name is in use

If a table with that name is there now, press **N**. Then type a new name for the current table at `New table name (blank = back):`. BrickBat renames the current table, and then recovers the dropped table.

Jobs, queries and views that use the name then read the recovered table.

If the rename works but the recovery fails, BrickBat shows **N** again. Press it to give the current table its old name again.

## How long Databricks keeps dropped tables

Press **K** in the list of dropped tables. BrickBat shows the time now, and where it comes from. For example:

```
Now: 14 days, set on the schema main.sales.
```

The time comes from the schema. If the schema has no setting, it comes from the catalog. If the catalog has no setting, the time is 7 days. To show the time, BrickBat needs CLI v1.5.0 or newer.

To change the time, type 7 to 30 days. To turn `UNDROP` off, type 0. Then Databricks deletes the files of dropped tables in 48 hours.

- A setting on a schema overrides the setting on its catalog.
- The new time applies only to tables that you drop after the change.
- The time also applies to dropped volumes. Recover them with `UNDROP VOLUME`.

This function is in Public Preview. If your workspace does not have it, the warehouse shows an error and nothing changes.

## Permissions

- To recover a table, you must own the table or have MANAGE on it. You also need CREATE TABLE on the schema.
- If you own the schema or its catalog, you can recover all its tables.
- To recover an external table, you also need CREATE EXTERNAL TABLE on its external location.
- A materialized view or a streaming table comes back only if its pipeline still exists.
- To set the time on a catalog, you must own the catalog or have MANAGE on it.
- To set the time on a schema, you must own the schema or its catalog, or have MANAGE on one of them.

## Limits

If a catalog has more than 20 schemas, BrickBat asks for part of a schema name first. Each schema needs one SQL statement. BrickBat reads up to 100 dropped tables in each schema. To change these limits, see [Settings](settings.md).

**Do it yourself:** [the SQL for dropped tables](../commands/dropped-tables.md)
