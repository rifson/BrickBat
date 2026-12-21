// Renders the shorter GIFs in the README, one per feature: profiles, secrets, one scope in every
// environment, the tables of a schema and their retention, one table, and dropped tables. Built
// from the same fictional screens as render-screenshots.js, so update those when the script's
// menus change. Needs ffmpeg, and gifsicle if it is there to shrink the GIFs (see render-demo.js).
//
//   cd tools && npm install && npx playwright install chromium
//   node render-features.js ../docs/screenshots [profiles secrets compare tables table dropped-tables]
const path = require('path');
const { k, d, h, ok, wn, P, L, line, CURSOR, USER, PROFILES, banner, screen, screens, frontPage, listRow, TAIL,
  FILTERED, PS, terminal, scopePage, compareScreen, TABLES, tablesPage, tablePage, droppedPage, HIST, historyPage,
} = require('./render-screenshots.js');
const { RHYTHM, lastLine, choose, typing, story, render } = require('./gif.js');

const OUT = path.resolve(process.argv[2] || path.join(__dirname, '../docs/screenshots'));
const ONLY = process.argv.slice(3);

// ---- shared --------------------------------------------------------------------
const waiting = line('   Select: ', CURSOR);
const sure = (yes) => (yes ? line('   Are you sure? [Y/N] Y') : line('   Are you sure? [Y/N] ', CURSOR));
const pause = [line(), line('  ', d(' Press any key to continue...'), CURSOR)];
const noCursor = (lines) => lines.map((l) => l.filter((s) => s !== CURSOR));
const loading = (title, what) => [...screen(title), line(), line('  ', d(what))];
// the tables of main.sales once R gave customers, payments and refunds 90 and 14 days
const RETAINED = TABLES.map((t, i) => ([0, 6, 7].includes(i) ? [t[0], t[1], '90 days', '14 days'] : t));

const GIFS = {};

// ---- profiles: switch to qa, then a terminal that uses it --------------------------
GIFS.profiles = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    front: 'All your profiles and their login status, on one screen',
    switch: 'Switch profile. Databricks commands without -p use it too',
    qa: 'BrickBat uses qa now. qa is also the CLI default',
    term: 'In this terminal, each databricks command uses qa',
    back: 'Type exit to go back to BrickBat',
  };
  const dev = frontPage();
  const qa = frontPage(PROFILES[1], PROFILES[1]);
  const checking = [...banner(), line(), line('  ', d('BrickBat reads your profiles and logins.'))];
  const pick = (t, cursor) => lastLine(screens['switch-profile'], typing('   Profile number (blank = back): ', t, cursor));
  const term = terminal(PROFILES[1]);
  const prompt = (t, cursor = true) => [...PS(t, 'qa'), ...(cursor ? [CURSOR] : [])];
  const CMD = 'databricks secrets list-scopes | findstr analytics';
  const ran = [...term, prompt(CMD, false),
    line(P('analytics.qa.secrets', 29) + 'DATABRICKS'), line(P('analytics_exports', 29) + 'DATABRICKS'), line()];

  hold(dev, 2200, CAP.front);
  show(lastLine(dev, choose('P')), 400, CAP.front, 'P');
  hold(pick('', true), 1600, CAP.switch);
  type('2', (t) => pick(t, true), CAP.switch);
  show(pick('2', false), 300, CAP.switch, 'Enter');
  show(checking, 900, CAP.switch);
  hold(qa, 2400, CAP.qa);
  show(lastLine(qa, choose('T')), 400, CAP.qa, 'T');
  hold([...term, prompt('')], 1400, CAP.term);
  type(CMD, (t) => [...term, prompt(t)], CAP.term, 0.6);
  show([...term, prompt(CMD, false)], 300, CAP.term, 'Enter');
  hold([...ran, prompt('')], 2600, CAP.term);
  type('exit', (t) => [...ran, prompt(t)], CAP.back);
  show([...ran, prompt('exit', false)], 300, CAP.back, 'Enter');
  show(checking, 900, CAP.back);
  hold(qa, 2200, CAP.back);
  return { shots };
};

