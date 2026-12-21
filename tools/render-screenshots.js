// Renders the README screenshots of BrickBat as Windows Terminal windows, with fictional data.
// Layout follows brickbat.bat: same prefixes, padding widths and colours (Campbell scheme),
// so update a screen here when its menu changes in the script.
//
//   cd tools && npm install && npx playwright install chromium
//   node render-screenshots.js ../docs/screenshots [screen ...]
const { chromium } = require('playwright');
const path = require('path');
const fs = require('fs');

const OUT = process.argv[2];
const FONT = path.join(__dirname, 'node_modules/@fontsource/cascadia-mono/files');
// inlined, because a page made with setContent() may not load file:// fonts
const font = (n) => 'data:font/woff2;base64,' +
  fs.readFileSync(path.join(FONT, `cascadia-mono-${n}-normal.woff2`)).toString('base64');

// ---- segments ---------------------------------------------------------------
const seg = (c) => (t) => ({ c, t });
const k = seg('key'), d = seg('dim'), h = seg('head'), ok = seg('ok'), er = seg('err'),
  wn = seg('warn'), br = seg('brand');
const P = (s, n) => (s.length >= n ? s : s + ' '.repeat(n - s.length));
const L = (s, n) => (s.length >= n ? s : ' '.repeat(n - s.length) + s);
const line = (...parts) => parts.map((p) => (typeof p === 'string' ? { c: '', t: p } : p));
const CURSOR = { c: 'cursor', t: '' };

// ---- fictional environment --------------------------------------------------
const VER = 'v1.2.0', CLI = 'CLI v0.298.0';
const USER = 'jane.doe@example.com';
const PROFILES = [
  { name: 'dev', host: 'https://acme-dev.cloud.databricks.com', ok: true, def: true },
  { name: 'qa', host: 'https://acme-qa.cloud.databricks.com', ok: true },
  { name: 'prod', host: 'https://acme-prod.cloud.databricks.com', ok: false },
  { name: 'azure-sandbox', host: 'https://adb-1234567890123456.7.azuredatabricks.net', ok: true },
];
const ACTIVE = PROFILES[0];

// ---- building blocks copied from the script ---------------------------------
const banner = () => [
  line(),
  line('  ', seg('b1')('██████╗ ██████╗ ██╗ ██████╗██╗  ██╗██████╗  █████╗ ████████╗')),
  line('  ', seg('b2')('██╔══██╗██╔══██╗██║██╔════╝██║ ██╔╝██╔══██╗██╔══██╗╚══██╔══╝')),
  line('  ', seg('b3')('██████╔╝██████╔╝██║██║     █████╔╝ ██████╔╝███████║   ██║')),
  line('  ', seg('b4')('██╔══██╗██╔══██╗██║██║     ██╔═██╗ ██╔══██╗██╔══██║   ██║')),
  line('  ', seg('b5')('██████╔╝██║  ██║██║╚██████╗██║  ██╗██████╔╝██║  ██║   ██║')),
  line('  ', seg('b6')('╚═════╝ ╚═╝  ╚═╝╚═╝ ╚═════╝╚═╝  ╚═╝╚═════╝ ╚═╝  ╚═╝   ╚═╝')),
  line('  ', d(`a menu for the Databricks CLI  ·  unofficial  ·  ${VER}      ${CLI}`)),
];
const screen = (title, prof = ACTIVE) => [
  line(),
  line('  ', br('█ BRICKBAT'), '  ', d('·'), '  ', h(title)),
  line('  ', d(`profile ${prof.name}   ${prof.host}`)),
  line('  ', d('─'.repeat(78))),
];
const choose = () => [line('   Select: ', CURSOR)];
const prompt = (text) => [line(text, CURSOR)];
// active is the profile BrickBat uses, def the CLI's default - another one once you switch
const profileRow = (p, i, num, active = ACTIVE, def = PROFILES.find((q) => q.def)) => {
  const mark = p === active ? ['  ', br('►'), ' '] : ['    '];
  const n = num ? [k(L(String(i + 1), 2)), '  '] : [];
  const s = p.ok ? ok('● logged in    ') : er('○ not logged in');
  const x = p === def ? ['  ', d('CLI default')] : [];
  return line(...mark, ...n, P(p.name, 16), ' ', s, '  ', d(p.host), ...x);
};
const listRow = (i, name, type = 'Databricks') =>
  line(' ', k(L(String(i), 4)), '  ', P(name, 48), ' ', d(type));
