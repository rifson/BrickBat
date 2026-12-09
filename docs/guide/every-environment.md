# One scope in every environment

BrickBat can show one scope in all the workspaces that you are logged in to. Use this to compare the scope in dev, qa and prod.

## Show a scope in every environment

Do one of these steps:

- In the Secrets menu, press **3**. Then type the name of the scope.
- On a scope, press **E**.

BrickBat shows the keys and the access of the scope in each workspace, on one screen.

![One scope in every environment](../screenshots/compare.png)

Each key has the same number in each environment.

| Key | Action |
| --- | --- |
| **U** | Add or update a key in some or all of the scopes. |
| **G** | Give or change access in some or all of the scopes. |
| **O** | Open one of the scopes. |
| **R** | Read the scopes again. |

**U** and **G** show only if there are 20 scopes or fewer.

## Environment words

If the scope name has an environment word, BrickBat also looks for the name with the other environment words. For example, `analytics.dev.secrets` also finds `analytics.qa.secrets` and `analytics.prod.secrets`.

Dots, underscores or dashes can be around the word. Thus, `ingest_dev` also finds `ingest_prod`.

To change the environment words, see [Settings](settings.md).

## Several scopes at once

You can change a key or an access entry in more scopes at the same time. Do this from one scope in every environment, or from a list of 20 scopes or fewer.

### Add or update a key

1. Press **U**.
2. Type the name of the key. In one scope in every environment, you can also type the number of the key.
3. Type the numbers of the scopes, or type **A** for all.
4. BrickBat shows if each scope has the key now. Select how to give the value:
   - **T**: Type a value for each scope.
   - **F**: Read one value from a file, for all the scopes.
5. Confirm the change.
6. If you selected **T**, type the value for each scope. BrickBat shows the environment above each prompt.

With **T**, each environment can have its own value. BrickBat does not change scopes that Azure Key Vault backs.

![Add a key in three environments](../screenshots/scope-set.png)

### Give access

1. Press **G**.
2. Type the e-mail of the user, the name of the group or the application ID of the service principal.
3. Select the access level: READ, WRITE or MANAGE.
4. Type the numbers of the scopes, or type **A** for all.
5. BrickBat shows the change in each scope. Confirm the change.

To read and change the access, you need MANAGE on each scope.

### Example: give api_key a new value in dev, qa and prod

1. On the front page, press **S**, then press **3**.
2. Type the name of the scope.
3. Press **U**, then type the number of `api_key`.
4. Type **A** for all the scopes.
5. Press **T**, confirm, and type the value for each environment.

After the change, BrickBat reads the scopes again. Then you can see the new update times.

**Do it yourself:** run [the CLI commands for secrets](../commands/secrets.md) one time for each profile.
