# Secrets

Do the steps in [Before you start](README.md#before-you-start) first.

## Show the scopes

```
databricks secrets list-scopes -p dev
```

## Find scopes by name

```
databricks secrets list-scopes -p dev | findstr /i analytics
```

## Create a scope

```
databricks secrets create-scope analytics.dev.secrets -p dev
```

## Delete a scope

This also deletes all the secrets in the scope.

```
databricks secrets delete-scope analytics.dev.secrets -p dev
```

## Show the keys in a scope

```
databricks secrets list-secrets analytics.dev.secrets -p dev
```

## Add or update a secret

The CLI asks for the value.

```
databricks secrets put-secret analytics.dev.secrets api_key -p dev
```

## Delete a secret

```
databricks secrets delete-secret analytics.dev.secrets api_key -p dev
```

## Show the access to a scope

```
databricks secrets list-acls analytics.dev.secrets -p dev
```

## Give access to a scope

Use `READ`, `WRITE` or `MANAGE`. If the user or group has access already, remove the access first.

```
databricks secrets put-acl analytics.dev.secrets ml-engineers READ -p dev
```

## Remove the access to a scope

```
databricks secrets delete-acl analytics.dev.secrets ml-engineers -p dev
```
