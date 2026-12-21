@echo off
setlocal EnableExtensions EnableDelayedExpansion
rem ============================================================================
rem  BrickBat - a menu for the Databricks CLI in the Windows terminal
rem
rem  * Front page with the login status of every profile
rem  * Log in, log out, switch or add a profile
rem  * Secret scopes: list, search, favourites, compare across environments,
rem    edit secrets and manage access
rem  * Tables: browse catalogs and schemas, search tables, see the basics of a
rem    table and its history, change its retention - one table or several at
rem    once - or make it append-only, and set how long dropped tables can be
rem    brought back with UNDROP
rem
rem  Needs Windows 10 or 11. Double-click it or run it from a terminal - it
rem  works from any folder, and offers to install the Databricks CLI if missing.
rem  Set NO_COLOR=1 in Windows if you want it without colours.
rem
rem  Unofficial - not affiliated with or endorsed by Databricks, Inc.
rem  MIT licence, see LICENSE.
rem ============================================================================
set "BB_VERSION=1.2.0"

rem ---- settings ----------------------------------------------------------------
rem  SYNC_CLI_DEFAULT=1 : switching profile here also runs databricks auth switch,
rem                       so plain databricks commands in every terminal follow it
rem  SYNC_CLI_DEFAULT=0 : BrickBat remembers its own profile, CLI default untouched
set "SYNC_CLI_DEFAULT=1"
rem  LOOKUP_LIMIT : looking inside scopes - for a key or for someone's access -
rem                 costs one call per scope, so it is only offered once a list
rem                 shows this many scopes or fewer. Looking for dropped tables in
rem                 a catalog takes one SQL statement per schema, so it looks in
rem                 this many schemas at most. Capped at 50.
set "LOOKUP_LIMIT=20"
if !LOOKUP_LIMIT! gtr 50 set "LOOKUP_LIMIT=50"
if !LOOKUP_LIMIT! lss 1 set "LOOKUP_LIMIT=1"
rem  ENV_WORDS : words that mark the environment inside scope names, like the dev
rem              in analytics.dev.secrets or analytics_dev. To find a scope in the
rem              other environments, that word is swapped for each of these.
set "ENV_WORDS=dev test tst qa uat stg stage staging preprod prod prd"
rem  HISTORY_LIMIT : how many of the newest versions the history of a table shows.
rem                  DESCRIBE HISTORY reads them in one SQL statement. Capped at 200.
set "HISTORY_LIMIT=30"
if !HISTORY_LIMIT! gtr 200 set "HISTORY_LIMIT=200"
if !HISTORY_LIMIT! lss 1 set "HISTORY_LIMIT=1"
rem  DROPPED_LIMIT : how many dropped tables are read per schema when looking for them.
rem                  SHOW TABLES DROPPED reads them in one SQL statement. Capped at 500.
set "DROPPED_LIMIT=100"
if !DROPPED_LIMIT! gtr 500 set "DROPPED_LIMIT=500"
if !DROPPED_LIMIT! lss 1 set "DROPPED_LIMIT=1"

rem ---- the workspace comes from the profile only -------------------------------
rem  BrickBat picks the workspace with -p. The CLI lets DATABRICKS_HOST, DATABRICKS_TOKEN
rem  and the like set in Windows win over -p, so changes would go to that workspace
rem  instead of the one shown. They are cleared for this window only.
set "ENV_AUTH="
for %%v in (HOST TOKEN AUTH_TYPE CLIENT_ID CLIENT_SECRET ACCOUNT_ID WORKSPACE_ID EXPERIMENTAL_IS_UNIFIED_HOST AZURE_RESOURCE_ID USERNAME PASSWORD) do if defined DATABRICKS_%%v (
  set "ENV_AUTH=!ENV_AUTH! DATABRICKS_%%v"
  set "DATABRICKS_%%v="
)

rem ---- console: UTF-8 for the banner and the CLI output, ANSI colours ----------
set "ORIG_CP="
for /f "tokens=2 delims=:." %%c in ('chcp') do set "ORIG_CP=%%c"
if defined ORIG_CP set "ORIG_CP=!ORIG_CP: =!"
chcp 65001 >nul
title BrickBat

for %%v in (c0 cB1 cB2 cB3 cB4 cB5 cB6 cBrand cHead cDim cKey cOk cErr cWarn) do set "%%v="
set "ESC="
if not defined NO_COLOR for /f %%e in ('echo prompt $E ^| cmd') do set "ESC=%%e"
if defined ESC (
  set "c0=!ESC![0m"
  set "cB1=!ESC![38;2;255;128;88m"
  set "cB2=!ESC![38;2;255;104;68m"
  set "cB3=!ESC![38;2;255;80;50m"
  set "cB4=!ESC![38;2;255;54;33m"
  set "cB5=!ESC![38;2;222;44;28m"
  set "cB6=!ESC![38;2;150;36;24m"
  set "cBrand=!ESC![38;2;255;54;33m"
  set "cHead=!ESC![1;97m"
  set "cDim=!ESC![90m"
  set "cKey=!ESC![96m"
  set "cOk=!ESC![92m"
  set "cErr=!ESC![91m"
  set "cWarn=!ESC![93m"
)

rem ---- state and temp files ----------------------------------------------------
set "STATE_DIR=!LOCALAPPDATA!\brickbat"
if not exist "!STATE_DIR!\" mkdir "!STATE_DIR!" >nul 2>&1
set "STATE_FILE=!STATE_DIR!\last_profile.txt"
set "FAV_FILE=!STATE_DIR!\favourites.txt"
set "WH_FILE=!STATE_DIR!\warehouses.txt"
set "TMPBASE=!TEMP!\brickbat_!RANDOM!!RANDOM!"
set "OUTF=!TMPBASE!_out.txt"
set "ERRF=!TMPBASE!_err.txt"
set "NAMEF=!TMPBASE!_names.txt"
set "HITF=!TMPBASE!_hits.txt"
set "SORTF=!TMPBASE!_sort.txt"
set "VISF=!TMPBASE!_vis.txt"
set "FAVTMP=!TMPBASE!_fav.txt"
set "PRINF=!TMPBASE!_prin.txt"
set "REQF=!TMPBASE!_req.json"
set "CMPF=!TMPBASE!_cmp.txt"
set "LSAVEF=!TMPBASE!_list.txt"

rem ---- is the Databricks CLI installed, and is it the new one? -----------------
set "CLI_VER="
set "CLI_TAG="
set "OLD_CLI="
where databricks >nul 2>&1
if errorlevel 1 goto :no_cli
for /f "tokens=*" %%v in ('databricks --version 2^>nul') do if not defined CLI_VER set "CLI_VER=%%v"
if not defined CLI_VER goto :no_cli
if /i "!CLI_VER:~0,8!"=="Version " goto :legacy_cli
set "CLI_VER=!CLI_VER:Databricks CLI =!"
set "CLI_TAG=CLI !CLI_VER!"
for /f "tokens=1,2 delims=v." %%a in ("!CLI_VER!") do (
  if "%%a"=="0" if %%b lss 297 set "OLD_CLI=1"
)

set "DBX_PROFILE="
set "DBX_KIND="
set "SCOPE_ORIGIN="
set "CK_N=0"
set "PF_N=0"
set "NEED_CHECK=1"

