# Profiles

Do the steps in [Before you start](README.md#before-you-start) first.

## Show the profiles and their login status

```
databricks auth profiles
```

## Log in

```
databricks auth login --profile dev
```

## Add a profile

```
databricks auth login --host https://acme-dev.cloud.databricks.com --profile dev
```

## Log out

```
databricks auth logout --profile dev
```

## Delete a profile

This logs out and removes the profile from your `.databrickscfg` file.

```
databricks auth logout --profile dev --delete
```

## Make a profile the default

```
databricks auth switch --profile dev
```

## Use a profile in one terminal only

Command Prompt:

```
set DATABRICKS_CONFIG_PROFILE=dev
```

PowerShell:

```powershell
$env:DATABRICKS_CONFIG_PROFILE = "dev"
```