// ---- secrets: the list, filtered, one scope opened, a secret given a new value -------
GIFS.secrets = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    list: 'All the scopes in the workspace, with numbers',
    filter: 'Filter the list by name. The numbers do not change',
    open: 'Open a scope: its secrets and who has access',
    put: 'Type a new value for a secret. BrickBat does not show it',
    saved: 'BrickBat saved the secret and emptied the clipboard',
    fav: 'Save the scope as a favourite. Open it from Secrets',
  };
  const menu = screens['secrets-menu'];
  const OFB = line('  ', k('[O]'), ' Open a scope     ', k('[F]'), ' Filter by name     ', k('[B]'), ' Back');
  // 214 scopes: the window shows the end of the list
  const LIST = ['salesforce-sync', 'sap-connector', 'scheduler.dev', 'schema-registry', 'scim-provisioning', ...TAIL];
  const all = [...screen('Scopes in dev'), line(), ...LIST.map((n, i) => listRow(214 - LIST.length + 1 + i, n)),
    line(), line('  ', d('214 scopes')), line(), OFB,
    line('  ', d('To see more actions, filter the list to 20 scopes or fewer.')), line(), waiting];
  const filtering = (t, cursor) => [...lastLine(all, choose('F')), line(),
    typing('   Part of the scope name (blank = show all the scopes): ', t, cursor)];
  const five = [...screen('Scopes in dev'), line(), ...FILTERED.map((n, i) => listRow([4, 5, 6, 7, 212][i], n)),
    line(), line('  ', d('Filter: analytics   Shown: 5 of 214 scopes')), line(), OFB,
    line('  ', k('[V]'), ' Show the secrets and access of these 5 scopes'),
    line('  ', k('[U]'), ' Add or update a secret in some or all of these scopes'),
    line('  ', k('[G]'), ' Give or change access in some or all of these scopes'),
    line('  ', k('[K]'), ' Find a secret in these 5 scopes'),
    line('  ', k('[P]'), ' Find the access of a user, group or service principal in these 5 scopes'), line(), waiting];
  const opening = (t, cursor) => [...lastLine(five, choose('O')), typing('   Scope number (blank = back): ', t, cursor)];
  const reading = loading('Scope analytics.dev.secrets', 'BrickBat reads the secrets and the access of analytics.dev.secrets in dev.');
  const scope = scopePage();
  const adding = (t, cursor) => [...lastLine(scope, choose('A')), line(),
    line('  Type the number of a secret. For a new secret, type its name.'),
    line('  ', d('A name can have letters, digits, - _ and . only.')),
    typing('   Secret number or new name (blank = back): ', t, cursor)];
  const how = [...adding('1', false), line('  ', wn('BrickBat replaces the value of api_key.')), line(),
    line('  ', k('[T]'), ' Type or paste the value. One line only.'),
    line('  ', k('[F]'), ' Read the value from a file. Use this for a value with line breaks.'),
    line('  ', k('[B]'), ' Back'), line(), waiting];
  const intro = [...lastLine(how, choose('T')), line(),
    line('  ', d('Type or paste the value, then press Enter. To paste, right-click or press Ctrl+V.')),
    line('  ', d('BrickBat does not show the value.')),
    line('  ', d('Type one line only. For a value with line breaks, use F.')), line()];
  const value = (n, cursor = true) => [...intro, line('   Value: ' + '*'.repeat(n), ...(cursor ? [CURSOR] : []))];
  // once Enter is pressed the hidden prompt is erased
  const saved = [...intro, line(),
    line('  ', ok('BrickBat saved api_key in analytics.dev.secrets in dev.')), line(),
    line('  ', d('BrickBat emptied the clipboard. If clipboard history is on, delete the value in Win+V too.')), ...pause];
  const after = scopePage({ updated: '2026-12-09 10:42 UTC' });

  hold(menu, 1400, CAP.list);
  show(lastLine(menu, choose('1')), 400, CAP.list, '1');
  show(loading('Scopes in dev', 'BrickBat reads the scopes.'), 700, CAP.list);
  hold(all, 2000, CAP.list);
  show(filtering('', true), 400, CAP.filter, 'F');
  type('analytics', (t) => filtering(t, true), CAP.filter);
  show(filtering('analytics', false), 300, CAP.filter, 'Enter');
  hold(five, 1800, CAP.filter);
  show(opening('', true), 450, CAP.open, 'O');
  type('6', (t) => opening(t, true), CAP.open);
  show(opening('6', false), 300, CAP.open, 'Enter');
  show(reading, 700, CAP.open);
  hold(scope, 2400, CAP.open);
  show(adding('', true), 450, CAP.put, 'A');
  type('1', (t) => adding(t, true), CAP.put);
  show(adding('1', false), 300, CAP.put, 'Enter');
  hold(how, 2000, CAP.put);
  show(value(0), 700, CAP.put, 'T');
  for (let n = 1; n <= 16; n++) show(value(n), Math.round(RHYTHM[n % RHYTHM.length] * 0.6), CAP.put);
  show(value(16, false), 300, CAP.put, 'Enter');
  hold(saved, 2600, CAP.saved);
  show(noCursor(saved), 250, CAP.saved, 'Enter');
  show(reading, 600, CAP.saved);
  hold(after, 1800, CAP.saved);
  show(lastLine(after, choose('S')), 400, CAP.fav, 'S');
  hold(scopePage({ updated: '2026-12-09 10:42 UTC', fav: true }), 2800, CAP.fav);
  return { shots };
};