rem ============================================================================
rem  FRONT PAGE
rem ============================================================================
:main
if "!NEED_CHECK!"=="1" (
  cls
  call :banner
  echo(
  echo   !cDim!BrickBat reads your profiles and logins.!c0!
  call :check_status
)
cls
call :banner
call :status_panel
echo(
if "!DBX_STATE!"=="IN" goto :main_in
if "!DBX_STATE!"=="OUT" goto :main_out
goto :main_none

:main_in
echo   !cKey![S]!c0! Secrets          !cKey![P]!c0! Switch profile    !cKey![T]!c0! Terminal with this profile
echo   !cKey![D]!c0! Tables           !cKey![N]!c0! New profile       !cKey![W]!c0! Open workspace in browser
echo   !cKey![L]!c0! Log in again     !cKey![O]!c0! Log out           !cKey![I]!c0! Info and update
echo   !cKey![R]!c0! Read again       !cKey![Q]!c0! Quit
echo(
call :menu SDPTLNWOIRQ
if "!MENU_KEY!"=="S" goto :secrets_menu
if "!MENU_KEY!"=="D" goto :tables_menu
if "!MENU_KEY!"=="P" goto :switch_profile
if "!MENU_KEY!"=="T" goto :open_terminal
if "!MENU_KEY!"=="L" goto :do_login
if "!MENU_KEY!"=="N" goto :new_profile
if "!MENU_KEY!"=="W" goto :open_workspace
if "!MENU_KEY!"=="O" goto :do_logout
if "!MENU_KEY!"=="I" goto :info
if "!MENU_KEY!"=="R" goto :refresh
if "!MENU_KEY!"=="Q" goto :quit
goto :main

:main_out
echo   !cKey![L]!c0! Log in to !cHead!!DBX_PROFILE!!c0!. The sign-in page opens in your browser.
echo   !cKey![P]!c0! Switch profile   !cKey![N]!c0! New profile       !cKey![O]!c0! Log out or remove this profile
echo   !cKey![I]!c0! Info and update  !cKey![R]!c0! Read again        !cKey![Q]!c0! Quit
echo(
call :menu LPNOIRQ
if "!MENU_KEY!"=="L" goto :do_login
if "!MENU_KEY!"=="P" goto :switch_profile
if "!MENU_KEY!"=="N" goto :new_profile
if "!MENU_KEY!"=="O" goto :do_logout
if "!MENU_KEY!"=="I" goto :info
if "!MENU_KEY!"=="R" goto :refresh
if "!MENU_KEY!"=="Q" goto :quit
goto :main

:main_none
echo   !cKey![N]!c0! New profile: connect a workspace. The sign-in page opens in your browser.
echo   !cKey![I]!c0! Info and update  !cKey![R]!c0! Read again        !cKey![Q]!c0! Quit
echo(
call :menu NIRQ
if "!MENU_KEY!"=="N" goto :new_profile
if "!MENU_KEY!"=="I" goto :info
if "!MENU_KEY!"=="R" goto :refresh
if "!MENU_KEY!"=="Q" goto :quit
goto :main

:refresh
set "NEED_CHECK=1"
goto :main

rem ============================================================================
rem  PROFILES: switch, log in, new profile, log out
rem ============================================================================
:switch_profile
call :screen "Switch profile"
echo(
for /l %%i in (1,1,!PF_N!) do call :print_profile_row %%i num
echo(
if "!SYNC_CLI_DEFAULT!"=="1" echo   !cDim!The profile that you select also becomes the default for databricks commands without -p.!c0!
call :pick_number !PF_N! "   Profile number (blank = back): "
if not defined PICK goto :main
for %%i in (!PICK!) do set "_newp=!PF_NAME_%%i!"
call :set_active "!_newp!"
set "NEED_CHECK=1"
goto :main

:do_login
if not defined DBX_PROFILE goto :new_profile
call :screen "Log in"
echo(
echo   Profile !cHead!!DBX_PROFILE!!c0!  !cDim!!DBX_HOST!!c0!
echo   Your browser opens now. Sign in there. Then go back to this window.
echo(
databricks auth login --profile "!DBX_PROFILE!"
if errorlevel 1 (
  echo(
  echo   !cErr!The login did not complete. Read the message above.!c0!
  call :pause_any
)
set "NEED_CHECK=1"
goto :main

:new_profile
call :screen "New profile"
echo(
echo   Connect a Databricks workspace. Sign in with your own account in the browser.
echo   !cDim!BrickBat adds a profile on this computer. It cannot add Databricks users.!c0!
echo   !cDim!Your admins add the users.!c0!
echo(
echo   Copy the workspace URL from the address bar of your browser. Then paste it here.
echo   !cDim!For example  https://dbc-a1b2c3d4-e5f6.cloud.databricks.com        AWS!c0!
echo   !cDim!             https://adb-1234567890123456.7.azuredatabricks.net    Azure!c0!
echo   !cDim!             https://1234567890123456.7.gcp.databricks.com         Google Cloud!c0!
echo(
:new_profile_url
set "NEW_HOST="
set /p "NEW_HOST=!c0!   Workspace URL (blank = back): "
if not defined NEW_HOST goto :main
set "NEW_HOST=!NEW_HOST:"=!"
call :trim_var NEW_HOST
if not defined NEW_HOST goto :main
call :normalize_host
if not defined NEW_HOST (
  echo   !cErr!BrickBat cannot read this URL. Copy it from the address bar of your browser.!c0!
  goto :new_profile_url
)
echo   !cDim!BrickBat uses !NEW_HOST!!c0!
echo(
echo   Type a short name for the profile, for example dev, test or prod.
:new_profile_name
set "NEW_NAME="
set /p "NEW_NAME=!c0!   Profile name (blank = back): "
if not defined NEW_NAME goto :main
set "NEW_NAME=!NEW_NAME:"=!"
call :trim_var NEW_NAME
if not defined NEW_NAME goto :main
set "_typed=!NEW_NAME!"
set "NEW_NAME=!NEW_NAME: =-!"
call :bad_chars NEW_NAME ""
if not errorlevel 1 (
  echo   !cErr!A profile name can have letters, digits, - _ and . only. It cannot start with -.!c0!
  goto :new_profile_name
)
call :pf_find "!NEW_NAME!"
if not errorlevel 1 (
  echo   !cWarn!The profile !NEW_NAME! is already on this computer.!c0!
  echo   !cDim!Type a different name. To use !NEW_NAME!, select it with P on the front page.!c0!
  goto :new_profile_name
)
if not "!_typed!"=="!NEW_NAME!" echo   !cDim!A profile name cannot have spaces. BrickBat uses the name !NEW_NAME!.!c0!
echo(
echo   !cDim!Your browser opens now. Sign in there. Then go back to this window.!c0!
echo(
databricks auth login --host "!NEW_HOST!" --profile "!NEW_NAME!"
if errorlevel 1 (
  echo(
  echo   !cErr!The login did not complete. Read the message above.!c0!
  call :pause_any
  set "NEED_CHECK=1"
  goto :main
)
call :set_active "!NEW_NAME!"
set "NEED_CHECK=1"
goto :main

:do_logout
if not defined DBX_PROFILE goto :main
call :screen "Log out"
echo(
echo   Profile !cHead!!DBX_PROFILE!!c0!  !cDim!!DBX_HOST!!c0!
echo(
echo   !cKey![Y]!c0! Log out. BrickBat removes the saved login and keeps the profile.
echo   !cKey![D]!c0! Log out and delete the profile from your .databrickscfg
echo   !cKey![B]!c0! Back
echo(
call :menu YDB
if not defined MENU_KEY goto :main
if "!MENU_KEY!"=="B" goto :main
set "_del="
if "!MENU_KEY!"=="D" set "_del=--delete"
call :dbx auth logout --profile "!DBX_PROFILE!" --auto-approve !_del!
echo(
if "!DBX_RC!"=="0" goto :do_logout_ok
call :show_err
findstr /i /c:"unknown command" "%ERRF%" >nul 2>&1
if not errorlevel 1 echo   !cWarn!Your Databricks CLI is old. Log out works only with v0.297 or newer. Update it under Info.!c0!
call :pause_any
goto :main
:do_logout_ok
for /f "usebackq delims=" %%l in ("%OUTF%") do echo   !cDim!%%l!c0!
echo   !cOk!You are logged out of !DBX_PROFILE!.!c0!
if defined _del (
  echo   !cOk!BrickBat deleted the profile from .databrickscfg.!c0!
  set "DBX_PROFILE="
)
call :pause_any
set "NEED_CHECK=1"
goto :main

:open_terminal
cls
echo(
echo   !cBrand!█ BRICKBAT!c0!  !cDim!·!c0!  !cHead!Terminal for !DBX_PROFILE!!c0!
echo(
echo   All databricks commands in this window use the profile !cHead!!DBX_PROFILE!!c0!  !cDim!!DBX_HOST!!c0!
echo   Type !cHead!exit!c0! to go back to BrickBat.
echo(
echo   !cDim!Examples  databricks current-user me!c0!
echo   !cDim!          databricks clusters list!c0!
echo   !cDim!          databricks secrets list-scopes!c0!
echo(
set "_oldcp=!DATABRICKS_CONFIG_PROFILE!"
set "_oldprompt=!PROMPT!"
set "DATABRICKS_CONFIG_PROFILE=!DBX_PROFILE!"
if defined c0 (set "PROMPT=$E[38;2;255;54;33m[BrickBat:!DBX_PROFILE!]$E[0m $P$G") else (set "PROMPT=[BrickBat:!DBX_PROFILE!] $P$G")
cmd /k
if defined _oldcp (set "DATABRICKS_CONFIG_PROFILE=!_oldcp!") else (set "DATABRICKS_CONFIG_PROFILE=")
if defined _oldprompt (set "PROMPT=!_oldprompt!") else (set "PROMPT=")
set "NEED_CHECK=1"
goto :main

:open_workspace
if defined DBX_HOST start "" "!DBX_HOST!"
goto :main

:info
call :screen "Info"
echo(
set "_cfg=!USERPROFILE!\.databrickscfg"
if defined DATABRICKS_CONFIG_FILE set "_cfg=!DATABRICKS_CONFIG_FILE!"
echo   !cDim!BrickBat          !c0!v!BB_VERSION!
echo   !cDim!Databricks CLI    !c0!!CLI_VER!
echo   !cDim!Profiles file     !c0!!_cfg!
echo   !cDim!Favourites        !c0!!FAV_FILE!
echo   !cDim!SQL warehouses    !c0!!WH_FILE!
echo   !cDim!Settings          !c0!SYNC_CLI_DEFAULT=!SYNC_CLI_DEFAULT!
echo   !cDim!                  !c0!LOOKUP_LIMIT=!LOOKUP_LIMIT!
echo   !cDim!                  !c0!HISTORY_LIMIT=!HISTORY_LIMIT!
echo   !cDim!                  !c0!ENV_WORDS=!ENV_WORDS!
echo   !cDim!                  To change the settings, edit the top of brickbat.bat.!c0!
if not defined DBX_PROFILE goto :info_menu
echo(
echo   !cDim!databricks auth describe --profile !DBX_PROFILE!!c0!
echo(
databricks auth describe --profile "!DBX_PROFILE!"
:info_menu
echo(
echo   !cKey![U]!c0! Update the Databricks CLI with winget     !cKey![B]!c0! Back
echo(
call :menu UB
if "!MENU_KEY!"=="U" goto :update_cli
goto :main

:update_cli
echo(
winget upgrade --id Databricks.DatabricksCLI -e
echo(
echo   !cDim!If winget installed a new version, close this window. Then start BrickBat again.!c0!
echo   !cDim!After a major upgrade, a profile can show Not logged in. To log in again, press L.!c0!
call :pause_any
goto :main

rem ============================================================================
rem  SECRETS
rem ============================================================================
:secrets_menu
if "!DBX_KIND!"=="account" (
  call :screen "Secrets"
  echo(
  echo   !cWarn!!DBX_PROFILE! is an account console profile.!c0! Secret scopes are in workspaces.
  echo   Switch to a workspace profile with P on the front page.
  call :pause_any
  goto :main
)
call :screen "Secrets"
call :load_favs
echo(
echo   !cDim!Secrets are in scopes. The access to a scope applies to all the secrets in it.!c0!
echo(
echo   !cKey![1]!c0! Show all scopes in !cHead!!DBX_PROFILE!!c0!
echo   !cKey![2]!c0! Search scopes by name
echo   !cKey![3]!c0! One scope in every environment: compare it, change a secret or the access
echo   !cKey![4]!c0! Create a new scope in !cHead!!DBX_PROFILE!!c0!
if not "!FAV_N!"=="0" echo   !cKey![F]!c0! Open a favourite
echo   !cKey![B]!c0! Back
echo(
echo   !cDim!FAVOURITES!c0!
if "!FAV_N!"=="0" echo   !cDim!  There are no favourites for !DBX_PROFILE!. To add one, open a scope and press S.!c0!
for /l %%i in (1,1,!FAV_N!) do call :print_fav_row %%i
echo(
echo   !cDim!When a list has !LOOKUP_LIMIT! scopes or fewer, BrickBat shows more actions. With them, you can!c0!
echo   !cDim!find secrets and access, and change many scopes at one time.!c0!
echo(
set "_mk=1234B"
if not "!FAV_N!"=="0" set "_mk=1234FB"
call :menu !_mk!
if "!MENU_KEY!"=="1" goto :show_all
if "!MENU_KEY!"=="2" goto :search_scopes
if "!MENU_KEY!"=="3" goto :compare_scope
if "!MENU_KEY!"=="4" goto :scope_create
if "!MENU_KEY!"=="F" goto :fav_open
goto :main

rem ---- open a favourite of the active workspace - 2 calls, like any scope -----
:fav_open
set "PICK=1"
if not "!FAV_N!"=="1" call :pick_number !FAV_N! "   Favourite number (blank = back): "
if not defined PICK goto :secrets_menu
for %%i in (!PICK!) do (
  set "SCOPE=!FAV_SCOPE_%%i!"
  set "SCOPE_TYPE=!FAV_TYPE_%%i!"
)
set "SP=!DBX_PROFILE!"
set "SCOPE_ORIGIN=menu"
goto :scope_page

rem ---- show all scopes of the active profile - one call ------------------------
:show_all
call :screen "Scopes in !DBX_PROFILE!"
echo(
echo   !cDim!BrickBat reads the scopes.!c0!
call :load_scopes "!DBX_PROFILE!"
if errorlevel 1 (
  echo(
  call :show_err
  call :pause_any
  goto :secrets_menu
)
if "!SC_N!"=="0" (
  echo(
  echo   This workspace has no scopes, or you do not have permission to see them.
  call :pause_any
  goto :secrets_menu
)
set "L_ONE=!DBX_PROFILE!"
set "L_TITLE=Scopes in !DBX_PROFILE!"
set "L_FILTER="
set "L_HOME="
for /l %%i in (1,1,!SC_N!) do (
  set "L_SCOPE_%%i=!SC_NAME_%%i!"
  set "L_TYPE_%%i=!SC_TYPE_%%i!"
)
set "L_N=!SC_N!"
goto :list_show

rem ---- search scope names - one call per environment ---------------------------
:search_scopes
call :screen "Search scopes by name"
echo(
set "Q_SEARCH="
set /p "Q_SEARCH=!c0!   Part of the scope name (blank = back): "
if not defined Q_SEARCH goto :secrets_menu
set "Q_SEARCH=!Q_SEARCH:"=!"
call :trim_var Q_SEARCH
if not defined Q_SEARCH goto :secrets_menu
echo(
echo   !cKey![C]!c0! Search in !DBX_PROFILE! only
echo   !cKey![A]!c0! Search in all the environments where you are logged in
echo   !cKey![B]!c0! Back
echo(
call :menu CAB
if not defined MENU_KEY goto :secrets_menu
if "!MENU_KEY!"=="B" goto :secrets_menu
echo(
echo   !cDim!BrickBat searches the scopes.!c0!
call :load_profiles
set "L_N=0"
set "L_ONE="
set "L_FILTER="
set "L_HOME="
set "L_TITLE=Scopes with !Q_SEARCH! in the name"
if "!MENU_KEY!"=="A" goto :search_all
set "L_ONE=!DBX_PROFILE!"
call :pf_find "!DBX_PROFILE!"
if defined _pf call :list_add_env !_pf!
goto :search_done
:search_all
set "_seen=|"
for /l %%i in (1,1,!PF_N!) do call :list_add_env %%i
:search_done
if not "!L_N!"=="0" goto :search_found
echo(
echo   BrickBat did not find a scope with !Q_SEARCH! in the name.
call :pause_any
goto :secrets_menu
:search_found
if not "!L_N!"=="1" goto :list_show
call :list_get 1
set "SCOPE_ORIGIN=menu"
goto :scope_page

rem ---- a list of scopes: filter it, open one, or look inside a few -------------
:list_show
call :screen "!L_TITLE!"
echo(
call :list_visible
if "!V_N!"=="0" (
  echo   !cDim!No scope in this list has !L_FILTER! in the name.!c0!
) else (
  call :list_print
)
echo(
if defined L_FILTER (
  echo   !cDim!Filter: !L_FILTER!   Shown: !V_N! of !L_N! scopes!c0!
) else (
  echo   !cDim!!L_N! scopes!c0!
)
echo(
if "!V_N!"=="0" goto :list_menu_empty
if !V_N! leq !LOOKUP_LIMIT! goto :list_menu_small
echo   !cKey![O]!c0! Open a scope     !cKey![F]!c0! Filter by name     !cKey![B]!c0! Back
echo   !cDim!To see more actions, filter the list to !LOOKUP_LIMIT! scopes or fewer.!c0!
echo(
call :menu OFB
if "!MENU_KEY!"=="O" goto :list_open
if "!MENU_KEY!"=="F" goto :list_filter
goto :secrets_menu
:list_menu_small
echo   !cKey![O]!c0! Open a scope     !cKey![F]!c0! Filter by name     !cKey![B]!c0! Back
echo   !cKey![V]!c0! Show the secrets and access of these !V_N! scopes
echo   !cKey![U]!c0! Add or update a secret in some or all of these scopes
echo   !cKey![G]!c0! Give or change access in some or all of these scopes
echo   !cKey![K]!c0! Find a secret in these !V_N! scopes
echo   !cKey![P]!c0! Find the access of a user, group or service principal in these !V_N! scopes
echo(
call :menu OFBVUGKP
if "!MENU_KEY!"=="O" goto :list_open
if "!MENU_KEY!"=="F" goto :list_filter
if "!MENU_KEY!"=="V" goto :list_view
if "!MENU_KEY!"=="U" goto :list_set
if "!MENU_KEY!"=="G" goto :list_grant
if "!MENU_KEY!"=="K" goto :lookup_key
if "!MENU_KEY!"=="P" goto :lookup_access
goto :secrets_menu
:list_menu_empty
echo   !cKey![F]!c0! Filter by name     !cKey![B]!c0! Back
echo(
call :menu FB
if "!MENU_KEY!"=="F" goto :list_filter
goto :secrets_menu

:list_open
call :pick_number !L_N! "   Scope number (blank = back): "
if not defined PICK goto :list_show
call :list_get !PICK!
set "SCOPE_ORIGIN=list"
goto :scope_page

:list_filter
echo(
set "_in="
set /p "_in=!c0!   Part of the scope name (blank = show all the scopes): "
if defined _in set "_in=!_in:"=!"
call :trim_var _in
set "L_FILTER=!_in!"
goto :list_show

:list_home
rem Back to where the list is shown: the scope in every environment, or the list of scopes
if "!L_HOME!"=="compare" goto :compare_menu
goto :list_show

:list_after
rem After a change. The scope in every environment is read again, so the change shows
if "!L_HOME!"=="compare" goto :compare_run
goto :list_show

rem ---- the secrets and access of every scope shown - two calls each --------------
:list_view
if !V_N! gtr !LOOKUP_LIMIT! goto :list_show
set "SP_FAV="
call :screen "Secrets and access of !V_N! scopes"
echo(
for /f "usebackq delims=" %%n in ("%VISF%") do call :list_view_one %%n
call :pause_any
goto :list_show

:list_view_one
rem %1 = list entry number. Its environment, then its secrets and access. The L list stays
call :list_get %~1
set "_h="
call :pf_find "!SP!"
if defined _pf for %%i in (!_pf!) do set "_h=!PF_HOST_%%i!"
echo   !cHead!!SP!!c0!  !cDim!!_h!!c0!
call :scope_head %~1 "!SCOPE!" "!SCOPE_TYPE!"
call :load_secrets "!SP!" "!SCOPE!"
call :scope_parts "!SP!" "!SCOPE!"
exit /b 0

rem ---- one secret in the scopes selected - one call each to read, one to save --
:list_set
if !V_N! gtr !LOOKUP_LIMIT! goto :list_home
echo(
echo   Add or update a secret in some or all of these scopes. Do these 3 steps:
echo     1. Type the name of the secret.
echo     2. Select the scopes.
echo     3. Type or paste the value, or read it from a file.
echo(
echo   !cHead!Step 1 of 3: The secret!c0!
rem On the scope in every environment, a number selects a secret from the list
set "_byno="
if "!L_HOME!"=="compare" if not "!CK_N!"=="0" set "_byno=1"
set "_ask=Secret name"
if defined _byno (
  set "_ask=Secret number or new name"
  echo   Type the number of a secret from the list. For a new secret, type its name.
)
echo   !cDim!A name can have letters, digits, - _ and . only.!c0!
rem A wrong answer asks again. Only blank goes back. KEY_ENV = KEY has * for the environment word
:list_set_key
set "KEY="
set "KEY_ENV="
set /p "KEY=!c0!   !_ask! (blank = back): "
if not defined KEY goto :list_home
set "KEY=!KEY:"=!"
call :trim_var KEY
if not defined KEY goto :list_home
if not "!KEY: =!"=="!KEY!" (
  echo   !cErr!A secret name cannot have spaces. Type one secret number or one name.!c0!
  echo   !cErr!You select the scopes in step 2.!c0!
  goto :list_set_key
)
call :bad_chars KEY ""
if not errorlevel 1 (
  echo   !cErr!A secret name can have letters, digits, - _ and . only. It cannot start with -.!c0!
  goto :list_set_key
)
if not defined _byno goto :list_set_name
call :is_index "!KEY!" !CK_N!
if defined PICK (
  for %%i in (!PICK!) do set "KEY=!CK_NAME_%%i!"
  call :has_star KEY
  if not errorlevel 1 set "KEY_ENV=1"
  goto :list_set_scopes
)
rem Only digits, but no such number in the list: more likely a wrong number than a new name
call :only_digits KEY
if errorlevel 1 goto :list_set_name
echo   !cWarn!The list has no secret number !KEY!.!c0! Add a new secret with the name !KEY!?
call :confirm
if not defined CONFIRMED goto :list_set_key
goto :list_set_scopes
:list_set_name
rem On the scope in every environment, a name with the environment word of a scope can
rem change with the scope: token_dev in dev, token_qa in qa
if not "!L_HOME!"=="compare" goto :list_set_scopes
if not defined CMP_PAT goto :list_set_scopes
call :key_env_word
if not defined _kw goto :list_set_scopes
echo(
echo   !cHead!!KEY!!c0! has the environment word !cHead!!_kw!!c0!.
echo   !cKey![Y]!c0! In each scope, change !_kw! to the environment word of that scope: !cHead!!_kp!!c0!
echo   !cKey![N]!c0! Use !cHead!!KEY!!c0! in all the scopes
echo(
call :menu YN
if "!MENU_KEY!"=="Y" (
  set "KEY=!_kp!"
  set "KEY_ENV=1"
)
:list_set_scopes
echo(
echo   !cHead!Step 2 of 3: The scopes for !KEY!!c0!
if defined KEY_ENV echo   In each scope, * is the environment word of that scope.
call :pick_scopes keys
if errorlevel 1 goto :list_home
call :screen "Add or update !KEY! in !T_NS!"
echo(
echo   !cDim!BrickBat reads the secret names in each scope. It makes one call for each scope.!c0!
if defined KEY_ENV echo   !cDim!In each scope, * is the environment word of that scope.!c0!
echo(
for /l %%i in (1,1,!T_N!) do call :list_set_row %%i
if defined _akv call :akv_note
if defined _noenv call :noenv_note
echo(
echo   !cHead!Step 3 of 3: The value!c0!
echo   !cKey![T]!c0! Type or paste a value for each scope. BrickBat asks one time for each scope.
echo   !cKey![F]!c0! Read one value from a file, for all the scopes.
echo   !cKey![B]!c0! Back
echo(
call :menu TFB
if "!MENU_KEY!"=="T" goto :list_set_typed
if "!MENU_KEY!"=="F" goto :list_set_file
goto :list_home
:list_set_typed
set "T_MODE=typed"
goto :list_set_go
:list_set_file
echo(
call :ask_value_file
if errorlevel 1 goto :list_home
set "T_MODE=file"
:list_set_go
echo(
echo   Add or update !cHead!!KEY!!c0! in !T_NS!?
call :confirm
if not defined CONFIRMED goto :list_home
if "!T_MODE!"=="typed" (
  echo(
  call :typed_intro
  echo   !cDim!BrickBat asks one time for each scope. The scope is above each prompt.!c0!
)
set "T_OK=0"
set "T_FAIL="
for /l %%i in (1,1,!T_N!) do call :list_set_one %%i
echo(
rem The name can have * for the environment word, so say "the secret"
if "!T_OK!"=="!T_N!" (
  echo   !cOk!BrickBat saved the secret in !T_NS!.!c0!
) else (
  if "!T_OK!"=="0" (
    echo   !cErr!BrickBat did not save the secret.!c0!
  ) else (
    echo   !cWarn!BrickBat saved the secret in !T_OK! of !T_N! scopes.!c0!
  )
  echo   !cWarn!Not saved in:!T_FAIL!!c0!
)
if "!T_MODE!"=="typed" if not "!T_OK!"=="0" call :clear_clipboard
call :pause_any
goto :list_after

:list_set_row
rem %1 = target number. One call: is the secret in that scope now? -> T_KEY_%1 = the secret
rem name in that scope. Secret names are not case-sensitive, so a secret there keeps its name
call :list_get !T_E_%~1!
set "_ew="
if defined KEY_ENV for %%e in (!T_E_%~1!) do set "_ew=!L_ENV_%%e!"
set "_tk=!KEY!"
if defined _ew (
  call :fill_pat "!KEY!" "!_ew!"
  set "_tk=!_fp!"
)
call :load_secrets "!SP!" "!SCOPE!"
if errorlevel 1 (
  set "_st=!cWarn!cannot read the secrets!c0!"
  set "_st2=!SE_ERR!"
) else (
  call :env_patterns "!_ew!"
  set "_st=!cOk!new secret!c0!"
  for /l %%k in (1,1,!SE_N!) do if /i "!SE_CK_%%k!"=="!KEY!" (
    set "_tk=!SE_NAME_%%k!"
    set "_st=!cWarn!replaces the value!c0!"
  )
)
set "T_KEY_%~1=!_tk!"
if not "!_tk!"=="!KEY!" set "_st=!_tk!: !_st!"
call :plan_row %~1
exit /b 0

:list_set_one
rem %1 = target number. Saves the secret there with its name in that scope - one call
call :list_get !T_E_%~1!
set "_k0=!KEY!"
set "KEY=!T_KEY_%~1!"
echo(
echo   !cHead!!SP!!c0!  !SCOPE!  !KEY!  !cDim!%~1 of !T_N!!c0!
if "!T_MODE!"=="file" (
  set "_rc=0"
  databricks secrets put-secret "!SCOPE!" "!KEY!" -p "!SP!" --log-level error < "!VFILE!" || set "_rc=1"
) else (
  call :put_typed
)
set "KEY=!_k0!"
if "!_rc!"=="0" (
  set /a T_OK+=1
  echo   !cOk!Saved.!c0!
) else (
  set "T_FAIL=!T_FAIL! !SP!:!SCOPE!"
  echo   !cErr!Not saved. Read the message above.!c0!
)
exit /b 0

rem ---- one access level in the scopes selected - one call each to read ---------
:list_grant
if !V_N! gtr !LOOKUP_LIMIT! goto :list_home
echo(
echo   Give the same access in some or all of these scopes. Do these 3 steps:
echo     1. Type who gets access.
echo     2. Select the access level.
echo     3. Select the scopes.
echo   If they have access in a scope now, BrickBat replaces it.
echo(
echo   !cHead!Step 1 of 3: Who gets access!c0!
echo   Type the e-mail of a user, the name of a group, or the application ID of a service principal.
echo   !cDim!To give access to all the users in the workspace, type users.!c0!
rem A wrong answer asks again. Only blank goes back
:list_grant_who
set "PRIN="
set /p "PRIN=!c0!   Who gets access (blank = back): "
if not defined PRIN goto :list_home
set "PRIN=!PRIN:"=!"
call :trim_var PRIN
if not defined PRIN goto :list_home
rem Only digits: more likely a scope number than the name of a group
call :only_digits PRIN
if not errorlevel 1 (
  echo   !cWarn!!PRIN! is a number.!c0! Give access to a group with the name !PRIN!?
  call :confirm
  if not defined CONFIRMED goto :list_grant_who
)
echo(
echo   !cHead!Step 2 of 3: The access level for !PRIN!!c0!
call :perm_menu
if not defined PERM goto :list_home
echo(
echo   !cHead!Step 3 of 3: The scopes for !PRIN!!c0!
call :pick_scopes access
if errorlevel 1 goto :list_home
call :screen "Give !PERM! access in !T_NS!"
echo(
echo   !cDim!Who gets access  !c0!!cHead!!PRIN!!c0!
echo   !cDim!BrickBat reads the access in each scope. It makes one call for each scope.!c0!
echo   !cDim!To read or change the access in a scope, you must have MANAGE in that scope.!c0!
echo(
set "T_GO=0"
for /l %%i in (1,1,!T_N!) do call :list_grant_row %%i
echo(
if "!T_GO!"=="0" (
  echo   There is nothing to change.
  call :pause_any
  goto :list_home
)
set "T_GS=!T_GO! scopes"
if "!T_GO!"=="1" set "T_GS=1 scope"
echo   Give !cHead!!PRIN!!c0! !PERM! access in !T_GS!?
call :confirm
if not defined CONFIRMED goto :list_home
set "T_OK=0"
set "T_FAIL="
set "T_LOST="
for /l %%i in (1,1,!T_N!) do if defined T_DO_%%i call :list_grant_one %%i
echo(
if "!T_OK!"=="!T_GO!" (
  echo   !cOk!BrickBat gave !PRIN! !PERM! access in !T_GS!.!c0!
) else (
  if "!T_OK!"=="0" (
    echo   !cErr!BrickBat did not give the access.!c0!
  ) else (
    echo   !cWarn!BrickBat gave !PRIN! !PERM! access in !T_OK! of !T_GO! scopes.!c0!
  )
  if defined T_FAIL echo   !cWarn!Not changed in:!T_FAIL!!c0!
  if defined T_LOST echo   !cErr!BrickBat removed the old access, but did not give !PERM! access in:!T_LOST!!c0!
)
call :pause_any
goto :list_after

:list_grant_row
rem %1 = target number. One call: what PRIN has there now, and whether it changes
set "T_DO_%~1="
call :list_get !T_E_%~1!
call :load_acls "!SP!" "!SCOPE!"
if errorlevel 1 (
  set "_st=!cWarn!cannot read, no change!c0!"
  set "_st2=!AC_ERR!"
  call :plan_row %~1
  exit /b 0
)
call :acl_state
set "T_CUR_%~1=!_cur!"
if /i "!_cur!"=="!PERM!" (
  set "_st=!cDim!has !PERM! now, no change!c0!"
  call :plan_row %~1
  exit /b 0
)
set "T_DO_%~1=1"
set /a T_GO+=1
if defined _cur (set "_st=!cWarn!replaces !_cur! with !PERM!!c0!") else set "_st=!cOk!new access!c0!"
call :plan_row %~1
call :acl_warn "     "
exit /b 0

:list_grant_one
rem %1 = target number. Gives PRIN PERM there - one call, three when an entry is replaced
call :list_get !T_E_%~1!
set "_cur=!T_CUR_%~1!"
echo(
echo   !cHead!!SP!!c0!  !SCOPE!
call :acl_apply
if "!DBX_RC!"=="0" (
  set /a T_OK+=1
  echo   !cOk!BrickBat gave the access.!c0!
) else (
  call :show_err
  if defined ACL_LOST (set "T_LOST=!T_LOST! !SP!:!SCOPE!") else set "T_FAIL=!T_FAIL! !SP!:!SCOPE!"
)
exit /b 0

:perm_menu
rem Asks for the access level -> PERM = READ, WRITE or MANAGE. Empty PERM = back
echo   !cKey![R]!c0! READ     Read the secrets and list their names
echo   !cKey![W]!c0! WRITE    READ, and add, update and delete secrets
echo   !cKey![M]!c0! MANAGE   WRITE, and change who has access
echo   !cKey![B]!c0! Back
echo(
call :menu RWMB
set "PERM="
if "!MENU_KEY!"=="R" set "PERM=READ"
if "!MENU_KEY!"=="W" set "PERM=WRITE"
if "!MENU_KEY!"=="M" set "PERM=MANAGE"
exit /b 0

:pick_scopes
rem %1 = keys leaves out Azure Key Vault scopes, whose secrets are in the Key Vault.
rem Asks for numbers from the list shown -> T_N and T_E_i, the entry numbers, and T_NS, the
rem count as text: 1 scope or 3 scopes. errorlevel 1 = back
set "_vis= "
set "_ex="
set "_exn=0"
for /f "usebackq delims=" %%n in ("%VISF%") do (
  set "_vis=!_vis!%%n "
  if !_exn! lss 2 set "_ex=!_ex! %%n"
  set /a _exn+=1
)
rem On the scope in every environment, the list is far above. Show it again - no CLI calls
if "!L_HOME!"=="compare" (
  echo(
  call :list_print
  echo(
)
echo   Type the numbers of the scopes, with a space between them. For example:!_ex!
echo   Type A for all the scopes.
:pick_scopes_ask
set "_in="
set /p "_in=!c0!   Scope numbers (blank = back): "
if not defined _in exit /b 1
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in exit /b 1
if /i "!_in!"=="A" set "_in=!_vis!"
rem Only digits, spaces and commas - a for loop would read * and ? as file patterns. The space
rem must be the last character of the options, and eol is a delimiter so no line is skipped
for /f "eol=, delims=0123456789, " %%x in ("!_in!") do (
  echo   !cErr!Type only scope numbers from the list, or A for all.!c0!
  goto :pick_scopes_ask
)
set "T_N=0"
set "_bad="
set "_akv="
set "_noenv="
for %%t in (!_in!) do (
  if "!_vis: %%t =!"=="!_vis!" (set "_bad=!_bad! %%t") else call :pick_scopes_add %%t %1
)
if defined _bad (
  echo   !cErr!These numbers are not in the list:!_bad!!c0!
  goto :pick_scopes_ask
)
if "!T_N!"=="0" (
  if defined _akv call :akv_note
  if defined _noenv call :noenv_note
  goto :pick_scopes_ask
)
set "T_NS=!T_N! scopes"
if "!T_N!"=="1" set "T_NS=1 scope"
exit /b 0

:akv_note
rem _akv = the Azure Key Vault scopes that pick_scopes left out
echo   !cDim!Azure Key Vault scopes, not changed:!_akv!!c0!
echo   !cDim!Add the secrets of these scopes in Azure Key Vault.!c0!
exit /b 0

:noenv_note
rem _noenv = the scopes that pick_scopes left out, because their names have no environment word
echo   !cDim!Scopes without an environment word, not changed:!_noenv!!c0!
exit /b 0

:pick_scopes_add
rem %1 = list entry number, %2 = keys or access. Adds it to T_E_i once
for /l %%i in (1,1,!T_N!) do if "!T_E_%%i!"=="%~1" exit /b 0
if "%~2"=="keys" if /i "!L_TYPE_%~1!"=="AZURE_KEYVAULT" (
  set "_akv=!_akv! %~1"
  exit /b 0
)
rem A secret name with * needs the environment word of the scope
if "%~2"=="keys" if defined KEY_ENV if not defined L_ENV_%~1 (
  set "_noenv=!_noenv! %~1"
  exit /b 0
)
set /a T_N+=1
set "T_E_!T_N!=%~1"
exit /b 0

:plan_row
rem %1 = target number, after list_get. Its list number, environment, scope and _st. _st2 =
rem a second line, for example an error. plan_row clears _st2
set "_num=    !T_E_%~1!"
set "_pp=!SP!"
call :pad _pp 14
set "_nm=!SCOPE!"
call :pad _nm 44
echo  !cKey!!_num:~-4!!c0!  !_pp! !_nm! !_st!
if defined _st2 echo        !cWarn!!_st2!!c0!
set "_st2="
exit /b 0

rem ---- look inside the scopes shown - one call each, never above the limit -----
:lookup_key
echo(
echo   !cDim!BrickBat reads the secret names in the !V_N! scopes. It makes one call for each scope.!c0!
set "Q_SEARCH="
set /p "Q_SEARCH=!c0!   Part of the secret name (blank = back): "
if not defined Q_SEARCH goto :list_show
set "Q_SEARCH=!Q_SEARCH:"=!"
call :trim_var Q_SEARCH
if not defined Q_SEARCH goto :list_show
set "LK_MODE=key"
set "M_WHAT=Secrets with !Q_SEARCH! in the name"
goto :lookup_run

:lookup_access
echo(
echo   Type the e-mail of a user, the name of a group, or the application ID of a service principal.
echo   !cDim!BrickBat reads the access of the !V_N! scopes. It makes one call for each scope.!c0!
echo   !cDim!BrickBat finds only direct entries, not the access that comes from a group.!c0!
echo   !cDim!To read the access of a scope, you must have MANAGE in it.!c0!
set "Q_PRIN="
set /p "Q_PRIN=!c0!   User, group or service principal (blank = back): "
if not defined Q_PRIN goto :list_show
set "Q_PRIN=!Q_PRIN:"=!"
call :trim_var Q_PRIN
if not defined Q_PRIN goto :list_show
set "LK_MODE=acl"
set "M_WHAT=Access of !Q_PRIN!"
goto :lookup_run

:lookup_run
if !V_N! gtr !LOOKUP_LIMIT! goto :list_show
set "M_N=0"
set "LK_DENIED=0"
set "LK_FAILED=0"
set "_done=0"
echo(
if not defined ESC <nul set /p "=   BrickBat reads !V_N! scopes "
for /f "usebackq delims=" %%n in ("%VISF%") do call :lookup_one %%n
if defined ESC (
  echo(
) else (
  echo  done
)
set "M_NOTE="
set "M_NOTE2="
set "_why=You do not have permission to read them."
if "!LK_MODE!"=="acl" set "_why=You do not have MANAGE in them."
if not "!LK_DENIED!"=="0" set "M_NOTE=Scopes not read: !LK_DENIED!. !_why!"
if not "!LK_FAILED!"=="0" set "M_NOTE2=Scopes not read: !LK_FAILED!. The call did not work. Check your connection, then search again."
goto :find_results

rem ---- one scope: secrets, access and actions ----------------------------------
:scope_page
call :sp_screen
echo(
echo   !cDim!BrickBat reads the secrets and the access of !SCOPE! in !SP!.!c0!
call :load_secrets "!SP!" "!SCOPE!"
call :load_acls "!SP!" "!SCOPE!"
:scope_page_show
call :sp_screen
set "SP_FAV="
call :is_fav "!SP_HOST!" "!SCOPE!"
if not errorlevel 1 set "SP_FAV=1"
set "_ty=Databricks"
if /i "!SCOPE_TYPE!"=="AZURE_KEYVAULT" set "_ty=Azure Key Vault. The secrets are in the Key Vault."
set "_favtag="
if defined SP_FAV set "_favtag=  !cWarn!favourite!c0!"
set "_fl=Save as favourite"
if defined SP_FAV set "_fl=Remove from favourites"
call :pad _fl 27
echo(
echo   !cDim!Scope        !c0!!cHead!!SCOPE!!c0!!_favtag!
echo   !cDim!Backend      !c0!!_ty!
echo   !cDim!Environment  !c0!!SP!  !cDim!!SP_HOST!!c0!
echo(
echo   !cHead!SECRETS!c0!  !cDim!names only. BrickBat does not show the values.!c0!
call :print_secrets
echo(
echo   !cHead!ACCESS!c0!  !cDim!for all the secrets in this scope!c0!
call :print_acls
echo(
echo   !cKey![A]!c0! Add or update a secret     !cKey![D]!c0! Delete a secret
echo   !cKey![G]!c0! Give or change access      !cKey![X]!c0! Remove access
echo   !cKey![S]!c0! !_fl!!cKey![E]!c0! This scope in every environment
echo   !cKey![Z]!c0! Delete this scope          !cKey![R]!c0! Read again    !cKey![B]!c0! Back
echo(
call :menu ADGXSEZRB
if "!MENU_KEY!"=="A" goto :secret_put
if "!MENU_KEY!"=="D" goto :secret_delete
if "!MENU_KEY!"=="G" goto :acl_put
if "!MENU_KEY!"=="X" goto :acl_delete
if "!MENU_KEY!"=="S" goto :fav_toggle
if "!MENU_KEY!"=="E" goto :compare_from_scope
if "!MENU_KEY!"=="Z" goto :scope_delete
if "!MENU_KEY!"=="R" goto :scope_page
if "!MENU_KEY!"=="B" goto :scope_back
goto :scope_page_show

:sp_screen
rem The scope page's header names the scope's own environment, which differs from the
rem active profile when the scope was found in another environment
set "SP_HOST="
call :pf_find "!SP!"
if defined _pf for %%i in (!_pf!) do set "SP_HOST=!PF_HOST_%%i!"
set "SCR_PROF=!SP!"
set "SCR_HOST=!SP_HOST!"
call :screen "Scope !SCOPE!"
exit /b 0

:scope_back
if "!SCOPE_ORIGIN!"=="list" goto :list_show
if "!SCOPE_ORIGIN!"=="results" goto :find_results_show
rem A scope opened from the scope in every environment may have changed, so that is read again
if "!SCOPE_ORIGIN!"=="compare" goto :compare_run
goto :secrets_menu

rem ---- save or remove a favourite - no calls, a line in favourites.txt --------
:fav_toggle
if not defined SP_HOST goto :scope_page_show
call :fav_host "!SP_HOST!"
if defined SP_FAV (
  call :fav_remove "!_fh!" "!SCOPE!"
  goto :scope_page_show
)
set "_ft=!SCOPE_TYPE!"
if not defined _ft set "_ft=DATABRICKS"
call :fav_remove "!_fh!" "!SCOPE!"
(>>"%FAV_FILE%" echo(!_fh! !SCOPE! !_ft!) 2>nul
goto :scope_page_show

rem ---- add or update a secret --------------------------------------------------
:secret_put
echo(
if /i "!SCOPE_TYPE!"=="AZURE_KEYVAULT" (
  echo   !cWarn!This scope reads its secrets from Azure Key Vault.!c0!
  echo   Databricks cannot write to the Key Vault. Add or change the secrets in the Azure portal.
  call :pause_any
  goto :scope_page_show
)
if "!SE_N!"=="0" (
  echo   Type the name of the secret.
  set "_ask=Secret name"
) else (
  echo   Type the number of a secret. For a new secret, type its name.
  set "_ask=Secret number or new name"
)
echo   !cDim!A name can have letters, digits, - _ and . only.!c0!
:secret_put_key
set "KEY="
set /p "KEY=!c0!   !_ask! (blank = back): "
if not defined KEY goto :scope_page_show
set "KEY=!KEY:"=!"
call :trim_var KEY
if not defined KEY goto :scope_page_show
if not "!KEY: =!"=="!KEY!" (
  echo   !cErr!A secret name cannot have spaces.!c0!
  goto :secret_put_key
)
call :bad_chars KEY ""
if not errorlevel 1 (
  echo   !cErr!A secret name can have letters, digits, - _ and . only. It cannot start with -.!c0!
  goto :secret_put_key
)
rem A number from the SECRETS list selects that secret
set "PICK="
for /l %%i in (1,1,!SE_N!) do if "!KEY!"=="%%i" set "PICK=%%i"
if defined PICK for %%i in (!PICK!) do set "KEY=!SE_NAME_%%i!"
rem A name in the list with other capital letters is that secret
set "_exists="
for /l %%i in (1,1,!SE_N!) do if /i "!SE_NAME_%%i!"=="!KEY!" set "_exists=%%i"
if defined _exists (
  for %%i in (!_exists!) do set "KEY=!SE_NAME_%%i!"
  echo   !cWarn!BrickBat replaces the value of !KEY!.!c0!
  goto :secret_put_how
)
rem Only digits, and the list has no secret with that number: ask, because a wrong number is
rem more frequent than a new secret with a number as its name
if "!SE_N!"=="0" goto :secret_put_new
call :only_digits KEY
if errorlevel 1 goto :secret_put_new
echo   !cWarn!The list has no secret number !KEY!.!c0! Add a new secret with the name !KEY!?
call :confirm
if not defined CONFIRMED goto :secret_put_key
:secret_put_new
if not defined SE_ERR echo   !cOk!!KEY! is a new secret in this scope.!c0!
:secret_put_how
echo(
echo   !cKey![T]!c0! Type or paste the value. One line only.
echo   !cKey![F]!c0! Read the value from a file. Use this for a value with line breaks.
echo   !cKey![B]!c0! Back
echo(
call :menu TFB
if "!MENU_KEY!"=="T" goto :secret_put_typed
if "!MENU_KEY!"=="F" goto :secret_put_file
goto :scope_page_show

:secret_put_typed
echo(
call :typed_intro
echo(
call :put_typed
set "PUT_CLIP=1"
goto :secret_put_done

:secret_put_file
echo(
call :ask_value_file
if errorlevel 1 goto :scope_page_show
rem || also catches a file that can't be opened, where cmd skips the command and keeps ERRORLEVEL
set "_rc=0"
set "PUT_CLIP="
databricks secrets put-secret "!SCOPE!" "!KEY!" -p "!SP!" --log-level error < "!VFILE!" || set "_rc=1"

:secret_put_done
echo(
if "!_rc!"=="0" (
  echo   !cOk!BrickBat saved !KEY! in !SCOPE! in !SP!.!c0!
) else (
  echo   !cErr!BrickBat did not save the secret. Read the message above.!c0!
)
rem A typed value was likely pasted: empty the clipboard after the result, as for many scopes
if "!_rc!"=="0" if defined PUT_CLIP call :clear_clipboard
call :pause_any
goto :scope_page

rem ---- delete a secret ---------------------------------------------------------
:secret_delete
echo(
if /i "!SCOPE_TYPE!"=="AZURE_KEYVAULT" (
  echo   !cWarn!This scope reads its secrets from Azure Key Vault.!c0!
  echo   Databricks cannot delete these secrets. Delete them in the Azure portal.
  call :pause_any
  goto :scope_page_show
)
if defined SE_ERR (
  echo   !cWarn!BrickBat cannot read the secrets in this scope. Press R to read again.!c0!
  call :pause_any
  goto :scope_page_show
)
if not "!SE_N!"=="0" goto :secret_delete_pick
echo   This scope has no secrets to delete.
call :pause_any
goto :scope_page_show
:secret_delete_pick
call :pick_number !SE_N! "   Secret number to delete (blank = back): "
if not defined PICK goto :scope_page_show
for %%i in (!PICK!) do set "KEY=!SE_NAME_%%i!"
echo(
echo   !cWarn!Jobs and notebooks that read !KEY! fail after you delete it.!c0!
echo   Delete !cHead!!KEY!!c0! from !SCOPE! in !SP!?
call :confirm
if not defined CONFIRMED goto :scope_page_show
call :dbx secrets delete-secret "!SCOPE!" "!KEY!" -p "!SP!"
set "MSG=BrickBat deleted !KEY!."
call :report
goto :scope_page

rem ---- give or change access ---------------------------------------------------
:acl_put
echo(
if defined AC_ERR (
  echo   !cWarn!BrickBat cannot read the access in this scope.!c0!
  echo   To read or change the access, you must have MANAGE in this scope. Press R to read again.
  call :pause_any
  goto :scope_page_show
)
if "!AC_N!"=="0" (
  set "_ask=Who gets access"
) else (
  echo   To change the access level of an entry, type its number. For new access:
  set "_ask=Entry number, or who gets access"
)
echo   Type the e-mail of a user, the name of a group, or the application ID of a service principal.
echo   !cDim!To give access to all the users in the workspace, type users.!c0!
:acl_put_who
set "PRIN="
set /p "PRIN=!c0!   !_ask! (blank = back): "
if not defined PRIN goto :scope_page_show
set "PRIN=!PRIN:"=!"
call :trim_var PRIN
if not defined PRIN goto :scope_page_show
rem A number from the ACCESS list selects that entry. PRIN is compared here, not sent to a
rem call, so ! ^ % in a typed name stay as typed
set "PICK="
for /l %%i in (1,1,!AC_N!) do if "!PRIN!"=="%%i" set "PICK=%%i"
if defined PICK (
  for %%i in (!PICK!) do set "PRIN=!AC_PRIN_%%i!"
  goto :acl_put_perm
)
rem Only digits, and the list has no entry with that number: ask, because a wrong number is
rem more frequent than a group with a number as its name
call :only_digits PRIN
if errorlevel 1 goto :acl_put_perm
if "!AC_N!"=="0" (
  echo   !cWarn!!PRIN! is a number.!c0!
) else (
  echo   !cWarn!The list has no entry number !PRIN!.!c0!
)
echo   Give access to a group with the name !PRIN!?
call :confirm
if not defined CONFIRMED goto :acl_put_who
:acl_put_perm
call :acl_state
echo(
if defined _cur (
  echo   !cHead!!PRIN!!c0! has !_cur! now. Select the new access level.
) else (
  echo   Select the access level for !cHead!!PRIN!!c0!.
)
call :perm_menu
if not defined PERM goto :scope_page_show
echo(
if /i "!_cur!"=="!PERM!" (
  echo   !PRIN! has !PERM! now. There is nothing to change.
  call :pause_any
  goto :scope_page_show
)
if defined _cur echo   !cWarn!!PRIN! has !_cur! now. BrickBat replaces it with !PERM!.!c0!
call :acl_warn ""
echo   Give !cHead!!PRIN!!c0! !PERM! access in !SCOPE!?
call :confirm
if not defined CONFIRMED goto :scope_page_show
call :acl_apply
set "MSG=BrickBat gave !PRIN! !PERM! access in !SCOPE!."
call :report
goto :scope_page

rem ---- remove access -----------------------------------------------------------
:acl_delete
echo(
if defined AC_ERR (
  echo   !cWarn!BrickBat cannot read the access in this scope.!c0!
  echo   To read or change the access, you must have MANAGE in this scope. Press R to read again.
  call :pause_any
  goto :scope_page_show
)
if not "!AC_N!"=="0" goto :acl_delete_pick
echo   This scope has no access entries to remove.
call :pause_any
goto :scope_page_show
:acl_delete_pick
call :pick_number !AC_N! "   Entry number to remove (blank = back): "
if not defined PICK goto :scope_page_show
for %%i in (!PICK!) do (
  set "PRIN=!AC_PRIN_%%i!"
  set "PERM=!AC_PERM_%%i!"
)
set "_mg=0"
for /l %%i in (1,1,!AC_N!) do if "!AC_PERM_%%i!"=="MANAGE" set /a _mg+=1
echo(
if "!PERM!"=="MANAGE" if "!_mg!"=="1" (
  echo   !cWarn!This is the only MANAGE access in this scope.!c0!
  echo   !cWarn!After the change, only a workspace admin can change the access here.!c0!
)
if /i "!PRIN!"=="!DBX_USER!" (
  echo   !cWarn!This is your user.!c0!
  echo   !cWarn!After the change, you have access to this scope only as a workspace admin or from a group.!c0!
)
echo   Remove the !PERM! access of !cHead!!PRIN!!c0! in !SCOPE!?
call :confirm
if not defined CONFIRMED goto :scope_page_show
set "DBX_ARGS=secrets delete-acl "!SCOPE!" "!PRIN!" -p "!SP!""
call :dbx_args
set "MSG=BrickBat removed the access of !PRIN!."
call :report
goto :scope_page

rem ---- delete the scope --------------------------------------------------------
:scope_delete
echo(
if /i "!SCOPE_TYPE!"=="AZURE_KEYVAULT" (
  echo   !cErr!BrickBat deletes the scope !SCOPE! in !SP!.!c0!
  echo   !cDim!The scope is a link to Azure Key Vault. The Key Vault and its secrets stay.!c0!
) else (
  echo   !cErr!BrickBat deletes the scope !SCOPE! in !SP! and all the secrets in it.!c0!
)
echo   !cErr!You cannot undo this.!c0!
set "_c="
set /p "_c=!c0!   To delete it, type the scope name (blank = back): "
if not defined _c goto :scope_page_show
if "!_c!"=="!SCOPE!" goto :scope_delete_go
echo   You typed a different name. BrickBat did not delete the scope.
call :pause_any
goto :scope_page_show
:scope_delete_go
call :dbx secrets delete-scope "!SCOPE!" -p "!SP!"
set "MSG=BrickBat deleted the scope !SCOPE! in !SP!."
call :report
if not "!DBX_RC!"=="0" goto :scope_page
if defined SP_FAV (
  call :fav_host "!SP_HOST!"
  call :fav_remove "!_fh!" "!SCOPE!"
)
goto :secrets_menu

rem ---- create a scope ----------------------------------------------------------
:scope_create
call :screen "Create a scope in !DBX_PROFILE!"
echo(
echo   A scope name can have letters, digits, - _ . and @ only, and 128 characters or fewer.
:scope_create_name
set "NEWSCOPE="
set /p "NEWSCOPE=!c0!   New scope name (blank = back): "
if not defined NEWSCOPE goto :secrets_menu
set "NEWSCOPE=!NEWSCOPE:"=!"
call :trim_var NEWSCOPE
if not defined NEWSCOPE goto :secrets_menu
if not "!NEWSCOPE: =!"=="!NEWSCOPE!" (
  echo   !cErr!A scope name cannot have spaces.!c0!
  goto :scope_create_name
)
call :bad_chars NEWSCOPE "@"
if not errorlevel 1 (
  echo   !cErr!A scope name can have letters, digits, - _ . and @ only. It cannot start with -.!c0!
  goto :scope_create_name
)
set "_akv="
if defined DBX_HOST if not "!DBX_HOST:azuredatabricks=!"=="!DBX_HOST!" set "_akv=1"
if not defined _akv goto :scope_create_manage
echo(
echo   Select the type of scope.
echo   !cKey![D]!c0! Databricks scope. BrickBat creates it now.
echo   !cKey![K]!c0! Azure Key Vault scope. You create it on a workspace page in your browser.
echo   !cKey![B]!c0! Back
echo(
call :menu DKB
if "!MENU_KEY!"=="K" goto :scope_create_akv
if not "!MENU_KEY!"=="D" goto :secrets_menu
:scope_create_manage
echo(
echo   Who gets MANAGE in the new scope?
echo   !cKey![M]!c0! Only you. This is the recommended setting. Give access to others later.
echo   !cKey![A]!c0! All users in the workspace. Use this when the workspace has no access control per user.
echo(
call :menu MA
if not defined MENU_KEY goto :secrets_menu
set "_imp="
if "!MENU_KEY!"=="A" set "_imp=--initial-manage-principal users"
call :dbx secrets create-scope "!NEWSCOPE!" -p "!DBX_PROFILE!" !_imp!
set "MSG=BrickBat created the scope !NEWSCOPE!."
call :report
if not "!DBX_RC!"=="0" goto :secrets_menu
set "SP=!DBX_PROFILE!"
set "SCOPE=!NEWSCOPE!"
set "SCOPE_TYPE=DATABRICKS"
set "SCOPE_ORIGIN=menu"
goto :scope_page
:scope_create_akv
start "" "!DBX_HOST!#secrets/createScope"
echo(
echo   The Create Secret Scope page opens in your browser. Use the name !cHead!!NEWSCOPE!!c0! there.
call :pause_any
goto :secrets_menu

rem ---- results of a lookup -----------------------------------------------------
:find_results
echo(
if not "!M_N!"=="0" goto :find_results_show
echo   No results.
if defined M_NOTE echo   !cDim!!M_NOTE!!c0!
if defined M_NOTE2 echo   !cDim!!M_NOTE2!!c0!
call :pause_any
goto :list_show
:find_results_show
call :screen "Results"
echo(
echo   !cDim!!M_WHAT!!c0!
echo(
for /l %%i in (1,1,!M_N!) do call :print_match %%i
echo(
if defined M_NOTE echo   !cDim!!M_NOTE!!c0!
if defined M_NOTE2 echo   !cDim!!M_NOTE2!!c0!
call :pick_number !M_N! "   Open a result by number (blank = back): "
if not defined PICK goto :list_show
for %%i in (!PICK!) do (
  set "SP=!M_PROF_%%i!"
  set "SCOPE=!M_SCOPE_%%i!"
  set "SCOPE_TYPE=!M_TYPE_%%i!"
)
set "SCOPE_ORIGIN=results"
goto :scope_page

rem ---- one scope in every environment: compare it, then change it in some or all -
:compare_scope
call :screen "One scope in every environment"
echo(
echo   Type the name of the scope. BrickBat finds it in each environment where you are logged in.
echo   The name can have an environment word, for example dev in analytics.dev.secrets.
echo   BrickBat also finds the names with the other environment words, for example qa and prod.
echo(
:compare_scope_name
set "Q_SCOPE="
set /p "Q_SCOPE=!c0!   Scope name (blank = back): "
if not defined Q_SCOPE goto :secrets_menu
set "Q_SCOPE=!Q_SCOPE:"=!"
call :trim_var Q_SCOPE
if not defined Q_SCOPE goto :secrets_menu
if not "!Q_SCOPE: =!"=="!Q_SCOPE!" (
  echo   !cErr!A scope name cannot have spaces.!c0!
  goto :compare_scope_name
)
call :bad_chars Q_SCOPE "@"
if not errorlevel 1 (
  echo   !cErr!A scope name can have letters, digits, - _ . and @ only. It cannot start with -.!c0!
  goto :compare_scope_name
)
set "CMP_BACK=menu"
goto :compare_run

:compare_from_scope
rem A scope opened from this screen is in it already. It may have changed, so read it again
if "!SCOPE_ORIGIN!"=="compare" goto :compare_run
set "Q_SCOPE=!SCOPE!"
set "CMP_BACK=scope"
set "CMP_SP=!SP!"
set "CMP_SCOPE=!SCOPE!"
set "CMP_TYPE=!SCOPE_TYPE!"
set "CMP_ORIGIN=!SCOPE_ORIGIN!"
rem The scopes found replace the list of scopes, which the scope page may go back to
set L_ > "%LSAVEF%" 2>nul
:compare_run
rem Q_SCOPE -> every environment's matching scopes in the L list, their secrets numbered the same
rem in every environment in CK_*, and the screen in CMPF. One call per environment, two per scope
call :scope_variants "!Q_SCOPE!"
set "CMP_PAT=!VAR_PAT!"
call :pat_words
set "CMP_TITLE=!Q_SCOPE!"
if defined VAR_PAT set "CMP_TITLE=!VAR_PAT!"
call :screen "!CMP_TITLE! in every environment"
echo(
echo   !cDim!BrickBat reads your profiles and the scopes.!c0!
call :load_profiles
for /l %%i in (1,1,!CK_N!) do set "_CK_!CK_NAME_%%i!="
set "CK_N=0"
set "L_N=0"
set "L_ONE="
set "L_FILTER="
set "L_HOME=compare"
set "L_TITLE=!CMP_TITLE! in every environment"
set "SP_FAV="
set "_seen=|"
(for /l %%i in (1,1,!PF_N!) do call :compare_env %%i) > "%CMPF%"
call :clear_variants
:compare_menu
call :screen "!CMP_TITLE! in every environment"
echo(
if defined CMP_PAT (
  echo   !cDim!* is one of the environment words: !ENV_WORDS!!c0!
  echo(
)
type "%CMPF%"
if "!L_N!"=="0" (
  echo   BrickBat did not find !CMP_TITLE! in the environments where you are logged in.
  call :pause_any
  goto :compare_back
)
call :list_visible
echo   !cDim!Scope numbers are at the left. Secret numbers are under Secrets.!c0!
echo   !cDim!A secret has the same number in all environments.!c0!
if defined CMP_PAT echo   !cDim!Secret names that are different only in the environment word have the same number.!c0!
echo(
set "_mk=ORB"
if !V_N! leq !LOOKUP_LIMIT! (
  set "_mk=UGORB"
  echo   !cKey![U]!c0! Add or update a secret in some or all of these scopes
  echo   !cKey![G]!c0! Give or change access in some or all of these scopes
)
echo   !cKey![O]!c0! Open a scope     !cKey![R]!c0! Read again     !cKey![B]!c0! Back
echo(
call :menu !_mk!
if "!MENU_KEY!"=="U" goto :list_set
if "!MENU_KEY!"=="G" goto :list_grant
if "!MENU_KEY!"=="O" goto :compare_open
if "!MENU_KEY!"=="R" goto :compare_run
goto :compare_back

:compare_open
set "PICK=1"
if not "!L_N!"=="1" call :pick_number !L_N! "   Scope number (blank = back): "
if not defined PICK goto :compare_menu
call :list_get !PICK!
set "SCOPE_ORIGIN=compare"
goto :scope_page

:compare_back
if not "!CMP_BACK!"=="scope" goto :secrets_menu
rem Back to the scope this screen was opened from, and the list of scopes it came from
for /f "delims==" %%v in ('set L_ 2^>nul') do set "%%v="
for /f "usebackq delims=" %%v in ("%LSAVEF%") do set "%%v"
set "SP=!CMP_SP!"
set "SCOPE=!CMP_SCOPE!"
set "SCOPE_TYPE=!CMP_TYPE!"
set "SCOPE_ORIGIN=!CMP_ORIGIN!"
goto :scope_page

rem ============================================================================
rem  TABLES - browse, search, the basics of a table, and its retention
rem ============================================================================
:tables_menu
if "!DBX_KIND!"=="account" (
  call :screen "Tables"
  echo(
  echo   !cWarn!!DBX_PROFILE! is an account console profile.!c0! Tables are in workspaces.
  echo   Switch to a workspace profile with P on the front page.
  call :pause_any
  goto :main
)
call :screen "Tables"
call :wh_load
echo(
echo   !cDim!The full name of a table is catalog.schema.table. Open a table to see its basics and history.!c0!
echo   !cDim!On the table page, you can change the retention and turn append-only on or off.!c0!
echo   !cDim!The retention sets the days of history and the days that VACUUM keeps the deleted files.!c0!
echo(
echo   !cKey![1]!c0! Browse catalogs and schemas in !cHead!!DBX_PROFILE!!c0!
echo   !cKey![2]!c0! Search tables by name
echo   !cKey![3]!c0! Open a catalog, a schema or a table by name
echo   !cKey![4]!c0! Dropped tables: recover a table, or set how long Databricks keeps dropped tables
echo   !cKey![W]!c0! Select the SQL warehouse for changes and the history
echo   !cKey![B]!c0! Back
echo(
echo   !cDim!SQL WAREHOUSE!c0!
if defined WH_ID (
  echo   !WH_NAME!  !cDim!!WH_ID!!c0!
) else (
  echo   !cDim!  None selected. BrickBat asks you to select one when it must use a warehouse.!c0!
)
echo(
echo   !cDim!BrickBat uses SQL on the warehouse for changes, for the history and for dropped tables.!c0!
echo   !cDim!If the warehouse is stopped, it starts.!c0!
echo(
call :menu 1234WB
if "!MENU_KEY!"=="1" goto :tb_catalogs
if "!MENU_KEY!"=="2" goto :tb_search
if "!MENU_KEY!"=="3" goto :tb_open_name
if "!MENU_KEY!"=="4" goto :ud
if "!MENU_KEY!"=="W" goto :tb_warehouse
goto :main

:tb_warehouse
call :wh_pick
goto :tables_menu

rem ---- browse: catalogs, then schemas, then the tables of one schema - one call each
:tb_catalogs
set "TB_VIA=browse"
call :screen "Catalogs in !DBX_PROFILE!"
echo(
echo   !cDim!BrickBat reads the catalogs.!c0!
call :load_catalogs
if errorlevel 1 (
  echo(
  call :show_err tables
  call :pause_any
  goto :tables_menu
)
if "!CA_N!"=="0" (
  echo(
  echo   This workspace has no catalogs, or you do not have permission to see them.
  call :pause_any
  goto :tables_menu
)
set "CA_FILTER="
call :match_list CA
:tb_cat_show
call :screen "Catalogs in !DBX_PROFILE!"
echo(
for /l %%i in (1,1,!CA_N!) do if defined CA_V_%%i call :catalog_row %%i
call :list_footer CA catalogs
call :pick_or_filter CA "Catalog"
if "!PF_DO!"=="back" goto :tables_menu
if "!PF_DO!"=="show" goto :tb_cat_show
set "TB_CAT=!CA_NAME_%PICK%!"

:tb_schemas
call :screen "Schemas in !TB_CAT!"
echo(
echo   !cDim!BrickBat reads the schemas.!c0!
call :load_schemas "!TB_CAT!"
if errorlevel 1 (
  echo(
  call :show_err tables
  call :pause_any
  goto :tb_up_cat
)
if "!SH_N!"=="0" (
  echo(
  echo   There are no schemas in !TB_CAT!, or you do not have permission to see them.
  call :pause_any
  goto :tb_up_cat
)
set "SH_FILTER="
call :match_list SH
:tb_sch_show
call :screen "Schemas in !TB_CAT!"
echo(
for /l %%i in (1,1,!SH_N!) do if defined SH_V_%%i call :schema_row %%i
call :list_footer SH schemas
call :pick_or_filter SH "Schema"
if "!PF_DO!"=="back" goto :tb_up_cat
if "!PF_DO!"=="show" goto :tb_sch_show
set "TB_SCH=!SH_NAME_%PICK%!"
:tb_tables
call :screen "Tables in !TB_CAT!.!TB_SCH!"
echo(
echo   !cDim!BrickBat reads the tables and their retention.!c0!
call :load_tables "!TB_CAT!" "!TB_SCH!"
if errorlevel 1 (
  echo(
  call :show_err tables
  call :pause_any
  goto :tb_up_sch
)
if "!TL_N!"=="0" (
  echo(
  echo   There are no tables in !TB_CAT!.!TB_SCH!, or you do not have permission to see them.
  call :pause_any
  goto :tb_up_sch
)
set "TL_TITLE=Tables in !TB_CAT!.!TB_SCH!"
set "TL_FILTER="
set "TL_BACK=schemas"
goto :tl_show

rem ---- search table names - one call per catalog -----------------------------------
:tb_search
call :screen "Search tables by name"
echo(
echo   !cDim!BrickBat finds tables, views and other objects from part of the name.!c0!
:tb_search_ask
set "Q_TAB="
set /p "Q_TAB=!c0!   Part of the table name (blank = back): "
if not defined Q_TAB goto :tables_menu
set "Q_TAB=!Q_TAB:"=!"
call :trim_var Q_TAB
if not defined Q_TAB goto :tables_menu
call :bad_chars Q_TAB ""
if errorlevel 1 if "!Q_TAB:.=!"=="!Q_TAB!" goto :tb_search_cat
echo   !cErr!Type only part of the table name, without the catalog and the schema.!c0!
echo   !cErr!Use letters, digits, - and _ only. The text cannot start with -.!c0!
goto :tb_search_ask
:tb_search_cat
rem Unity Catalog keeps names in lower case
for %%c in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do set "Q_TAB=!Q_TAB:%%c=%%c!"
echo(
echo   Type a catalog name to search in that catalog only.
echo   !cDim!To search all the catalogs, BrickBat makes one call for each catalog.!c0!
:tb_search_cat_ask
set "Q_CAT="
set /p "Q_CAT=!c0!   Catalog name (blank = all the catalogs): "
if defined Q_CAT set "Q_CAT=!Q_CAT:"=!"
if defined Q_CAT call :trim_var Q_CAT
if defined Q_CAT (
  set "_ok="
  call :bad_chars Q_CAT ""
  if errorlevel 1 if "!Q_CAT:.=!"=="!Q_CAT!" set "_ok=1"
  if not defined _ok (
    echo   !cErr!Type one catalog name. Use letters, digits, - and _ only.!c0!
    goto :tb_search_cat_ask
  )
  for %%c in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do set "Q_CAT=!Q_CAT:%%c=%%c!"
)
echo(
echo   !cDim!BrickBat searches the tables.!c0!
set "TL_N=0"
set "_tskipis=1"
set "_tk="
if defined Q_CAT goto :tb_search_one
call :load_catalogs
if errorlevel 1 (
  set "_tskipis="
  echo(
  call :show_err tables
  call :pause_any
  goto :tables_menu
)
for /l %%i in (1,1,!CA_N!) do call :tl_add_catalog "!CA_NAME_%%i!"
goto :tb_search_done
:tb_search_one
call :tl_add_catalog "!Q_CAT!"
:tb_search_done
set "_tskipis="
if not "!TL_N!"=="0" goto :tb_search_found
echo(
echo   BrickBat did not find a table with !Q_TAB! in the name.
call :pause_any
goto :tables_menu
:tb_search_found
set "TL_TITLE=Tables with !Q_TAB! in the name"
if defined Q_CAT set "TL_TITLE=Tables in !Q_CAT! with !Q_TAB! in the name"
set "TL_FILTER="
set "TL_BACK=menu"
if not "!TL_N!"=="1" goto :tl_show
set "TP_NAME=!TL_NAME_1!"
set "TP_IDX=1"
set "TP_BACK=menu"
goto :tp

rem ---- open a table by its full name - one call ---------------------------------
:tb_open_name
call :screen "Open by name"
echo(
echo   Type the name of a catalog, a schema or a table. Put a dot between the names.
echo   !cDim!For example  main                a catalog. BrickBat shows its schemas.!c0!
echo   !cDim!             main.sales          a schema. BrickBat shows its tables.!c0!
echo   !cDim!             main.sales.orders   a table. BrickBat opens it.!c0!
echo(
:tb_open_name_ask
set "_in="
set /p "_in=!c0!   Name (blank = back): "
if not defined _in goto :tables_menu
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in goto :tables_menu
if "!_in:~-1!"=="." set "_in=!_in:~0,-1!"
if not defined _in goto :tables_menu
set "_ok="
call :bad_chars _in ""
if errorlevel 1 if "!_in:..=!"=="!_in!" if not "!_in:~0,1!"=="." set "_ok=1"
set "_n1="
set "_n2="
set "_n3="
set "_n4="
if defined _ok for /f "tokens=1-4 delims=." %%a in ("!_in!") do (
  set "_n1=%%a"
  set "_n2=%%b"
  set "_n3=%%c"
  set "_n4=%%d"
)
if defined _n4 set "_ok="
if not defined _n1 set "_ok="
if not defined _ok (
  echo   !cErr!Type one, two or three names with a dot between them, for example main.sales.!c0!
  echo   !cErr!A name can have letters, digits, - and _ only. It cannot start with -.!c0!
  goto :tb_open_name_ask
)
rem Unity Catalog keeps names in lower case
for %%c in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do set "_in=!_in:%%c=%%c!"
for /f "tokens=1-3 delims=." %%a in ("!_in!") do (
  set "_n1=%%a"
  set "_n2=%%b"
  set "_n3=%%c"
)
if defined _n3 (
  set "TP_NAME=!_in!"
  set "TP_IDX="
  set "TP_BACK=name"
  goto :tp
)
set "TB_CAT=!_n1!"
if defined _n2 (
  set "TB_SCH=!_n2!"
  set "TB_VIA=name2"
  goto :tb_tables
)
set "TB_VIA=name"
goto :tb_schemas

rem ---- going up from a schema list or a table list: to the list above it, or back to
rem      the name prompt when the name skipped that list
:tb_up_cat
if "!TB_VIA!"=="name" goto :tb_open_name
goto :tb_cat_show

:tb_up_sch
if "!TB_VIA!"=="name2" goto :tb_open_name
goto :tb_sch_show

rem ---- a list of tables: filter it, open one, or change the retention of several ---
:tl_show
call :screen "!TL_TITLE!"
echo(
call :tl_visible
if "!V_N!"=="0" (
  echo   !cDim!No table in this list has !TL_FILTER! in the name.!c0!
) else (
  echo   !cDim!     Table                                                Type       History       Deleted files!c0!
  for /f "usebackq delims=" %%n in ("%VISF%") do call :tl_row %%n
)
echo(
if defined TL_FILTER (
  echo   !cDim!Filter: !TL_FILTER!   Shown: !V_N! of !TL_N! tables!c0!
) else (
  echo   !cDim!!TL_N! tables!c0!
)
set "_unk="
for /f "usebackq delims=" %%n in ("%VISF%") do if not defined TL_KNOWN_%%n set "_unk=1"
if defined _unk echo   !cDim!? = not read. BrickBat reads it when you open the table or change the retention.!c0!
echo(
if "!V_N!"=="0" goto :tl_menu_empty
echo   !cKey![O]!c0! Open a table     !cKey![F]!c0! Filter by name     !cKey![B]!c0! Back
echo   !cKey![R]!c0! Change the retention of some or all of these tables
set "_mk=OFBR"
if defined _unk if !V_N! leq !LOOKUP_LIMIT! (
  echo   !cKey![V]!c0! Read the retention of these !V_N! tables. BrickBat makes one call for each table.
  set "_mk=!_mk!V"
)
if "!TL_BACK!"=="schemas" (
  echo   !cKey![U]!c0! Dropped tables in !TB_CAT!.!TB_SCH!: recover a table, or set how long Databricks keeps them
  set "_mk=!_mk!U"
)
echo(
call :menu !_mk!
if "!MENU_KEY!"=="U" (
  set "UD_NAME=!TB_CAT!.!TB_SCH!"
  set "UD_BACK=list"
  set "DT_FILTER="
  goto :dt
)
if "!MENU_KEY!"=="O" goto :tl_open
if "!MENU_KEY!"=="F" goto :tl_filter
if "!MENU_KEY!"=="R" goto :tl_ret
if "!MENU_KEY!"=="V" goto :tl_view
goto :tl_back
:tl_menu_empty
echo   !cKey![F]!c0! Filter by name     !cKey![B]!c0! Back
echo(
call :menu FB
if "!MENU_KEY!"=="F" goto :tl_filter
goto :tl_back

:tl_back
if "!TL_BACK!"=="schemas" goto :tb_up_sch
goto :tables_menu

:tl_open
call :pick_number !TL_N! "   Table number (blank = back): "
if not defined PICK goto :tl_show
set "TP_NAME=!TL_NAME_%PICK%!"
set "TP_IDX=!PICK!"
set "TP_BACK=list"
goto :tp

:tl_filter
echo(
set "_in="
set /p "_in=!c0!   Part of the table name (blank = show all the tables): "
if defined _in set "_in=!_in:"=!"
call :trim_var _in
set "TL_FILTER=!_in!"
goto :tl_show

:tl_view
if !V_N! gtr !LOOKUP_LIMIT! goto :tl_show
set "_done=0"
set "_prog=1"
echo(
for /f "usebackq delims=" %%n in ("%VISF%") do call :tl_fill %%n
set "_prog="
goto :tl_show

rem ---- the retention of the tables selected - one ALTER TABLE each, two to set and reset
:tl_ret
echo(
echo   Change the retention of some or all of these tables. Do these 3 steps:
echo     1. Type the days of history.
echo     2. Type the days for deleted files.
echo     3. Select the tables.
echo   BrickBat does not change views, pipeline tables or tables that are not Delta.
echo(
call :ask_retention steps
if errorlevel 1 goto :tl_show
echo(
echo   !cHead!Step 3 of 3: The tables!c0!
call :tl_pick
if errorlevel 1 goto :tl_show
call :wh_ensure
if errorlevel 1 goto :tl_show
call :screen "Change the retention of !T_NS!"
echo(
echo   !cDim!BrickBat reads the tables that it did not read before. It makes one call for each table.!c0!
echo(
set "T_GO=0"
set "_done=0"
for /l %%i in (1,1,!T_N!) do call :tl_ret_row %%i
echo(
if "!T_GO!"=="0" (
  echo   There is nothing to change.
  call :pause_any
  goto :tl_show
)
set "T_GS=!T_GO! tables"
if "!T_GO!"=="1" set "T_GS=1 table"
echo   !cDim!BrickBat runs ALTER TABLE on the SQL warehouse !WH_NAME! for each table.!c0!
echo   !cDim!To change a table, you must be its owner or have MANAGE on it.!c0!
echo   !cDim!If you make the history shorter, you cannot recover the older history.!c0!
echo   Change the retention of !T_GS!?
call :confirm
if not defined CONFIRMED goto :tl_show
set "T_OK=0"
set "T_FAIL="
set "_done=0"
for /l %%i in (1,1,!T_N!) do if defined T_DO_%%i call :tl_ret_one %%i
echo(
if "!T_OK!"=="!T_GO!" (
  echo   !cOk!BrickBat changed the retention of !T_GS!.!c0!
) else (
  if "!T_OK!"=="0" (
    echo   !cErr!BrickBat did not change the retention.!c0!
  ) else (
    echo   !cWarn!BrickBat changed the retention of !T_OK! of !T_GO! tables.!c0!
  )
  echo   !cWarn!Not changed:!T_FAIL!!c0!
)
call :pause_any
goto :tl_show

:tl_ret_row
rem %1 = target number. Reads the table if needed - one call - and shows what changes
set "T_DO_%~1="
set "_e=!T_E_%~1!"
call :tl_fill !_e!
set "_num=    !_e!"
for %%e in (!_e!) do (
  set "_tfn=!TL_NAME_%%e!"
  set "_cl=!TL_LOG_%%e!"
  set "_cd=!TL_DEL_%%e!"
  set "_kn=!TL_KNOWN_%%e!"
)
if not defined _kn (
  echo  !cKey!!_num:~-4!!c0!  !_tfn!  !cWarn!BrickBat could not read it. No change.!c0!
  if defined TI_ERR echo        !cWarn!!TI_ERR!!c0!
  exit /b 0
)
call :tl_alterable !_e!
if errorlevel 1 (
  echo  !cKey!!_num:~-4!!c0!  !_tfn!  !cDim!It is a !_why!. No change.!c0!
  exit /b 0
)
call :ret_plan
if not defined _chg (
  echo  !cKey!!_num:~-4!!c0!  !_tfn!  !cDim!It has this retention now. No change.!c0!
  exit /b 0
)
set "T_DO_%~1=1"
set /a T_GO+=1
echo  !cKey!!_num:~-4!!c0!  !cHead!!_tfn!!c0!
echo         !cDim!history!c0! !_pl!   !cDim!deleted files!c0! !_pd!
call :ret_warn "        "
exit /b 0

:tl_ret_one
rem %1 = target number. Changes it - one or two SQL statements
set "_e=!T_E_%~1!"
for %%e in (!_e!) do (
  set "_tfn=!TL_NAME_%%e!"
  set "_cl=!TL_LOG_%%e!"
  set "_cd=!TL_DEL_%%e!"
)
call :ret_plan
set /a _done+=1
echo(
echo   !cHead!!_tfn!!c0!  !cDim!!_done! of !T_GO!!c0!
call :ret_apply "!_tfn!"
if "!_rc!"=="0" (
  set /a T_OK+=1
  set "TL_LOG_!_e!=!_nl!"
  set "TL_DEL_!_e!=!_nd!"
  echo   !cOk!BrickBat changed the retention.!c0!
) else (
  set "T_FAIL=!T_FAIL! !_tfn!"
  echo   !cErr!!SQL_ERR!!c0!
)
exit /b 0

rem ---- one table: its basics, its retention and actions --------------------------
:tp
call :screen "Table !TP_NAME!"
echo(
echo   !cDim!BrickBat reads !TP_NAME!.!c0!
call :load_table "!TP_NAME!"
if not errorlevel 1 goto :tp_loaded
echo(
call :show_err tables
echo(
echo   !cKey![L]!c0! Read again     !cKey![B]!c0! Back
echo(
call :menu LB
if "!MENU_KEY!"=="L" goto :tp
goto :tp_back
:tp_loaded
if defined TP_IDX call :tl_from_ti !TP_IDX!
:tp_show
call :screen "Table !TI_NAME!"
echo(
set "_fm="
if defined TI_FMT set "_fm=  !cDim!·!c0!  !TI_FMT!"
echo   !cDim!Table        !c0!!cHead!!TI_NAME!!c0!
echo   !cDim!Type         !c0!!TI_TYPE!!_fm!
if defined TI_OWNER echo   !cDim!Owner        !c0!!TI_OWNER!
call :ms_to_date "!TI_CAT!"
set "_by="
if defined TI_CBY set "_by=  !cDim!by !TI_CBY!!c0!"
if defined _date echo   !cDim!Created      !c0!!_date!!_by!
call :ms_to_date "!TI_UAT!"
set "_by="
if defined TI_UBY set "_by=  !cDim!by !TI_UBY!!c0!"
if defined _date echo   !cDim!Updated      !c0!!_date!!_by!
if defined TI_LOC echo   !cDim!Location     !c0!!TI_LOC!
if defined TI_COMMENT echo   !cDim!Comment      !c0!!TI_COMMENT!
if not "!TC_N!"=="0" echo   !cDim!Columns      !c0!!TC_N!  !cDim!C lists them!c0!
if /i "!TI_PO!"=="ENABLE" echo   !cDim!Maintenance  !c0!predictive optimization on  !cDim!Databricks runs VACUUM with the retention below.!c0!
if /i "!TI_PO!"=="DISABLE" echo   !cDim!Maintenance  !c0!predictive optimization off  !cDim!VACUUM runs only when a user starts it.!c0!
echo(
echo   !cHead!RETENTION!c0!
call :can_retain "!TI_TYPE!" "!TI_FMT!"
if errorlevel 1 (
  echo   !cDim!  Only Delta tables have a retention. This is a !_why!.!c0!
  if /i "!TI_TYPE!"=="STREAMING_TABLE" echo   !cDim!  A pipeline manages this table. Set the table properties in the pipeline.!c0!
  if /i "!TI_TYPE!"=="MATERIALIZED_VIEW" echo   !cDim!  A pipeline manages this table. Set the table properties in the pipeline.!c0!
  goto :tp_menu
)
call :ret_cell "!TI_LOG!" 30 10
set "_tag="
if not defined TI_LOG set "_tag=default"
call :pad _tag 9
echo   !cDim!History        !c0!!_cell!!cDim!!_tag!time travel and DESCRIBE HISTORY go back this far!c0!
call :ret_cell "!TI_DEL!" 7 10
set "_tag="
if not defined TI_DEL set "_tag=default"
call :pad _tag 9
echo   !cDim!Deleted files  !c0!!_cell!!cDim!!_tag!VACUUM keeps files that the table does not use this long!c0!
set "_nl=!TI_LOG!"
set "_nd=!TI_DEL!"
call :ret_warn ""
echo   !cDim!Table properties delta.logRetentionDuration and delta.deletedFileRetentionDuration.!c0!
echo(
echo   !cHead!WRITES!c0!
rem Laid out like the retention above: the value, default when the property isn't set, what it means
set "_o=off"
set "_oc="
set "_ad=you can add, change and delete rows"
if /i "!TI_APP!"=="true" (
  set "_o=on"
  set "_oc=!cWarn!"
  set "_ad=you can only add rows. UPDATE and DELETE fail."
)
set "_tag="
if not defined TI_APP set "_tag=default"
call :pad _o 10
call :pad _tag 9
echo   !cDim!Append-only    !c0!!_oc!!_o!!c0!!cDim!!_tag!!_ad!!c0!
echo   !cDim!Table property delta.appendOnly.!c0!
:tp_menu
rem Only the actions that apply: retention and append-only on Delta tables, the history also
rem on pipeline tables. Opened from the dropped tables, B goes back to them, so there is no U
echo(
set "_mk=CWULB"
if "!TP_BACK!"=="dropped" set "_mk=CWLB"
call :can_retain "!TI_TYPE!" "!TI_FMT!"
if errorlevel 1 goto :tp_menu_hist
set "_al=Turn append-only on"
if /i "!TI_APP!"=="true" set "_al=Turn append-only off"
echo   !cKey![R]!c0! Change the retention       !cKey![A]!c0! !_al!
set "_mk=!_mk!RA"
:tp_menu_hist
call :can_history "!TI_TYPE!" "!TI_FMT!"
if errorlevel 1 goto :tp_menu_rest
echo   !cKey![H]!c0! History and files: all the actions on the table
set "_mk=!_mk!H"
:tp_menu_rest
set "_sch="
for /f "tokens=1,2 delims=." %%a in ("!TI_NAME!") do set "_sch=%%a.%%b"
echo   !cKey![C]!c0! Show the columns           !cKey![W]!c0! Open in Catalog Explorer
if not "!TP_BACK!"=="dropped" echo   !cKey![U]!c0! Dropped tables in !_sch!: recover a table, or set how long Databricks keeps them
echo   !cKey![L]!c0! Read again                 !cKey![B]!c0! Back
echo(
call :menu !_mk!
if "!MENU_KEY!"=="R" goto :tp_ret
if "!MENU_KEY!"=="A" goto :tp_app
if "!MENU_KEY!"=="U" goto :tp_undrop
if "!MENU_KEY!"=="H" goto :th
if "!MENU_KEY!"=="C" goto :tp_columns
if "!MENU_KEY!"=="W" goto :tp_explorer
if "!MENU_KEY!"=="L" goto :tp
goto :tp_back

:tp_back
if "!TP_BACK!"=="list" goto :tl_show
if "!TP_BACK!"=="name" goto :tb_open_name
if "!TP_BACK!"=="dropped" goto :dt_show
goto :tables_menu

:tp_columns
call :screen "Columns of !TI_NAME!"
echo(
if "!TC_N!"=="0" echo   !cDim!There are no columns to show.!c0!
for /l %%i in (1,1,!TC_N!) do call :column_row %%i
call :pause_any
goto :tp_show

:tp_explorer
if not defined DBX_HOST goto :tp_show
for /f "tokens=1-3 delims=." %%a in ("!TI_NAME!") do start "" "!DBX_HOST!/explore/data/%%a/%%b/%%c"
goto :tp_show

:tp_ret
echo(
call :can_retain "!TI_TYPE!" "!TI_FMT!"
if errorlevel 1 (
  echo   !cWarn!BrickBat sets the retention only on Delta tables. This is a !_why!.!c0!
  call :pause_any
  goto :tp_show
)
call :ask_retention
if errorlevel 1 goto :tp_show
set "_cl=!TI_LOG!"
set "_cd=!TI_DEL!"
call :ret_plan
if not defined _chg (
  echo(
  echo   !cDim!!TI_NAME! has this retention now. There is nothing to change.!c0!
  call :pause_any
  goto :tp_show
)
call :wh_ensure
if errorlevel 1 goto :tp_show
call :screen "Change the retention of !TI_NAME!"
echo(
echo   !cDim!History        !c0!!_pl!
echo   !cDim!Deleted files  !c0!!_pd!
call :ret_warn ""
echo(
echo   !cDim!BrickBat runs ALTER TABLE on the SQL warehouse !WH_NAME!.!c0!
echo   !cDim!To change the table, you must be its owner or have MANAGE on it.!c0!
echo   !cDim!If you make the history shorter, you cannot recover the older history.!c0!
echo   Change the retention of !cHead!!TI_NAME!!c0!?
call :confirm
if not defined CONFIRMED goto :tp_show
echo(
call :ret_apply "!TI_NAME!"
echo(
if "!_rc!"=="0" (
  echo   !cOk!BrickBat changed the retention of !TI_NAME!.!c0!
) else (
  echo   !cErr!!SQL_ERR!!c0!
  echo   !cDim!BrickBat did not make more changes.!c0!
)
call :pause_any
goto :tp

rem ---- append-only: the table property delta.appendOnly - one ALTER TABLE --------
:tp_app
echo(
call :can_retain "!TI_TYPE!" "!TI_FMT!"
if errorlevel 1 (
  echo   !cWarn!Only Delta tables have append-only. This is a !_why!.!c0!
  call :pause_any
  goto :tp_show
)
call :sql_name "!TI_NAME!"
if errorlevel 1 (
  echo   !cErr!BrickBat cannot change this table. The name must have letters, digits, - and _ only.!c0!
  call :pause_any
  goto :tp_show
)
call :wh_ensure
if errorlevel 1 goto :tp_show
set "_av=true"
set "_aw=on"
if /i "!TI_APP!"=="true" (
  set "_av=false"
  set "_aw=off"
)
call :screen "Append-only for !TI_NAME!"
echo(
if "!_av!"=="true" (
  echo   When append-only is on, you can only add rows to !TI_NAME!.
  echo   !cDim!UPDATE, DELETE and MERGE that change or delete rows fail.!c0!
  echo   !cDim!An overwrite of the table also fails. INSERT, OPTIMIZE and VACUUM continue to work.!c0!
) else (
  echo   When append-only is off, you can change and delete the rows of !TI_NAME! again.
)
echo(
echo   !cDim!BrickBat runs ALTER TABLE on the SQL warehouse !WH_NAME!.!c0!
echo   !cDim!To change the table, you must be its owner or have MANAGE on it.!c0!
echo   Turn append-only !cHead!!_aw!!c0! for !cHead!!TI_NAME!!c0!?
call :confirm
if not defined CONFIRMED goto :tp_show
echo(
set "SQL_STMT=ALTER TABLE !_q! SET TBLPROPERTIES ('delta.appendOnly' = '!_av!')"
set "_rf="
call :sql_run
if errorlevel 1 set "_rf=1"
echo(
if defined _rf (
  echo   !cErr!!SQL_ERR!!c0!
  echo   !cDim!BrickBat did not change the table.!c0!
) else (
  echo   !cOk!Append-only is !_aw! for !TI_NAME!.!c0!
)
call :pause_any
goto :tp

:tp_undrop
for /f "tokens=1,2 delims=." %%a in ("!TI_NAME!") do set "UD_NAME=%%a.%%b"
set "UD_BACK=table"
set "UD_TP=!TI_NAME!"
set "UD_TP_BACK=!TP_BACK!"
set "UD_TP_IDX=!TP_IDX!"
set "DT_FILTER="
goto :dt

rem ---- dropped tables: the ones UNDROP can still bring back in a catalog or a schema - one
rem      SHOW TABLES DROPPED per schema - and how long they are kept - one ALTER CATALOG or
rem      ALTER SCHEMA ... SET RETAIN DROPPED
:ud
call :screen "Dropped tables"
echo(
echo   Type the catalog or the schema where the table was. You can add part of the table name.
echo   BrickBat shows the dropped tables that UNDROP can recover. Select a table to recover it.
echo(
echo   !cDim!For example  main                all the schemas in the catalog main!c0!
echo   !cDim!             main.sales          the schema main.sales!c0!
echo   !cDim!             main.sales.orders   the tables in main.sales with orders in the name!c0!
echo(
:ud_name_ask
set "_in="
set /p "_in=!c0!   Catalog, catalog.schema or catalog.schema.table (blank = back): "
if not defined _in goto :tables_menu
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in goto :tables_menu
if "!_in:~-1!"=="." set "_in=!_in:~0,-1!"
if not defined _in goto :tables_menu
set "_ok="
call :bad_chars _in ""
if errorlevel 1 if "!_in:..=!"=="!_in!" if not "!_in:~0,1!"=="." set "_ok=1"
set "_n4="
if defined _ok for /f "tokens=1-4 delims=." %%a in ("!_in!") do set "_n4=%%d"
if defined _n4 set "_ok="
if not defined _ok (
  echo   !cErr!Type one, two or three names with a dot between them, for example main.sales.!c0!
  echo   !cErr!A name can have letters, digits, - and _ only. It cannot start with -.!c0!
  goto :ud_name_ask
)
rem Unity Catalog keeps names in lower case
for %%c in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do set "_in=!_in:%%c=%%c!"
set "DT_FILTER="
for /f "tokens=1-3 delims=." %%a in ("!_in!") do (
  set "UD_NAME=%%a"
  if not "%%b"=="" set "UD_NAME=%%a.%%b"
  set "DT_FILTER=%%c"
)
set "UD_BACK=name"

:dt
rem UD_NAME = catalog or catalog.schema, UD_BACK = where B goes: list, table or name, and
rem DT_FILTER = part of a table name, to show only those
set "UD_CAT="
set "UD_SCH="
for /f "tokens=1,2 delims=." %%a in ("!UD_NAME!") do (
  set "UD_CAT=%%a"
  set "UD_SCH=%%b"
)
set "DS_FILTER="
set "DT_CHANGED="
call :wh_ensure
if errorlevel 1 goto :dt_back
if defined UD_SCH (
  set "DS_N=1"
  set "DS_1=!UD_SCH!"
  goto :dt_read
)
call :screen "Dropped tables in !UD_NAME!"
echo(
echo   !cDim!BrickBat reads the schemas of !UD_CAT!.!c0!
call :load_schemas "!UD_CAT!"
if errorlevel 1 (
  echo(
  call :show_err tables
  call :pause_any
  goto :dt_back
)
call :dt_schemas
set "DS_ALL=!DS_N!"
if !DS_N! leq !LOOKUP_LIMIT! goto :dt_read
:dt_narrow
call :screen "Dropped tables in !UD_NAME!"
echo(
echo   !UD_CAT! has !DS_ALL! schemas. BrickBat looks in a maximum of !LOOKUP_LIMIT! schemas at a time.
echo   Type part of the schema name to make the list shorter.
echo   !cDim!BrickBat runs one SQL statement for each schema.!c0!
echo   !cDim!LOOKUP_LIMIT at the top of brickbat.bat sets how many.!c0!
echo(
:dt_narrow_ask
set "_in="
set /p "_in=!c0!   Part of the schema name (blank = back): "
if defined _in set "_in=!_in:"=!"
call :trim_var _in
if not defined _in goto :dt_back
call :bad_chars _in ""
if not errorlevel 1 (
  echo   !cErr!Use letters, digits, - and _ only. The text cannot start with -.!c0!
  goto :dt_narrow_ask
)
set "DS_FILTER=!_in!"
call :dt_schemas
if "!DS_N!"=="0" (
  echo   !cErr!No schema in !UD_CAT! has !DS_FILTER! in the name.!c0!
  goto :dt_narrow_ask
)
if !DS_N! gtr !LOOKUP_LIMIT! (
  echo   !cErr!!DS_N! schemas have !DS_FILTER! in the name. Type more of the name.!c0!
  goto :dt_narrow_ask
)

:dt_read
rem One SHOW TABLES DROPPED per schema in DS -> DT_N entries, and DT_O_k = the entry shown as
rem number k: the last one dropped first
call :screen "Dropped tables in !UD_NAME!"
echo(
set "DT_N=0"
set "DT_BAD=0"
set "DT_ERR="
set "DT_MORE=0"
set "_done=0"
if "!DS_N!"=="0" goto :dt_show
if "!DS_N!"=="1" (
  echo   !cDim!BrickBat reads the dropped tables in !UD_CAT!.!DS_1! on the SQL warehouse !WH_NAME!.!c0!
) else (
  echo   !cDim!BrickBat reads the dropped tables in !DS_N! schemas of !UD_CAT!.!c0!
  echo   !cDim!It runs one SQL statement for each schema on the SQL warehouse !WH_NAME!.!c0!
)
for /l %%s in (1,1,!DS_N!) do call :dt_read_schema %%s
call :dt_order

:dt_show
call :screen "Dropped tables in !UD_NAME!"
echo(
set "_shown=0"
if "!DT_N!"=="0" goto :dt_show_foot
if defined UD_SCH (
  echo   !cDim!     Table                                        Type       Dropped, UTC      Owner!c0!
) else (
  echo   !cDim!     Schema.table                                 Type       Dropped, UTC      Owner!c0!
)
for /l %%k in (1,1,!DT_N!) do call :dt_row %%k
:dt_show_foot
echo(
if defined DS_FILTER (
  set "_sn=!DS_N! schemas"
  if "!DS_N!"=="1" set "_sn=1 schema"
  echo   !cDim!In !_sn! of !UD_CAT! with !DS_FILTER! in the name.!c0!
)
if "!DT_N!"=="0" (
  if "!DS_N!"=="0" (
    echo   There are no schemas in !UD_CAT!, or you do not have permission to see them.
  ) else if "!DT_BAD!"=="0" (
    echo   There are no dropped tables in !UD_NAME! that you can recover.
  )
) else if defined DT_FILTER (
  echo   !cDim!Filter: !DT_FILTER!   Shown: !_shown! of !DT_N! dropped tables. The last table dropped is first.!c0!
) else (
  echo   !cDim!!DT_N! dropped tables. The last table dropped is first.!c0!
)
if not "!DT_BAD!"=="0" (
  if "!DT_BAD!"=="!DS_N!" (
    echo   !cErr!!DT_ERR!!c0!
    echo   !cDim!Make sure that the name is correct.!c0!
    echo   !cDim!To see dropped tables, you must have USE CATALOG, USE SCHEMA and CAN USE on the warehouse.!c0!
  ) else (
    echo   !cWarn!BrickBat could not read !DT_BAD! of the !DS_N! schemas. The first error:!c0!
    echo   !cWarn!!DT_ERR!!c0!
  )
)
if !DT_MORE! gtr 0 (
  echo   !cDim!BrickBat reads a maximum of !DROPPED_LIMIT! dropped tables in each schema. There can be more.!c0!
  echo   !cDim!DROPPED_LIMIT at the top of brickbat.bat sets how many.!c0!
)
if not "!DT_BAD!"=="!DS_N!" (
  echo   !cDim!BrickBat shows only the dropped tables that you can recover. These are all of them if you own!c0!
  echo   !cDim!the schema or its catalog, or have MANAGE on the schema. If not, these are only your tables.!c0!
  echo   !cDim!By default, Databricks keeps dropped tables for 7 days. To see or change this, press K.!c0!
)
echo(
set "_mk=KRB"
if not "!DT_N!"=="0" (
  echo   !cKey![U]!c0! Recover a table            !cKey![F]!c0! Filter by name
  set "_mk=UFKRB"
)
echo   !cKey![K]!c0! See or change how long Databricks keeps dropped tables in !UD_NAME!
echo   !cKey![R]!c0! Read again                 !cKey![B]!c0! Back
echo(
call :menu !_mk!
if "!MENU_KEY!"=="U" goto :dt_undrop
if "!MENU_KEY!"=="F" goto :dt_filter
if "!MENU_KEY!"=="K" goto :ud_set
if "!MENU_KEY!"=="R" goto :dt_read
goto :dt_back

:dt_back
rem Back where the dropped tables were opened from. A table list or a table page is read
rem again when a table was brought back or renamed
if "!UD_BACK!"=="name" goto :ud
if "!UD_BACK!"=="list" (
  if defined DT_CHANGED goto :tb_tables
  goto :tl_show
)
if not "!UD_BACK!"=="table" goto :tables_menu
set "TP_BACK=!UD_TP_BACK!"
set "TP_IDX=!UD_TP_IDX!"
if "!TI_NAME!"=="!UD_TP!" if not defined DT_CHANGED goto :tp_show
set "TP_NAME=!UD_TP!"
goto :tp

:dt_filter
echo(
:dt_filter_ask
set "_in="
set /p "_in=!c0!   Part of the table name (blank = show all the tables): "
if defined _in set "_in=!_in:"=!"
call :trim_var _in
if defined _in call :bad_chars _in ""
if defined _in if not errorlevel 1 (
  echo   !cErr!Use letters, digits, . - and _ only. The text cannot start with -.!c0!
  goto :dt_filter_ask
)
set "DT_FILTER=!_in!"
goto :dt_show

rem ---- bring one back: UNDROP ... WITH ID, so the very table picked comes back even when more
rem      tables of that name were dropped
:dt_undrop
call :pick_number !DT_N! "   Number of the table to recover (blank = back): "
if not defined PICK goto :dt_show
set "DU_I=!DT_O_%PICK%!"
set "DU_NAME=!DT_FULL_%DU_I%!"
set "DU_ID=!DT_ID_%DU_I%!"
set "DU_TYPE=!DT_TYPE_%DU_I%!"
if defined DT_DONE_%DU_I% (
  echo   !cDim!BrickBat already recovered !DU_NAME!.!c0!
  call :pause_any
  goto :dt_show
)
call :is_guid "!DU_ID!"
if errorlevel 1 (
  echo   !cErr!BrickBat cannot recover this table. Databricks did not give its table ID.!c0!
  call :pause_any
  goto :dt_show
)
set "DU_SQL=UNDROP TABLE WITH ID '!DU_ID!'"
if /i "!DU_TYPE!"=="MATERIALIZED_VIEW" set "DU_SQL=UNDROP MATERIALIZED VIEW WITH ID '!DU_ID!'"
call :screen "Recover !DU_NAME!"
echo(
echo   !cDim!Table        !c0!!cHead!!DU_NAME!!c0!
call :dt_type "!DU_TYPE!"
echo   !cDim!Type         !c0!!_ty!
call :dt_when "!DT_AT_%DU_I%!"
if defined _when echo   !cDim!Dropped      !c0!!_when! UTC
call :dt_when "!DT_CA_%DU_I%!"
set "_by="
if defined DT_CB_%DU_I% set "_by=  !cDim!by !DT_CB_%DU_I%!!c0!"
if defined _when echo   !cDim!Created      !c0!!_when! UTC!_by!
if defined DT_OWN_%DU_I% echo   !cDim!Owner        !c0!!DT_OWN_%DU_I%!
if defined DT_CMT_%DU_I% echo   !cDim!Comment      !c0!!DT_CMT_%DU_I%!
echo   !cDim!Id           !c0!!DU_ID!
echo(
echo   The recovered table has its old name, !DU_NAME!.
echo   !cDim!UNDROP does not recover primary keys and foreign keys.!c0!
echo   !cDim!To add them again, use ALTER TABLE ... ADD CONSTRAINT.!c0!
if /i "!DU_TYPE!"=="EXTERNAL" echo   !cDim!For an external table, you must also have CREATE EXTERNAL TABLE on its external location.!c0!
set "_pl="
if /i "!DU_TYPE!"=="MATERIALIZED_VIEW" set "_pl=1"
if /i "!DU_TYPE!"=="STREAMING_TABLE" set "_pl=1"
if defined _pl (
  echo   !cDim!UNDROP can recover a materialized view or a streaming table only if a pipeline created it,!c0!
  echo   !cDim!and the pipeline still exists. It cannot recover them if Databricks SQL created them.!c0!
)
echo(
echo   !cDim!BrickBat runs this statement on the SQL warehouse !WH_NAME!:!c0!
echo   !cDim!  !DU_SQL!!c0!
echo   !cDim!To recover the table, you must own the schema or its catalog.!c0!
echo   !cDim!Or, you must own the table or have MANAGE on it, and have CREATE TABLE on the schema.!c0!
echo   Recover !cHead!!DU_NAME!!c0!?
call :confirm
if not defined CONFIRMED goto :dt_show
echo(
set "SQL_STMT=!DU_SQL!"
call :sql_run
if errorlevel 1 goto :dt_undrop_failed
set "DT_DONE_!DU_I!=1"
set "DT_CHANGED=1"
echo(
echo   !cOk!BrickBat recovered !DU_NAME!.!c0!
goto :dt_undrop_done

:dt_undrop_failed
echo(
echo   !cErr!!SQL_ERR!!c0!
rem A table of that name is there now: TABLE_ALREADY_EXISTS.UNDROP_TABLE_ALREADY_EXISTS
set "_ae="
if defined SQL_ERR if not "!SQL_ERR:ALREADY_EXISTS=!"=="!SQL_ERR!" set "_ae=1"
if defined SQL_ERR if not "!SQL_ERR:already exists=!"=="!SQL_ERR!" set "_ae=1"
if not defined _ae (
  echo   !cDim!BrickBat did not recover the table.!c0!
  call :pause_any
  goto :dt_show
)
echo(
echo   A different table has the name !DU_NAME! now.
echo   To recover the dropped table, first give a new name to the table that is there now.
echo(
echo   !cKey![N]!c0! Rename the table that is there now, then recover the dropped table
echo   !cKey![B]!c0! Back
echo(
call :menu NB
if "!MENU_KEY!"=="N" goto :dt_rename
goto :dt_show

:dt_rename
for /f "tokens=1-3 delims=." %%a in ("!DU_NAME!") do (
  set "DR_CAT=%%a"
  set "DR_SCH=%%b"
  set "DR_OLD=%%c"
)
echo(
echo   Type a new name for the table that is there now, in !DR_CAT!.!DR_SCH!.
:dt_rename_ask
set "_in="
set /p "_in=!c0!   New table name (blank = back): "
if not defined _in goto :dt_show
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in goto :dt_show
set "_ok="
call :bad_chars _in ""
if errorlevel 1 if "!_in:.=!"=="!_in!" set "_ok=1"
if not defined _ok (
  echo   !cErr!Type only the table name, without the catalog and the schema.!c0!
  echo   !cErr!Use letters, digits, - and _ only. The name cannot start with -.!c0!
  goto :dt_rename_ask
)
for %%c in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do set "_in=!_in:%%c=%%c!"
if "!_in!"=="!DR_OLD!" (
  echo   !cErr!The table has this name now. Type a different name.!c0!
  goto :dt_rename_ask
)
set "DR_NEW=!_in!"
set "DR_SQL=ALTER TABLE `!DR_CAT!`.`!DR_SCH!`.`!DR_OLD!` RENAME TO `!DR_CAT!`.`!DR_SCH!`.`!DR_NEW!`"
call :screen "Rename, then recover !DU_NAME!"
echo(
echo   The table that is there now gets the name !cHead!!DR_CAT!.!DR_SCH!.!DR_NEW!!c0!.
echo   The recovered table gets the name !cHead!!DU_NAME!!c0!.
echo   Jobs, queries and views that use this name then read the recovered table.
echo(
echo   !cDim!BrickBat runs two statements on the SQL warehouse !WH_NAME!:!c0!
echo   !cDim!  !DR_SQL!!c0!
echo   !cDim!  !DU_SQL!!c0!
echo   Rename !DU_NAME! to !cHead!!DR_NEW!!c0!, then recover the dropped table?
call :confirm
if not defined CONFIRMED goto :dt_show
echo(
set "SQL_STMT=!DR_SQL!"
call :sql_run
if errorlevel 1 (
  echo(
  echo   !cErr!!SQL_ERR!!c0!
  echo   !cDim!BrickBat did not change anything.!c0!
  call :pause_any
  goto :dt_show
)
set "DT_CHANGED=1"
set "SQL_STMT=!DU_SQL!"
call :sql_run
if errorlevel 1 (
  echo(
  echo   !cWarn!BrickBat renamed !DU_NAME! to !DR_CAT!.!DR_SCH!.!DR_NEW!.!c0!
  echo   !cWarn!BrickBat could not recover the dropped table:!c0!
  echo   !cErr!!SQL_ERR!!c0!
  goto :dt_rename_undo
)
set "DT_DONE_!DU_I!=1"
echo(
echo   !cOk!BrickBat recovered !DU_NAME!.!c0!
echo   !cOk!The other table has the name !DR_CAT!.!DR_SCH!.!DR_NEW! now.!c0!
:dt_undrop_done
echo(
echo   !cKey![O]!c0! Open !DU_NAME!     !cKey![B]!c0! Back to the dropped tables
echo(
call :menu OB
if "!MENU_KEY!"=="B" goto :dt_show
set "TP_NAME=!DU_NAME!"
set "TP_IDX="
set "TP_BACK=dropped"
goto :tp

:dt_rename_undo
echo(
echo   !cKey![N]!c0! Rename !DR_NEW! back to !DR_OLD!
echo   !cKey![B]!c0! Back. The table keeps the name !DR_NEW!.
echo(
call :menu NB
if not "!MENU_KEY!"=="N" goto :dt_show
set "SQL_STMT=ALTER TABLE `!DR_CAT!`.`!DR_SCH!`.`!DR_NEW!` RENAME TO `!DR_CAT!`.`!DR_SCH!`.`!DR_OLD!`"
echo(
echo   !cDim!BrickBat runs this statement on the SQL warehouse !WH_NAME!:!c0!
echo   !cDim!  !SQL_STMT!!c0!
echo   Rename the table back to !cHead!!DU_NAME!!c0!?
call :confirm
if not defined CONFIRMED goto :dt_show
echo(
set "_rf="
call :sql_run
if errorlevel 1 set "_rf=1"
echo(
if defined _rf (
  echo   !cErr!!SQL_ERR!!c0!
  echo   !cDim!The table still has the name !DR_CAT!.!DR_SCH!.!DR_NEW!.!c0!
) else (
  echo   !cOk!The table has the name !DU_NAME! again.!c0!
)
call :pause_any
goto :dt_show

rem ---- how long tables dropped in UD_NAME from now on are kept, then back to the list
:ud_set
if defined UD_SCH (
  set "UD_KIND=schema"
  set "UD_SQL=ALTER SCHEMA `!UD_CAT!`.`!UD_SCH!`"
  set "UD_WHO=own the schema or its catalog, or have MANAGE on one of them"
) else (
  set "UD_KIND=catalog"
  set "UD_SQL=ALTER CATALOG `!UD_CAT!`"
  set "UD_WHO=own the catalog, or have MANAGE on it"
)
call :screen "How long Databricks keeps dropped tables in !UD_NAME!"
echo(
echo   !cDim!BrickBat reads how long Databricks keeps dropped tables in !UD_NAME!.!c0!
call :ud_now
call :screen "How long Databricks keeps dropped tables in !UD_NAME!"
echo(
call :ud_now_show
echo(
echo   Type the number of days that UNDROP TABLE can recover a dropped managed table
echo   in the !UD_KIND! !cHead!!UD_NAME!!c0!. Type 7 to 30, or type 0 to turn UNDROP off.
if "!UD_KIND!"=="schema" echo   !cDim!This setting has priority over the setting of the catalog !UD_CAT!.!c0!
if "!UD_KIND!"=="catalog" echo   !cDim!If a schema in !UD_CAT! has its own setting, the schema keeps its setting.!c0!
echo   !cDim!The setting applies only to the tables and volumes that users drop after the change.!c0!
echo(
:ud_ask
set "_in="
set /p "_in=!c0!   Days (blank = back): "
if not defined _in goto :ud_back
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in goto :ud_back
set "_bad="
call :only_digits _in
if errorlevel 1 set "_bad=1"
if not defined _bad if not "!_in:~2!"=="" set "_bad=1"
if not defined _bad if "!_in:~0,1!"=="0" if not "!_in!"=="0" set "_in=!_in:~1!"
if not defined _bad (
  if !_in! lss 7 if not "!_in!"=="0" set "_bad=1"
  if !_in! gtr 30 set "_bad=1"
)
if defined _bad (
  echo   !cErr!Type a number of days from 7 to 30, or 0 to turn UNDROP off.!c0!
  goto :ud_ask
)
set "UD_DAYS=!_in!"
call :wh_ensure
if errorlevel 1 goto :ud_back
rem Turning it off is written 0 HOURS in the Databricks docs
set "SQL_STMT=!UD_SQL! SET RETAIN DROPPED TO !UD_DAYS! DAYS"
if "!UD_DAYS!"=="0" set "SQL_STMT=!UD_SQL! SET RETAIN DROPPED TO 0 HOURS"
call :screen "How long Databricks keeps dropped tables in !UD_NAME!"
echo(
if "!UD_DAYS!"=="0" (
  echo   !cWarn!After this change, UNDROP cannot recover tables and volumes dropped in !UD_NAME!.!c0!
  echo   !cWarn!Databricks deletes their files in 48 hours or less.!c0!
) else (
  echo   After this change, UNDROP TABLE can recover tables dropped in !UD_NAME! for !UD_DAYS! days.
)
echo   !cDim!Tables dropped before this change keep their old time.!c0!
echo(
echo   !cDim!BrickBat runs this statement on the SQL warehouse !WH_NAME!:!c0!
echo   !cDim!  !SQL_STMT!!c0!
echo   !cDim!To change this setting, you must !UD_WHO!.!c0!
echo   !cDim!This is a public preview. If your workspace does not have it, the statement fails.!c0!
if "!UD_DAYS!"=="0" (
  echo   Turn UNDROP off for !cHead!!UD_NAME!!c0!?
) else (
  echo   Keep dropped tables in !cHead!!UD_NAME!!c0! for !cHead!!UD_DAYS! days!c0!?
)
call :confirm
if not defined CONFIRMED goto :ud_back
echo(
set "_rf="
call :sql_run
if errorlevel 1 set "_rf=1"
echo(
if defined _rf (
  echo   !cErr!!SQL_ERR!!c0!
  echo   !cDim!BrickBat did not change the setting.!c0!
) else if "!UD_DAYS!"=="0" (
  echo   !cOk!UNDROP is off for tables dropped in !UD_NAME! after this change.!c0!
) else (
  echo   !cOk!Databricks keeps tables dropped in !UD_NAME! after this change for !UD_DAYS! days.!c0!
)
call :pause_any
:ud_back
goto :dt_show

rem ---- the history of a table: its files now, and every action on it -------------
rem  Two SQL statements on the warehouse: DESCRIBE DETAIL for the files and size,
rem  DESCRIBE HISTORY for the last HISTORY_LIMIT versions
:th
call :can_history "!TI_TYPE!" "!TI_FMT!"
if errorlevel 1 (
  echo(
  echo   !cWarn!Only Delta tables have a history. This is a !_why!.!c0!
  call :pause_any
  goto :tp_show
)
call :wh_ensure
if errorlevel 1 goto :tp_show
call :sql_name "!TI_NAME!"
if errorlevel 1 (
  echo(
  echo   !cErr!BrickBat cannot read the history of this table.!c0!
  echo   !cErr!The name must have letters, digits, - and _ only.!c0!
  call :pause_any
  goto :tp_show
)
set "TH_Q=!_q!"
set "TH_FILTER="
call :screen "History of !TI_NAME!"
echo(
echo   !cDim!BrickBat reads the files and the last !HISTORY_LIMIT! versions on the SQL warehouse !WH_NAME!.!c0!
set "TD_FILES="
set "TD_SIZE="
set "TD_MOD="
set "SQL_STMT=DESCRIBE DETAIL !TH_Q!"
call :sql_run
if not errorlevel 1 (
  call :sql_result
  call :sql_col numFiles
  for %%c in (!_ci!) do set "TD_FILES=!R_1_%%c!"
  call :sql_col sizeInBytes
  for %%c in (!_ci!) do set "TD_SIZE=!R_1_%%c!"
  call :sql_col lastModified
  for %%c in (!_ci!) do set "TD_MOD=!R_1_%%c!"
)
set "SQL_STMT=DESCRIBE HISTORY !TH_Q! LIMIT !HISTORY_LIMIT!"
call :sql_run
if errorlevel 1 (
  echo(
  echo   !cErr!!SQL_ERR!!c0!
  echo   !cDim!To read the history, you must have SELECT on the table and CAN USE on the warehouse.!c0!
  call :pause_any
  goto :tp_show
)
call :sql_result
for %%n in (version timestamp userName operation operationParameters operationMetrics) do (
  call :sql_col %%n
  set "HX_%%n=!_ci!"
)
:th_show
call :screen "History of !TI_NAME!"
echo(
if defined TD_FILES (
  call :human_size "!TD_SIZE!"
  set "_mod="
  if defined TD_MOD set "_mod=!TD_MOD:~0,16!"
  if defined _mod set "_mod=  !cDim!last change!c0! !_mod:T= ! UTC"
  echo   !cDim!Files now    !c0!!TD_FILES! files, !_hs!!_mod!
)
call :ret_cell "!TI_LOG!" 30 0
set "_h1=!_cell!"
call :ret_cell "!TI_DEL!" 7 0
echo   !cDim!Retention    !c0!history !_h1!, deleted files !_cell!
echo   !cDim!             Versions older than the history retention leave the history.!c0!
echo   !cDim!             VACUUM deletes unused files after the deleted-file retention.!c0!
echo(
if "!RR_N!"=="0" (
  echo   !cDim!There are no versions in the history.!c0!
) else (
  echo    !cDim!Version  When, UTC         Operation                          By!c0!
  set "_shown=0"
  for /l %%r in (1,1,!RR_N!) do call :hist_row %%r
)
echo(
if defined TH_FILTER (
  echo   !cDim!Filter: !TH_FILTER!   Shown: !_shown! of the last !RR_N! versions!c0!
) else (
  echo   !cDim!The last !RR_N! versions. The newest version is first.!c0!
  echo   !cDim!HISTORY_LIMIT at the top of brickbat.bat sets how many.!c0!
)
echo(
echo   !cKey![V]!c0! Show the details of a version    !cKey![F]!c0! Filter by operation, for example VACUUM
echo   !cKey![R]!c0! Read again                       !cKey![B]!c0! Back
echo(
call :menu VFRB
if "!MENU_KEY!"=="V" goto :th_version
if "!MENU_KEY!"=="F" goto :th_filter
if "!MENU_KEY!"=="R" goto :th
goto :tp_show

:th_filter
echo(
echo   !cDim!For example VACUUM, OPTIMIZE, WRITE, MERGE, DELETE, UPDATE, TBLPROPERTIES or RESTORE.!c0!
:th_filter_ask
set "_in="
set /p "_in=!c0!   Part of the operation name (blank = show all the versions): "
if defined _in set "_in=!_in:"=!"
call :trim_var _in
if defined _in call :bad_chars _in ""
if defined _in if not errorlevel 1 (
  echo   !cErr!Use letters, digits, . - and _ only. The text cannot start with -.!c0!
  goto :th_filter_ask
)
set "TH_FILTER=!_in!"
goto :th_show

:th_version
set "_in="
set /p "_in=!c0!   Version number (blank = back): "
if defined _in set "_in=!_in:"=!"
call :trim_var _in
if not defined _in goto :th_show
set "_row="
for /l %%r in (1,1,!RR_N!) do for %%c in (!HX_version!) do if "!R_%%r_%%c!"=="!_in!" set "_row=%%r"
if not defined _row (
  echo   !cErr!Version !_in! is not in the list. Type a version number from the list.!c0!
  goto :th_version
)
call :screen "Version !_in! of !TI_NAME!"
echo(
for /l %%c in (1,1,!RC_N!) do call :hist_field !_row! %%c
call :pause_any
goto :th_show

rem ============================================================================
rem  SUBROUTINES - screens and status
rem ============================================================================
:banner
echo(
echo   !cB1!██████╗ ██████╗ ██╗ ██████╗██╗  ██╗██████╗  █████╗ ████████╗!c0!
echo   !cB2!██╔══██╗██╔══██╗██║██╔════╝██║ ██╔╝██╔══██╗██╔══██╗╚══██╔══╝!c0!
echo   !cB3!██████╔╝██████╔╝██║██║     █████╔╝ ██████╔╝███████║   ██║!c0!
echo   !cB4!██╔══██╗██╔══██╗██║██║     ██╔═██╗ ██╔══██╗██╔══██║   ██║!c0!
echo   !cB5!██████╔╝██║  ██║██║╚██████╗██║  ██╗██████╔╝██║  ██║   ██║!c0!
echo   !cB6!╚═════╝ ╚═╝  ╚═╝╚═╝ ╚═════╝╚═╝  ╚═╝╚═════╝ ╚═╝  ╚═╝   ╚═╝!c0!
echo   !cDim!a menu for the Databricks CLI  ·  unofficial  ·  v!BB_VERSION!      !CLI_TAG!!c0!
exit /b 0

:screen
set "_title=%~1"
cls
echo(
echo   !cBrand!█ BRICKBAT!c0!  !cDim!·!c0!  !cHead!!_title!!c0!
if defined SCR_PROF (
  echo   !cDim!profile !SCR_PROF!   !SCR_HOST!!c0!
  if not "!SCR_PROF!"=="!DBX_PROFILE!" echo   !cWarn!Your active profile is !DBX_PROFILE!. The changes on this page go to !SCR_PROF!.!c0!
) else if defined DBX_PROFILE echo   !cDim!profile !DBX_PROFILE!   !DBX_HOST!!c0!
set "SCR_PROF="
echo   !cDim!──────────────────────────────────────────────────────────────────────────────!c0!
exit /b 0

:status_panel
echo(
if defined OLD_CLI (
  echo   !cWarn!Your Databricks CLI !CLI_VER! is old. Update it under Info.!c0!
  echo   !cWarn!Log out and Switch profile work only with v0.297 or newer.!c0!
)
if "!DBX_STATE!"=="ERR" (
  echo   !cErr!BrickBat could not read your profiles.!c0! !DBX_ERR!
  exit /b 0
)
if "!PF_N!"=="0" (
  echo   !cWarn!There are no profiles.!c0! Press N to connect your first workspace.
  exit /b 0
)
set "_tag="
if "!DBX_ISDEFAULT!"=="true" set "_tag=   !cDim!CLI default!c0!"
echo   !cDim!Profile    !c0!!cHead!!DBX_PROFILE!!c0!!_tag!
echo   !cDim!Workspace  !c0!!DBX_HOST!
if "!DBX_STATE!"=="IN" (
  echo   !cDim!Status     !c0!!cOk!● Logged in!c0! as !cHead!!DBX_USER!!c0!
) else (
  echo   !cDim!Status     !c0!!cErr!● Not logged in!c0!
  echo   !cDim!           There is no login, or it expired. Or BrickBat cannot connect to the workspace.!c0!
)
if defined ENV_AUTH echo   !cWarn!Note:!c0! !cDim!BrickBat does not use!ENV_AUTH! from Windows. It uses the profile above.!c0!
if defined DATABRICKS_CONFIG_PROFILE if not "!DATABRICKS_CONFIG_PROFILE!"=="!DBX_PROFILE!" (
  echo   !cWarn!Note:!c0! !cDim!Windows has DATABRICKS_CONFIG_PROFILE=!DATABRICKS_CONFIG_PROFILE!.!c0!
  echo   !cDim!      databricks commands without -p use that profile, not the CLI default.!c0!
)
echo(
echo   !cDim!ENVIRONMENTS!c0!
for /l %%i in (1,1,!PF_N!) do call :print_profile_row %%i
exit /b 0

:print_profile_row
rem %1 = profile index, %2 = num to show a selection number
set "_n=!PF_NAME_%~1!"
call :pad _n 16
set "_h=!PF_HOST_%~1!"
set "_mark=    "
if "!PF_NAME_%~1!"=="!DBX_PROFILE!" set "_mark=  !cBrand!►!c0! "
set "_num="
if "%~2"=="num" (
  set "_num=   %~1"
  set "_num=!cKey!!_num:~-2!!c0!  "
)
if "!PF_VALID_%~1!"=="true" (
  set "_s=!cOk!● logged in    !c0!"
) else (
  set "_s=!cErr!○ not logged in!c0!"
)
set "_x="
if "!PF_KIND_%~1!"=="account" set "_x=!_x!  !cDim!account console!c0!"
if "!PF_DEFAULT_%~1!"=="true" set "_x=!_x!  !cDim!CLI default!c0!"
echo !_mark!!_num!!_n! !_s!  !cDim!!_h!!c0!!_x!
exit /b 0

:check_status
set "NEED_CHECK=0"
set "DBX_STATE=NONE"
set "DBX_USER="
set "DBX_HOST="
set "DBX_ERR="
set "DBX_ISDEFAULT="
set "DBX_KIND="
call :load_profiles
if errorlevel 1 (
  set "DBX_STATE=ERR"
  call :first_err DBX_ERR
  exit /b 0
)
if "!PF_N!"=="0" (
  set "DBX_PROFILE="
  exit /b 0
)
call :resolve_active
call :pf_find "!DBX_PROFILE!"
if errorlevel 1 exit /b 0
set "_valid="
for %%i in (!_pf!) do (
  set "DBX_HOST=!PF_HOST_%%i!"
  set "DBX_ISDEFAULT=!PF_DEFAULT_%%i!"
  set "DBX_KIND=!PF_KIND_%%i!"
  set "_valid=!PF_VALID_%%i!"
)
set "DBX_STATE=OUT"
if not "!_valid!"=="true" exit /b 0
if "!DBX_KIND!"=="account" (
  set "DBX_STATE=IN"
  set "DBX_USER=account console profile"
  exit /b 0
)
call :dbx current-user me -p "!DBX_PROFILE!" -o json
if not "!DBX_RC!"=="0" exit /b 0
set "DBX_STATE=IN"
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_k=%%a"
  set "_k=!_k: =!"
  set "_k=!_k:"=!"
  if "!_k!"=="userName" (
    set "_v=%%b"
    call :clean_json_value
    set "DBX_USER=!_v!"
  )
)
if not defined DBX_USER set "DBX_USER=unknown user"
exit /b 0

rem ============================================================================
rem  SUBROUTINES - profiles
rem ============================================================================
:load_profiles
rem Fills PF_N and PF_NAME_i, PF_HOST_i, PF_VALID_i, PF_DEFAULT_i, PF_KIND_i
set "PF_N=0"
call :dbx auth profiles -o json
if not "!DBX_RC!"=="0" exit /b 1
set "_pn="
set "_ph="
set "_pv="
set "_pd="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_k=%%a"
  set "_k=!_k: =!"
  set "_k=!_k:"=!"
  set "_v=%%b"
  if "!_k!"=="name" (
    call :clean_json_value
    set "_pn=!_v!"
  )
  if "!_k!"=="host" (
    call :clean_json_value
    set "_ph=!_v!"
  )
  if "!_k!"=="valid" (
    call :clean_json_value
    set "_pv=!_v!"
  )
  if "!_k!"=="default" (
    call :clean_json_value
    set "_pd=!_v!"
  )
  if "!_k:~0,1!"=="}" call :pf_emit
)
exit /b 0

:pf_emit
if not defined _pn exit /b 0
set /a PF_N+=1
if not defined _pv set "_pv=false"
if not defined _pd set "_pd=false"
set "PF_NAME_!PF_N!=!_pn!"
set "PF_HOST_!PF_N!=!_ph!"
set "PF_VALID_!PF_N!=!_pv!"
set "PF_DEFAULT_!PF_N!=!_pd!"
set "PF_KIND_!PF_N!=workspace"
if defined _ph if /i "!_ph:~0,17!"=="https://accounts." set "PF_KIND_!PF_N!=account"
set "_pn="
set "_ph="
set "_pv="
set "_pd="
exit /b 0

:pf_find
rem %1 = profile name -> _pf = its index, errorlevel 1 if not found
set "_pf="
for /l %%i in (1,1,!PF_N!) do if "!PF_NAME_%%i!"=="%~1" set "_pf=%%i"
if defined _pf exit /b 0
exit /b 1

:resolve_active
rem Keep the current profile if it still exists, otherwise pick one
if not defined DBX_PROFILE goto :resolve_pick
call :pf_find "!DBX_PROFILE!"
if not errorlevel 1 exit /b 0
:resolve_pick
set "DBX_PROFILE="
set "_saved="
if exist "%STATE_FILE%" set /p _saved=<"%STATE_FILE%"
if defined _saved call :pf_find "!_saved!"
if errorlevel 1 set "_saved="
set "_cli="
for /l %%i in (1,1,!PF_N!) do if "!PF_DEFAULT_%%i!"=="true" set "_cli=!PF_NAME_%%i!"
if "!SYNC_CLI_DEFAULT!"=="1" (
  if defined _cli (set "DBX_PROFILE=!_cli!") else if defined _saved set "DBX_PROFILE=!_saved!"
) else (
  if defined _saved (set "DBX_PROFILE=!_saved!") else if defined _cli set "DBX_PROFILE=!_cli!"
)
if defined DBX_PROFILE exit /b 0
call :pf_find "DEFAULT"
if not errorlevel 1 (
  set "DBX_PROFILE=DEFAULT"
  exit /b 0
)
set "DBX_PROFILE=!PF_NAME_1!"
exit /b 0

:set_active
rem %1 = profile name. Remembered by BrickBat and, with SYNC_CLI_DEFAULT=1, by the CLI
set "DBX_PROFILE=%~1"
(>"%STATE_FILE%" echo(!DBX_PROFILE!) 2>nul
if not "!SYNC_CLI_DEFAULT!"=="1" exit /b 0
call :dbx auth switch --profile "!DBX_PROFILE!"
exit /b 0

:normalize_host
rem Turns whatever was pasted into https://host
set "NEW_HOST=!NEW_HOST:"=!"
if not defined NEW_HOST exit /b 0
set "NEW_HOST=!NEW_HOST: =!"
if not defined NEW_HOST exit /b 0
set "_h=!NEW_HOST:*://=!"
set "_hh="
for /f "delims=#?/" %%h in ("!_h!") do set "_hh=%%h"
if not defined _hh (
  set "NEW_HOST="
  exit /b 0
)
set "NEW_HOST=https://!_hh!"
exit /b 0

:env_usable
rem %1 = profile index. errorlevel 0 when secrets can be read there
if "!PF_KIND_%~1!"=="account" exit /b 1
if "!PF_VALID_%~1!"=="true" exit /b 0
echo   !cDim!!PF_NAME_%~1!: not logged in. BrickBat does not read this environment.!c0!
exit /b 1

rem ============================================================================
rem  SUBROUTINES - secrets data
rem ============================================================================
:load_scopes
rem %1 = profile -> SC_N, SC_NAME_i, SC_TYPE_i sorted by name
set "SC_N=0"
call :dbx secrets list-scopes -p "%~1"
if not "!DBX_RC!"=="0" exit /b 1
(
  for /f "usebackq tokens=1,2" %%a in ("%OUTF%") do (
    if not "%%a %%b"=="Scope Backend" echo(%%a %%b
  )
) > "%SORTF%"
sort "%SORTF%" /o "%NAMEF%"
for /f "usebackq tokens=1,2" %%a in ("%NAMEF%") do (
  set /a SC_N+=1
  set "SC_NAME_!SC_N!=%%a"
  set "SC_TYPE_!SC_N!=%%b"
)
exit /b 0

:load_secrets
rem %1 = profile, %2 = scope -> SE_N, SE_NAME_i, SE_TS_i sorted by key, or SE_ERR
set "SE_N=0"
set "SE_ERR="
call :dbx secrets list-secrets "%~2" -p "%~1"
if not "!DBX_RC!"=="0" (
  call :first_err SE_ERR
  exit /b 1
)
(
  for /f "usebackq tokens=1,2" %%a in ("%OUTF%") do (
    if not "%%a %%b"=="Key Last" echo(%%a %%b
  )
) > "%SORTF%"
sort "%SORTF%" /o "%NAMEF%"
for /f "usebackq tokens=1,2" %%a in ("%NAMEF%") do (
  set /a SE_N+=1
  set "SE_NAME_!SE_N!=%%a"
  set "SE_TS_!SE_N!=%%b"
)
exit /b 0

:load_acls
rem %1 = profile, %2 = scope -> AC_N, AC_PRIN_i, AC_PERM_i, or AC_ERR
set "AC_N=0"
set "AC_ERR="
call :dbx secrets list-acls "%~2" -p "%~1" -o json
if not "!DBX_RC!"=="0" (
  call :first_err AC_ERR
  exit /b 1
)
call :parse_acl_json
exit /b 0

:parse_acl_json
rem A principal is copied with delayed expansion off and read back with set /p, so ! and ^
rem in a name survive. The CLI's JSON writes & < > as \u0026 \u003c \u003e and \ as \\.
set "AC_N=0"
set "_ape="
set "_apr="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_k=%%a"
  set "_k=!_k: =!"
  set "_k=!_k:"=!"
  if "!_k!"=="permission" (
    set "_v=%%b"
    call :clean_json_value
    set "_ape=!_v!"
  )
  if "!_k!"=="principal" (
    setlocal DisableDelayedExpansion
    >"%PRINF%" echo(%%b
    endlocal
    set "_v="
    <"%PRINF%" set /p "_v="
    call :clean_json_value
    if defined _v (
      set "_v=!_v:\u0026=&!"
      set "_v=!_v:\u003c=<!"
      set "_v=!_v:\u003e=>!"
      set "_v=!_v:\\=\!"
    )
    set "_apr=!_v!"
  )
  if "!_k:~0,1!"=="}" call :acl_emit
)
call :acl_emit
exit /b 0

:acl_emit
if not defined _apr exit /b 0
set /a AC_N+=1
set "AC_PRIN_!AC_N!=!_apr!"
set "AC_PERM_!AC_N!=!_ape!"
set "_apr="
set "_ape="
exit /b 0

:write_names
rem %1 = SC or SE -> writes the names of that list to NAMEF, one per line
(
  for /l %%i in (1,1,!%~1_N!) do echo(!%~1_NAME_%%i!
) > "%NAMEF%"
exit /b 0

rem ============================================================================
rem  SUBROUTINES - secrets display
rem ============================================================================
:list_add_env
rem %1 = profile index. Adds that environment's scopes whose name contains Q_SEARCH
call :env_usable %~1
if errorlevel 1 exit /b 0
if defined L_ONE goto :list_add_env_go
call :host_seen %~1
if not errorlevel 1 exit /b 0
:list_add_env_go
set "_p=!PF_NAME_%~1!"
call :load_scopes "!_p!"
if errorlevel 1 (
  call :first_err _e
  echo   !cErr!!_p!: !_e!!c0!
  exit /b 0
)
call :write_names SC
findstr /i /l /n /c:"!Q_SEARCH!" "%NAMEF%" > "%HITF%"
set "_hits=0"
for /f "usebackq tokens=1 delims=:" %%n in ("%HITF%") do (
  set /a L_N+=1, _hits+=1
  if not defined L_ONE set "L_PROF_!L_N!=!_p!"
  set "L_SCOPE_!L_N!=!SC_NAME_%%n!"
  set "L_TYPE_!L_N!=!SC_TYPE_%%n!"
)
echo   !_p!: !_hits! of !SC_N! scopes match
exit /b 0

:list_visible
rem VISF = numbers of the list entries whose name contains L_FILTER, V_N = how many
(
  for /l %%i in (1,1,!L_N!) do echo(!L_SCOPE_%%i!
) > "%NAMEF%"
if defined L_FILTER (
  findstr /i /l /n /c:"!L_FILTER!" "%NAMEF%" > "%HITF%"
) else (
  findstr /n /r /c:".*" "%NAMEF%" > "%HITF%"
)
set "V_N=0"
(
  for /f "usebackq tokens=1 delims=:" %%n in ("%HITF%") do (
    set /a V_N+=1
    echo(%%n
  )
) > "%VISF%"
exit /b 0

:list_print
for /f "usebackq delims=" %%n in ("%VISF%") do call :list_row %%n
exit /b 0

:list_row
rem %1 = list entry number
set "_num=    %~1"
set "_ty=Databricks"
if /i "!L_TYPE_%~1!"=="AZURE_KEYVAULT" set "_ty=Azure Key Vault"
set "_nm=!L_SCOPE_%~1!"
if "!_nm:~48!"=="" (
  set "_nm=!_nm!                                                "
  set "_nm=!_nm:~0,48!"
)
if defined L_ONE (
  echo  !cKey!!_num:~-4!!c0!  !_nm! !cDim!!_ty!!c0!
  exit /b 0
)
set "_pp=!L_PROF_%~1!"
if "!_pp:~14!"=="" (
  set "_pp=!_pp!              "
  set "_pp=!_pp:~0,14!"
)
echo  !cKey!!_num:~-4!!c0!  !_pp! !_nm! !cDim!!_ty!!c0!
exit /b 0

:list_get
rem %1 = list entry number -> SP, SCOPE and SCOPE_TYPE
set "SCOPE=!L_SCOPE_%~1!"
set "SCOPE_TYPE=!L_TYPE_%~1!"
if defined L_ONE (
  set "SP=!L_ONE!"
) else (
  set "SP=!L_PROF_%~1!"
)
exit /b 0

:print_secrets
rem ROW_IND = indent before each row, ROW_KEYNUM = number secrets by _CK_<SE_CK_i> instead of
rem 1, 2, 3
if defined SE_ERR (
  echo   !ROW_IND!!cErr!  !SE_ERR!!c0!
  exit /b 0
)
if "!SE_N!"=="0" (
  echo   !ROW_IND!!cDim!  This scope has no secrets.!c0!
  exit /b 0
)
for /l %%i in (1,1,!SE_N!) do call :print_secret_row %%i
exit /b 0

:print_secret_row
call :ms_to_date "!SE_TS_%~1!"
set "_num=    %~1"
if defined ROW_KEYNUM for /f "delims=" %%n in ("!SE_CK_%~1!") do set "_num=    !_CK_%%n!"
set "_nm=!SE_NAME_%~1!"
call :pad _nm 44
echo  !ROW_IND!!cKey!!_num:~-4!!c0!  !_nm! !cDim!!_date!!c0!
exit /b 0

:print_acls
rem ROW_IND = indent before each row, ROW_NONUM = rows without numbers
if defined AC_ERR (
  echo   !ROW_IND!!cWarn!  !AC_ERR!!c0!
  if "!AC_ERR:does not exist=!"=="!AC_ERR!" (
    echo   !ROW_IND!!cDim!  To read or change the access, you must have MANAGE in this scope.!c0!
  ) else if defined SP_FAV (
    echo   !cDim!  Press S to remove it from your favourites.!c0!
  )
  exit /b 0
)
if "!AC_N!"=="0" (
  echo   !ROW_IND!!cDim!  This scope has no access entries.!c0!
  exit /b 0
)
for /l %%i in (1,1,!AC_N!) do call :print_acl_row %%i
exit /b 0

:print_acl_row
set "_num=    %~1"
if defined ROW_NONUM set "_num=    "
set "_rp=!AC_PRIN_%~1!"
set "_tag="
call :is_guid "!_rp!"
if not errorlevel 1 set "_tag=  !cDim!service principal!c0!"
call :pad _rp 52
set "_rl=!AC_PERM_%~1!"
set "_rc=!cOk!"
if /i "!_rl!"=="WRITE" set "_rc=!cWarn!"
if /i "!_rl!"=="MANAGE" set "_rc=!cBrand!"
call :pad _rl 6
echo  !ROW_IND!!cKey!!_num:~-4!!c0!  !_rp! !_rc!!_rl!!c0!!_tag!
exit /b 0

:print_fav_row
set "_num=    %~1"
set "_ty="
if /i "!FAV_TYPE_%~1!"=="AZURE_KEYVAULT" set "_ty=  !cDim!Azure Key Vault!c0!"
echo  !cKey!!_num:~-4!!c0!  !FAV_SCOPE_%~1!!_ty!
exit /b 0

:bad_chars
rem %1 = variable name, %2 = extra allowed characters. errorlevel 0 when the value has a
rem character other than letters, digits, . _ - and %2, or starts with - (read as an
rem option by the CLI). eol is a delimiter, so no line is skipped as a comment.
if "!%~1:~0,1!"=="-" exit /b 0
for /f "eol=- delims=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-%~2" %%x in ("!%~1!") do exit /b 0
exit /b 1

:only_digits
rem %1 = variable name. errorlevel 0 when its value is digits only. The digits are removed
rem from a copy, so no character in the value can be read as a FOR option or skip a line
set "_nd=!%~1!"
for %%d in (0 1 2 3 4 5 6 7 8 9) do if defined _nd set "_nd=!_nd:%%d=!"
if defined _nd exit /b 1
exit /b 0

:has_star
rem %1 = variable name. errorlevel 0 when its value has a *
if not defined %~1 exit /b 1
for /f "delims=*" %%x in ("!%~1!") do if "%%x"=="!%~1!" exit /b 1
exit /b 0

:upper
rem %1 = variable name, not empty -> its value in capital letters. The replace of !x:a=A! is
rem not case-sensitive, so each small letter becomes the capital letter
for %%u in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do set "%~1=!%~1:%%u=%%u!"
exit /b 0

:is_guid
rem %1 = text. errorlevel 0 when it looks like an application ID: 8-4-4-4-12 hex digits
set "_g=%~1"
if not defined _g exit /b 1
if not "!_g:~36!"=="" exit /b 1
if "!_g:~35,1!"=="" exit /b 1
if not "!_g:~8,1!!_g:~13,1!!_g:~18,1!!_g:~23,1!"=="----" exit /b 1
for /f "delims=0123456789abcdefABCDEF-" %%x in ("!_g!") do exit /b 1
exit /b 0

:print_match
set "_num=    %~1"
set "_mp=!M_PROF_%~1!"
call :pad _mp 14
set "_msc=!M_SCOPE_%~1!"
call :pad _msc 40
set "_mk="
if defined M_KEY_%~1 set "_mk=!cHead!!M_KEY_%~1!!c0!"
echo  !cKey!!_num:~-4!!c0!  !_mp! !_msc! !_mk!
exit /b 0

:ms_to_date
rem %1 = epoch milliseconds -> _date = YYYY-MM-DD HH:MM UTC
set "_date="
set "_ms=%~1"
if not defined _ms exit /b 0
for /f "delims=0123456789" %%x in ("!_ms!") do exit /b 0
if "!_ms:~0,-3!"=="" exit /b 0
set "_s=!_ms:~0,-3!"
:ms_strip
if "!_s:~0,1!"=="0" if not "!_s!"=="0" (
  set "_s=!_s:~1!"
  goto :ms_strip
)
set /a "_days=_s/86400, _sod=_s%%86400"
set /a "_z=_days+719468, _era=_z/146097, _doe=_z-_era*146097"
set /a "_yoe=(_doe-_doe/1460+_doe/36524-_doe/146096)/365"
set /a "_y=_yoe+_era*400, _doy=_doe-(365*_yoe+_yoe/4-_yoe/100)"
set /a "_mp=(5*_doy+2)/153"
set /a "_d=_doy-(153*_mp+2)/5+1, _m=_mp+3"
if !_m! gtr 12 set /a "_m-=12, _y+=1"
set /a "_hh=_sod/3600, _mi=_sod%%3600/60"
set "_m=0!_m!"
set "_d=0!_d!"
set "_hh=0!_hh!"
set "_mi=0!_mi!"
set "_date=!_y!-!_m:~-2!-!_d:~-2! !_hh:~-2!:!_mi:~-2! UTC"
exit /b 0

rem ============================================================================
rem  SUBROUTINES - looking inside a few scopes, comparing environments
rem ============================================================================
:lookup_one
rem %1 = list entry number. Looks for the key or the principal in that scope
set "_sc=!L_SCOPE_%~1!"
set "_sct=!L_TYPE_%~1!"
if defined L_ONE (
  set "_p=!L_ONE!"
) else (
  set "_p=!L_PROF_%~1!"
)
set /a _done+=1
if defined ESC (
  <nul set /p "=!ESC![1G!ESC![K   Scope !_done! of !V_N!:  !_p!  !_sc!"
) else (
  <nul set /p "=."
)
if "!LK_MODE!"=="acl" (
  call :lookup_acl
) else (
  call :lookup_key_in
)
exit /b 0

:lookup_acl
call :load_acls "!_p!" "!_sc!"
if errorlevel 1 (
  set "_e=!AC_ERR!"
  call :lookup_failed
  exit /b 0
)
for /l %%a in (1,1,!AC_N!) do if /i "!AC_PRIN_%%a!"=="!Q_PRIN!" call :lookup_hit "!AC_PERM_%%a!"
exit /b 0

:lookup_key_in
call :load_secrets "!_p!" "!_sc!"
if errorlevel 1 (
  set "_e=!SE_ERR!"
  call :lookup_failed
  exit /b 0
)
if "!SE_N!"=="0" exit /b 0
call :write_names SE
findstr /i /l /n /c:"!Q_SEARCH!" "%NAMEF%" > "%HITF%"
for /f "usebackq tokens=1 delims=:" %%n in ("%HITF%") do call :lookup_hit "!SE_NAME_%%n!"
exit /b 0

:lookup_hit
rem %1 = what to show after the scope - the permission or the key
set /a M_N+=1
set "M_PROF_!M_N!=!_p!"
set "M_SCOPE_!M_N!=!_sc!"
set "M_TYPE_!M_N!=!_sct!"
set "M_KEY_!M_N!=%~1"
exit /b 0

:lookup_failed
rem _e = error text. Permission problems are counted apart from other failures
set "_den="
if defined _e (
  if not "!_e:permission=!"=="!_e!" set "_den=1"
  if not "!_e:denied=!"=="!_e!" set "_den=1"
  if not "!_e:forbidden=!"=="!_e!" set "_den=1"
)
if defined _den (
  set /a LK_DENIED+=1
) else (
  set /a LK_FAILED+=1
)
exit /b 0

:compare_env
rem %1 = profile index. Lists the scopes there - one call - and shows keys and access
rem for every scope whose name is one of the variants - two calls per scope found.
rem Its output goes to CMPF, so progress goes to the console directly
call :env_usable %~1
if errorlevel 1 exit /b 0
call :host_seen %~1
if not errorlevel 1 exit /b 0
set "_p=!PF_NAME_%~1!"
if defined ESC (
  >con <nul set /p "=!ESC![1G!ESC![K   !cDim!BrickBat reads !_p!.!c0!"
) else >con <nul set /p "=."
echo   !cHead!!_p!!c0!  !cDim!!PF_HOST_%~1!!c0!
call :load_scopes "!_p!"
if errorlevel 1 (
  call :first_err _e
  echo   !cErr!  !_e!!c0!
  echo(
  exit /b 0
)
set "_matches="
for /l %%i in (1,1,!SC_N!) do if defined _C_!SC_NAME_%%i! set "_matches=!_matches! %%i"
if defined _matches goto :compare_env_found
echo   !cDim!  This environment has no scope with this name.!c0!
echo(
exit /b 0
:compare_env_found
for %%m in (!_matches!) do call :compare_show %%m
exit /b 0

:compare_show
rem %1 = the scope's number in SC of environment _p. Adds it to the L list and shows it with
rem its secrets, numbered the same in every environment, and its access - two calls.
rem L_ENV_n = the environment word in the scope name. Secret names that are different only
rem in that word get the same number: token_dev in dev and token_qa in qa are token_*
set /a L_N+=1
set "L_PROF_!L_N!=!_p!"
set "L_SCOPE_!L_N!=!SC_NAME_%~1!"
set "L_TYPE_!L_N!=!SC_TYPE_%~1!"
set "_ew="
if defined CMP_PAT for /f "delims=" %%s in ("!SC_NAME_%~1!") do set "_ew=!_EW_%%s!"
set "L_ENV_!L_N!=!_ew!"
call :scope_head !L_N! "!SC_NAME_%~1!" "!SC_TYPE_%~1!"
call :load_secrets "!_p!" "!SC_NAME_%~1!"
call :env_patterns "!_ew!"
for /l %%k in (1,1,!SE_N!) do for /f "delims=" %%c in ("!SE_CK_%%k!") do (
  if not defined _CK_%%c (
    set /a CK_N+=1
    set "CK_NAME_!CK_N!=%%c"
    set "_CK_%%c=!CK_N!"
  )
)
set "ROW_KEYNUM=1"
call :scope_parts "!_p!" "!SC_NAME_%~1!"
set "ROW_KEYNUM="
exit /b 0

:scope_head
rem %1 = number, %2 = scope name, %3 = scope type. The scope's row
set "_num=    %~1"
set "_ty="
if /i "%~3"=="AZURE_KEYVAULT" set "_ty=  !cDim!Azure Key Vault!c0!"
echo  !cKey!!_num:~-4!!c0!  !cHead!%~2!c0!!_ty!
exit /b 0

:scope_parts
rem %1 = profile, %2 = scope, after load_secrets. Shows its secrets, then reads and shows its
rem access - one call
set "ROW_IND=      "
echo   !cDim!      Secrets!c0!
call :print_secrets
call :load_acls "%~1" "%~2"
echo   !cDim!      Access!c0!
set "ROW_NONUM=1"
call :print_acls
set "ROW_NONUM="
set "ROW_IND="
echo(
exit /b 0

:env_patterns
rem %1 = the environment word of the scope, after load_secrets -> SE_CK_i = the secret name
rem with that word as *, or the name itself when it has no such word or is only that word
for /l %%k in (1,1,!SE_N!) do set "SE_CK_%%k=!SE_NAME_%%k!"
if "%~1"=="" exit /b 0
for /l %%k in (1,1,!SE_N!) do (
  set "_es=.!SE_NAME_%%k!."
  for %%p in (1 2) do for %%l in (. _ -) do for %%r in (. _ -) do set "_es=!_es:%%l%~1%%r=%%l*%%r!"
  if not "!_es!"==".*." set "SE_CK_%%k=!_es:~1,-1!"
)
exit /b 0

:key_env_word
rem Has KEY the environment word of a scope in the L list? -> _kw = that word, _kp = KEY with
rem the word as *. Else _kw is empty
set "_kw="
set "_kp="
for /l %%i in (1,1,!L_N!) do if not defined _kw if defined L_ENV_%%i call :key_env_try "!L_ENV_%%i!"
exit /b 0

:key_env_try
rem %1 = an environment word
set "_ks=.!KEY!."
for %%p in (1 2) do for %%l in (. _ -) do for %%r in (. _ -) do set "_ks=!_ks:%%l%~1%%r=%%l*%%r!"
if "!_ks!"==".!KEY!." exit /b 0
if "!_ks!"==".*." exit /b 0
set "_kw=%~1"
set "_kp=!_ks:~1,-1!"
exit /b 0

:pat_words
rem CMP_PAT = the scope name with * for the environment word -> _EW_<scope name> = the word,
rem for each word in ENV_WORDS. No CLI calls
for %%n in (!EW_LIST!) do set "_EW_%%n="
set "EW_LIST="
if not defined CMP_PAT exit /b 0
for %%w in (!ENV_WORDS!) do (
  call :fill_pat "!CMP_PAT!" %%w
  if not defined _EW_!_fp! (
    set "_EW_!_fp!=%%w"
    set "EW_LIST=!EW_LIST! !_fp!"
  )
)
exit /b 0

:fill_pat
rem %1 = a name with * for the environment word, %2 = a word -> _fp = the name with the word
rem in place of *. When the name has no small letters, the word is in capitals too
set "_fw=%~2"
set "_fu=%~1"
call :upper _fu
if "!_fu!"=="%~1" call :upper _fw
rem # on each side, so a * at the start or end is not lost
set "_fr=#%~1#"
set "_fp="
:fill_pat_loop
set "_fa="
set "_fb="
for /f "tokens=1,* delims=*" %%a in ("!_fr!") do (
  set "_fa=%%a"
  set "_fb=%%b"
)
set "_fp=!_fp!!_fa!"
if defined _fb (
  set "_fp=!_fp!!_fw!"
  set "_fr=!_fb!"
  goto :fill_pat_loop
)
set "_fp=!_fp:~1,-1!"
exit /b 0

:scope_variants
rem %1 = scope name. Marks _C_name for the name itself and for every name it has when
rem an environment word in it - between dots, underscores or dashes - is swapped for
rem another word in ENV_WORDS. VAR_PAT = the name with that word shown as *
set "VAR_PAT="
set "VAR_LIST="
set "_x=.%~1."
call :add_variant "%~1"
for %%w in (!ENV_WORDS!) do for %%l in (. _ -) do for %%r in (. _ -) do call :scope_variants_of "%%l%%w%%r" "%%l" "%%r"
exit /b 0

:scope_variants_of
rem %1 = an environment word with a character on each side, %2 and %3 = those characters.
rem When the name contains it, adds the name with the word swapped for every ENV_WORDS word
set "_t=!_x:%~1=!"
if "!_t!"=="!_x!" exit /b 0
for %%v in (!ENV_WORDS!) do (
  set "_y=!_x:%~1=%~2%%v%~3!"
  call :add_variant "!_y:~1,-1!"
)
if defined VAR_PAT exit /b 0
set "_y=!_x:%~1=%~2*%~3!"
set "VAR_PAT=!_y:~1,-1!"
exit /b 0

:add_variant
rem %1 = a scope name to look for in every environment
if defined _C_%~1 exit /b 0
set "_C_%~1=1"
set "VAR_LIST=!VAR_LIST! %~1"
exit /b 0

:clear_variants
for %%c in (!VAR_LIST!) do set "_C_%%c="
set "VAR_LIST="
exit /b 0

:host_seen
rem %1 = profile index. errorlevel 0 when a profile for the same workspace was already
rem handled in this round (start a round with _seen=|), else remembers it: errorlevel 1
set "_hh=!PF_HOST_%~1!"
if not defined _hh exit /b 1
if "!_hh:~-1!"=="/" set "_hh=!_hh:~0,-1!"
if not "!_seen:|%_hh%|=!"=="!_seen!" exit /b 0
set "_seen=!_seen!!_hh!|"
exit /b 1

rem ============================================================================
rem  SUBROUTINES - tables: catalogs, schemas, tables
rem  The CLI writes JSON with two spaces per level, so a key's indent says which
rem  object it belongs to: in a list, a table's own keys are four spaces in.
rem ============================================================================
:match_list
rem %1 = CA or SH, with its filter in CA_FILTER or SH_FILTER -> %1_V_i set for the names that
rem contain it, ignoring case, %1_M = how many, %1_LAST = the last of them
set "%~1_M=0"
set "%~1_LAST="
set "_flt=!%~1_FILTER!"
for /l %%i in (1,1,!%~1_N!) do (
  set "%~1_V_%%i="
  set "_x=!%~1_NAME_%%i!"
  set "_hit=1"
  if defined _flt call :name_has _x
  if defined _hit (
    set "%~1_V_%%i=1"
    set /a %~1_M+=1
    set "%~1_LAST=%%i"
  )
)
exit /b 0

:name_has
rem %1 = variable, _flt = text without special characters -> _hit cleared when the value
rem doesn't contain it
if "!%~1:%_flt%=!"=="!%~1!" set "_hit="
exit /b 0

:list_footer
rem %1 = CA or SH, %2 = what the list holds. How many are shown, under the filter
echo(
if defined %~1_FILTER (
  echo   !cDim!Filter: !%~1_FILTER!   Shown: !%~1_M! of !%~1_N! %~2!c0!
) else (
  echo   !cDim!!%~1_N! %~2!c0!
)
if "!%~1_M!"=="0" echo   !cDim!No name in this list has !%~1_FILTER! in it.!c0!
echo(
exit /b 0

:pick_or_filter
rem %1 = CA or SH, %2 = what to ask for. A number opens that entry, other text filters the
rem names, and a filter with one match opens it -> PF_DO = open with PICK, show or back
set "PF_DO=back"
set "PICK="
:pick_or_filter_ask
set "_in="
set /p "_in=!c0!   %~2 number, or part of the name to find it (* = show all, blank = back): "
if not defined _in exit /b 0
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in exit /b 0
set "PF_DO=show"
if "!_in!"=="*" (
  set "%~1_FILTER="
  call :match_list %~1
  exit /b 0
)
call :is_index "!_in!" !%~1_N!
if defined PICK (
  set "PF_DO=open"
  exit /b 0
)
call :bad_chars _in ""
if not errorlevel 1 (
  echo   !cErr!Use letters, digits, . - and _ only. The text cannot start with -.!c0!
  set "PF_DO=back"
  goto :pick_or_filter_ask
)
set "%~1_FILTER=!_in!"
call :match_list %~1
if not "!%~1_M!"=="1" exit /b 0
set "PICK=!%~1_LAST!"
set "PF_DO=open"
exit /b 0

:load_catalogs
rem -> CA_N, CA_NAME_i, CA_TYPE_i - one call
set "CA_N=0"
call :dbx catalogs list -p "!DBX_PROFILE!" -o json
if not "!DBX_RC!"=="0" exit /b 1
set "_jn="
set "_jt="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_r=%%a"
  set "_v=%%b"
  if "!_r!"=="  }" call :catalog_emit
  if "!_r!"=="  }," call :catalog_emit
  if "!_r:~0,4!"=="    " if not "!_r:~4,1!"==" " (
    set "_k=!_r: =!"
    set "_k=!_k:"=!"
    if "!_k!"=="name" (
      call :clean_json_value
      set "_jn=!_v!"
    )
    if "!_k!"=="catalog_type" (
      call :clean_json_value
      set "_jt=!_v!"
    )
  )
)
exit /b 0

:catalog_emit
if not defined _jn exit /b 0
set /a CA_N+=1
set "CA_NAME_!CA_N!=!_jn!"
set "CA_TYPE_!CA_N!=!_jt!"
set "_jn="
set "_jt="
exit /b 0

:catalog_row
set "_num=    %~1"
set "_nm=!CA_NAME_%~1!"
call :pad _nm 40
set "_ty="
if defined CA_TYPE_%~1 set "_ty=!CA_TYPE_%~1!"
if defined _ty set "_ty=!_ty:_CATALOG=!"
if /i "!_ty!"=="MANAGED" set "_ty="
if /i "!_ty!"=="DELTASHARING" set "_ty=Delta Sharing"
if /i "!_ty!"=="FOREIGN" set "_ty=foreign"
if /i "!_ty!"=="SYSTEM" set "_ty=system"
if /i "!_ty!"=="INTERNAL" set "_ty=internal"
echo  !cKey!!_num:~-4!!c0!  !_nm! !cDim!!_ty!!c0!
exit /b 0

:load_schemas
rem %1 = catalog -> SH_N, SH_NAME_i - one call
set "SH_N=0"
call :dbx schemas list "%~1" -p "!DBX_PROFILE!" -o json
if not "!DBX_RC!"=="0" exit /b 1
set "_jn="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_r=%%a"
  set "_v=%%b"
  if "!_r!"=="  }" call :schema_emit
  if "!_r!"=="  }," call :schema_emit
  if "!_r:~0,4!"=="    " if not "!_r:~4,1!"==" " (
    set "_k=!_r: =!"
    set "_k=!_k:"=!"
    if "!_k!"=="name" (
      call :clean_json_value
      set "_jn=!_v!"
    )
  )
)
exit /b 0

:schema_emit
if not defined _jn exit /b 0
set /a SH_N+=1
set "SH_NAME_!SH_N!=!_jn!"
set "_jn="
exit /b 0

:schema_row
set "_num=    %~1"
set "_tag="
if "!SH_NAME_%~1!"=="information_schema" set "_tag=  !cDim!views that describe this catalog!c0!"
echo  !cKey!!_num:~-4!!c0!  !SH_NAME_%~1!!_tag!
exit /b 0

:load_tables
rem %1 = catalog, %2 = schema -> TL_N and TL_*, retention included - one call. Columns are
rem left out to keep it small; a CLI too old for that flag gets them anyway
set "TL_N=0"
call :dbx tables list "%~1" "%~2" -p "!DBX_PROFILE!" --omit-columns -o json
if not "!DBX_RC!"=="0" (
  findstr /i /c:"unknown flag" "%ERRF%" >nul 2>&1
  if errorlevel 1 exit /b 1
  call :dbx tables list "%~1" "%~2" -p "!DBX_PROFILE!" -o json
  if not "!DBX_RC!"=="0" exit /b 1
)
set "_tk=1"
call :parse_tables
set "_tk="
exit /b 0

:tl_add_catalog
rem %1 = catalog. Adds its tables whose name contains Q_TAB - one call
set "_c=%~1"
if "!_c:~0,2!"=="__" exit /b 0
set "_pat=%%!Q_TAB!%%"
set "DBX_ARGS=tables list-summaries "!_c!" --table-name-pattern "!_pat!" -p "!DBX_PROFILE!" -o json"
call :dbx_args
if not "!DBX_RC!"=="0" (
  call :first_err _e
  echo   !cDim!!_c!: not read. !_e!!c0!
  exit /b 0
)
set "_before=!TL_N!"
call :parse_tables
set /a _hits=TL_N-_before
echo   !_c!: !_hits! found
exit /b 0

:parse_tables
rem OUTF = a JSON list of tables or table summaries -> added to TL_*. _tk=1 marks their
rem retention as known, _tskipis leaves out information_schema
set "_tn="
set "_tt="
set "_tf="
set "_tl="
set "_td="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_r=%%a"
  set "_v=%%b"
  if "!_r!"=="  }" call :tl_emit
  if "!_r!"=="  }," call :tl_emit
  set "_k=!_r: =!"
  set "_k=!_k:"=!"
  if "!_k!"=="delta.logRetentionDuration" (
    call :clean_json_value
    set "_tl=!_v!"
  )
  if "!_k!"=="delta.deletedFileRetentionDuration" (
    call :clean_json_value
    set "_td=!_v!"
  )
  if "!_r:~0,4!"=="    " if not "!_r:~4,1!"==" " (
    if "!_k!"=="full_name" (
      call :clean_json_value
      set "_tn=!_v!"
    )
    if "!_k!"=="table_type" (
      call :clean_json_value
      set "_tt=!_v!"
    )
    if "!_k!"=="data_source_format" (
      call :clean_json_value
      set "_tf=!_v!"
    )
  )
)
exit /b 0

:tl_emit
if not defined _tn exit /b 0
if defined _tskipis if not "!_tn:.information_schema.=!"=="!_tn!" goto :tl_emit_clear
set /a TL_N+=1
set "TL_NAME_!TL_N!=!_tn!"
set "TL_TYPE_!TL_N!=!_tt!"
set "TL_FMT_!TL_N!=!_tf!"
set "TL_LOG_!TL_N!=!_tl!"
set "TL_DEL_!TL_N!=!_td!"
set "TL_KNOWN_!TL_N!=!_tk!"
:tl_emit_clear
set "_tn="
set "_tt="
set "_tf="
set "_tl="
set "_td="
exit /b 0

:tl_visible
rem VISF = numbers of the list entries whose name contains TL_FILTER, V_N = how many
(
  for /l %%i in (1,1,!TL_N!) do echo(!TL_NAME_%%i!
) > "%NAMEF%"
if defined TL_FILTER (
  findstr /i /l /n /c:"!TL_FILTER!" "%NAMEF%" > "%HITF%"
) else (
  findstr /n /r /c:".*" "%NAMEF%" > "%HITF%"
)
set "V_N=0"
(
  for /f "usebackq tokens=1 delims=:" %%n in ("%HITF%") do (
    set /a V_N+=1
    echo(%%n
  )
) > "%VISF%"
exit /b 0

:tl_row
rem %1 = list entry: number, name, type and its two retention settings
set "_num=    %~1"
set "_nm=!TL_NAME_%~1!"
call :pad _nm 52
set "_ty=!TL_TYPE_%~1!"
if not defined _ty set "_ty=?"
if /i "!_ty!"=="MATERIALIZED_VIEW" set "_ty=MAT VIEW"
if /i "!_ty!"=="STREAMING_TABLE" set "_ty=STREAMING"
if /i "!_ty!"=="METRIC_VIEW" set "_ty=METRIC"
call :pad _ty 10
call :tl_alterable %~1
if errorlevel 1 (
  echo  !cKey!!_num:~-4!!c0!  !_nm! !_ty! !cDim!!_why!!c0!
  exit /b 0
)
if not defined TL_KNOWN_%~1 (
  echo  !cKey!!_num:~-4!!c0!  !_nm! !_ty! !cDim!?             ?!c0!
  exit /b 0
)
call :ret_cell "!TL_LOG_%~1!" 30 13
set "_c1=!_cell!"
call :ret_cell "!TL_DEL_%~1!" 7 13
echo  !cKey!!_num:~-4!!c0!  !_nm! !_ty! !_c1! !_cell!
exit /b 0

:tl_fill
rem %1 = list entry. Reads that table when its retention is not known yet - one call
if defined TL_KNOWN_%~1 exit /b 0
set "TI_ERR="
if defined _prog set /a _done+=1
if defined _prog if defined ESC <nul set /p "=!ESC![1G!ESC![K   Table !_done!: !TL_NAME_%~1!"
if defined _prog if not defined ESC <nul set /p "=."
call :load_table "!TL_NAME_%~1!"
if errorlevel 1 (
  call :first_err TI_ERR
  exit /b 0
)
call :tl_from_ti %~1
exit /b 0

:tl_from_ti
rem %1 = list entry. Copies the table just read into it
set "TL_TYPE_%~1=!TI_TYPE!"
set "TL_FMT_%~1=!TI_FMT!"
set "TL_LOG_%~1=!TI_LOG!"
set "TL_DEL_%~1=!TI_DEL!"
set "TL_KNOWN_%~1=1"
exit /b 0

:tl_alterable
rem %1 = list entry. errorlevel 0 when retention can be set on it, else _why
call :can_retain "!TL_TYPE_%~1!" "!TL_FMT_%~1!"
exit /b

:can_retain
rem %1 = table type, %2 = format, empty when not known yet. errorlevel 0 when ALTER TABLE
rem can set its retention, else _why says what it is
set "_why="
if /i "%~1"=="VIEW" set "_why=view"
if /i "%~1"=="METRIC_VIEW" set "_why=metric view"
if /i "%~1"=="MATERIALIZED_VIEW" set "_why=materialized view"
if /i "%~1"=="STREAMING_TABLE" set "_why=streaming table"
if /i "%~1"=="FOREIGN" set "_why=foreign table"
if not defined _why if not "%~2"=="" if /i not "%~2"=="DELTA" set "_why=%~2 table, not Delta"
if defined _why exit /b 1
exit /b 0

:can_history
rem %1 = table type, %2 = format. errorlevel 0 when it has a Delta history, else _why
call :can_retain "%~1" "%~2"
if not errorlevel 1 exit /b 0
if "!_why!"=="materialized view" exit /b 0
if "!_why!"=="streaming table" exit /b 0
exit /b 1

:tl_pick
rem Asks for numbers from the list shown -> T_N and T_E_i, the entry numbers, and T_NS, the
rem count as text: 1 table or 3 tables. Leaves out what cannot get a retention. errorlevel 1 = back
set "_vis= "
set "_ex="
set "_exn=0"
for /f "usebackq delims=" %%n in ("%VISF%") do (
  set "_vis=!_vis!%%n "
  if !_exn! lss 2 set "_ex=!_ex! %%n"
  set /a _exn+=1
)
echo   Type the numbers of the tables, with a space between them. For example:!_ex!
echo   Type A for all the tables.
:tl_pick_ask
set "_in="
set /p "_in=!c0!   Table numbers (blank = back): "
if not defined _in exit /b 1
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in exit /b 1
if /i "!_in!"=="A" set "_in=!_vis!"
for /f "eol=, delims=0123456789, " %%x in ("!_in!") do (
  echo   !cErr!Type only table numbers from the list, or A for all.!c0!
  goto :tl_pick_ask
)
set "T_N=0"
set "_bad="
set "_left="
set "_leftn=0"
for %%t in (!_in!) do (
  if "!_vis: %%t =!"=="!_vis!" (set "_bad=!_bad! %%t") else call :tl_pick_add %%t
)
for /l %%i in (1,1,!T_N!) do set "T_IN_!T_E_%%i!="
if defined _bad (
  echo   !cErr!These numbers are not in the list:!_bad!!c0!
  goto :tl_pick_ask
)
if defined _left (
  if not "!_left:~18!"=="" set "_left= !_leftn! tables"
  echo   !cDim!BrickBat does not change views, pipeline tables and tables that are not Delta:!_left!!c0!
)
if "!T_N!"=="0" (
  echo   !cErr!Type the numbers of Delta tables.!c0!
  goto :tl_pick_ask
)
set "T_NS=!T_N! tables"
if "!T_N!"=="1" set "T_NS=1 table"
exit /b 0

:tl_pick_add
rem %1 = list entry number. Adds it to T_E_i once, or to _left once
if defined T_IN_%~1 exit /b 0
call :tl_alterable %~1
if errorlevel 1 (
  set "_lx=!_left! "
  if "!_lx: %~1 =!"=="!_lx!" (
    set "_left=!_left! %~1"
    set /a _leftn+=1
  )
  exit /b 0
)
set "T_IN_%~1=1"
set /a T_N+=1
set "T_E_!T_N!=%~1"
exit /b 0

:load_table
rem %1 = full name -> TI_* its basics and retention, TC_N, TC_NAME_i and TC_TYPE_i its
rem columns - one call. Top-level keys are two spaces in, a column's own keys six
for %%v in (NAME TYPE FMT OWNER CAT CBY UAT UBY LOC COMMENT LOG DEL PO APP) do set "TI_%%v="
set "TC_N=0"
call :dbx tables get "%~1" -p "!DBX_PROFILE!" -o json
if not "!DBX_RC!"=="0" exit /b 1
set "_sec="
set "_cn="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_r=%%a"
  set "_v=%%b"
  set "_k=!_r: =!"
  set "_k=!_k:"=!"
  if "!_r:~0,2!"=="  " if not "!_r:~2,1!"==" " (
    set "_sec=!_k!"
    if "!_k!"=="full_name" call :ti_set NAME
    if "!_k!"=="table_type" call :ti_set TYPE
    if "!_k!"=="data_source_format" call :ti_set FMT
    if "!_k!"=="owner" call :ti_set OWNER
    if "!_k!"=="created_at" call :ti_set CAT
    if "!_k!"=="created_by" call :ti_set CBY
    if "!_k!"=="updated_at" call :ti_set UAT
    if "!_k!"=="updated_by" call :ti_set UBY
    if "!_k!"=="storage_location" call :ti_set LOC
    if "!_k!"=="comment" call :ti_set COMMENT
  )
  if "!_sec!"=="properties" (
    if "!_k!"=="delta.logRetentionDuration" call :ti_set LOG
    if "!_k!"=="delta.deletedFileRetentionDuration" call :ti_set DEL
    if "!_k!"=="delta.appendOnly" call :ti_set APP
  )
  if "!_sec!"=="effective_predictive_optimization_flag" if "!_k!"=="value" call :ti_set PO
  if "!_sec!"=="columns" if "!_r:~0,6!"=="      " if not "!_r:~6,1!"==" " (
    if "!_k!"=="name" (
      call :clean_json_value
      set "_cn=!_v!"
    )
    if "!_k!"=="type_text" call :tc_emit
  )
)
if not defined TI_NAME set "TI_NAME=%~1"
exit /b 0

:ti_set
rem %1 = the TI_ variable that gets _v
call :clean_json_value
if defined _v (
  set "_v=!_v:\u0026=&!"
  set "_v=!_v:\u003c=<!"
  set "_v=!_v:\u003e=>!"
)
set "TI_%~1=!_v!"
exit /b 0

:tc_emit
call :clean_json_value
set /a TC_N+=1
set "TC_NAME_!TC_N!=!_cn!"
set "TC_TYPE_!TC_N!=!_v!"
set "_cn="
exit /b 0

:column_row
set "_num=    %~1"
set "_nm=!TC_NAME_%~1!"
call :pad _nm 40
echo  !cKey!!_num:~-4!!c0!  !_nm! !cDim!!TC_TYPE_%~1!!c0!
exit /b 0

rem ============================================================================
rem  SUBROUTINES - retention
rem  delta.logRetentionDuration: how long the table history is kept - time travel
rem    and DESCRIBE HISTORY reach back this far. Default interval 30 days.
rem  delta.deletedFileRetentionDuration: how long VACUUM keeps data files the
rem    table no longer uses. Default interval 7 days.
rem ============================================================================
:ask_retention
rem %1 = steps: show the step labels, for many tables. -> R_LOG and R_DEL: a number of days,
rem D for the default, or empty to keep. errorlevel 1 = back
if "%~1"=="steps" echo   !cHead!Step 1 of 3: History!c0!
echo   Time travel and DESCRIBE HISTORY go back this number of days. The default is 30 days.
:ask_ret_log
set "R_LOG="
set /p "R_LOG=!c0!   History in days (blank = keep, D = default): "
call :ret_input R_LOG
if errorlevel 1 goto :ask_ret_log
echo(
if "%~1"=="steps" echo   !cHead!Step 2 of 3: Deleted files!c0!
echo   VACUUM keeps the files that a table does not use for this number of days. The default is 7 days.
echo   Time travel uses the history and these files. The shorter of the two sets its limit.
if not defined R_LOG echo   !cDim!The history does not change. If you leave this blank too, BrickBat goes back.!c0!
:ask_ret_del
set "R_DEL="
set /p "R_DEL=!c0!   Deleted files in days (blank = keep, D = default): "
call :ret_input R_DEL
if errorlevel 1 goto :ask_ret_del
if not defined R_LOG if not defined R_DEL exit /b 1
exit /b 0

:ret_input
rem %1 = variable. Cleans it to empty, D, or days from 1 to 36500. errorlevel 1 = not valid
if not defined %~1 exit /b 0
set "%~1=!%~1:"=!"
if not defined %~1 exit /b 0
set "%~1=!%~1: =!"
if not defined %~1 exit /b 0
if /i "!%~1!"=="D" (
  set "%~1=D"
  exit /b 0
)
:ret_input_zero
if "!%~1:~0,1!"=="0" if not "!%~1!"=="0" (
  set "%~1=!%~1:~1!"
  goto :ret_input_zero
)
set "_bad="
for /f "eol=0 delims=0123456789" %%x in ("!%~1!") do set "_bad=1"
if not defined _bad if not "!%~1:~5!"=="" set "_bad=1"
if not defined _bad if !%~1! lss 1 set "_bad=1"
if not defined _bad if !%~1! gtr 36500 set "_bad=1"
if not defined _bad exit /b 0
echo   !cErr!Type a number of days from 1 to 36500, D for the default, or leave it blank.!c0!
exit /b 1

:ret_plan
rem _cl, _cd = the current values, R_LOG, R_DEL = the change -> _nl, _nd = the new values,
rem _chg when something changes, _set and _unset for ALTER TABLE, _pl and _pd to show
set "_chg="
set "_set="
set "_unset="
set "_nl=!_cl!"
if "!R_LOG!"=="D" set "_nl="
if defined R_LOG if not "!R_LOG!"=="D" set "_nl=interval !R_LOG! days"
set "_nd=!_cd!"
if "!R_DEL!"=="D" set "_nd="
if defined R_DEL if not "!R_DEL!"=="D" set "_nd=interval !R_DEL! days"
call :ret_short "!_cl!" 30
set "_pl=!_o!"
if /i not "!_nl!"=="!_cl!" (
  set "_chg=1"
  call :ret_short "!_nl!" 30
  set "_pl=!_pl! → !_o!"
  if defined _nl (set "_set='delta.logRetentionDuration' = '!_nl!'") else set "_unset='delta.logRetentionDuration'"
)
call :ret_short "!_cd!" 7
set "_pd=!_o!"
if /i not "!_nd!"=="!_cd!" (
  set "_chg=1"
  call :ret_short "!_nd!" 7
  set "_pd=!_pd! → !_o!"
  set "_pk='delta.deletedFileRetentionDuration'"
  if defined _nd (
    if defined _set (set "_set=!_set!, !_pk! = '!_nd!'") else set "_set=!_pk! = '!_nd!'"
  ) else (
    if defined _unset (set "_unset=!_unset!, !_pk!") else set "_unset=!_pk!"
  )
)
exit /b 0

:ret_short
rem %1 = property value, %2 = default days -> _o, like 30 days or 7 days, default
set "_o=%~1"
if not defined _o (
  set "_o=%~2 days, default"
  exit /b 0
)
if /i "!_o:~0,9!"=="interval " set "_o=!_o:~9!"
exit /b 0

:ret_cell
rem %1 = property value, %2 = default days, %3 = width -> _cell, dimmed when it is the default
set "_o=%~1"
set "_cc="
if not defined _o (
  set "_o=%~2 days"
  set "_cc=!cDim!"
)
if /i "!_o:~0,9!"=="interval " set "_o=!_o:~9!"
call :pad _o %~3
set "_cell=!_cc!!_o!!c0!"
exit /b 0

:ret_days
rem %1 = property value, %2 = default days -> _rd = days, empty when BrickBat can't tell
set "_rd="
set "_x=%~1"
if not defined _x (
  set "_rd=%~2"
  exit /b 0
)
if /i "!_x:~0,9!"=="interval " set "_x=!_x:~9!"
set "_n="
set "_un="
for /f "tokens=1,2" %%a in ("!_x!") do (
  set "_n=%%a"
  set "_un=%%b"
)
if not defined _n exit /b 0
if not defined _un exit /b 0
for /f "delims=0123456789" %%y in ("!_n!") do exit /b 0
:ret_days_zero
if "!_n:~0,1!"=="0" if not "!_n!"=="0" (
  set "_n=!_n:~1!"
  goto :ret_days_zero
)
if not "!_n:~6!"=="" exit /b 0
if /i "!_un:~0,3!"=="day" set /a _rd=_n
if /i "!_un:~0,4!"=="week" set /a _rd=_n*7
if /i "!_un:~0,4!"=="hour" set /a _rd=_n/24
exit /b 0

:ret_warn
rem %1 = indent. Warns about _nl and _nd, the retention a table has or gets
call :ret_days "!_nl!" 30
set "_wl=!_rd!"
call :ret_days "!_nd!" 7
set "_wd=!_rd!"
if defined _wd if !_wd! lss 7 (
  echo %~1  !cWarn!A deleted-file retention of less than 7 days is a risk.!c0!
  echo %~1  !cWarn!VACUUM can delete files that a long query or a slow write still uses.!c0!
)
if defined _wl if defined _wd if !_wl! lss !_wd! echo %~1  !cWarn!The history is shorter than the deleted files. Time travel goes back only !_wl! days.!c0!
exit /b 0

:ret_apply
rem %1 = full table name, _set and _unset from :ret_plan -> _rc 0 when done, else SQL_ERR
set "_rc=1"
call :sql_name "%~1"
if errorlevel 1 (
  set "SQL_ERR=BrickBat cannot change this table. The name must have letters, digits, - and _ only."
  exit /b 1
)
if defined _set (
  set "SQL_STMT=ALTER TABLE !_q! SET TBLPROPERTIES (!_set!)"
  call :sql_run
  if errorlevel 1 exit /b 1
)
if defined _unset (
  set "SQL_STMT=ALTER TABLE !_q! UNSET TBLPROPERTIES IF EXISTS (!_unset!)"
  call :sql_run
  if errorlevel 1 exit /b 1
)
set "_rc=0"
exit /b 0

rem ============================================================================
rem  SUBROUTINES - SQL warehouses and statements
rem  warehouses.txt in STATE_DIR holds one line per workspace: its URL, the id
rem  and the name of the warehouse picked there.
rem ============================================================================
:wh_load
rem The warehouse picked for the active workspace -> WH_ID, WH_NAME
set "WH_ID="
set "WH_NAME="
if not defined DBX_HOST exit /b 0
if not exist "%WH_FILE%" exit /b 0
call :fav_host "!DBX_HOST!"
for /f "usebackq tokens=1,2,*" %%a in ("%WH_FILE%") do if /i "%%a"=="!_fh!" (
  set "WH_ID=%%b"
  set "WH_NAME=%%c"
)
exit /b 0

:wh_ensure
rem errorlevel 0 when a warehouse is picked for the active workspace - asks for one if not
call :wh_load
if defined WH_ID exit /b 0
call :wh_pick
exit /b

:wh_pick
rem Lists the SQL warehouses - one call - and remembers the one picked. errorlevel 1 = none
call :screen "SQL warehouse"
echo(
echo   !cDim!BrickBat reads the SQL warehouses.!c0!
call :dbx warehouses list -p "!DBX_PROFILE!" -o json
if not "!DBX_RC!"=="0" (
  echo(
  call :show_err
  call :pause_any
  exit /b 1
)
set "WL_N=0"
set "_wi="
set "_wn="
set "_ws="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_r=%%a"
  set "_v=%%b"
  if "!_r!"=="  }" call :wl_emit
  if "!_r!"=="  }," call :wl_emit
  if "!_r:~0,4!"=="    " if not "!_r:~4,1!"==" " (
    set "_k=!_r: =!"
    set "_k=!_k:"=!"
    if "!_k!"=="id" (
      call :clean_json_value
      set "_wi=!_v!"
    )
    if "!_k!"=="name" (
      call :clean_json_value
      set "_wn=!_v!"
    )
    if "!_k!"=="state" (
      call :clean_json_value
      set "_ws=!_v!"
    )
  )
)
call :screen "SQL warehouse"
echo(
if "!WL_N!"=="0" (
  echo   There is no SQL warehouse that you can use.
  echo   Ask for CAN USE on a warehouse, or create a warehouse in the workspace.
  call :pause_any
  exit /b 1
)
echo   Select a SQL warehouse. BrickBat uses it to make changes and to read the history.
echo   !cDim!If the warehouse is stopped, it starts. It stops again after its auto-stop time.!c0!
echo(
for /l %%i in (1,1,!WL_N!) do call :wl_row %%i
echo(
call :pick_number !WL_N! "   Warehouse number (blank = back): "
if not defined PICK exit /b 1
for %%i in (!PICK!) do (
  set "WH_ID=!WL_ID_%%i!"
  set "WH_NAME=!WL_NAME_%%i!"
)
call :fav_host "!DBX_HOST!"
if exist "%WH_FILE%" (
  (
    for /f "usebackq tokens=1,* delims= " %%a in ("%WH_FILE%") do if /i not "%%a"=="!_fh!" echo(%%a %%b
  ) > "%FAVTMP%"
  move /y "%FAVTMP%" "%WH_FILE%" >nul 2>&1
)
(>>"%WH_FILE%" echo(!_fh! !WH_ID! !WH_NAME!) 2>nul
exit /b 0

:wl_emit
if not defined _wi exit /b 0
if /i "!_ws:~0,6!"=="DELETE" goto :wl_emit_clear
set /a WL_N+=1
set "WL_ID_!WL_N!=!_wi!"
set "WL_NAME_!WL_N!=!_wn!"
set "WL_STATE_!WL_N!=!_ws!"
:wl_emit_clear
set "_wi="
set "_wn="
set "_ws="
exit /b 0

:wl_row
set "_num=    %~1"
set "_nm=!WL_NAME_%~1!"
call :pad _nm 44
set "_st=!WL_STATE_%~1!"
set "_sc=!cWarn!"
if /i "!_st!"=="RUNNING" set "_sc=!cOk!"
if /i "!_st!"=="STOPPED" set "_sc=!cDim!"
echo  !cKey!!_num:~-4!!c0!  !_nm! !_sc!!_st!!c0!
exit /b 0

:sql_name
rem %1 = catalog.schema.table -> _q = `catalog`.`schema`.`table`. errorlevel 1 when a name
rem has characters other than letters, digits, - and _
set "_q="
set "_x=%~1"
if not defined _x exit /b 1
call :bad_chars _x ""
if not errorlevel 1 exit /b 1
for /f "tokens=1-3 delims=." %%a in ("!_x!") do if not "%%c"=="" set "_q=`%%a`.`%%b`.`%%c`"
if not defined _q exit /b 1
exit /b 0

:sql_run
rem SQL_STMT on warehouse WH_ID of the active profile -> errorlevel 0 when it succeeded, else
rem SQL_ERR. Its answer stays in OUTF. Waits up to five minutes for a warehouse that starts.
rem The request goes in a file, so no quote in it is parsed by cmd
set "SQL_ERR="
>"%REQF%" echo({"warehouse_id": "!WH_ID!", "statement": "!SQL_STMT!", "wait_timeout": "30s", "on_wait_timeout": "CONTINUE"}
set "DBX_ARGS=api post /api/2.0/sql/statements --json "@!REQF!" -p "!DBX_PROFILE!""
call :dbx_args
if not "!DBX_RC!"=="0" goto :sql_run_failed
call :sql_parse
set "_tries=0"
:sql_run_wait
if "!SQL_STATE!"=="SUCCEEDED" exit /b 0
if "!SQL_STATE!"=="PENDING" goto :sql_run_more
if "!SQL_STATE!"=="RUNNING" goto :sql_run_more
if not defined SQL_ERR set "SQL_ERR=The statement ended as !SQL_STATE!."
if not defined SQL_STATE set "SQL_ERR=BrickBat does not understand the answer from the SQL warehouse."
exit /b 1
:sql_run_more
if not defined SQL_ID (
  set "SQL_ERR=The SQL warehouse did not give a statement ID. BrickBat cannot wait for the result."
  exit /b 1
)
set /a _tries+=1
if !_tries! gtr 100 (
  set "DBX_ARGS=api post /api/2.0/sql/statements/!SQL_ID!/cancel -p "!DBX_PROFILE!""
  call :dbx_args
  set "SQL_ERR=The warehouse did not finish in 5 minutes. BrickBat cancelled the statement."
  exit /b 1
)
if "!_tries!"=="1" echo   !cDim!The warehouse is not ready. BrickBat waits for it for a maximum of 5 minutes.!c0!
ping -n 4 127.0.0.1 >nul 2>&1
set "DBX_ARGS=api get /api/2.0/sql/statements/!SQL_ID! -p "!DBX_PROFILE!""
call :dbx_args
if not "!DBX_RC!"=="0" goto :sql_run_failed
call :sql_parse
goto :sql_run_wait
:sql_run_failed
call :first_err SQL_ERR
if not "!SQL_ERR:arehouse=!"=="!SQL_ERR!" set "SQL_ERR=!SQL_ERR!  To select a different warehouse, press W in Tables."
exit /b 1

:sql_parse
rem OUTF = an answer of the Statement Execution API -> SQL_STATE, SQL_ID, SQL_ERR
set "SQL_STATE="
set "SQL_ID="
set "_m="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_k=%%a"
  set "_k=!_k: =!"
  set "_k=!_k:"=!"
  set "_v=%%b"
  if "!_k!"=="statement_id" if not defined SQL_ID (
    call :clean_json_value
    set "SQL_ID=!_v!"
  )
  if "!_k!"=="state" if not defined SQL_STATE (
    call :clean_json_value
    set "SQL_STATE=!_v!"
  )
  if "!_k!"=="message" if not defined _m (
    call :clean_json_value
    set "_m=!_v!"
  )
)
if not defined SQL_STATE for %%s in (SUCCEEDED FAILED CANCELED CLOSED PENDING RUNNING) do (
  if not defined SQL_STATE findstr /c:"\"%%s\"" "%OUTF%" >nul 2>&1 && set "SQL_STATE=%%s"
)
if not defined _m exit /b 0
rem The first line of the message, without the SQL it quotes
set "_m=!_m:\n=|!"
for /f "tokens=1 delims=|" %%m in ("!_m!") do set "_m=%%m"
set "_m=!_m:\u0026=&!"
set "_m=!_m:\u003c=<!"
set "_m=!_m:\u003e=>!"
set "SQL_ERR=!_m!"
exit /b 0

:sql_result
rem The rows of the last statement in OUTF -> RC_N and RC_NAME_i the column names, RR_N the
rem rows, R_r_c the values, empty for null. The rows come as JSON arrays of strings
set "RC_N=0"
set "RR_N=0"
set "_sec="
set "_inrow="
set "_vi="
for /f "usebackq delims=" %%l in ("%OUTF%") do (
  set "_l=%%l"
  call :sql_result_line
)
exit /b 0

:sql_result_line
set "_u=!_l: =!"
set "_u=!_u:"=!"
if defined _inrow goto :sql_result_value
if "!_sec!"=="cols" (
  if "!_u!"=="]" set "_sec="
  if "!_u!"=="]," set "_sec="
  if "!_u:~0,5!"=="name:" (
    set "_u=!_u:~5!"
    if "!_u:~-1!"=="," set "_u=!_u:~0,-1!"
    set /a RC_N+=1
    set "RC_NAME_!RC_N!=!_u!"
  )
  exit /b 0
)
if "!_sec!"=="data" (
  if "!_u!"=="]" set "_sec="
  if "!_u!"=="]," set "_sec="
  if "!_u!"=="[" (
    set /a RR_N+=1
    set "_col=0"
    set "_inrow=1"
    if not defined _vi for /l %%i in (0,1,30) do if "!_l:~%%i,1!"=="[" if not defined _vi set /a _vi=%%i+2
  )
  exit /b 0
)
if "!_u!"=="columns:[" set "_sec=cols"
if "!_u!"=="data_array:[" set "_sec=data"
exit /b 0
:sql_result_value
rem A value is indented deeper than the bracket that closes its row
set "_t=!_l:~%_vi%!"
if not defined _t (
  set "_inrow="
  exit /b 0
)
set /a _col+=1
if "!_t:~-1!"=="," set "_t=!_t:~0,-1!"
if "!_t!"=="null" (
  set "R_!RR_N!_!_col!="
  exit /b 0
)
set "_t=!_t:~1,-1!"
if defined _t (
  set "_t=!_t:\"="!"
  set "_t=!_t:\u0026=&!"
  set "_t=!_t:\u003c=<!"
  set "_t=!_t:\u003e=>!"
  set "_t=!_t:\\=\!"
)
set "R_!RR_N!_!_col!=!_t!"
exit /b 0

:sql_col
rem %1 = column name -> _ci = its number in the last result, 0 when it has none. Case is
rem ignored: SHOW TABLES DROPPED can name tableId tableid
set "_ci=0"
for /l %%i in (1,1,!RC_N!) do if /i "!RC_NAME_%%i!"=="%~1" set "_ci=%%i"
exit /b 0

rem ============================================================================
rem  SUBROUTINES - dropped tables
rem ============================================================================
:dt_schemas
rem The schemas of UD_CAT to look in: all but information_schema, or those whose name contains
rem DS_FILTER -> DS_N, DS_i
set "DS_N=0"
set "_flt=!DS_FILTER!"
for /l %%i in (1,1,!SH_N!) do (
  set "_x=!SH_NAME_%%i!"
  set "_hit=1"
  if "!_x!"=="information_schema" set "_hit="
  if defined _flt call :name_has _x
  if defined _hit (
    set /a DS_N+=1
    set "DS_!DS_N!=!_x!"
  )
)
exit /b 0

:dt_read_schema
rem %1 = a number in DS. Its dropped tables -> the next DT entries, or DT_BAD and DT_ERR when
rem the statement fails
set "_sch=!DS_%~1!"
set /a _done+=1
if !DS_N! gtr 1 (
  if defined ESC <nul set /p "=!ESC![1G!ESC![K   !_done! of !DS_N!: !_sch!"
  if not defined ESC <nul set /p "=."
)
set "SQL_STMT=SHOW TABLES DROPPED IN `!UD_CAT!`.`!_sch!` LIMIT !DROPPED_LIMIT!"
call :sql_run
if errorlevel 1 (
  set /a DT_BAD+=1
  if not defined DT_ERR set "DT_ERR=!SQL_ERR!"
  exit /b 0
)
call :sql_result
if !RR_N! geq !DROPPED_LIMIT! set /a DT_MORE+=1
for %%n in (catalogName schemaName tableName tableId tableType deletedAt createdAt createdBy owner comment) do (
  call :sql_col %%n
  set "DX_%%n=!_ci!"
)
for /l %%r in (1,1,!RR_N!) do call :dt_add %%r
exit /b 0

:dt_add
rem %1 = a row of SHOW TABLES DROPPED -> the next DT entry
for /f "tokens=1-10" %%a in ("!DX_catalogName! !DX_schemaName! !DX_tableName! !DX_tableId! !DX_tableType! !DX_deletedAt! !DX_createdAt! !DX_createdBy! !DX_owner! !DX_comment!") do (
  set "_dc=!R_%~1_%%a!"
  set "_ds=!R_%~1_%%b!"
  set "_dn=!R_%~1_%%c!"
  set "_did=!R_%~1_%%d!"
  set "_dty=!R_%~1_%%e!"
  set "_dat=!R_%~1_%%f!"
  set "_dca=!R_%~1_%%g!"
  set "_dcb=!R_%~1_%%h!"
  set "_dow=!R_%~1_%%i!"
  set "_dcm=!R_%~1_%%j!"
)
if not defined _dn exit /b 0
if not defined _dc set "_dc=!UD_CAT!"
if not defined _ds set "_ds=!_sch!"
set /a DT_N+=1
set "DT_FULL_!DT_N!=!_dc!.!_ds!.!_dn!"
set "DT_SHOW_!DT_N!=!_dn!"
if not defined UD_SCH set "DT_SHOW_!DT_N!=!_ds!.!_dn!"
set "DT_ID_!DT_N!=!_did!"
set "DT_TYPE_!DT_N!=!_dty!"
set "DT_AT_!DT_N!=!_dat!"
set "DT_CA_!DT_N!=!_dca!"
set "DT_CB_!DT_N!=!_dcb!"
set "DT_OWN_!DT_N!=!_dow!"
set "DT_CMT_!DT_N!=!_dcm!"
set "DT_DONE_!DT_N!="
exit /b 0

:dt_order
rem DT_O_k = the entry shown as number k: by when it was dropped, the last one first
for /l %%i in (1,1,!DT_N!) do set "DT_O_%%i=%%i"
if !DT_N! lss 2 exit /b 0
(
  for /l %%i in (1,1,!DT_N!) do (
    set "_k=!DT_AT_%%i!"
    if not defined _k set "_k=0"
    echo(!_k!#%%i
  )
) > "%SORTF%"
sort /r "%SORTF%" /o "%NAMEF%"
set "_k=0"
for /f "usebackq tokens=2 delims=#" %%i in ("%NAMEF%") do (
  set /a _k+=1
  set "DT_O_!_k!=%%i"
)
exit /b 0

:dt_row
rem %1 = a number in the list: name, type, when it was dropped and its owner. Skipped when the
rem name doesn't contain DT_FILTER
set "_i=!DT_O_%~1!"
set "_x=!DT_SHOW_%_i%!"
set "_hit=1"
set "_flt=!DT_FILTER!"
if defined _flt call :name_has _x
if not defined _hit exit /b 0
set /a _shown+=1
set "_num=    %~1"
set "_nm=!_x!"
call :pad _nm 44
call :dt_type "!DT_TYPE_%_i%!"
if "!_ty!"=="MATERIALIZED VIEW" set "_ty=MAT VIEW"
if "!_ty!"=="STREAMING TABLE" set "_ty=STREAMING"
call :pad _ty 10
call :dt_when "!DT_AT_%_i%!"
set "_w=!_when!"
set "_wc="
if defined DT_DONE_%_i% (
  set "_w=recovered"
  set "_wc=!cOk!"
)
call :pad _w 16
echo  !cKey!!_num:~-4!!c0!  !_nm! !_ty! !_wc!!_w!!c0!  !cDim!!DT_OWN_%_i%!!c0!
exit /b 0

:dt_type
rem %1 = a table type as SHOW TABLES DROPPED gives it -> _ty in capitals, with spaces for _
set "_ty=%~1"
if not defined _ty set "_ty=?"
for %%c in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do set "_ty=!_ty:%%c=%%c!"
set "_ty=!_ty:_= !"
exit /b 0

:dt_when
rem %1 = a time as SHOW TABLES DROPPED gives it -> _when = YYYY-MM-DD HH:MM, or the value as it
rem came when it has another form
set "_when=%~1"
if not defined _when exit /b 0
call :only_digits _when
if errorlevel 1 goto :dt_when_text
call :ms_to_date "!_when!"
if defined _date set "_when=!_date:~0,16!"
exit /b 0
:dt_when_text
if not "!_when:~4,1!!_when:~7,1!"=="--" exit /b 0
set "_when=!_when:~0,16!"
set "_when=!_when:T= !"
exit /b 0

:ud_now
rem How long UD_NAME keeps dropped tables now -> UD_H in hours, UD_FROM = schema, catalog or
rem default: the schema's own setting, else its catalog's, else 7 days - one call each. SQL
rem can't read it. UD_FROM stays empty when it can't be read: UD_WHY = old for a CLI before
rem v1.5.0, which leaves the setting out of its answer, else the error is in ERRF
set "UD_H="
set "UD_FROM="
set "UD_WHY=old"
for /f "tokens=1,2 delims=v." %%a in ("!CLI_VER!") do (
  if %%a gtr 1 set "UD_WHY="
  if "%%a"=="1" if %%b geq 5 set "UD_WHY="
)
if defined UD_WHY exit /b 0
if defined UD_SCH (
  set "DBX_ARGS=schemas get "!UD_CAT!.!UD_SCH!" -p "!DBX_PROFILE!" -o json"
  call :dbx_args
  if not "!DBX_RC!"=="0" exit /b 0
  call :ud_hours
  if defined UD_H (
    set "UD_FROM=schema"
    exit /b 0
  )
)
set "DBX_ARGS=catalogs get "!UD_CAT!" -p "!DBX_PROFILE!" -o json"
call :dbx_args
if not "!DBX_RC!"=="0" exit /b 0
call :ud_hours
if defined UD_H (
  set "UD_FROM=catalog"
  exit /b 0
)
set "UD_H=168"
set "UD_FROM=default"
exit /b 0

:ud_hours
rem OUTF = a schema or a catalog -> UD_H = its custom_max_retention_hours, empty when it has
rem no setting of its own. Top-level keys are two spaces in
set "UD_H="
for /f "usebackq tokens=1,* delims=:" %%a in ("%OUTF%") do (
  set "_r=%%a"
  set "_v=%%b"
  if "!_r:~0,2!"=="  " if not "!_r:~2,1!"==" " (
    set "_k=!_r: =!"
    set "_k=!_k:"=!"
    if "!_k!"=="custom_max_retention_hours" (
      call :clean_json_value
      set "UD_H=!_v!"
    )
  )
)
if not defined UD_H exit /b 0
call :only_digits UD_H
if errorlevel 1 set "UD_H="
if defined UD_H if not "!UD_H:~6!"=="" set "UD_H="
exit /b 0

:ud_now_show
rem The line with how long UD_NAME keeps dropped tables now, from :ud_now
if "!UD_WHY!"=="old" (
  echo   !cDim!By default, Databricks keeps dropped tables for 7 days.!c0!
  echo   !cDim!To see the setting here, you must have Databricks CLI v1.5.0 or newer. Update it under Info.!c0!
  exit /b 0
)
if not defined UD_FROM (
  call :first_err _e
  echo   !cDim!By default, Databricks keeps dropped tables for 7 days. BrickBat could not read the setting:!c0!
  echo   !cErr!!_e!!c0!
  exit /b 0
)
set "_on=, the default"
if "!UD_FROM!"=="schema" set "_on=, set on the schema !UD_CAT!.!UD_SCH!"
if "!UD_FROM!"=="catalog" set "_on=, set on the catalog !UD_CAT!"
if "!UD_H!"=="0" (
  echo   Now: !cWarn!off!c0!!_on!.
  echo   UNDROP cannot recover the tables that users drop here.
  exit /b 0
)
set /a "_d=UD_H/24, _m=UD_H%%24"
set "_t=!UD_H! hours"
if "!_m!"=="0" set "_t=!_d! days"
echo   Now: !cHead!!_t!!c0!!_on!.
exit /b 0

rem ============================================================================
rem  SUBROUTINES - history
rem ============================================================================
:hist_row
rem %1 = a row of DESCRIBE HISTORY: version, time, operation and who, then a line with its
rem parameters and metrics. Rows whose operation doesn't contain TH_FILTER are skipped
for /f "tokens=1-6" %%a in ("!HX_version! !HX_timestamp! !HX_userName! !HX_operation! !HX_operationParameters! !HX_operationMetrics!") do (
  set "_hv=!R_%~1_%%a!"
  set "_hts=!R_%~1_%%b!"
  set "_hu=!R_%~1_%%c!"
  set "_hop=!R_%~1_%%d!"
  set "_hpa=!R_%~1_%%e!"
  set "_hme=!R_%~1_%%f!"
)
if not defined _hop set "_hop=?"
if defined TH_FILTER if "!_hop:%TH_FILTER%=!"=="!_hop!" exit /b 0
set /a _shown+=1
set "_ts="
if defined _hts set "_ts=!_hts:~0,16!"
if defined _ts set "_ts=!_ts:T= !"
call :pad _ts 16
set "_num=         !_hv!"
set "_oc="
for %%w in (VACUUM OPTIMIZE TBLPROPERTIES RESTORE) do if not "!_hop:%%w=!"=="!_hop!" set "_oc=!cWarn!"
set "_op=!_hop!"
call :pad _op 34
echo  !cKey!!_num:~-9!!c0!  !_ts!  !_oc!!_op!!c0! !cDim!!_hu!!c0!
call :json_flat _hpa
set "_line=!_jf!"
call :json_flat _hme
if defined _jf if defined _line (set "_line=!_line!|!_jf!") else set "_line=!_jf!"
if not defined _line exit /b 0
set "_line=!_line:|=   !"
if not "!_line:~104!"=="" set "_line=!_line:~0,101!..."
echo              !cDim!!_line!!c0!
exit /b 0

:hist_field
rem %1 = result row, %2 = column. Shows that column when it has a value, an object one entry
rem per line
set "_fv=!R_%~1_%~2!"
if not defined _fv exit /b 0
set "_fn=!RC_NAME_%~2!"
if "!_fv:~0,1!"=="{" goto :hist_field_obj
call :pad _fn 20
echo   !cDim!!_fn!!c0!!_fv!
exit /b 0
:hist_field_obj
echo   !cDim!!_fn!!c0!
call :json_flat _fv
if not defined _jf echo   !cDim!  none!c0!
:hist_field_next
if not defined _jf exit /b 0
set "_x=!_jf!"
set "_jf="
for /f "eol=| tokens=1* delims=|" %%a in ("!_x!") do (
  echo     %%a
  set "_jf=%%b"
)
goto :hist_field_next

:json_flat
rem %1 = variable that holds a flat JSON object -> _jf = its entries as key=value, separated
rem by |, without quotes
set "_jf="
if not defined %~1 exit /b 0
set "_jf=!%~1!"
if not "!_jf:~0,1!"=="{" (
  set "_jf="
  exit /b 0
)
set "_jf=!_jf:~1,-1!"
if not defined _jf exit /b 0
set "_jf=!_jf:":"==!"
set "_jf=!_jf:":==!"
rem The | is escaped: the quote in the search text ends the quoted part of this line
set "_jf=!_jf:,"=^|!"
set "_jf=!_jf:"=!"
exit /b 0

:human_size
rem %1 = a number of bytes -> _hs, like 12.3 GB
set "_hs="
set "_b=%~1"
if not defined _b exit /b 0
for /f "delims=0123456789" %%x in ("!_b!") do (
  set "_hs=!_b! bytes"
  exit /b 0
)
set "_len=0"
for /l %%i in (0,1,20) do if not "!_b:~%%i,1!"=="" set /a _len=%%i+1
if !_len! leq 3 (
  set "_hs=!_b! bytes"
  exit /b 0
)
set "_un=KB"
set "_k=3"
if !_len! gtr 6 (
  set "_un=MB"
  set "_k=6"
)
if !_len! gtr 9 (
  set "_un=GB"
  set "_k=9"
)
if !_len! gtr 12 (
  set "_un=TB"
  set "_k=12"
)
set /a _il=_len-_k
for %%i in (!_il!) do set "_hs=!_b:~0,%%i!.!_b:~%%i,1! !_un!"
exit /b 0

rem ============================================================================
rem  SUBROUTINES - favourites
rem  favourites.txt in STATE_DIR holds one line per favourite: workspace URL,
rem  scope name and backend type, separated by spaces. Scope names have none.
rem ============================================================================
:fav_host
rem %1 = workspace URL -> _fh = the same URL without a trailing slash
set "_fh=%~1"
if not defined _fh exit /b 0
if "!_fh:~-1!"=="/" set "_fh=!_fh:~0,-1!"
exit /b 0

:load_favs
rem Favourites of the active workspace -> FAV_N, FAV_SCOPE_i, FAV_TYPE_i
set "FAV_N=0"
if not defined DBX_HOST exit /b 0
if not exist "%FAV_FILE%" exit /b 0
call :fav_host "!DBX_HOST!"
for /f "usebackq tokens=1,2,3" %%a in ("%FAV_FILE%") do (
  if /i "%%a"=="!_fh!" (
    set /a FAV_N+=1
    set "FAV_SCOPE_!FAV_N!=%%b"
    set "FAV_TYPE_!FAV_N!=%%c"
  )
)
exit /b 0

:is_fav
rem %1 = workspace URL, %2 = scope. errorlevel 0 when the scope is a favourite there
if not exist "%FAV_FILE%" exit /b 1
call :fav_host "%~1"
if not defined _fh exit /b 1
for /f "usebackq tokens=1,2" %%a in ("%FAV_FILE%") do if /i "%%a"=="!_fh!" if "%%b"=="%~2" exit /b 0
exit /b 1

:fav_remove
rem %1 = workspace URL without a trailing slash, %2 = scope. Removes that favourite
if not exist "%FAV_FILE%" exit /b 0
(
  for /f "usebackq tokens=1,2,3" %%a in ("%FAV_FILE%") do (
    set "_keep=1"
    if /i "%%a"=="%~1" if "%%b"=="%~2" set "_keep="
    if defined _keep echo(%%a %%b %%c
  )
) > "%FAVTMP%"
move /y "%FAVTMP%" "%FAV_FILE%" >nul 2>&1
exit /b 0

rem ============================================================================
rem  SUBROUTINES - running the CLI, input and output helpers
rem ============================================================================
:dbx
rem Runs databricks with the given arguments. stdout to OUTF, stderr to ERRF,
rem exit code in DBX_RC. NO_COLOR keeps colour codes out of the captured output.
set "_nc=!NO_COLOR!"
set "NO_COLOR=1"
databricks %* >"%OUTF%" 2>"%ERRF%"
set "DBX_RC=!errorlevel!"
if defined _nc (set "NO_COLOR=!_nc!") else (set "NO_COLOR=")
exit /b !DBX_RC!

:typed_intro
rem Clears stray keys and says how to paste. _flush = leftover keys from a paste with line
rem breaks can be dropped after each value - not where PowerShell is blocked
set "_flush=1"
powershell -NoProfile -NonInteractive -Command "$Host.UI.RawUI.FlushInputBuffer()" >nul 2>&1 || set "_flush="
echo   !cDim!Type or paste the value, then press Enter. To paste, right-click or press Ctrl+V.!c0!
echo   !cDim!BrickBat does not show the value.!c0!
if defined _flush (
  echo   !cDim!Type one line only. For a value with line breaks, use F.!c0!
) else (
  echo   !cWarn!Type one line only. For a value with line breaks, use F.!c0!
  echo   !cWarn!If you paste more lines, BrickBat uses them as answers to the next prompts.!c0!
)
exit /b 0

:put_typed
rem SCOPE, KEY, SP -> _rc. PowerShell reads the value, hidden, and writes it straight to the
rem CLI's input - it never lands in a variable or file of BrickBat. Not the CLI's own prompt:
rem that reads raw key presses, and pasted characters typed with AltGr, like ~ on Danish and
rem other keyboards, can get lost there. The prompt line is erased after Enter, as the CLI
rem does. 90 = PowerShell can't do it here, 91 = nothing typed.
rem The log level is pinned, because debug logging would print the value.
if not defined _flush goto :put_typed_cli
set "BB_SCOPE=!SCOPE!"
set "BB_KEY=!KEY!"
set "BB_PROF=!SP!"
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { exit 90 }; $s = Read-Host -AsSecureString -Prompt '   Value'; try { $r = $Host.UI.RawUI; $w = $r.BufferSize.Width; $n = [Math]::Ceiling((10 + $s.Length) / $w); $c = $r.CursorPosition; $c.X = 0; $c.Y = [Math]::Max(0, $c.Y - $n); $r.CursorPosition = $c; [Console]::Write(' ' * ($w * $n - 1)); $r.CursorPosition = $c } catch {}; if ($s.Length -eq 0) { exit 91 }; $m = [Runtime.InteropServices.Marshal]; $b = $m::SecureStringToBSTR($s); try { $v = $m::PtrToStringBSTR($b) } finally { $m::ZeroFreeBSTR($b) }; $d = (New-Object Text.UTF8Encoding $false).GetBytes($v); $v = $null; $q = [char]34; $i = New-Object Diagnostics.ProcessStartInfo; $i.FileName = (Get-Command databricks -CommandType Application -TotalCount 1).Source; $i.Arguments = 'secrets put-secret ' + $q + $env:BB_SCOPE + $q + ' ' + $q + $env:BB_KEY + $q + ' -p ' + $q + $env:BB_PROF + $q + ' --log-level error'; $i.UseShellExecute = $false; $i.RedirectStandardInput = $true; $p = [Diagnostics.Process]::Start($i); $p.StandardInput.BaseStream.Write($d, 0, $d.Length); $p.StandardInput.Close(); [Array]::Clear($d, 0, $d.Length); $p.WaitForExit(); exit $p.ExitCode"
set "_rc=!errorlevel!"
set "BB_SCOPE="
set "BB_KEY="
set "BB_PROF="
if "!_rc!"=="90" goto :put_typed_cli
if "!_rc!"=="91" echo   !cWarn!You did not type a value.!c0!
goto :put_typed_flush
:put_typed_cli
rem Where PowerShell is blocked, the CLI asks for the value itself. It hides the value only
rem where it may use colours: with NO_COLOR, TERM=dumb or Git Bash it reads the console in
rem clear instead, so those are cleared for this call.
setlocal
set "NO_COLOR="
if /i "!TERM!"=="dumb" set "TERM="
set "MSYSTEM="
databricks secrets put-secret "!SCOPE!" "!KEY!" -p "!SP!" --log-level error
endlocal & set "_rc=%errorlevel%"
:put_typed_flush
rem Drop keys left over from a paste with line breaks, so they can't reach the next prompts
if defined _flush powershell -NoProfile -NonInteractive -Command "$Host.UI.RawUI.FlushInputBuffer()" >nul 2>&1
exit /b 0

:clear_clipboard
rem A pipe, not <nul: clip takes NUL for console input and leaves the clipboard as it is
type nul | clip >nul 2>&1
if errorlevel 1 exit /b 0
echo(
echo   !cDim!BrickBat emptied the clipboard. If clipboard history is on, delete the value in Win+V too.!c0!
exit /b 0

:ask_value_file
rem Asks for the file that holds the value and checks it -> VFILE. errorlevel 1 = back
echo   Type the path to the file, or drag the file into this window.
echo   !cDim!BrickBat sends the file as it is. A line break at the end becomes part of the secret.!c0!
:ask_value_file_ask
set "VFILE="
set /p "VFILE=!c0!   File path (blank = back): "
if not defined VFILE exit /b 1
set "VFILE=!VFILE:"=!"
call :trim_var VFILE
if not defined VFILE exit /b 1
if not exist "!VFILE!" (
  echo   !cErr!BrickBat cannot find this file: !VFILE!!c0!
  goto :ask_value_file_ask
)
if exist "!VFILE!\" (
  echo   !cErr!This is a folder, not a file: !VFILE!!c0!
  goto :ask_value_file_ask
)
rem Check the bytes in memory, without showing them. The path reaches PowerShell through
rem the environment, so no part of it is read as code.
set "_vf="
for /f %%r in ('powershell -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$b=[IO.File]::ReadAllBytes($env:VFILE);$n=$b.Length;$f='.';if($n -eq 0){$f+='E'};if($n -ge 2 -and $b[0]+$b[1] -eq 509){$f+='U'};if($n -ge 3 -and $b[0] -eq 239 -and $b[1] -eq 187 -and $b[2] -eq 191){$f+='B'};if($n -gt 0 -and $b[$n-1] -eq 10){$f+='N'};$f" 2^>nul') do set "_vf=%%r"
if not defined _vf echo   !cDim!BrickBat cannot check this file. Make sure that it has no line break at the end.!c0!
if defined _vf if not "!_vf!"=="." (
  if not "!_vf:E=!"=="!_vf!" echo   !cWarn!The file is empty.!c0!
  if not "!_vf:U=!"=="!_vf!" echo   !cWarn!The file is UTF-16. Save it as UTF-8, or the secret is UTF-16 too.!c0!
  if not "!_vf:B=!"=="!_vf!" echo   !cWarn!The file starts with a byte-order mark. The mark becomes part of the secret.!c0!
  if not "!_vf:N=!"=="!_vf!" (
    echo   !cWarn!The file ends with a line break. The line break becomes part of the secret.!c0!
    echo   !cWarn!This is correct for JSON or PEM, but not for a password or a token.!c0!
  )
  echo   Use this file?
  call :confirm
  if not defined CONFIRMED exit /b 1
)
exit /b 0

:acl_state
rem AC_* of a scope and PRIN -> _cur = PRIN's permission there (empty if none), _mg = how
rem many MANAGE entries the scope has
set "_cur="
set "_mg=0"
for /l %%i in (1,1,!AC_N!) do (
  if "!AC_PERM_%%i!"=="MANAGE" set /a _mg+=1
  if /i "!AC_PRIN_%%i!"=="!PRIN!" set "_cur=!AC_PERM_%%i!"
)
exit /b 0

:acl_warn
rem %1 = indent. PRIN, PERM, and _cur and _mg from :acl_state -> warns when the change takes
rem MANAGE from your login (_w1) or from the only MANAGE entry in the scope (_w2)
set "_w1="
set "_w2="
if /i "!PRIN!"=="!DBX_USER!" if not "!PERM!"=="MANAGE" set "_w1=1"
if "!_cur!"=="MANAGE" if not "!PERM!"=="MANAGE" if "!_mg!"=="1" set "_w2=1"
if defined _w1 echo %~1  !cWarn!This is your user. After the change, you have !PERM! only.!c0!
if defined _w2 (
  echo %~1  !cWarn!This is the only MANAGE access in this scope.!c0!
  echo %~1  !cWarn!After the change, only a workspace admin can change the access here.!c0!
) else if defined _w1 echo %~1  !cWarn!Then you can change the access only as a workspace admin or with MANAGE from a group.!c0!
exit /b 0

:acl_apply
rem SCOPE, SP, PRIN, PERM and _cur from :acl_state -> DBX_RC, and ACL_LOST when the old entry
rem was removed but the new one not set. Replacing an entry means delete, then put. Never for
rem MANAGE: if the put failed, nobody might be left with MANAGE
set "ACL_LOST="
set "DBX_ARGS=secrets put-acl "!SCOPE!" "!PRIN!" !PERM! -p "!SP!""
call :dbx_args
if "!DBX_RC!"=="0" exit /b 0
findstr /i /c:"ALREADY_EXISTS" /c:"already exists" "%ERRF%" >nul 2>&1
if errorlevel 1 exit /b 0
if "!_cur!"=="MANAGE" (
  echo(
  if /i "!PRIN!"=="!DBX_USER!" (
    echo   !cWarn!You have MANAGE now. To change your access, ask a workspace admin or another user with MANAGE.!c0!
  ) else (
    echo   !cWarn!!PRIN! has MANAGE now. BrickBat does not replace MANAGE access.!c0!
    echo   !cWarn!Open the scope, remove this access with X, then give !PERM! access.!c0!
  )
  exit /b 0
)
set "DBX_ARGS=secrets delete-acl "!SCOPE!" "!PRIN!" -p "!SP!""
call :dbx_args
if not "!DBX_RC!"=="0" exit /b 0
set "DBX_ARGS=secrets put-acl "!SCOPE!" "!PRIN!" !PERM! -p "!SP!""
call :dbx_args
if not "!DBX_RC!"=="0" (
  set "ACL_LOST=1"
  echo   !cErr!BrickBat removed the old access of !PRIN!, but could not give !PERM! access.!c0!
)
exit /b 0

:dbx_args
rem Like :dbx, with the arguments in DBX_ARGS. They are expanded once and never parsed
rem again, so ! ^ % & in a principal reach the CLI exactly as shown on screen
set "_nc=!NO_COLOR!"
set "NO_COLOR=1"
databricks !DBX_ARGS! >"%OUTF%" 2>"%ERRF%"
set "DBX_RC=!errorlevel!"
if defined _nc (set "NO_COLOR=!_nc!") else (set "NO_COLOR=")
exit /b !DBX_RC!

:clean_json_value
rem Strips quotes, surrounding spaces and a trailing comma from _v
if not defined _v exit /b 0
set "_v=!_v:"=!"
:clean_json_lead
if not defined _v exit /b 0
if "!_v:~0,1!"==" " (
  set "_v=!_v:~1!"
  goto :clean_json_lead
)
if "!_v:~-1!"=="," set "_v=!_v:~0,-1!"
:clean_json_trim
if not defined _v exit /b 0
if "!_v:~-1!"==" " (
  set "_v=!_v:~0,-1!"
  goto :clean_json_trim
)
exit /b 0

:first_err
rem %1 = variable that receives the most useful line of ERRF
set "%~1="
for /f "usebackq delims=" %%e in (`findstr /b /c:"Error:" "%ERRF%" 2^>nul`) do if not defined %~1 set "%~1=%%e"
if not defined %~1 for /f "usebackq delims=" %%e in ("%ERRF%") do if not defined %~1 set "%~1=%%e"
if not defined %~1 set "%~1=The command failed without an error message."
exit /b 0

:show_err
call :first_err _e
echo   !cErr!!_e!!c0!
rem %1 = tables for the hint about table privileges instead of scope permissions
findstr /i /c:"PERMISSION_DENIED" /c:"does not have" /c:"not authorized" /c:"INSUFFICIENT_PERMISSIONS" "%ERRF%" >nul 2>&1
if not errorlevel 1 (
  if "%~1"=="tables" (
    echo   !cDim!Your user does not have the necessary privilege.!c0!
    echo   !cDim!To see a table, you must have USE CATALOG, USE SCHEMA and a privilege on the table.!c0!
    echo   !cDim!To change a table, you must own it or have MANAGE on it.!c0!
  ) else (
    echo   !cDim!Your user does not have the necessary permission.!c0!
    echo   !cDim!In a secret scope, you must have WRITE to change a secret and MANAGE to change the access.!c0!
  )
)
findstr /i /c:"refresh token" /c:"invalid_grant" /c:"auth login" /c:"default credentials" "%ERRF%" >nul 2>&1
if not errorlevel 1 echo   !cDim!There is no login for this profile, or it expired. To log in again, press L on the front page.!c0!
exit /b 0

:report
rem Reports the last dbx call: MSG in green on success, the error otherwise
echo(
if not "!DBX_RC!"=="0" goto :report_err
echo   !cOk!!MSG!!c0!
call :pause_any
exit /b 0
:report_err
call :show_err
call :pause_any
exit /b 1

:menu
rem %1 = allowed keys -> MENU_KEY = the key that was pressed
set "MENU_KEY="
set "_keys=%~1"
choice /c !_keys! /n /m "!c0!   Select: "
set /a "_i=!errorlevel!-1"
if !_i! lss 0 exit /b 0
set "MENU_KEY=!_keys:~%_i%,1!"
exit /b 0

:pause_any
echo(
<nul set /p "=!cDim!   Press any key to continue...!c0!"
pause >nul
echo(
exit /b 0

:confirm
set "CONFIRMED="
choice /c YN /n /m "!c0!   Are you sure? [Y/N] "
if "!errorlevel!"=="1" set "CONFIRMED=1"
exit /b 0

:pick_number
rem %1 = highest number, %2 = prompt -> PICK = the selected number, empty = back. A value
rem that is not a number from the list asks again
set "PICK="
set "_in="
set /p "_in=!c0!%~2"
if not defined _in exit /b 0
set "_in=!_in:"=!"
call :trim_var _in
if not defined _in exit /b 0
for /l %%i in (1,1,%~1) do if "!_in!"=="%%i" set "PICK=%%i"
if defined PICK exit /b 0
echo   !cErr!Type a number from the list, or leave it blank.!c0!
goto :pick_number

:is_index
rem %1 = text, %2 = highest number -> PICK = the number when text is 1..%2
set "PICK="
set "_x=%~1"
if not defined _x exit /b 0
set "_x=!_x: =!"
if not defined _x exit /b 0
for /l %%i in (1,1,%~2) do if "!_x!"=="%%i" set "PICK=%%i"
exit /b 0

:pad
rem %1 = variable name, %2 = width up to 64. Pads with spaces, never cuts the value. An
rem empty one becomes all spaces: !x:~n! of an undefined x is ~n, not empty
if defined %~1 if not "!%~1:~%~2!"=="" exit /b 0
set "%~1=!%~1!                                                                "
set "%~1=!%~1:~0,%~2!"
exit /b 0

:trim_var
rem %1 = variable name -> leading and trailing spaces removed
:trim_var_lead
if not defined %~1 exit /b 0
if "!%~1:~0,1!"==" " (
  set "%~1=!%~1:~1!"
  goto :trim_var_lead
)
:trim_var_loop
if not defined %~1 exit /b 0
if "!%~1:~-1!"==" " (
  set "%~1=!%~1:~0,-1!"
  goto :trim_var_loop
)
exit /b 0

rem ============================================================================
rem  NO CLI / OLD CLI / QUIT
rem ============================================================================
:no_cli
cls
call :banner
echo(
echo   !cErr!BrickBat cannot find the Databricks CLI on this computer.!c0!
echo(
echo   !cKey![Y]!c0! Install it now with winget     !cKey![Q]!c0! Quit
echo(
call :menu YQ
if not "!MENU_KEY!"=="Y" goto :quit
winget install --id Databricks.DatabricksCLI -e
set "_rc=!errorlevel!"
rem 0x8A15002B: no newer version - the CLI is already installed, this window just can't see it
if "!_rc!"=="-1978335189" set "_rc=0"
echo(
if "!_rc!"=="0" (
  echo   !cOk!The Databricks CLI is installed.!c0! Close this window. Then start BrickBat again.
) else (
  echo   !cErr!The install did not finish. Read the message above.!c0!
)
call :pause_any
goto :quit

:legacy_cli
cls
call :banner
echo(
echo   !cWarn!BrickBat found the old Python Databricks CLI: !CLI_VER!!c0!
echo   BrickBat works only with the new Databricks CLI. Remove the old CLI with this command:
echo(
echo       pip uninstall databricks-cli
echo(
echo   Then start BrickBat again. If the new CLI is not installed, BrickBat can install it.
call :pause_any
goto :quit

:quit
del "%OUTF%" "%ERRF%" "%NAMEF%" "%HITF%" "%SORTF%" "%VISF%" "%FAVTMP%" "%PRINF%" "%REQF%" "%CMPF%" "%LSAVEF%" >nul 2>&1
if defined ORIG_CP chcp !ORIG_CP! >nul
endlocal
exit /b 0
