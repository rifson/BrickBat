# Commands and SQL

These pages show the Databricks CLI commands and the SQL that BrickBat uses. Use them to do the same tasks without BrickBat.

- [Before you start](#before-you-start)
- [Profiles](profiles.md)
  - [Show the profiles and their login status](profiles.md#show-the-profiles-and-their-login-status)
  - [Log in](profiles.md#log-in)
  - [Add a profile](profiles.md#add-a-profile)
  - [Log out](profiles.md#log-out)
  - [Delete a profile](profiles.md#delete-a-profile)
  - [Make a profile the default](profiles.md#make-a-profile-the-default)
  - [Use a profile in one terminal only](profiles.md#use-a-profile-in-one-terminal-only)
- [Secrets](secrets.md)
  - [Show the scopes](secrets.md#show-the-scopes)
  - [Find scopes by name](secrets.md#find-scopes-by-name)
  - [Create a scope](secrets.md#create-a-scope)
  - [Delete a scope](secrets.md#delete-a-scope)
  - [Show the keys in a scope](secrets.md#show-the-keys-in-a-scope)
  - [Add or update a secret](secrets.md#add-or-update-a-secret)
  - [Delete a secret](secrets.md#delete-a-secret)
  - [Show the access to a scope](secrets.md#show-the-access-to-a-scope)
  - [Give access to a scope](secrets.md#give-access-to-a-scope)
  - [Remove the access to a scope](secrets.md#remove-the-access-to-a-scope)
- [Tables and their retention](tables.md)
  - [Show the catalogs, schemas and tables](tables.md#show-the-catalogs-schemas-and-tables)
  - [Find tables by name](tables.md#find-tables-by-name)
  - [Show the retention of a table](tables.md#show-the-retention-of-a-table)
  - [Change the retention of a table](tables.md#change-the-retention-of-a-table)
  - [Show the older versions that you can go back to](tables.md#show-the-older-versions-that-you-can-go-back-to)
  - [Read an older version of a table](tables.md#read-an-older-version-of-a-table)
  - [Restore a table to an older version](tables.md#restore-a-table-to-an-older-version)
- [One table](table.md)
  - [Show the basics of a table](table.md#show-the-basics-of-a-table)
  - [Make a table append-only](table.md#make-a-table-append-only)
  - [Show the size and the files of a table](table.md#show-the-size-and-the-files-of-a-table)
  - [Show the history of a table](table.md#show-the-history-of-a-table)
- [Dropped tables](dropped-tables.md)
  - [Show the dropped tables in a schema](dropped-tables.md#show-the-dropped-tables-in-a-schema)
  - [Recover a dropped table](dropped-tables.md#recover-a-dropped-table)
  - [Recover a dropped table by its ID](dropped-tables.md#recover-a-dropped-table-by-its-id)
  - [Show how long dropped tables are kept](dropped-tables.md#show-how-long-dropped-tables-are-kept)
  - [Set how long dropped tables are kept](dropped-tables.md#set-how-long-dropped-tables-are-kept)

## Before you start

Make sure that the Databricks CLI is installed:

```
databricks --version
```

If the command is not found, [install the Databricks CLI](https://docs.databricks.com/aws/en/dev-tools/cli/install).

- `-p dev` runs a command in the workspace of the profile `dev`. Without `-p`, the CLI uses the default profile.
- Run the SQL in the SQL editor of your workspace.
- Replace the example names with your names: the profile `dev`, the scope `analytics.dev.secrets`, the key `api_key`, the group `ml-engineers` and the table `main.sales.orders`.