// ---- one scope in every environment, then READ for a group in all of them ------------
GIFS.compare = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    side: 'One scope in every environment, on one screen',
    grant: 'Give a group access in some or all of the scopes, in 3 steps',
    plan: 'BrickBat shows the change in each environment first',
    done: 'BrickBat reads again: ml-engineers has READ in dev and qa',
  };
  const menu = screens['secrets-menu'];
  const ask = (t, cursor) => [...screen('One scope in every environment'), line(),
    line('  Type the name of the scope. BrickBat finds it in each environment where you are logged in.'),
    line('  The name can have an environment word, for example dev in analytics.dev.secrets.'),
    line('  BrickBat also finds the names with the other environment words, for example qa and prod.'),
    line(),
    typing('   Scope name (blank = back): ', t, cursor)];
  // one progress line, written over for each environment
  const reading = (cap) => {
    const top = loading('analytics.*.secrets in every environment', 'BrickBat reads your profiles and the scopes.');
    show(top, 500, cap);
    for (const env of ['dev', 'qa', 'azure-sandbox']) show([...top, line('   ', d(`BrickBat reads ${env}.`))], 400, cap);
  };
  const cmp = compareScreen();
  const SCOPES = [['dev', 'analytics.dev.secrets'], ['qa', 'analytics.qa.secrets']];
  const scopeRow = ([env, sc], i) => line(' ', k(L(String(i + 1), 4)), '  ', P(env, 14), ' ', P(sc, 48), ' ', d('Databricks'));
  const who = (t, cursor) => [...lastLine(cmp, choose('G')), line(),
    line('  Give the same access in some or all of these scopes. Do these 3 steps:'),
    line('    1. Type who gets access.'),
    line('    2. Select the access level.'),
    line('    3. Select the scopes.'),
    line('  If they have access in a scope now, BrickBat replaces it.'),
    line(),
    line('  ', h('Step 1 of 3: Who gets access')),
    line('  Type the e-mail of a user, the name of a group, or the application ID of a service principal.'),
    line('  ', d('To give access to all the users in the workspace, type users.')),
    typing('   Who gets access (blank = back): ', t, cursor)];
  const perm = [...who('ml-engineers', false), line(),
    line('  ', h('Step 2 of 3: The access level for ml-engineers')),
    line('  ', k('[R]'), ' READ     Read the secrets and list their names'),
    line('  ', k('[W]'), ' WRITE    READ, and add, update and delete secrets'),
    line('  ', k('[M]'), ' MANAGE   WRITE, and change who has access'),
    line('  ', k('[B]'), ' Back'), line(), waiting];
  // step 3 shows the scopes again, because the list is far above
  const nums = (t, cursor) => [...lastLine(perm, choose('R')), line(),
    line('  ', h('Step 3 of 3: The scopes for ml-engineers')), line(),
    ...SCOPES.map(scopeRow), line(),
    line('  Type the numbers of the scopes, with a space between them. For example: 1 2'),
    line('  Type A for all the scopes.'),
    typing('   Scope numbers (blank = back): ', t, cursor)];
  // one row per scope, as its access is read
  const plan = (n) => [...screen('Give READ access in 2 scopes'), line(),
    line('  ', d('Who gets access  '), h('ml-engineers')),
    line('  ', d('BrickBat reads the access in each scope. It makes one call for each scope.')),
    line('  ', d('To read or change the access in a scope, you must have MANAGE in that scope.')), line(),
    ...SCOPES.slice(0, n).map(([env, sc], i) => line(' ', k(L(String(i + 1), 4)), '  ', P(env, 14), ' ', P(sc, 44), ' ', ok('new access')))];
  const asking = (yes) => [...plan(2), line(), line('  Give ', h('ml-engineers'), ' READ access in 2 scopes?'), sure(yes)];
  const doing = (n, busy) => [...asking(true), ...SCOPES.slice(0, n).flatMap(([env, sc], i) =>
    [line(), line('  ', h(env), '  ', sc), ...(busy && i === n - 1 ? [] : [line('  ', ok('BrickBat gave the access.'))])])];
  const done = [...doing(2), line(), line('  ', ok('BrickBat gave ml-engineers READ access in 2 scopes.')), ...pause];

  hold(menu, 1400, CAP.side);
  show(lastLine(menu, choose('3')), 400, CAP.side, '3');
  hold(ask('', true), 1100, CAP.side);
  type('analytics.dev.secrets', (t) => ask(t, true), CAP.side, 0.8);
  show(ask('analytics.dev.secrets', false), 300, CAP.side, 'Enter');
  reading(CAP.side);
  hold(cmp, 3600, CAP.side);
  show(who('', true), 450, CAP.grant, 'G');
  hold(who('', true), 1600, CAP.grant);
  type('ml-engineers', (t) => who(t, true), CAP.grant, 0.8);
  show(perm, 450, CAP.grant, 'Enter');
  hold(perm, 1200, CAP.grant);
  show(nums('', true), 450, CAP.grant, 'R');
  hold(nums('', true), 1200, CAP.grant);
  type('A', (t) => nums(t, true), CAP.grant);
  show(nums('A', false), 300, CAP.grant, 'Enter');
  show(plan(0), 500, CAP.plan);
  show(plan(1), 450, CAP.plan);
  show(plan(2), 300, CAP.plan);
  hold(asking(false), 2400, CAP.plan);
  show(asking(true), 400, CAP.plan, 'Y');
  for (let n = 1; n <= 2; n++) {
    show(doing(n, true), 550, CAP.plan);
    show(doing(n), 250, CAP.plan);
  }
  hold(done, 2000, CAP.plan);
  show(noCursor(done), 250, CAP.plan, 'Enter');
  reading(CAP.done);
  hold(compareScreen(true), 3600, CAP.done);
  return { shots, rows: 40 };
};

