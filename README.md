# BrickBat

A menu for the Databricks CLI in the Windows terminal.

![BrickBat demo: searching every environment for a scope, then adding or updating one key in dev, qa and the sandbox at once](docs/screenshots/demo.gif)

## Features

- Login status of every profile at a glance
- Log in through the browser, log out, switch or add a profile
- A terminal where every `databricks` command uses the profile you picked
- Browse, search, create and delete secret scopes
- Add, update and delete secrets, without ever showing their values
- Grant, change and remove access to a scope
- Update one key or one person's access in several scopes at once, like dev, qa and prod
- Favourite scopes, a key press away
- See one scope in dev, qa and prod side by side, and update a key in all of them from there
- Browse catalogs and schemas, search tables by name, and see the basics of a table
- See and change a Delta table's retention, for one table or a whole schema at once
- Make a Delta table append-only, or turn that off again
- Find dropped tables where you think they were and bring one back, and set how long they are kept
- A table's history: its files and size, and every action on it, like writes, OPTIMIZE and VACUUM
- Works with AWS, Azure and Google Cloud workspaces

## Get started

Download [`brickbat.bat`](brickbat.bat) and double-click it. It runs on Windows 10 or 11 from any folder, and offers to install the Databricks CLI if you don't have it.

Screenshots and details are in the [guide](docs/GUIDE.md).

---

Unofficial, and not affiliated with Databricks, Inc. MIT [license](LICENSE).
