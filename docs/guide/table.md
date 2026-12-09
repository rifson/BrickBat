# One table

To open a table, select it in a list. You can also press **3** in Tables and type its full name.

![One table](../screenshots/table.png)

The table shows:

- its type, format and owner
- when it was created and last changed
- the location of its files, and its comment
- the number of its columns
- if predictive optimization maintains it
- its retention, and if it is append-only

| Key | Action |
| --- | --- |
| **R** | Change the retention. See [Change the retention](tables.md#change-the-retention). |
| **A** | Turn append-only on or off. |
| **H** | Show the history and the files. |
| **C** | Show the columns. |
| **W** | Open the table in Catalog Explorer. |
| **U** | Show the dropped tables of the schema. |
| **L** | Read the table again. |

The menu shows only the keys that apply to the table. For example, **R** and **A** show only for Delta tables.

## Append-only

On an append-only table, you can only add rows. `UPDATE`, `DELETE` and `MERGE` fail if they change or remove rows. An overwrite of the table also fails. `INSERT`, `OPTIMIZE` and `VACUUM` still work.

To turn append-only on or off, press **A**. BrickBat sets the table property `delta.appendOnly`. **Writes** on the table shows if append-only is on.

## History and files

Press **H**. BrickBat shows the number of files and their size. It also shows the newest versions of the table: when, who, the operation, and its parameters and metrics.

![The history of a table](../screenshots/table-history.png)

| Key | Action |
| --- | --- |
| **V** | Show all the data of one version. |
| **F** | Filter by operation, for example `VACUUM` or `TBLPROPERTIES`. |
| **R** | Read the history again. |

## Permissions

- To change the retention or append-only, you must own the table or have MANAGE on it.
- To read the history, you need SELECT on the table.

**Do it yourself:** [the SQL for one table](../commands/table.md)