const secretRow = (i, name, date) => line(' ', k(L(String(i), 4)), '  ', P(name, 44), ' ', d(date));
const aclRow = (i, prin, perm) => {
  const col = perm === 'MANAGE' ? br : perm === 'WRITE' ? wn : ok;
  const guid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(prin);
  return line(' ', k(L(String(i), 4)), '  ', P(prin, 52), ' ', col(P(perm, 6)),
    ...(guid ? ['  ', d('service principal')] : []));
};

// ---- screens ----------------------------------------------------------------
const screens = {};

// the front page, for the profile in use - and the CLI's default, which follows it when switched
const frontPage = (active = ACTIVE, def = PROFILES.find((q) => q.def)) => [
  ...banner(),
  line(),
  line('  ', d('Profile    '), h(active.name), ...(active === def ? ['   ', d('CLI default')] : [])),
  line('  ', d('Workspace  '), active.host),
  line('  ', d('Status     '), ok('● Logged in'), ' as ', h(USER)),
  line(),
  line('  ', d('ENVIRONMENTS')),
  ...PROFILES.map((p, i) => profileRow(p, i, false, active, def)),
  line(),
  line('  ', k('[S]'), ' Secrets          ', k('[P]'), ' Switch profile    ', k('[T]'), ' Terminal with this profile'),
  line('  ', k('[D]'), ' Tables           ', k('[N]'), ' New profile       ', k('[W]'), ' Open workspace in browser'),
  line('  ', k('[L]'), ' Log in again     ', k('[O]'), ' Log out           ', k('[I]'), ' Info and update'),
  line('  ', k('[R]'), ' Read again       ', k('[Q]'), ' Quit'),
  line(),
  ...choose(),
];
screens['front-page'] = frontPage();

screens['switch-profile'] = [
  ...screen('Switch profile'),
  line(),
  ...PROFILES.map((p, i) => profileRow(p, i, true)),
  line(),
  line('  ', d('The profile that you select also becomes the default for databricks commands without -p.')),
  ...prompt('   Profile number (blank = back): '),
];

screens['secrets-menu'] = [
  ...screen('Secrets'),
  line(),
  line('  ', d('Secrets are in scopes. The access to a scope applies to all the secrets in it.')),
  line(),
  line('  ', k('[1]'), ' Show all scopes in ', h('dev')),
  line('  ', k('[2]'), ' Search scopes by name'),
  line('  ', k('[3]'), ' One scope in every environment: compare it, change a secret or the access'),
  line('  ', k('[4]'), ' Create a new scope in ', h('dev')),
  line('  ', k('[F]'), ' Open a favourite'),
  line('  ', k('[B]'), ' Back'),
  line(),
  line('  ', d('FAVOURITES')),
  ...['payments.dev.secrets', 'warehouse.dev.secrets', 'ingest_dev']
    .map((n, i) => line(' ', k(L(String(i + 1), 4)), '  ', n)),
  line(),
  line('  ', d('When a list has 20 scopes or fewer, BrickBat shows more actions. With them, you can')),
  line('  ', d('find secrets and access, and change many scopes at one time.')),
  line(),
  ...choose(),
];

const ALL = [
  'analytics-sandbox', 'analytics.dev.legacy', 'analytics.dev.secrets', 'analytics_exports',
  'billing-api', 'crm-sync.dev', 'data-platform-admin', 'finance-reports.dev', 'ingest_dev', 'kafka.ingest.dev', 'marketing.dev.secrets',
  'ml-feature-store', 'payments.dev.secrets', 'search-index.dev', 'warehouse.dev.secrets',
];
// 214 rows scroll past, so the window shows the end of the list, as a real terminal does
const TAIL = [
  'search-index.dev', 'sharepoint-sync', 'slack-alerts', 'snowflake-migration',
  'spark-streaming.dev.secrets', 'support-tools', 'tableau-extracts', 'tax-engine.dev',
  'telemetry.dev.secrets', 'terraform-ci', 'translations-api', 'user-events.dev', 'vault-sync',
  'warehouse.dev.secrets', 'weather-feed', 'web-analytics.dev.secrets',
  'workflows-api', 'zendesk-export',
];
screens['scope-list'] = [
  ...TAIL.map((n, i) => listRow(214 - TAIL.length + 1 + i, n)),
  line(),
  line('  ', d('214 scopes')),
  line(),
  line('  ', k('[O]'), ' Open a scope     ', k('[F]'), ' Filter by name     ', k('[B]'), ' Back'),
  line('  ', d('To see more actions, filter the list to 20 scopes or fewer.')),
  line(),
  ...choose(),
];

