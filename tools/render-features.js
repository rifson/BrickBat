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
const waiting = line('   Choose: ', CURSOR);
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
    front: 'Every profile, and whether you are logged in, at a glance',
    switch: 'Switch profile - plain databricks commands follow it',
    qa: 'qa is the profile in use now, and the CLI default too',
    term: 'A terminal where every databricks command uses that profile',
    back: 'Type exit to go back to BrickBat',
  };
  const dev = frontPage();
  const qa = frontPage(PROFILES[1], PROFILES[1]);
  const checking = [...banner(), line(), line('  ', d('Checking your profiles and logins...'))];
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

// ---- secrets: the list, filtered, one scope opened, a key given a new value ----------
GIFS.secrets = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    list: 'Every scope in the workspace, numbered',
    filter: 'Filter the list by name - the numbers stay the same',
    open: 'Open a scope: its keys and who has access',
    put: 'Give a key a new value - typed hidden, never shown',
    saved: 'Saved - and the clipboard emptied, in case it was pasted',
    fav: 'Save it as a favourite, to open it straight from Secrets',
  };
  const menu = screens['secrets-menu'];
  const OFB = line('  ', k('[O]'), ' Open a scope     ', k('[F]'), ' Filter by name     ', k('[B]'), ' Back');
  // 214 scopes: the window shows the end of the list
  const LIST = ['salesforce-sync', 'sap-connector', 'scheduler.dev', 'schema-registry', 'scim-provisioning', ...TAIL];
  const all = [...screen('Scopes in dev'), line(), ...LIST.map((n, i) => listRow(214 - LIST.length + 1 + i, n)),
    line(), line('  ', d('214 scopes')), line(), OFB,
    line('  ', d('Filter down to 20 scopes or fewer to look inside them or change several at once.')), line(), waiting];
  const filtering = (t, cursor) => [...lastLine(all, choose('F')), line(),
    typing('   Scope name contains (blank = show the whole list): ', t, cursor)];
  const five = [...screen('Scopes in dev'), line(), ...FILTERED.map((n, i) => listRow([4, 5, 6, 7, 212][i], n)),
    line(), line('  ', d('Filter: analytics  -  5 of 214 scopes shown')), line(), OFB,
    line('  ', k('[V]'), ' Show the keys and access of these 5 scopes'),
    line('  ', k('[U]'), ' Add or update a key in some or all of them'),
    line('  ', k('[G]'), ' Grant or change access in some or all of them'),
    line('  ', k('[K]'), ' Find a key in these 5 scopes'),
    line('  ', k('[P]'), " Check someone's access on these 5 scopes"), line(), waiting];
  const opening = (t, cursor) => [...lastLine(five, choose('O')), typing('   Scope number (blank = back): ', t, cursor)];
  const reading = loading('Scope analytics.dev.secrets', 'Loading secrets and access for analytics.dev.secrets in dev...');
  const scope = scopePage();
  const adding = (t, cursor) => [...lastLine(scope, choose('A')), line(),
    line("  Type a secret's number to give it a new value, or a new key name to add one."),
    line('  ', d('Key names may use letters, digits, - _ and . only.')),
    typing('   Secret number or new key (blank = back): ', t, cursor)];
  const how = [...adding('1', false), line('  ', wn('api_key already exists in dev - its value will be replaced.')), line(),
    line('  ', k('[T]'), ' Type or paste the value - hidden, one line only'),
    line('  ', k('[F]'), ' Read the value from a file - for multi-line values like JSON keys or certificates'),
    line('  ', k('[B]'), ' Back'), line(), waiting];
  const intro = [...lastLine(how, choose('T')), line(),
    line('  ', d('You are asked for the value now, hidden. Paste with right-click or Ctrl+V, then press Enter.')),
    line('  ', d('One line only. For a value with line breaks, use F instead.')), line()];
  const value = (n, cursor = true) => [...intro, line('   Value: ' + '*'.repeat(n), ...(cursor ? [CURSOR] : []))];
  // once Enter is pressed the hidden prompt is erased
  const saved = [...intro, line(),
    line('  ', d('BrickBat emptied the clipboard. If clipboard history is on, delete the value in Win+V too.')), line(),
    line('  ', ok('Saved api_key in analytics.dev.secrets in dev.')), ...pause];
  const after = scopePage({ updated: '2026-12-09 10:42 UTC' });

  hold(menu, 1400, CAP.list);
  show(lastLine(menu, choose('1')), 400, CAP.list, '1');
  show(loading('Scopes in dev', 'Loading scopes...'), 700, CAP.list);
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
    side: 'One scope in every environment, side by side',
    grant: 'Grant a group access in all of them in one go',
    plan: 'See what changes in each environment first',
    done: 'Done - read again, ml-engineers can read in dev and qa',
  };
  const menu = screens['secrets-menu'];
  const ask = (t, cursor) => [...screen('One scope in every environment'), line(),
    line("  Type the scope's name. It is looked up in every environment you are logged in to."),
    line('  When the name has an environment word in it, like the dev in analytics.dev.secrets'),
    line('  or analytics_dev, the other environments are searched with that word swapped - qa,'),
    line('  prod and so on.'), line(),
    typing('   Scope name (blank = back): ', t, cursor)];
  // one progress line, written over for each environment
  const reading = (cap) => {
    const top = loading('analytics.*.secrets in every environment', 'Checking logins...');
    show(top, 500, cap);
    for (const env of ['dev', 'qa', 'azure-sandbox']) show([...top, line('   ', d(`Reading ${env}...`))], 400, cap);
  };
  const cmp = compareScreen();
  const who = (t, cursor) => [...lastLine(cmp, choose('G')), line(),
    line('  Gives one principal the same access in the scopes you pick. A user e-mail, a group name'),
    line("  or a service principal's application ID."),
    line('  ', d('users means everyone in the workspace. Existing access for the same principal is replaced.')),
    typing('   Principal (blank = back): ', t, cursor)];
  const perm = [...who('ml-engineers', false), line(),
    line('  ', k('[R]'), ' READ     read secrets and list the keys'),
    line('  ', k('[W]'), ' WRITE    READ, plus add, update and delete secrets'),
    line('  ', k('[M]'), ' MANAGE   WRITE, plus change who has access'),
    line('  ', k('[B]'), ' Back'), line(), waiting];
  const nums = (t, cursor) => [...lastLine(perm, choose('R')),
    typing('   Scope numbers from the list, separated by spaces (A = all, blank = back): ', t, cursor)];
  const SCOPES = [['dev', 'analytics.dev.secrets'], ['qa', 'analytics.qa.secrets']];
  // one row per scope, as its access is read
  const plan = (n) => [...screen('Grant READ in 2 scopes'), line(),
    line('  ', d('Principal  '), h('ml-engineers')),
    line('  ', d('Reading the access on each of them - one call per scope, and it needs MANAGE.')), line(),
    ...SCOPES.slice(0, n).map(([env, sc], i) => line(' ', k(L(String(i + 1), 4)), '  ', P(env, 14), ' ', P(sc, 44), ' ', ok('new')))];
  const asking = (yes) => [...plan(2), line(), line('  Give ', h('ml-engineers'), ' READ in the 2 scopes that change?'), sure(yes)];
  const doing = (n, busy) => [...asking(true), ...SCOPES.slice(0, n).flatMap(([env, sc], i) =>
    [line(), line('  ', h(env), '  ', sc), ...(busy && i === n - 1 ? [] : [line('  ', ok('Done.'))])])];
  const done = [...doing(2), line(), line('  ', ok('ml-engineers now has READ in all 2 scopes.')), ...pause];

  hold(menu, 1400, CAP.side);
  show(lastLine(menu, choose('3')), 400, CAP.side, '3');
  hold(ask('', true), 1100, CAP.side);
  type('analytics.dev.secrets', (t) => ask(t, true), CAP.side, 0.8);
  show(ask('analytics.dev.secrets', false), 300, CAP.side, 'Enter');
  reading(CAP.side);
  hold(cmp, 3600, CAP.side);
  show(who('', true), 450, CAP.grant, 'G');
  type('ml-engineers', (t) => who(t, true), CAP.grant, 0.8);
  show(perm, 450, CAP.grant, 'Enter');
  hold(perm, 1200, CAP.grant);
  show(nums('', true), 450, CAP.grant, 'R');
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
    browse: 'Browse catalogs and schemas - no SQL warehouse needed',
    list: 'Every table in a schema, with its retention',
    ret: 'Change the retention of a whole schema at once',
    plan: 'See what changes first - views and pipeline tables are left out',
    done: 'Changed in one go: 90 days of history, files kept 14 days',
  };
  const menu = [...screen('Tables'), line(),
    line('  ', d('Tables are named catalog.schema.table. Open one to see its basics and its history, change')),
    line('  ', d('its retention or make it append-only. Retention is set per Delta table: how far back its')),
    line('  ', d('history goes, and how long VACUUM keeps files it no longer uses.')), line(),
    line('  ', k('[1]'), ' Browse catalogs and schemas in ', h('dev')),
    line('  ', k('[2]'), ' Search tables by name'),
    line('  ', k('[3]'), ' Open by name - a catalog, a schema or a table'),
    line('  ', k('[4]'), ' Dropped tables - find one and bring it back, or set how long they are kept'),
    line('  ', k('[W]'), ' Pick the SQL warehouse for changes and the history'),
    line('  ', k('[B]'), ' Back'), line(),
    line('  ', d('SQL WAREHOUSE')),
    line('  Shared SQL warehouse  ', d('4b9f2c1e8a7d3056')), line(),
    line('  ', d('Browsing and searching need no warehouse. Changes and the history run as SQL on it,')),
    line('  ', d('and a stopped warehouse starts for that.')), line(), waiting];
  const CATALOGS = [['main', ''], ['marketing', ''], ['partner_share', 'Delta Sharing'], ['postgres_crm', 'foreign'], ['system', 'system']];
  const catalogs = (t, cursor) => [...screen('Catalogs in dev'), line(),
    ...CATALOGS.map(([n, type], i) => line(' ', k(L(String(i + 1), 4)), '  ', P(n, 40), ' ', d(type))),
    line(), line('  ', d('5 catalogs')), line(),
    typing('   Catalog number, or part of a name to search (* = all, blank = back): ', t, cursor)];
  const SCHEMAS = ['default', 'finance', 'information_schema', 'marketing', 'sales'];
  const schemas = (t, cursor) => [...screen('Schemas in main'), line(),
    ...SCHEMAS.map((n, i) => line(' ', k(L(String(i + 1), 4)), '  ', n,
      ...(n === 'information_schema' ? ['  ', d('views that describe this catalog')] : []))),
    line(), line('  ', d('5 schemas')), line(),
    typing('   Schema number, or part of a name to search (* = all, blank = back): ', t, cursor)];
  const list = tablesPage();
  // R: the new retention, then the tables - as in the tables-list screenshot
  const intro = screens['tables-list'].slice(0, -5);
  const days = (t, cursor) => [...intro, typing('   History in days (blank = keep, D = default): ', t, cursor)];
  const files = (t, cursor) => [...days('90', false), typing('   Deleted files in days (blank = keep, D = default): ', t, cursor)];
  const nums = (t, cursor) => [...files('14', false), line(),
    typing('   Table numbers from the list, separated by spaces (A = all, blank = back): ', t, cursor)];
  const PLAN = [
    [1, 'main.sales.customers', '30 days, default → 90 days', '7 days, default → 14 days'],
    [4, 'main.sales.order_lines'],
    [5, 'main.sales.orders'],
    [7, 'main.sales.payments', '30 days, default → 90 days', '7 days, default → 14 days'],
    [8, 'main.sales.refunds', '30 days, default → 90 days', '7 days → 14 days'],
  ];
  const asking = (yes) => [...screen('Change the retention of 5 tables'), line(),
    line('  ', d('Reading the current retention of the tables not read yet - one call per table.')), line(),
    ...PLAN.flatMap(([n, name, hist, del]) => (hist
      ? [line(' ', k(L(String(n), 4)), '  ', h(name)), line('        ', d('history'), ' ', hist, '   ', d('deleted files'), ' ', del)]
      : [line(' ', k(L(String(n), 4)), '  ', name, '  ', d('skipped - has this retention already'))])),
    line(),
    line('  ', d('Each change runs ALTER TABLE on SQL warehouse Shared SQL warehouse. It needs you to own the')),
    line('  ', d("table, or have MANAGE on it. A shorter history can't be made longer again later.")),
    line('  Change the retention of the 3 tables that change?'), sure(yes)];
  const CHANGED = PLAN.filter((p) => p[2]).map((p) => p[1]);
  const doing = (n, busy) => [...asking(true), ...CHANGED.slice(0, n).flatMap((name, i) =>
    [line(), line('  ', h(name), '  ', d(`${i + 1} of 3`)), ...(busy && i === n - 1 ? [] : [line('  ', ok('Done.'))])])];
  const done = [...doing(3), line(), line('  ', ok('Changed the retention of all 3 tables.')), ...pause];

  hold(menu, 1800, CAP.browse);
  show(lastLine(menu, choose('1')), 400, CAP.browse, '1');
  show(loading('Catalogs in dev', 'Loading catalogs...'), 600, CAP.browse);
  hold(catalogs('', true), 1600, CAP.browse);
  type('1', (t) => catalogs(t, true), CAP.browse);
  show(catalogs('1', false), 300, CAP.browse, 'Enter');
  show(loading('Schemas in main', 'Loading schemas...'), 600, CAP.browse);
  hold(schemas('', true), 1400, CAP.browse);
  type('sales', (t) => schemas(t, true), CAP.browse);
  show(schemas('sales', false), 300, CAP.browse, 'Enter');
  show(loading('Tables in main.sales', 'Loading the tables and their retention...'), 800, CAP.list);
  hold(list, 3000, CAP.list);
  show(days('', true), 500, CAP.ret, 'R');
  hold(days('', true), 1600, CAP.ret);
  type('90', (t) => days(t, true), CAP.ret);
  show(files('', true), 400, CAP.ret, 'Enter');
  type('14', (t) => files(t, true), CAP.ret);
  show(nums('', true), 400, CAP.ret, 'Enter');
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
    app: 'Make it append-only - rows can then only be added',
    hist: 'Its history: the last 30 versions, every action on the table',
    filter: 'Filter the history - here for changes to its properties',
  };
  const list = tablesPage(RETAINED);
  const opening = (t, cursor) => [...lastLine(list, choose('O')), typing('   Table number (blank = back): ', t, cursor)];
  const reading = loading('Table main.sales.orders', 'Loading main.sales.orders...');
  const off = tablePage();
  const asking = (yes) => [...screen('Append-only for main.sales.orders'), line(),
    line('  With append-only on, rows can only be added to main.sales.orders.'),
    line('  ', d('UPDATE, DELETE and MERGE that change or remove rows fail, and so does overwriting')),
    line('  ', d('the table. INSERT, appends, OPTIMIZE and VACUUM still work.')), line(),
    line('  ', d('This runs ALTER TABLE on SQL warehouse Shared SQL warehouse. It needs you to own the table,')),
    line('  ', d('or have MANAGE on it.')),
    line('  Turn append-only ', h('on'), ' for ', h('main.sales.orders'), '?'), sure(yes)];
  const done = [...asking(true), line(), line(), line('  ', ok('Append-only is on for main.sales.orders.')), ...pause];
  const on = tablePage(true);
  const last = '2026-12-09 10:51 UTC';
  const history = historyPage({ rows: VERSIONS, last });
  const filtering = (t, cursor) => [...lastLine(history, choose('F')), line(),
    line('  ', d('For example VACUUM, OPTIMIZE, WRITE, MERGE, DELETE, UPDATE, TBLPROPERTIES or RESTORE.')),
    typing('   Operation contains (blank = show every version): ', t, cursor)];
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
    'Reading the files and the last 30 versions on SQL warehouse Shared SQL warehouse...'), 1000, CAP.hist);
  hold(history, 3000, CAP.hist);
  show(filtering('', true), 450, CAP.filter, 'F');
  type('TBLPROPERTIES', (t) => filtering(t, true), CAP.filter, 0.8);
  show(filtering('TBLPROPERTIES', false), 300, CAP.filter, 'Enter');
  hold(filtered, 3600, CAP.filter);
  return { shots, cols: 120 };
};

