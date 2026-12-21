# Profiles

A profile connects BrickBat to one Databricks workspace. Your profiles are in your `.databrickscfg` file.

## The front page

The front page shows the active profile. It also shows all your profiles, and if you are logged in to each one.

![The front page](../screenshots/front-page.png)

| Key | Action |
| --- | --- |
| **S** | Open [Secrets](secrets.md). |
| **D** | Open [Tables](tables.md). |
| **P** | Switch to a different profile. |
| **N** | Add a profile. |
| **T** | Open a terminal for the active profile. |
| **W** | Open the workspace in your browser. |
| **L** | Log in again. |
| **O** | Log out, or delete the profile. |
| **I** | Show the versions, the files and the settings. To update the CLI, press **U** there. |
| **R** | Read the profiles and their login status again. |
| **Q** | Quit BrickBat. |

If you are not logged in, press **L** to log in. Your browser opens for the sign-in.

## Switch profile

Press **P**, then type the number of the profile.

BrickBat also makes this profile the CLI default. Then all `databricks` commands use it. To stop this, see [Settings](settings.md).

![Switch profile](../screenshots/switch-profile.png)

## Add a profile

1. Press **N**.
2. Copy the workspace URL from the address bar of your browser. Then paste it at `Workspace URL (blank = back):`.
3. Type a short name for the profile, for example `dev`, `test` or `prod`. Use letters, digits, `-`, `_` and `.` only.
4. Sign in to Databricks in your browser. Then go back to the BrickBat window.

If BrickBat cannot read the URL or the name, it tells you why and asks again. If the name has spaces, BrickBat changes them to `-`.

BrickBat adds a profile on this computer only. It cannot add Databricks users. Your admins add the users.

![Add a profile](../screenshots/new-profile.png)

## Open a terminal

Press **T**. In this terminal, each `databricks` command uses the active profile. To go back to BrickBat, type `exit`.

![A terminal for the dev profile](../screenshots/terminal.png)

## Log out

Press **O**, then press one of these keys:

- **Y**: Log out. BrickBat keeps the profile.
- **D**: Log out, and delete the profile from your `.databrickscfg` file.

## Good to know

- BrickBat uses only the profile to find the workspace. It ignores `DATABRICKS_HOST`, `DATABRICKS_TOKEN` and the other `DATABRICKS_` variables in Windows.
- **L** logs in with OAuth in your browser. A profile with a personal access token changes to OAuth.
- An account console profile cannot open Secrets or Tables. Switch to a workspace profile first.

**Do it yourself:** [the CLI commands for profiles](../commands/profiles.md)