const FILTERED = ['analytics-sandbox', 'analytics.dev.legacy', 'analytics.dev.secrets',
  'analytics_exports', 'web-analytics.dev.secrets'];
// a search in every logged-in environment, filtered by name
const SEARCH = [
  ['dev', 'analytics-sandbox'], ['dev', 'analytics.dev.legacy'], ['dev', 'analytics.dev.secrets'],
  ['dev', 'analytics_exports'], ['dev', 'web-analytics.dev.secrets'], ['qa', 'analytics.qa.secrets'],
  ['qa', 'analytics_exports'], ['azure-sandbox', 'analytics.sandbox.secrets'],
];
const searchRow = (i) => line(' ', k(L(String(i), 4)), '  ', P(SEARCH[i - 1][0], 14), ' ', P(SEARCH[i - 1][1], 48), ' ', d('Databricks'));
screens['scope-filter'] = [
  ...screen('Scopes with analytics in the name'),
  line(),
  ...[3, 5, 6, 8].map(searchRow),
  line(),
  line('  ', d('Filter: secrets   Shown: 4 of 8 scopes')),
  line(),
  line('  ', k('[O]'), ' Open a scope     ', k('[F]'), ' Filter by name     ', k('[B]'), ' Back'),
  line('  ', k('[V]'), ' Show the secrets and access of these 4 scopes'),
  line('  ', k('[U]'), ' Add or update a secret in some or all of these scopes'),
  line('  ', k('[G]'), ' Give or change access in some or all of these scopes'),
  line('  ', k('[K]'), ' Find a secret in these 4 scopes'),
  line('  ', k('[P]'), ' Find the access of a user, group or service principal in these 4 scopes'),
  line(),
  ...choose(),
];

// U on that list, for 3 6 8: what changes in each scope, before anything is saved
const planRow = (i, state) => line(' ', k(L(String(i), 4)), '  ', P(SEARCH[i - 1][0], 14), ' ', P(SEARCH[i - 1][1], 44), ' ', state);
screens['scope-set'] = [
  ...screen('Add or update api_key in 3 scopes'),
  line(),
  line('  ', d('BrickBat reads the secret names in each scope. It makes one call for each scope.')),
  line(),
  planRow(3, wn('replaces the value')),
  planRow(6, wn('replaces the value')),
  planRow(8, ok('new secret')),
  line(),
  line('  ', h('Step 3 of 3: The value')),
  line('  ', k('[T]'), ' Type or paste a value for each scope. BrickBat asks one time for each scope.'),
  line('  ', k('[F]'), ' Read one value from a file, for all the scopes.'),
  line('  ', k('[B]'), ' Back'),
  line(),
  ...choose(),
];

// updated is api_key's date, a new one once A gave it a new value; fav once S saved it as a favourite
const scopePage = ({ updated = '2026-07-28 11:30 UTC', fav = false } = {}) => [
  ...screen('Scope analytics.dev.secrets'),
  line(),
  line('  ', d('Scope        '), h('analytics.dev.secrets'), ...(fav ? ['  ', wn('favourite')] : [])),
  line('  ', d('Backend      '), 'Databricks'),
  line('  ', d('Environment  '), 'dev  ', d(ACTIVE.host)),
  line(),
  line('  ', h('SECRETS'), '  ', d('names only. BrickBat does not show the values.')),
  secretRow(1, 'api_key', updated),
  secretRow(2, 'service_account.json', '2026-05-02 08:15 UTC'),
  secretRow(3, 'warehouse_token', '2026-09-20 10:00 UTC'),
  line(),
  line('  ', h('ACCESS'), '  ', d('for all the secrets in this scope')),
  aclRow(1, 'data-platform-admins', 'MANAGE'),
  aclRow(2, 'analytics-engineers', 'WRITE'),
  aclRow(3, 'analytics-readers', 'READ'),
  aclRow(4, '7c1e9a52-3f4b-4d8e-9a61-2b5c8d0e4f17', 'MANAGE'),
  line(),
  line('  ', k('[A]'), ' Add or update a secret     ', k('[D]'), ' Delete a secret'),
  line('  ', k('[G]'), ' Give or change access      ', k('[X]'), ' Remove access'),
  line('  ', k('[S]'), ' ' + P(fav ? 'Remove from favourites' : 'Save as favourite', 27), k('[E]'), ' This scope in every environment'),
  line('  ', k('[Z]'), ' Delete this scope          ', k('[R]'), ' Read again    ', k('[B]'), ' Back'),
  line(),
  ...choose(),
];
screens['scope'] = scopePage();

