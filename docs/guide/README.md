# BrickBat guide

This guide tells you how to use BrickBat. Each page is about one part of BrickBat.

- [Start BrickBat](#start-brickbat)
- [Use the menus](#use-the-menus)
- [Profiles](profiles.md)
- [Secrets](secrets.md)
- [One scope in every environment](every-environment.md)
- [Tables](tables.md)
- [One table](table.md)
- [Dropped tables](dropped-tables.md)
- [Settings and files](settings.md)

To do the same tasks without BrickBat, use the [commands and SQL](../commands/README.md).

## Start BrickBat

1. Download [`brickbat.bat`](../../brickbat.bat).
2. Double-click the file.

BrickBat runs on Windows 10 or 11, from any folder.

- If the Databricks CLI is not installed, BrickBat asks to install it. Press **Y** to install it with winget.
- If you have the old Python CLI, remove it with `pip uninstall databricks-cli`. Then start BrickBat again.
- To log out or to switch profiles, BrickBat needs CLI v0.297 or newer. If your CLI is older, BrickBat shows a warning.

To update the CLI, press **I** on the front page, then press **U**.

## Use the menus

- To select an item, press its key at `Select:`. For example, press **S** for `[S] Secrets`.
- To go back, press **B**.
- If BrickBat asks for text, the prompt tells you what an empty answer does. For example, `(blank = back)`.
- If an answer is not correct, BrickBat tells you why and asks the same question again.
- Some tasks have more steps. BrickBat shows the steps first, then `Step 1 of 3` and so on at each prompt.