// ---- tables: browse to a schema, then change the retention of all its tables ---------
GIFS.tables = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    browse: 'Browse catalogs and schemas. You do not need a SQL warehouse for this',
    list: 'All the tables in a schema, with their retention',
    ret: 'Change the retention of many tables, in 3 steps',
    plan: 'BrickBat shows the change first. It does not change views or pipeline tables',
    done: 'BrickBat changed 3 tables: 90 days of history, 14 days for deleted files',
  };
  const menu = [...screen('Tables'), line(),
    line('  ', d('The full name of a table is catalog.schema.table. Open a table to see its basics and history.')),
    line('  ', d('On the table page, you can change the retention and turn append-only on or off.')),
    line('  ', d('The retention sets the days of history and the days that VACUUM keeps the deleted files.')), line(),
    line('  ', k('[1]'), ' Browse catalogs and schemas in ', h('dev')),
    line('  ', k('[2]'), ' Search tables by name'),
    line('  ', k('[3]'), ' Open a catalog, a schema or a table by name'),
    line('  ', k('[4]'), ' Dropped tables: recover a table, or set how long Databricks keeps dropped tables'),
    line('  ', k('[W]'), ' Select the SQL warehouse for changes and the history'),
    line('  ', k('[B]'), ' Back'), line(),
    line('  ', d('SQL WAREHOUSE')),
    line('  Shared SQL warehouse  ', d('4b9f2c1e8a7d3056')), line(),
    line('  ', d('BrickBat uses SQL on the warehouse for changes, for the history and for dropped tables.')),
    line('  ', d('If the warehouse is stopped, it starts.')), line(), waiting];
  const CATALOGS = [['main', ''], ['marketing', ''], ['partner_share', 'Delta Sharing'], ['postgres_crm', 'foreign'], ['system', 'system']];
  const catalogs = (t, cursor) => [...screen('Catalogs in dev'), line(),
    ...CATALOGS.map(([n, type], i) => line(' ', k(L(String(i + 1), 4)), '  ', P(n, 40), ' ', d(type))),
    line(), line('  ', d('5 catalogs')), line(),
    typing('   Catalog number, or part of the name to find it (* = show all, blank = back): ', t, cursor)];
  const SCHEMAS = ['default', 'finance', 'information_schema', 'marketing', 'sales'];
  const schemas = (t, cursor) => [...screen('Schemas in main'), line(),
    ...SCHEMAS.map((n, i) => line(' ', k(L(String(i + 1), 4)), '  ', n,
      ...(n === 'information_schema' ? ['  ', d('views that describe this catalog')] : []))),
    line(), line('  ', d('5 schemas')), line(),
    typing('   Schema number, or part of the name to find it (* = show all, blank = back): ', t, cursor)];
  const list = tablesPage();
  // R: the 3 steps, as in the tables-list screenshot
  const start = [...list.slice(0, -1), line('   Select: R'), line(),
    line('  Change the retention of some or all of these tables. Do these 3 steps:'),
    line('    1. Type the days of history.'),
    line('    2. Type the days for deleted files.'),
    line('    3. Select the tables.'),
    line('  BrickBat does not change views, pipeline tables or tables that are not Delta.'), line(),
    line('  ', h('Step 1 of 3: History')),
    line('  Time travel and DESCRIBE HISTORY go back this number of days. The default is 30 days.')];
  const days = (t, cursor) => [...start, typing('   History in days (blank = keep, D = default): ', t, cursor)];
  const files = (t, cursor) => [...days('90', false), line(),
    line('  ', h('Step 2 of 3: Deleted files')),
    line('  VACUUM keeps the files that a table does not use for this number of days. The default is 7 days.'),
    line('  Time travel uses the history and these files. The shorter of the two sets its limit.'),
    typing('   Deleted files in days (blank = keep, D = default): ', t, cursor)];
  const nums = (t, cursor) => [...files('14', false), line(),
    line('  ', h('Step 3 of 3: The tables')),
    line('  Type the numbers of the tables, with a space between them. For example: 1 2'),
    line('  Type A for all the tables.'),
    typing('   Table numbers (blank = back): ', t, cursor)];
  const PLAN = [
    [1, 'main.sales.customers', '30 days, default → 90 days', '7 days, default → 14 days'],
    [4, 'main.sales.order_lines'],
    [5, 'main.sales.orders'],
    [7, 'main.sales.payments', '30 days, default → 90 days', '7 days, default → 14 days'],
    [8, 'main.sales.refunds', '30 days, default → 90 days', '7 days → 14 days'],
  ];
  const asking = (yes) => [...screen('Change the retention of 5 tables'), line(),
    line('  ', d('BrickBat reads the tables that it did not read before. It makes one call for each table.')), line(),
    ...PLAN.flatMap(([n, name, hist, del]) => (hist
      ? [line(' ', k(L(String(n), 4)), '  ', h(name)), line('        ', d('history'), ' ', hist, '   ', d('deleted files'), ' ', del)]
      : [line(' ', k(L(String(n), 4)), '  ', name, '  ', d('It has this retention now. No change.'))])),
    line(),
    line('  ', d('BrickBat runs ALTER TABLE on the SQL warehouse Shared SQL warehouse for each table.')),
    line('  ', d('To change a table, you must be its owner or have MANAGE on it.')),
    line('  ', d('If you make the history shorter, you cannot recover the older history.')),
    line('  Change the retention of 3 tables?'), sure(yes)];
  const CHANGED = PLAN.filter((p) => p[2]).map((p) => p[1]);
  const doing = (n, busy) => [...asking(true), ...CHANGED.slice(0, n).flatMap((name, i) =>
    [line(), line('  ', h(name), '  ', d(`${i + 1} of 3`)), ...(busy && i === n - 1 ? [] : [line('  ', ok('BrickBat changed the retention.'))])])];
  const done = [...doing(3), line(), line('  ', ok('BrickBat changed the retention of 3 tables.')), ...pause];

  hold(menu, 1800, CAP.browse);
  show(lastLine(menu, choose('1')), 400, CAP.browse, '1');
  show(loading('Catalogs in dev', 'BrickBat reads the catalogs.'), 600, CAP.browse);
  hold(catalogs('', true), 1600, CAP.browse);
  type('1', (t) => catalogs(t, true), CAP.browse);
  show(catalogs('1', false), 300, CAP.browse, 'Enter');
  show(loading('Schemas in main', 'BrickBat reads the schemas.'), 600, CAP.browse);
  hold(schemas('', true), 1400, CAP.browse);
  type('sales', (t) => schemas(t, true), CAP.browse);
  show(schemas('sales', false), 300, CAP.browse, 'Enter');
  show(loading('Tables in main.sales', 'BrickBat reads the tables and their retention.'), 800, CAP.list);
  hold(list, 3000, CAP.list);
  show(days('', true), 500, CAP.ret, 'R');
  hold(days('', true), 1600, CAP.ret);
  type('90', (t) => days(t, true), CAP.ret);
  show(files('', true), 400, CAP.ret, 'Enter');
  hold(files('', true), 1200, CAP.ret);
  type('14', (t) => files(t, true), CAP.ret);
  show(nums('', true), 400, CAP.ret, 'Enter');
  hold(nums('', true), 1200, CAP.ret);
  type('A', (t) => nums(t, true), CAP.ret);
  show(screens['tables-list'], 900, CAP.ret, 'Enter');
  hold(asking(false), 3600, CAP.plan);
  show(asking(true), 400, CAP.plan, 'Y');
  for (let n = 1; n <= 3; n++) {
    show(doing(n, true), 550, CAP.done);
    show(doing(n), 250, CAP.done);
  }
  hold(done, 2000, CAP.done);
  show(noCursor(done), 250, CAP.done, 'Enter');
  hold(tablesPage(RETAINED), 3000, CAP.done);
  return { shots };
};