// one scope per environment: numbered like a list, secrets numbered the same everywhere
const cmpEnv = (p, n, scope, keys, acls) => [
  line('  ', h(p.name), '  ', d(p.host)),
  line(' ', k(L(String(n), 4)), '  ', h(scope)),
  line('  ', d('      Secrets')),
  ...keys.map(([i, name, t]) => line('       ', k(L(String(i), 4)), '  ', P(name, 44), ' ', d(t))),
  line('  ', d('      Access')),
  ...acls.map(([prin, perm]) => {
    const col = perm === 'MANAGE' ? br : perm === 'WRITE' ? wn : ok;
    return line('           ', '  ', P(prin, 52), ' ', col(P(perm, 6)));
  }),
  line(),
];
// granted adds the READ that G gives ml-engineers in both scopes - last, as the API lists it
const compareScreen = (granted = false) => [
  ...screen('analytics.*.secrets in every environment'),
  line(),
  line('  ', d('* is one of the environment words: dev test tst qa uat stg stage staging preprod prod prd')),
  line(),
  ...cmpEnv(PROFILES[0], 1, 'analytics.dev.secrets',
    [[1, 'api_key', '2026-07-28 11:30 UTC'], [2, 'service_account.json', '2026-05-02 08:15 UTC'],
      [3, 'warehouse_token', '2026-09-20 10:00 UTC']],
    [['data-platform-admins', 'MANAGE'], ['analytics-engineers', 'WRITE'], ['analytics-readers', 'READ'],
      ...(granted ? [['ml-engineers', 'READ']] : [])]),
  ...cmpEnv(PROFILES[1], 2, 'analytics.qa.secrets',
    [[1, 'api_key', '2026-08-04 09:12 UTC']],
    [['data-platform-admins', 'MANAGE'], ['analytics-readers', 'READ'], ...(granted ? [['ml-engineers', 'READ']] : [])]),
  line('  ', d('prod: not logged in. BrickBat does not read this environment.')),
  line('  ', h('azure-sandbox'), '  ', d(PROFILES[3].host)),
  line('  ', d('  This environment has no scope with this name.')),
  line(),
  line('  ', d('Scope numbers are at the left. Secret numbers are under Secrets.')),
  line('  ', d('A secret has the same number in all environments.')),
  line('  ', d('Secret names that are different only in the environment word have the same number.')),
  line(),
  line('  ', k('[U]'), ' Add or update a secret in some or all of these scopes'),
  line('  ', k('[G]'), ' Give or change access in some or all of these scopes'),
  line('  ', k('[O]'), ' Open a scope     ', k('[R]'), ' Read again     ', k('[B]'), ' Back'),
  line(),
  ...choose(),
];
screens['compare'] = compareScreen();

screens['new-profile'] = [
  ...screen('New profile'),
  line(),
  line('  Connect a Databricks workspace. Sign in with your own account in the browser.'),
  line('  ', d('BrickBat adds a profile on this computer. It cannot add Databricks users.')),
  line('  ', d('Your admins add the users.')),
  line(),
  line('  Copy the workspace URL from the address bar of your browser. Then paste it here.'),
  line('  ', d('For example  https://dbc-a1b2c3d4-e5f6.cloud.databricks.com        AWS')),
  line('  ', d('             https://adb-1234567890123456.7.azuredatabricks.net    Azure')),
  line('  ', d('             https://1234567890123456.7.gcp.databricks.com         Google Cloud')),
  line(),
  line('   Workspace URL (blank = back): https://acme-staging.cloud.databricks.com'),
  line('  ', d('BrickBat uses https://acme-staging.cloud.databricks.com')),
  line(),
  line('  Type a short name for the profile, for example dev, test or prod.'),
  ...prompt('   Profile name (blank = back): staging'),
];

const PS = (cmd, prof = 'dev') => line(br(`[BrickBat:${prof}]`), ' C:\\Users\\jane>', cmd);
// T on the front page: what is shown above the first prompt
const terminal = (p = ACTIVE) => [
  line(),
  line('  ', br('█ BRICKBAT'), '  ', d('·'), '  ', h(`Terminal for ${p.name}`)),
  line(),
  line('  All databricks commands in this window use the profile ', h(p.name), '  ', d(p.host)),
  line('  Type ', h('exit'), ' to go back to BrickBat.'),
  line(),
  line('  ', d('Examples  databricks current-user me')),
  line('  ', d('          databricks clusters list')),
  line('  ', d('          databricks secrets list-scopes')),
  line(),
];
screens['terminal'] = [
  ...terminal(),
  // piped, so the CLI prints no colours; the column fits the longest scope name in the workspace
  PS('databricks secrets list-scopes | findstr analytics'),
  ...FILTERED.map((n) => line(P(n, 29), 'DATABRICKS')),
  line(),
  [...PS(''), CURSOR],
];

