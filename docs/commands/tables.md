# Tables and their retention

Do the steps in [Before you start](README.md#before-you-start) first.

## Show the catalogs, schemas and tables

```sql
SHOW CATALOGS;
SHOW SCHEMAS IN main;
SHOW TABLES IN main.sales;
```

## Find tables by name

`%` matches any text.

```sql
SELECT table_catalog, table_schema, table_name
FROM system.information_schema.tables
WHERE table_name ILIKE '%orders%';
```

## Show the retention of a table

```sql
SHOW TBLPROPERTIES main.sales.orders;
```

| Property | What it keeps | Default |
| --- | --- | --- |
| `delta.logRetentionDuration` | The history | 30 days |
| `delta.deletedFileRetentionDuration` | The deleted files | 7 days |

If a property is not in the result, the table uses the default.

## Change the retention of a table

Keep the deleted files for 7 days or more.

```sql
ALTER TABLE main.sales.orders SET TBLPROPERTIES (
  'delta.logRetentionDuration' = 'interval 90 days',
  'delta.deletedFileRetentionDuration' = 'interval 14 days'
);
```