// ---- dropped tables: bring one back, then keep the ones dropped from now on 14 days ----
GIFS['dropped-tables'] = () => {
  const { shots, show, hold, type } = story();
  const CAP = {
    list: 'The tables dropped from a schema, the last one dropped first',
    back: 'Bring a dropped table back',
    keep: 'See how long dropped tables are kept now, then keep them longer',
    after: 'Back in the list of tables',
  };
  const NAME = 'main.sales.refunds_2025';
  const ID = '3f2a9c41-7b6e-4d1a-9c85-0e4b7a2f6d19';
  const WH = 'SQL warehouse Shared SQL warehouse';
  const tables = tablesPage(RETAINED);
  const dropped = droppedPage();
  const picking = (t, cursor) => [...lastLine(dropped, choose('U')),
    typing('   Number of the table to bring back (blank = back): ', t, cursor)];
  const asking = (yes) => [...screen(`Bring back ${NAME}`), line(),
    line('  ', d('Table        '), h(NAME)),
    line('  ', d('Type         '), 'EXTERNAL'),
    line('  ', d('Dropped      '), '2026-12-03 16:45 UTC'),
    line('  ', d('Created      '), '2025-01-06 09:30 UTC  ', d(`by ${USER}`)),
    line('  ', d('Owner        '), USER),
    line('  ', d('Id           '), ID), line(),
    line(`  It comes back under its old name, ${NAME}.`),
    line('  ', d("Primary and foreign keys don't come back - add them again with ALTER TABLE ... ADD CONSTRAINT.")),
    line('  ', d('An external table also needs CREATE EXTERNAL TABLE on its external location.')), line(),
    line('  ', d(`This runs UNDROP TABLE WITH ID '${ID}' on ${WH}.`)),
    line('  ', d('It needs you to own the table or have MANAGE on it, with CREATE TABLE on the schema - or')),
    line('  ', d('to own the schema or its catalog.')),
    line('  Bring back ', h(NAME), '?'), sure(yes)];
  const back = [...asking(true), line(), line(), line('  ', ok(`${NAME} is back.`)), line(),
    line('  ', k('[O]'), ` Open ${NAME}     `, k('[B]'), ' Back to the dropped tables'), line(), waiting];
  const after = droppedPage(true);
  const top = [...screen('How long dropped tables are kept in main.sales'), line()];
  // K reads the setting of the schema, then of its catalog, before it asks
  const reading = loading('How long dropped tables are kept in main.sales', 'Reading how long main.sales keeps dropped tables...');
  const days = (t, cursor) => [...top,
    line('  Now: ', h('7 days'), ', the default.'), line(),
    line('  For how many days can a managed table dropped in the schema ', h('main.sales'), ' be brought back'),
    line('  with UNDROP TABLE? 7 to 30, or 0 to turn UNDROP off.'),
    line('  ', d('A setting here wins over the one of the catalog main.')),
    line('  ', d('It counts for tables and volumes dropped from now on - those dropped before keep the time they had.')),
    line(), typing('   Days (blank = back): ', t, cursor)];
  // the screen is drawn again once the days are typed
  const confirm = (yes) => [...top,
    line('  Tables dropped in main.sales from now on can be brought back with UNDROP TABLE for 14 days.'),
    line('  ', d('Tables dropped before keep the time they had.')), line(),
    line('  ', d(`This runs ALTER SCHEMA \`main\`.\`sales\` SET RETAIN DROPPED TO 14 DAYS on ${WH}.`)),
    line('  ', d('It needs you to own the schema or its catalog, or have MANAGE on one of them.')),
    line('  ', d("It is in public preview - where it isn't available yet, the warehouse answers with an error.")),
    line('  Keep dropped tables in ', h('main.sales'), ' for ', h('14 days'), '?'), sure(yes)];
  const kept = [...confirm(true), line(), line(),
    line('  ', ok('Tables dropped in main.sales from now on can be brought back for 14 days.')), ...pause];
  // brought back, so B reads the tables again
  const again = tablesPage([...RETAINED.slice(0, 8), [NAME, 'EXTERNAL', '', ''], RETAINED[8]]);

  hold(tables, 1400, CAP.list);
  show(lastLine(tables, choose('U')), 400, CAP.list, 'U');
  show(loading('Dropped tables in main.sales', `Reading the dropped tables in main.sales on ${WH}...`), 1000, CAP.list);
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
  show(loading('Tables in main.sales', 'Loading the tables and their retention...'), 800, CAP.after);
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