// ---- tables -------------------------------------------------------------------
const ret = (v, def) => (v ? P(v, 13) : d(P(`${def} days`, 13)));
const tableRow = (i, name, type, log, del, why) => line(' ', k(L(String(i), 4)), '  ', P(name, 52), ' ', P(type, 10), ' ',
  ...(why ? [d(why)] : [ret(log, 30), ' ', ret(del, 7)]));
// the tables in main.sales: name, type, history and deleted files - blank for the default - or why
// they have no retention
const TABLES = [
  ['main.sales.customers', 'MANAGED', '', ''],
  ['main.sales.daily_revenue', 'MAT VIEW', '', '', 'materialized view'],
  ['main.sales.order_events', 'STREAMING', '', '', 'streaming table'],
  ['main.sales.order_lines', 'MANAGED', '90 days', '14 days'],
  ['main.sales.orders', 'MANAGED', '90 days', '14 days'],
  ['main.sales.orders_raw_csv', 'EXTERNAL', '', '', 'CSV table, not Delta'],
  ['main.sales.payments', 'MANAGED', '', ''],
  ['main.sales.refunds', 'EXTERNAL', '', '7 days'],
  ['main.sales.top_customers_v', 'VIEW', '', '', 'view'],
];
const tablesPage = (tables = TABLES) => [
  ...screen('Tables in main.sales'),
  line(),
  line('  ', d('     ' + P('Table', 53) + P('Type', 11) + P('History', 14) + 'Deleted files')),
  ...tables.map((t, i) => tableRow(i + 1, ...t)),
  line(),
  line('  ', d(`${tables.length} tables`)),
  line(),
  line('  ', k('[O]'), ' Open a table     ', k('[F]'), ' Filter by name     ', k('[B]'), ' Back'),
  line('  ', k('[R]'), ' Change the retention of some or all of these tables'),
  line('  ', k('[U]'), ' Dropped tables in main.sales: recover a table, or set how long Databricks keeps them'),
  line(),
  ...choose(),
];
screens['tables-list'] = [
  ...tablesPage().slice(0, -1),
  line('   Select: R'),
  line(),
  line('  Change the retention of some or all of these tables. Do these 3 steps:'),
  line('    1. Type the days of history.'),
  line('    2. Type the days for deleted files.'),
  line('    3. Select the tables.'),
  line('  BrickBat does not change views, pipeline tables or tables that are not Delta.'),
  line(),
  line('  ', h('Step 1 of 3: History')),
  line('  Time travel and DESCRIBE HISTORY go back this number of days. The default is 30 days.'),
  line('   History in days (blank = keep, D = default): 90'),
  line(),
  line('  ', h('Step 2 of 3: Deleted files')),
  line('  VACUUM keeps the files that a table does not use for this number of days. The default is 7 days.'),
  line('  Time travel uses the history and these files. The shorter of the two sets its limit.'),
  line('   Deleted files in days (blank = keep, D = default): 14'),
  line(),
  line('  ', h('Step 3 of 3: The tables')),
  line('  Type the numbers of the tables, with a space between them. For example: 1 2'),
  line('  Type A for all the tables.'),
  line('   Table numbers (blank = back): A'),
  line('  ', d('BrickBat does not change views, pipeline tables and tables that are not Delta: 2 3 6 9')),
];

