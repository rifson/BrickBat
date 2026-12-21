# One scope in every environment

BrickBat can show one scope in all the workspaces that you are logged in to. Use this to compare the scope in dev, qa and prod.

## Show a scope in every environment

Do one of these steps:

- In the Secrets menu, press **3**. Then type the name of the scope.
- On a scope, press **E**.

BrickBat shows the secrets and the access of the scope in each workspace, on one screen.

![One scope in every environment](../screenshots/compare.png)

The screen has two sets of numbers:

- The scope numbers are at the left.
- The secret numbers are under **Secrets**. A secret has the same number in all environments.

| Key | Action |
| --- | --- |
| **U** | Add or update a secret in some or all of the scopes. |
| **G** | Give or change access in some or all of the scopes. |
| **O** | Open one of the scopes. |
| **R** | Read the scopes again. |

**U** and **G** show only if there are 20 scopes or fewer.

## Environment words

If the scope name has an environment word, BrickBat also looks for the name with the other environment words. For example, `analytics.dev.secrets` also finds `analytics.qa.secrets` and `analytics.prod.secrets`.

Dots, underscores or dashes can be around the word. Thus, `ingest_dev` also finds `ingest_prod`.

To change the environment words, see [Settings](settings.md).

### Secret names with an environment word

A secret name can also have the environment word of its scope. For example, `token_dev` in dev and `token_qa` in qa. These secrets get the same number. The screen shows them as `token_*`. The `*` is the environment word of each scope.

- If you select `token_*` with **U**, BrickBat changes `token_dev` in dev and `token_qa` in qa. In prod, it adds `token_prod`.
- If you type a new name with an environment word, for example `new-dev-key`, BrickBat asks:
  - **Y**: In each scope, change `dev` to the environment word of that scope.
  - **N**: Use `new-dev-key` in all the scopes.

BrickBat leaves out a scope that has no environment word in its name. Secret names without an environment word are the same in all the scopes.

## Several scopes at once

You can change a secret or an access entry in more scopes at the same time. Do this from one scope in every environment, or from a list of 20 scopes or fewer.

### Add or update a secret

Press **U**. BrickBat shows the 3 steps:

1. **The secret.** Type the number of a secret from the list. For a new secret, type its name. A name cannot have spaces. In a list that is not one scope in every environment, type the name.
2. **The scopes.** BrickBat shows the scopes again. Type the numbers of the scopes, with a space between them, for example `1 2 4`. Type **A** for all.
3. **The value.** BrickBat shows if each scope has the secret now: `new secret` or `replaces the value`. Select how to give the value:
   - **T**: Type or paste a value for each scope. BrickBat asks one time for each scope. The scope is above each prompt.
   - **F**: Read one value from a file, for all the scopes.

Then confirm the change. If an answer is not correct, BrickBat tells you why and asks again. Blank goes back.

With **T**, each environment can have its own value. BrickBat does not change Azure Key Vault scopes.

![Add a secret in three environments](../screenshots/scope-set.png)

### Give access

Press **G**. BrickBat shows the 3 steps:

1. **Who gets access.** Type the e-mail of a user, the name of a group, or the application ID of a service principal. To give access to all the users in the workspace, type `users`.
2. **The access level.** Select **R** (READ), **W** (WRITE) or **M** (MANAGE).
3. **The scopes.** Type the numbers of the scopes, or type **A** for all.

BrickBat shows the change in each scope. If they have access in a scope now, BrickBat replaces it. Confirm the change.

To read and change the access in a scope, you must have MANAGE in that scope.

### Example: give api_key a new value in dev, qa and prod

1. On the front page, press **S**, then press **3**.
2. Type the name of the scope.
3. Press **U**, then type the number of `api_key`.
4. Type **A** for all the scopes.
5. Press **T**, confirm, and type the value for each environment.

After the change, BrickBat reads the scopes again. Then you can see the new update times.

**Do it yourself:** run [the CLI commands for secrets](../commands/secrets.md) one time for each profile.
