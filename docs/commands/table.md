# One table

Do the steps in [Before you start](README.md#before-you-start) first.

## Show the basics of a table

```sql
DESCRIBE TABLE EXTENDED main.sales.orders;
```

## Make a table append-only

On an append-only table, you can only add rows. To stop append-only, use `'false'`.

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES ('delta.appendOnly' = 'true');
```

## Show the size and the files of a table

```sql
DESCRIBE DETAIL main.sales.orders;
```

## Show the history of a table

```sql
DESCRIBE HISTORY main.sales.orders;
```