// ---- one table: append-only on, then its history, filtered ---------------------------
// the 30 versions the history reads: append-only turned on, the 7 of the screenshot, and older ones
const merge = (v, ts, ins, upd) => [v, ts, 'MERGE', 'etl-orders@example.com',
  `predicate=[(target.order_id = source.order_id)]   numTargetRowsInserted=${ins}   numTargetRowsUpdated=${upd}   numOutputRows=${ins + upd}`];
const VERSIONS = [
  [2219, '2026-12-09 10:51', 'SET TBLPROPERTIES', USER, 'properties={delta.appendOnly:true}'],
  ...HIST,
  ...[[14, 401, 29], [13, 377, 44], [12, 359, 31], [11, 342, 26], [10, 318, 38],
    [9, 296, 22], [8, 254, 17], [7, 213, 12], [6, 187, 15], [5, 162, 11]]
    .map(([hr, ins, upd], i) => merge(2211 - i, `2026-11-24 ${String(hr).padStart(2, '0')}:40`, ins, upd)),
  [2201, '2026-11-24 04:02', 'VACUUM END', 'predictive-optimization',
    'status=COMPLETED   numDeletedFiles=274   numVacuumedDirectories=1'],
  [2200, '2026-11-24 04:00', 'VACUUM START', 'predictive-optimization',
    'retentionCheckEnabled=true   defaultRetentionMillis=1209600000   numFilesToDelete=274   sizeOfDataToDelete=8.1e9'],
  [2199, '2026-11-24 03:31', 'OPTIMIZE', 'predictive-optimization',
    'predicate=[]   auto=true   zOrderBy=[]   numRemovedFiles=251   numAddedFiles=11   numRemovedBytes=7712403456'],
  ...[['2026-11-24 02:40', 148, 13], ['2026-11-24 01:40', 139, 10], ['2026-11-24 00:40', 152, 14],
    ['2026-11-23 23:40', 171, 16], ['2026-11-23 22:40', 203, 19], ['2026-11-23 21:40', 236, 21], ['2026-11-23 20:40', 268, 24]]
    .map(([ts, ins, upd], i) => merge(2198 - i, ts, ins, upd)),
  [2191, '2026-11-23 19:40', 'WRITE', 'etl-orders@example.com',
    'mode=Append   partitionBy=[]   numFiles=6   numOutputRows=2140   numOutputBytes=74213888'],
  merge(2190, '2026-11-23 18:40', 305, 27),
];
GIFS.table = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    open: 'Open a table: its basics, retention and writes',
    app: 'Turn append-only on. Then you can only add rows',
    hist: 'The history: the last 30 versions, all the actions on the table',
    filter: 'Filter the history. Here, for the changes to the table properties',
  };
  const list = tablesPage(RETAINED);
  const opening = (t, cursor) => [...lastLine(list, choose('O')), typing('   Table number (blank = back): ', t, cursor)];
  const reading = loading('Table main.sales.orders', 'BrickBat reads main.sales.orders.');
  const off = tablePage();
  const asking = (yes) => [...screen('Append-only for main.sales.orders'), line(),
    line('  When append-only is on, you can only add rows to main.sales.orders.'),
    line('  ', d('UPDATE, DELETE and MERGE that change or delete rows fail.')),
    line('  ', d('An overwrite of the table also fails. INSERT, OPTIMIZE and VACUUM continue to work.')), line(),
    line('  ', d('BrickBat runs ALTER TABLE on the SQL warehouse Shared SQL warehouse.')),
    line('  ', d('To change the table, you must be its owner or have MANAGE on it.')),
    line('  Turn append-only ', h('on'), ' for ', h('main.sales.orders'), '?'), sure(yes)];
  const done = [...asking(true), line(), line(), line('  ', ok('Append-only is on for main.sales.orders.')), ...pause];
  const on = tablePage(true);
  const last = '2026-12-09 10:51 UTC';
  const history = historyPage({ rows: VERSIONS, last });
  const filtering = (t, cursor) => [...lastLine(history, choose('F')), line(),
    line('  ', d('For example VACUUM, OPTIMIZE, WRITE, MERGE, DELETE, UPDATE, TBLPROPERTIES or RESTORE.')),
    typing('   Part of the operation name (blank = show all the versions): ', t, cursor)];
  const filtered = historyPage({ rows: VERSIONS.filter((v) => v[2].includes('TBLPROPERTIES')), last, filter: 'TBLPROPERTIES' });

  hold(list, 1600, CAP.open);
  show(opening('', true), 450, CAP.open, 'O');
  type('5', (t) => opening(t, true), CAP.open);
  show(opening('5', false), 300, CAP.open, 'Enter');
  show(reading, 700, CAP.open);
  hold(off, 3200, CAP.open);
  show(lastLine(off, choose('A')), 400, CAP.app, 'A');
  hold(asking(false), 2600, CAP.app);
  show(asking(true), 500, CAP.app, 'Y');
  show([...asking(true), line()], 600, CAP.app);
  hold(done, 1800, CAP.app);
  show(noCursor(done), 250, CAP.app, 'Enter');
  show(reading, 600, CAP.app);
  hold(on, 2600, CAP.app);
  show(lastLine(on, choose('H')), 400, CAP.hist, 'H');
  show(loading('History of main.sales.orders',
    'BrickBat reads the files and the last 30 versions on the SQL warehouse Shared SQL warehouse.'), 1000, CAP.hist);
  hold(history, 3000, CAP.hist);
  show(filtering('', true), 450, CAP.filter, 'F');
  type('TBLPROPERTIES', (t) => filtering(t, true), CAP.filter, 0.8);
  show(filtering('TBLPROPERTIES', false), 300, CAP.filter, 'Enter');
  hold(filtered, 3600, CAP.filter);
  return { shots, cols: 120 };
};