// on once A turned append-only on - that also moves the Updated time
const tablePage = (on = false) => [
  ...screen('Table main.sales.orders'),
  line(),
  line('  ', d('Table        '), h('main.sales.orders')),
  line('  ', d('Type         '), 'MANAGED  ', d('·'), '  DELTA'),
  line('  ', d('Owner        '), 'sales-data-engineers'),
  line('  ', d('Created      '), '2025-03-14 09:12 UTC  ', d('by jane.doe@example.com')),
  on ? line('  ', d('Updated      '), '2026-12-09 10:51 UTC  ', d(`by ${USER}`))
    : line('  ', d('Updated      '), '2026-11-25 22:40 UTC  ', d('by etl-orders@example.com')),
  line('  ', d('Location     '), 's3://acme-uc-dev/metastore/1f0c/tables/8a2e41c7'),
  line('  ', d('Comment      '), 'One row per order, loaded hourly from the shop'),
  line('  ', d('Columns      '), '14  ', d('C lists them')),
  line('  ', d('Maintenance  '), 'predictive optimization on  ', d('Databricks runs VACUUM with the retention below.')),
  line(),
  line('  ', h('RETENTION')),
  line('  ', d('History        '), P('90 days', 10), d(P('', 9) + 'time travel and DESCRIBE HISTORY go back this far')),
  line('  ', d('Deleted files  '), P('14 days', 10), d(P('', 9) + 'VACUUM keeps files that the table does not use this long')),
  line('  ', d('Table properties delta.logRetentionDuration and delta.deletedFileRetentionDuration.')),
  line(),
  line('  ', h('WRITES')),
  on ? line('  ', d('Append-only    '), wn(P('on', 10)), d(P('', 9) + 'you can only add rows. UPDATE and DELETE fail.'))
    : line('  ', d('Append-only    '), P('off', 10), d(P('default', 9) + 'you can add, change and delete rows')),
  line('  ', d('Table property delta.appendOnly.')),
  line(),
  line('  ', k('[R]'), ' Change the retention       ', k('[A]'), on ? ' Turn append-only off' : ' Turn append-only on'),
  line('  ', k('[H]'), ' History and files: all the actions on the table'),
  line('  ', k('[C]'), ' Show the columns           ', k('[W]'), ' Open in Catalog Explorer'),
  line('  ', k('[U]'), ' Dropped tables in main.sales: recover a table, or set how long Databricks keeps them'),
  line('  ', k('[L]'), ' Read again                 ', k('[B]'), ' Back'),
  line(),
  ...choose(),
];
screens['table'] = tablePage();

// col colours the when column, as ok does for a table that BrickBat recovered
const droppedRow = (i, name, type, when, owner, col = String) => line(' ', k(L(String(i), 4)), '  ', P(name, 44), ' ', P(type, 10), ' ',
  col(P(when, 16)), '  ', d(owner));
// back once U recovered refunds_2025
const droppedPage = (back = false) => [
  ...screen('Dropped tables in main.sales'),
  line(),
  line('  ', d('     ' + P('Table', 45) + P('Type', 11) + P('Dropped, UTC', 18) + 'Owner')),
  droppedRow(1, 'orders', 'MANAGED', '2026-12-07 14:02', 'sales-data-engineers'),
  droppedRow(2, 'orders_backfill_tmp', 'MANAGED', '2026-12-06 03:10', 'etl-orders@example.com'),
  back ? droppedRow(3, 'refunds_2025', 'EXTERNAL', 'recovered', USER, ok)
    : droppedRow(3, 'refunds_2025', 'EXTERNAL', '2026-12-03 16:45', USER),
  droppedRow(4, 'orders', 'MANAGED', '2026-12-01 08:30', 'sales-data-engineers'),
  line(),
  line('  ', d('4 dropped tables. The last table dropped is first.')),
  line('  ', d('BrickBat shows only the dropped tables that you can recover. These are all of them if you own')),
  line('  ', d('the schema or its catalog, or have MANAGE on the schema. If not, these are only your tables.')),
  line('  ', d('By default, Databricks keeps dropped tables for 7 days. To see or change this, press K.')),
  line(),
  line('  ', k('[U]'), ' Recover a table            ', k('[F]'), ' Filter by name'),
  line('  ', k('[K]'), ' See or change how long Databricks keeps dropped tables in main.sales'),
  line('  ', k('[R]'), ' Read again                 ', k('[B]'), ' Back'),
  line(),
  ...choose(),
];
screens['dropped-tables'] = droppedPage();

