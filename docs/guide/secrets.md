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

BrickBat never shows the values of secrets. It shows only the secret names. The CLI and the Databricks API call a secret name a *key*.

## Lists of scopes

To open a scope, press **O**, then type its number. To filter the list by name, press **F**.

![Every scope in the workspace](../screenshots/scope-list.png)

If the list has 20 scopes or fewer, you can also use these keys:

| Key | Action |
| --- | --- |
| **V** | Show the secrets and the access of all the scopes. |
| **K** | Find a secret in the scopes. |
| **P** | Find the access of a user, group or service principal. |
| **U** | Add or update a secret in some or all of the scopes. |
| **G** | Give or change access in some or all of the scopes. |

If the list has more than 20 scopes, BrickBat shows: `To see more actions, filter the list to 20 scopes or fewer.`

For **U** and **G**, see [Several scopes at once](every-environment.md#several-scopes-at-once).

**P** finds only direct access. It does not find access that comes from a group.

![A search in every environment, filtered by name](../screenshots/scope-filter.png)

## One scope

A scope shows its secrets and who has access.

![One scope](../screenshots/scope.png)

| Key | Action |
| --- | --- |
| **A** | Add or update a secret. |
| **D** | Delete a secret. |
| **G** | Give or change access. |
| **X** | Remove access. |
| **S** | Save the scope as a favourite. Press **S** again to remove it. |
| **E** | Show this scope in every environment. |
| **Z** | Delete the scope. |
| **R** | Read the scope again. |

To see the secrets of a scope, you must have READ in it. To see its access, you must have MANAGE.

## Add or update a secret

1. On the scope, press **A**.
2. Type the number of a secret. For a new secret, type its name. The prompt is `Secret number or new name (blank = back):`.
3. Select how to give the value:
   - **T**: Type or paste the value. BrickBat does not show it. Use one line only.
   - **F**: Read the value from a file. Use this for a value with line breaks, for example a JSON key file.

A name can have letters, digits, `-`, `_` and `.` only. If the name is not correct, BrickBat tells you why and asks again. If you type a name that is in the list with different capital letters, BrickBat updates that secret.

After a typed value, BrickBat empties the clipboard. If clipboard history is on, delete the value in Win+V too.

BrickBat sends a file as it is. It warns you if the file is empty or UTF-16. It also warns you if the file starts with a byte-order mark or ends with a line break.

## Give access

1. On the scope, press **G**.
2. Type the number of an access entry, or type who gets access. The prompt is `Entry number, or who gets access (blank = back):`.
3. Select the access level:
   - **R**: READ. Read the secrets and list their names.
   - **W**: WRITE. READ, and add, update and delete secrets.
   - **M**: MANAGE. WRITE, and change who has access.

Who gets access is the e-mail of a user, the name of a group or the application ID of a service principal. To give access to all the users in the workspace, type `users`.

If you change your own access to less than MANAGE, BrickBat warns you. It also warns you before you change the only MANAGE entry.

## Create a scope

1. In the Secrets menu, press **4**.
2. Type the name of the new scope.
3. On Azure, select the type of scope:
   - **D**: Databricks scope. BrickBat creates it now.
   - **K**: Azure Key Vault scope. You create it on a workspace page in your browser. BrickBat opens the page.
4. Select who gets MANAGE in the new scope: only you (**M**), or all the users in the workspace (**A**).

A scope name can have letters, digits, `-`, `_`, `.` and `@` only, and 128 characters or fewer.

An Azure Key Vault scope reads its secrets from the Key Vault. Add and delete these secrets in the Azure portal. You can give access to the scope in BrickBat.

## Favourites

To save a scope as a favourite, open it and press **S**. To open a favourite, press **F** in the Secrets menu. The menu shows the favourites of the active workspace.

**Do it yourself:** [the CLI commands for secrets](../commands/secrets.md)
