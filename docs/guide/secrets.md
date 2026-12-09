# Secrets

On the front page, press **S** to open Secrets.

![The Secrets menu](../screenshots/secrets-menu.png)

| Key | Action |
| --- | --- |
| **1** | Show all the scopes in the workspace. |
| **2** | Find scopes by name. Then press **C** for this workspace, or **A** for all the workspaces that you are logged in to. |
| **3** | Show one scope in every environment. See [One scope in every environment](every-environment.md). |
| **4** | Create a scope. |
| **F** | Open a favourite. This key shows only if you have favourites. |

BrickBat never shows the values of secrets.

## Lists of scopes

To open a scope, press **O**, then type its number. To filter the list by name, press **F**.

![Every scope in the workspace](../screenshots/scope-list.png)

If the list has 20 scopes or fewer, you can also use these keys:

| Key | Action |
| --- | --- |
| **V** | Show the keys and the access of all the scopes. |
| **K** | Find a key in the scopes. |
| **P** | Find the access of one user, group or service principal. |
| **U** | Add or update a key in some or all of the scopes. |
| **G** | Give or change access in some or all of the scopes. |

For **U** and **G**, see [Several scopes at once](every-environment.md#several-scopes-at-once).

**P** finds only direct access. It does not find access that comes from a group.

![A search in every environment, filtered by name](../screenshots/scope-filter.png)

## One scope

A scope shows its keys and who has access.

![One scope](../screenshots/scope.png)

| Key | Action |
| --- | --- |
| **A** | Add a secret, or give a secret a new value. |
| **D** | Delete a secret. |
| **G** | Give or change access. |
| **X** | Remove access. |
| **S** | Save the scope as a favourite. Press **S** again to remove it. |
| **E** | Show this scope in every environment. |
| **Z** | Delete the scope. |
| **R** | Read the scope again. |

To see the keys of a scope, you need READ on it. To see its access, you need MANAGE.

## Add or update a secret

1. On the scope, press **A**.
2. Type the number of the key. For a new key, type its name.
3. Select how to give the value:
   - **T**: Type or paste the value. BrickBat hides it. Use one line only.
   - **F**: Read the value from a file. Use this for values with more lines, for example JSON keys.

After a typed value, BrickBat empties the clipboard. If clipboard history is on, also delete the value in Win+V.

BrickBat sends a file exactly as it is. It warns you if the file is empty or UTF-16. It also warns you if the file starts with a byte-order mark or ends with a line break.

## Give access

1. On the scope, press **G**.
2. Type the number of an access entry, or type a new principal.
3. Select the access level:
   - **R**: READ. Read the secrets and list the keys.
   - **W**: WRITE. READ, and add, update and delete secrets.
   - **M**: MANAGE. WRITE, and change who has access.

A principal is the e-mail of a user, the name of a group or the application ID of a service principal. To give access to all the users in the workspace, type `users`.

## Create a scope

1. In the Secrets menu, press **4**.
2. Type the name of the new scope.
3. On Azure, select the type of scope:
   - **D**: Databricks-backed.
   - **K**: Azure Key Vault-backed. BrickBat opens the page in the workspace, because you can create these scopes only there.
4. Select who has MANAGE at the start: only you (**M**), or all the users in the workspace (**A**).

For a scope that Azure Key Vault backs, add and delete the secrets in the Key Vault. You can give access to the scope in BrickBat.

## Favourites

To save a scope as a favourite, open it and press **S**. To open a favourite, press **F** in the Secrets menu. The menu shows the favourites of the active workspace.

**Do it yourself:** [the CLI commands for secrets](../commands/secrets.md)