const hist = (v, ts, op, who, detail) => {
  const maint = /VACUUM|OPTIMIZE|TBLPROPERTIES|RESTORE/.test(op);
  // the script cuts a detail line longer than 104 characters to its first 101 and ...
  const det = detail && detail.length > 104 ? detail.slice(0, 101) + '...' : detail;
  return [
    line(' ', k(L(String(v), 9)), '  ', ts, '  ', maint ? wn(P(op, 34)) : P(op, 34), ' ', d(who)),
    ...(det ? [line('             ', d(det))] : []),
  ];
};
// the versions of main.sales.orders, newest first: version, when, operation, by and its details
const HIST = [
  [2218, '2026-11-25 22:40', 'MERGE', 'etl-orders@example.com',
    'predicate=[(target.order_id = source.order_id)]   numTargetRowsInserted=412   numTargetRowsUpdated=37   numOutputRows=449'],
  [2217, '2026-11-25 21:40', 'MERGE', 'etl-orders@example.com',
    'predicate=[(target.order_id = source.order_id)]   numTargetRowsInserted=388   numTargetRowsUpdated=21   numOutputRows=409'],
  [2216, '2026-11-25 04:02', 'VACUUM END', 'predictive-optimization',
    'status=COMPLETED   numDeletedFiles=316   numVacuumedDirectories=1'],
  [2215, '2026-11-25 04:00', 'VACUUM START', 'predictive-optimization',
    'retentionCheckEnabled=true   defaultRetentionMillis=1209600000   numFilesToDelete=316   sizeOfDataToDelete=9.4e9'],
  [2214, '2026-11-25 03:31', 'OPTIMIZE', 'predictive-optimization',
    'predicate=[]   auto=true   zOrderBy=[]   numRemovedFiles=288   numAddedFiles=12   numRemovedBytes=8803162112'],
  [2213, '2026-11-24 16:05', 'SET TBLPROPERTIES', 'jane.doe@example.com',
    'properties={delta.logRetentionDuration:interval 90 days,delta.deletedFileRetentionDuration:interval 14 days}'],
  [2212, '2026-11-24 15:40', 'DELETE', 'jane.doe@example.com',
    'predicate=[(order_date < 2019-01-01)]   numDeletedRows=18204   numRemovedFiles=31   numAddedFiles=4'],
];
// rows are the versions shown, last the time of the last change, filter what F filtered them on
const historyPage = ({ rows = HIST, last = '2026-11-25 22:40 UTC', filter } = {}) => [
  ...screen('History of main.sales.orders'),
  line(),
  line('  ', d('Files now    '), '1284 files, 38.6 GB  ', d('last change'), ' ' + last),
  line('  ', d('Retention    '), 'history 90 days, deleted files 14 days'),
  line('  ', d('             Versions older than the history retention leave the history.')),
  line('  ', d('             VACUUM deletes unused files after the deleted-file retention.')),
  line(),
  line(d('   Version  When, UTC         Operation                          By')),
  ...rows.flatMap((r) => hist(...r)),
  line(),
  ...(filter ? [line('  ', d(`Filter: ${filter}   Shown: ${rows.length} of the last 30 versions`))]
    : [line('  ', d('The last 30 versions. The newest version is first.')),
      line('  ', d('HISTORY_LIMIT at the top of brickbat.bat sets how many.'))]),
  line(),
  line('  ', k('[V]'), ' Show the details of a version    ', k('[F]'), ' Filter by operation, for example VACUUM'),
  line('  ', k('[R]'), ' Read again                       ', k('[B]'), ' Back'),
  line(),
  ...choose(),
];
screens['table-history'] = historyPage();

// ---- page -------------------------------------------------------------------
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
// For the animated demo: flat drops the padding and shadow, rows fixes the height so frames
// line up, caption adds a strip under the terminal, key shows the key just pressed in it
const inter = (w) => 'data:font/woff2;base64,' + fs.readFileSync(
  path.join(__dirname, `node_modules/@fontsource/inter/files/inter-latin-${w}-normal.woff2`)).toString('base64');
const captionCss = () => `@font-face{font-family:Inter;src:url(${inter(400)});font-weight:400}
@font-face{font-family:Inter;src:url(${inter(600)});font-weight:600}
.cap{height:48px;display:flex;align-items:center;gap:12px;padding:0 20px;background:#151515;
  border-top:1px solid #272727;font:400 16px Inter,sans-serif;color:#e9e9e9;letter-spacing:.1px}
.cap .mark{width:4px;height:20px;background:#ff3621;border-radius:2px;flex:none}
.cap kbd{margin-left:auto;min-width:16px;padding:3px 10px 2px;border:1px solid #4d4d4d;border-bottom-width:3px;
  border-radius:6px;background:#242424;font:600 14px Inter,sans-serif;color:#fff;text-align:center}`;