// ---- dropped tables: recover one, then keep the ones dropped after the change 14 days -
GIFS['dropped-tables'] = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    list: 'The dropped tables of a schema. The last table dropped is first',
    back: 'Recover a dropped table',
    keep: 'See how long Databricks keeps dropped tables, then change it',
    after: 'The list of tables again',
  };
  const NAME = 'main.sales.refunds_2025';
  const ID = '3f2a9c41-7b6e-4d1a-9c85-0e4b7a2f6d19';
  const WH = 'SQL warehouse Shared SQL warehouse';
  const tables = tablesPage(RETAINED);
  const dropped = droppedPage();
  const picking = (t, cursor) => [...lastLine(dropped, choose('U')),
    typing('   Number of the table to recover (blank = back): ', t, cursor)];
  const asking = (yes) => [...screen(`Recover ${NAME}`), line(),
    line('  ', d('Table        '), h(NAME)),
    line('  ', d('Type         '), 'EXTERNAL'),
    line('  ', d('Dropped      '), '2026-12-03 16:45 UTC'),
    line('  ', d('Created      '), '2025-01-06 09:30 UTC  ', d(`by ${USER}`)),
    line('  ', d('Owner        '), USER),
    line('  ', d('Id           '), ID), line(),
    line(`  The recovered table has its old name, ${NAME}.`),
    line('  ', d('UNDROP does not recover primary keys and foreign keys.')),
    line('  ', d('To add them again, use ALTER TABLE ... ADD CONSTRAINT.')),
    line('  ', d('For an external table, you must also have CREATE EXTERNAL TABLE on its external location.')), line(),
    line('  ', d(`BrickBat runs this statement on the ${WH}:`)),
    line('  ', d(`  UNDROP TABLE WITH ID '${ID}'`)),
    line('  ', d('To recover the table, you must own the schema or its catalog.')),
    line('  ', d('Or, you must own the table or have MANAGE on it, and have CREATE TABLE on the schema.')),
    line('  Recover ', h(NAME), '?'), sure(yes)];
  const back = [...asking(true), line(), line(), line('  ', ok(`BrickBat recovered ${NAME}.`)), line(),
    line('  ', k('[O]'), ` Open ${NAME}     `, k('[B]'), ' Back to the dropped tables'), line(), waiting];
  const after = droppedPage(true);
  const TITLE = 'How long Databricks keeps dropped tables in main.sales';
  const top = [...screen(TITLE), line()];
  // K reads the setting of the schema, then of its catalog, before it asks
  const reading = loading(TITLE, 'BrickBat reads how long Databricks keeps dropped tables in main.sales.');
  const days = (t, cursor) => [...top,
    line('  Now: ', h('7 days'), ', the default.'), line(),
    line('  Type the number of days that UNDROP TABLE can recover a dropped managed table'),
    line('  in the schema ', h('main.sales'), '. Type 7 to 30, or type 0 to turn UNDROP off.'),
    line('  ', d('This setting has priority over the setting of the catalog main.')),
    line('  ', d('The setting applies only to the tables and volumes that users drop after the change.')),
    line(), typing('   Days (blank = back): ', t, cursor)];
  // the screen is drawn again once the days are typed
  const confirm = (yes) => [...top,
    line('  After this change, UNDROP TABLE can recover tables dropped in main.sales for 14 days.'),
    line('  ', d('Tables dropped before this change keep their old time.')), line(),
    line('  ', d(`BrickBat runs this statement on the ${WH}:`)),
    line('  ', d('  ALTER SCHEMA `main`.`sales` SET RETAIN DROPPED TO 14 DAYS')),
    line('  ', d('To change this setting, you must own the schema or its catalog, or have MANAGE on one of them.')),
    line('  ', d('This is a public preview. If your workspace does not have it, the statement fails.')),
    line('  Keep dropped tables in ', h('main.sales'), ' for ', h('14 days'), '?'), sure(yes)];
  const kept = [...confirm(true), line(), line(),
    line('  ', ok('Databricks keeps tables dropped in main.sales after this change for 14 days.')), ...pause];
  // recovered, so B reads the tables again
  const again = tablesPage([...RETAINED.slice(0, 8), [NAME, 'EXTERNAL', '', ''], RETAINED[8]]);

  hold(tables, 1400, CAP.list);
  show(lastLine(tables, choose('U')), 400, CAP.list, 'U');
  show(loading('Dropped tables in main.sales', `BrickBat reads the dropped tables in main.sales on the ${WH}.`), 1000, CAP.list);
  hold(dropped, 2800, CAP.list);
  show(picking('', true), 450, CAP.back, 'U');
  type('3', (t) => picking(t, true), CAP.back);
  show(picking('3', false), 300, CAP.back, 'Enter');
  hold(asking(false), 3000, CAP.back);
  show(asking(true), 500, CAP.back, 'Y');
  show([...asking(true), line()], 800, CAP.back);
  hold(back, 2000, CAP.back);
  show(lastLine(back, choose('B')), 400, CAP.back, 'B');
  hold(after, 1400, CAP.back);
  show(lastLine(after, choose('K')), 400, CAP.keep, 'K');
  show(reading, 900, CAP.keep);
  hold(days('', true), 2800, CAP.keep);
  type('14', (t) => days(t, true), CAP.keep);
  show(days('14', false), 300, CAP.keep, 'Enter');
  hold(confirm(false), 2800, CAP.keep);
  show(confirm(true), 500, CAP.keep, 'Y');
  show([...confirm(true), line()], 800, CAP.keep);
  hold(kept, 2000, CAP.keep);
  show(noCursor(kept), 250, CAP.keep, 'Enter');
  hold(after, 1400, CAP.after);
  show(lastLine(after, choose('B')), 400, CAP.after, 'B');
  show(loading('Tables in main.sales', 'BrickBat reads the tables and their retention.'), 800, CAP.after);
  hold(again, 3000, CAP.after);
  return { shots, cols: 120 };
};

// ---- render ----------------------------------------------------------------------
(async () => {
  for (const [name, make] of Object.entries(GIFS)) {
    if (ONLY.length && !ONLY.includes(name)) continue;
    const { shots, ...size } = make();
    await render(shots, { gif: path.join(OUT, `${name}.gif`), ...size });
  }
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
