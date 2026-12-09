# Dropped tables

Do the steps in [Before you start](README.md#before-you-start) first.

## Show the dropped tables in a schema

```sql
SHOW TABLES DROPPED IN main.sales;
```

## Recover a dropped table

```sql
UNDROP TABLE main.sales.orders;
```

If more dropped tables have the same name, use the `tableId` from `SHOW TABLES DROPPED`:

```sql
UNDROP TABLE WITH ID '<tableId>';
```

## Show how long dropped tables are kept

Use CLI v1.5.0 or newer. SQL cannot show this time.

The time is in hours, so 336 is 14 days. 0 means that `UNDROP` is off. If the schema shows no time, it uses the time of the catalog. If the catalog also shows no time, the time is 7 days.

```
databricks schemas get main.sales -p dev | findstr retention
databricks catalogs get main -p dev | findstr retention
```

## Set how long dropped tables are kept

Use 7 to 30 days. The default is 7 days. For a catalog, use `ALTER CATALOG main`.

```sql
ALTER SCHEMA main.sales SET RETAIN DROPPED TO 14 DAYS;
```