const html = (lines, cols, { flat = false, rows = 0, caption, key } = {}) => `<!doctype html><html><head><meta charset="utf-8"><style>
@font-face{font-family:Cascadia;src:url(${font('latin-400')});font-weight:400;unicode-range:U+0000-00FF,U+2000-206F}
@font-face{font-family:Cascadia;src:url(${font('latin-700')});font-weight:700;unicode-range:U+0000-00FF,U+2000-206F}
@font-face{font-family:Cascadia;src:url(${font('symbols2-400')});font-weight:400 700;unicode-range:U+2500-259F}
html,body{margin:0;background:transparent}
.pad{display:inline-block;padding:${flat ? 0 : '28px 34px 40px'}}
.win{display:inline-block;background:#0c0c0c;border-radius:8px;overflow:hidden;
  box-shadow:${flat ? 'none' : '0 14px 34px rgba(0,0,0,.38),0 0 0 1px rgba(255,255,255,.07)'}}
.bar{height:40px;background:#202020;display:flex;align-items:flex-end;font:12px "Segoe UI",system-ui,sans-serif;color:#fff}
.tab{height:32px;margin-left:8px;padding:0 10px 0 12px;background:#0c0c0c;border-radius:6px 6px 0 0;
  display:flex;align-items:center;gap:10px;min-width:200px}
.tab .ic{width:14px;height:11px;border:1px solid #9a9a9a;border-radius:2px;font:7px/11px monospace;color:#ddd;text-indent:1px;box-sizing:border-box;overflow:hidden}
.tab .x{margin-left:auto;color:#ccc;font-size:13px}
.plus{height:32px;display:flex;align-items:center;gap:16px;padding:0 14px;color:#ccc;font-size:16px}
.plus span:last-child{font-size:10px;padding-left:12px;border-left:1px solid #444;line-height:14px}
.ctl{margin-left:auto;align-self:stretch;display:flex}
.ctl span{width:46px;display:flex;align-items:center;justify-content:center}
.ctl svg{stroke:#ddd;stroke-width:1;fill:none}
pre{margin:0;padding:10px 14px 18px;font:15px/18px Cascadia,"DejaVu Sans Mono",monospace;color:#cccccc;
  width:${cols}ch;${rows ? `height:${rows * 18}px;` : ''}white-space:pre;-webkit-font-smoothing:antialiased}
.key{color:#61d6d6}.dim{color:#767676}.head{color:#f2f2f2;font-weight:700}.ok{color:#16c60c}
.err{color:#e74856}.warn{color:#f9f1a5}.brand{color:#ff3621}.pq{color:#3b78ff;font-weight:700}
.b1{color:#ff8058}.b2{color:#ff6844}.b3{color:#ff5032}.b4{color:#ff3621}.b5{color:#de2c1c}.b6{color:#962418}
.cursor{display:inline-block;width:2px;height:16px;background:#cccccc;vertical-align:-3px}
.cursor.off{visibility:hidden}
${caption === undefined ? '' : captionCss()}
</style></head><body><div class="pad"><div class="win">
<div class="bar"><div class="tab"><div class="ic">C:\\</div>BrickBat<span class="x">✕</span></div>
<div class="plus"><span>+</span><span>⌄</span></div>
<div class="ctl"><span><svg width="10" height="10"><path d="M0 5.5h10"/></svg></span>
<span><svg width="10" height="10"><rect x=".5" y=".5" width="9" height="9"/></svg></span>
<span><svg width="10" height="10"><path d="M0 0l10 10M10 0L0 10"/></svg></span></div></div>
<pre>
${lines.map((l) => l.map((s) => s.c ? `<span class="${s.c}">${esc(s.t)}</span>` : esc(s.t)).join('')).join('\n')}</pre>
${caption === undefined ? '' : `<div class="cap"><span class="mark"></span><span>${esc(caption)}</span>${key ? `<kbd>${esc(key)}</kbd>` : ''}</div>`}
</div></div></body></html>`;

const width = (lines) => Math.max(...lines.map((l) => l.reduce((n, s) => n + [...s.t].length, 0)));
module.exports = { k, d, h, ok, er, wn, br, P, L, line, CURSOR, USER, PROFILES, ACTIVE, banner, screen, screens, html, width,
  profileRow, frontPage, listRow, secretRow, aclRow, TAIL, FILTERED, SEARCH, searchRow, planRow, cmpEnv, PS, terminal,
  scopePage, compareScreen, ret, tableRow, TABLES, tablesPage, tablePage, droppedRow, droppedPage, hist, HIST, historyPage };

if (require.main === module) (async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 2, viewport: { width: 1400, height: 900 } });
  const only = process.argv.slice(3);
  for (const [name, lines] of Object.entries(screens)) {
    if (only.length && !only.includes(name)) continue;
    await page.setContent(html(lines, Math.max(width(lines) + 2, 96)));
    await page.evaluate(() => document.fonts.ready);
    const el = await page.$('.pad');
    await el.screenshot({ path: path.join(OUT, `${name}.png`), omitBackground: true });
    console.log('wrote', name);
  }
  await browser.close();
})();
