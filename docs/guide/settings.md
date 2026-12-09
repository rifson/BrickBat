# Settings and files

## Settings

The settings are at the top of `brickbat.bat`. To change a setting, open the file in a text editor. Each setting has a comment.

| Setting | Default | What it does |
| --- | --- | --- |
| `SYNC_CLI_DEFAULT` | `1` | With `1`, the profile that you switch to also becomes the CLI default. With `0`, the CLI default does not change. |
| `LOOKUP_LIMIT` | `20` | The maximum number of items in a list for **V**, **U**, **G**, **K** and **P**. Also the maximum number of schemas in one search for dropped tables. At most 50. |
| `ENV_WORDS` | `dev test tst qa uat stg stage staging preprod prod prd` | The [environment words](every-environment.md#environment-words). |
| `HISTORY_LIMIT` | `30` | The number of versions in the history of a table. At most 200. |
| `DROPPED_LIMIT` | `100` | The maximum number of dropped tables that BrickBat reads in each schema. At most 500. |

To turn off the colours, set the environment variable `NO_COLOR=1`.

## Files

BrickBat keeps these files in `%LOCALAPPDATA%\brickbat`:

| File | What it keeps |
| --- | --- |
| `last_profile.txt` | The profile that you used last. |
| `favourites.txt` | Your favourite scopes, one scope on each line. |
| `warehouses.txt` | The SQL warehouse for each workspace. |

BrickBat writes the output of the CLI to `%TEMP%`. This output has names, but never secret values. When you press **Q** to quit, BrickBat deletes these files.
