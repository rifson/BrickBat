r"""A fake Databricks CLI to test BrickBat. Made-up data only. It never calls a workspace.

Set up and run (Windows, cmd, in this folder):
  1. Build databricks.exe. It runs "python fakecli.py" with the same raw arguments:
       C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /nologo /out:databricks.exe Shim.cs
  2. Write the start state:
       python fakecli.py --init-state state.json
  3. Start BrickBat with the fake first in PATH and its own settings folder:
       set "FAKECLI_PYTHON=<full path of python.exe>"
       set "FAKECLI_STATE=%CD%\state.json"
       set "FAKECLI_LOG=%CD%\fakecli.log"
       set "PATH=%CD%;%PATH%"
       set "LOCALAPPDATA=%TEMP%\brickbat-test"
       mkdir "%LOCALAPPDATA%"
       ..\..\brickbat.bat
  4. Read fakecli.log. It shows each call and each change.
  Step 2 again starts from the start state. databricks.exe, state.json and fakecli.log stay
  out of git (tools/.gitignore).

Options (environment variables):
  FAKECLI_FAIL = text1|text2 : a call whose arguments contain one of them fails
  FAKECLI_ACL_EXISTS = 1     : put-acl on an existing entry fails with ALREADY_EXISTS
  FAKECLI_VERSION            : what --version says (default v1.5.0)
"""
import json
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.environ.get('FAKECLI_STATE') or os.path.join(HERE, 'state.json')
LOG = os.environ.get('FAKECLI_LOG') or os.path.join(HERE, 'fakecli.log')
VERSION = os.environ.get('FAKECLI_VERSION', 'v1.5.0')

DEV = 'https://adb-1111111111111111.11.azuredatabricks.net'
QA = 'https://adb-2222222222222222.12.azuredatabricks.net'
PROD = 'https://adb-3333333333333333.13.azuredatabricks.net'
SANDBOX = 'https://adb-4444444444444444.14.azuredatabricks.net'
ACCOUNT = 'https://accounts.azuredatabricks.net'
USER = 'jane.doe@example.com'
SP_ID = '9f1c2b3a-1234-4abc-9def-0123456789ab'
TS = 1764500000000  # 2025-11-30


def sec(*names, ts=TS):
    return {n: {'ts': ts + i * 86400000, 'value': 'old-' + n} for i, n in enumerate(names)}


def acl(*pairs):
    return [{'principal': p, 'permission': m} for p, m in pairs]


def col(name, type_text):
    return {'name': name, 'type_text': type_text, 'type_name': type_text.split('(')[0]}


def table(name, ttype='MANAGED', fmt='DELTA', props=None, cols=None, comment=None, loc=None):
    t = {'name': name, 'table_type': ttype, 'owner': USER, 'created_at': TS - 50 * 86400000,
         'created_by': USER, 'updated_at': TS, 'updated_by': USER,
         'properties': dict(props or {}), 'columns': cols or [col('id', 'bigint')]}
    if fmt:
        t['data_source_format'] = fmt
    if comment:
        t['comment'] = comment
    if loc:
        t['storage_location'] = loc
    return t


def initial_state():
    ret60 = {'delta.logRetentionDuration': 'interval 60 days',
             'delta.deletedFileRetentionDuration': 'interval 14 days'}
    dev = {
        'scopes': {
            'analytics.dev.secrets': {'backend': 'DATABRICKS', 'secrets': sec(
                'api_key', 'dev.db.password', 'storage-dev-key', 'token_dev', 'devices_key'),
                'acls': acl((USER, 'MANAGE'), ('data-engineers', 'READ'), (SP_ID, 'READ'))},
            'team-a_dev': {'backend': 'DATABRICKS', 'secrets': sec('client_secret'),
                           'acls': acl((USER, 'MANAGE'))},
            'shared-kv': {'backend': 'AZURE_KEYVAULT', 'kv': '/subscriptions/0000/vaults/acme-kv',
                          'secrets': sec('kv-secret'), 'acls': acl((USER, 'MANAGE'))},
        },
        'catalogs': {
            'main': {'type': 'MANAGED_CATALOG', 'schemas': {
                'default': {'tables': {}},
                'sales': {'tables': {
                    'orders': table('orders', props=ret60, comment='One row per order', cols=[
                        col('order_id', 'bigint'), col('customer_id', 'bigint'),
                        col('amount', 'decimal(10,2)'), col('order_date', 'date')]),
                    'customers': table('customers', cols=[col('id', 'bigint'), col('name', 'string'),
                                                          col('email', 'string')]),
                    'orders_by_day': table('orders_by_day', ttype='VIEW', fmt=None),
                    'clicks_stream': table('clicks_stream', ttype='STREAMING_TABLE'),
                    'legacy_export': table('legacy_export', ttype='EXTERNAL', fmt='CSV',
                                           loc='abfss://data@acmestore.dfs.core.windows.net/export'),
                    'audit_log': table('audit_log', props={'delta.appendOnly': 'true'}),
                }, 'dropped': [
                    {'tableName': 'orders_old', 'tableId': '3f2a1b4c-5d6e-4f70-8a9b-0c1d2e3f4a5b',
                     'tableType': 'MANAGED', 'deletedAt': str(TS - 2 * 86400000)},
                    {'tableName': 'customers', 'tableId': '7b8c9d0e-1f2a-4b3c-8d4e-5f6a7b8c9d0e',
                     'tableType': 'MANAGED', 'deletedAt': str(TS - 1 * 86400000)},
                ]},
                'finance': {'tables': {
                    'ledger': table('ledger'),
                    'budgets': table('budgets', props={'delta.logRetentionDuration': 'interval 90 days'}),
                }, 'dropped': []},
                'information_schema': {'tables': {'tables': table('tables', ttype='VIEW', fmt=None)}},
            }},
            'sandbox_cat': {'type': 'MANAGED_CATALOG', 'schemas': {
                'tmp': {'tables': {'scratch': table('scratch')}}}},
            'samples': {'type': 'DELTASHARING_CATALOG', 'schemas': {}},
            'system': {'type': 'SYSTEM_CATALOG', 'schemas': {}},
        },
        'warehouses': [
            {'id': 'a1b2c3d4e5f60718', 'name': 'Starter Warehouse', 'state': 'RUNNING'},
            {'id': '0f1e2d3c4b5a6978', 'name': 'Reporting', 'state': 'STOPPED'},
            {'id': '99aa88bb77cc66dd', 'name': 'Old', 'state': 'DELETED'},
        ],
    }
    qa = {
        'scopes': {
            'analytics.qa.secrets': {'backend': 'DATABRICKS', 'secrets': sec(
                'api_key', 'qa.db.password', 'storage-qa-key', 'token_QA', 'devices_key'),
                'acls': acl((USER, 'MANAGE'), ('data-engineers', 'READ'))},
            'team-a_qa': {'backend': 'DATABRICKS', 'secrets': sec('client_secret'),
                          'acls': acl((USER, 'MANAGE'))},
        },
        'catalogs': {}, 'warehouses': [],
    }
    prod = {
        'scopes': {
            'analytics.prod.secrets': {'backend': 'DATABRICKS', 'secrets': sec('api_key', 'storage-prd-key'),
                                       'acls': acl((USER, 'MANAGE'), ('ops-team', 'MANAGE'))},
            'ops.prod.locked': {'backend': 'DATABRICKS', 'secrets': sec('pager_key'),
                                'acls': acl(('data-engineers', 'READ'))},
        },
        'catalogs': {}, 'warehouses': [],
    }
    return {
        'user': USER,
        'groups': ['data-engineers'],
        'profiles': [
            {'name': 'acme-dev', 'host': DEV, 'valid': True, 'default': True},
            {'name': 'acme-qa', 'host': QA, 'valid': True, 'default': False},
            {'name': 'acme-prod', 'host': PROD, 'valid': True, 'default': False},
            {'name': 'acme-sandbox', 'host': SANDBOX, 'valid': False, 'default': False},
            {'name': 'acme-account', 'host': ACCOUNT, 'valid': True, 'default': False},
        ],
        'workspaces': {DEV: dev, QA: qa, PROD: prod,
                       SANDBOX: {'scopes': {}, 'catalogs': {}, 'warehouses': []}},
        'seq': 0,
    }


# ---- output helpers -----------------------------------------------------------------------
def out(s):
    sys.stdout.buffer.write(s.encode('utf-8'))
    sys.stdout.buffer.flush()


def err(s):
    sys.stderr.buffer.write(s.encode('utf-8'))
    sys.stderr.buffer.flush()


def jdump(o):
    s = json.dumps(o, indent=2)
    return s.replace('&', '\\u0026').replace('<', '\\u003c').replace('>', '\\u003e') + '\n'


def log(s):
    with open(LOG, 'a', encoding='utf-8') as f:
        f.write(s + '\n')


def fail(msg):
    log('    -> FAIL: ' + msg)
    err('Error: ' + msg + '\n')
    sys.exit(1)


def text_table(rows):
    w = [max(len(r[i]) for r in rows) for i in range(len(rows[0]))]
    return ''.join('  '.join(c.ljust(w[i]) for i, c in enumerate(r)).rstrip() + '\n' for r in rows)


def load():
    with open(STATE, encoding='utf-8') as f:
        return json.load(f)


def save(st):
    with open(STATE, 'w', encoding='utf-8') as f:
        json.dump(st, f, indent=1)


VALUE_FLAGS = {'-p', '--profile', '-o', '--output', '--log-level', '--json', '--table-name-pattern',
               '--initial-manage-principal', '--host', '--string-value', '--bytes-value',
               '--scope-backend-type', '--max-results', '--page-token', '-t', '--target'}


def parse(argv):
    pos, opt = [], {}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a.startswith('-') and len(a) > 1:
            if a.startswith('--') and '=' in a:
                k, v = a.split('=', 1)
                opt[k] = v
            elif a in VALUE_FLAGS and i + 1 < len(argv):
                opt[a] = argv[i + 1]
                i += 1
            else:
                opt[a] = True
        else:
            pos.append(a)
        i += 1
    if '--profile' in opt and '-p' not in opt:
        opt['-p'] = opt['--profile']
    return pos, opt


def profile(st, name):
    return next((p for p in st['profiles'] if p['name'] == name), None)


def ws(st, opt):
    name = opt.get('-p')
    if not name:
        fail('cannot configure default credentials, please check '
             'https://docs.databricks.com/en/dev-tools/auth.html to configure credentials')
    p = profile(st, name)
    if not p:
        fail('resolve: ~/.databrickscfg has no %s profile configured' % name)
    if not p['valid']:
        fail('A new access token could not be retrieved because the refresh token is invalid. '
             'To reauthenticate, run `databricks auth login --host %s --profile %s`' % (p['host'], name))
    if p['host'].startswith('https://accounts.'):
        fail('this command is not available for an account profile')
    return p, st['workspaces'].setdefault(p['host'], {'scopes': {}, 'catalogs': {}, 'warehouses': []})


def read_value():
    # One byte at a time: stdin may be the test's answer file, shared with cmd
    buf = b''
    while True:
        try:
            c = os.read(0, 1)
        except OSError:
            break
        if not c or c == b'\n':
            break
        buf += c
    return buf.rstrip(b'\r').decode('utf-8', 'replace')


# ---- auth and user ----------------------------------------------------------------------
def auth_profiles(st, args, opt):
    ps = [{'name': p['name'], 'host': p['host'], 'cloud': 'azure', 'auth_type': 'databricks-cli',
           'valid': p['valid'], 'default': p['default']} for p in st['profiles']]
    out(jdump({'profiles': ps}))


def auth_switch(st, args, opt):
    name = opt.get('-p')
    if not profile(st, name):
        fail('profile %s not found' % name)
    for p in st['profiles']:
        p['default'] = p['name'] == name
    save(st)
    out('Default profile: %s\n' % name)


def auth_describe(st, args, opt):
    p = profile(st, opt.get('-p'))
    if not p:
        fail('profile not found')
    out('Host: %s\nUser: %s\nAuthenticated with: databricks-cli\n' % (p['host'], st['user']))


def auth_login(st, args, opt):
    name = opt.get('-p')
    p = profile(st, name)
    if not p:
        host = opt.get('--host')
        if not host:
            fail('no host given')
        p = {'name': name, 'host': host.rstrip('/'), 'valid': True, 'default': False}
        st['profiles'].append(p)
        st['workspaces'].setdefault(p['host'], {'scopes': {}, 'catalogs': {}, 'warehouses': []})
    p['valid'] = True
    save(st)
    out('Profile %s was successfully saved\n' % name)


def auth_logout(st, args, opt):
    name = opt.get('-p')
    p = profile(st, name)
    if not p:
        fail('profile %s not found' % name)
    if opt.get('--delete'):
        st['profiles'].remove(p)
    else:
        p['valid'] = False
    save(st)
    out('Logged out of profile %s\n' % name)


def current_user_me(st, args, opt):
    ws(st, opt)
    out(jdump({'active': True, 'displayName': 'Jane Doe', 'id': '1234567890',
               'userName': st['user']}))


# ---- secrets ------------------------------------------------------------------------------
ORDER = {'': 0, 'READ': 1, 'WRITE': 2, 'MANAGE': 3}


def my_perm(st, s):
    best = ''
    for a in s['acls']:
        if a['principal'] in [st['user'], 'users'] + st['groups']:
            if ORDER.get(a['permission'], 0) > ORDER[best]:
                best = a['permission']
    return best


def scope_of(w, name):
    s = w['scopes'].get(name)
    if s is None:
        fail('Scope %s does not exist!' % name)
    return s


def need(st, s, name, level):
    if ORDER[my_perm(st, s)] < ORDER[level]:
        fail('PERMISSION_DENIED: User %s does not have %s permission on scope %s'
             % (st['user'], level, name))


def secrets_list_scopes(st, args, opt):
    p, w = ws(st, opt)
    rows = [('Scope', 'Backend', 'KeyVault')]
    rows += [(n, s['backend'], s.get('kv', '')) for n, s in w['scopes'].items()]
    out(text_table(rows))


def secrets_list_secrets(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    need(st, s, args[0], 'READ')
    rows = [('Key', 'Last Updated Timestamp')]
    rows += [(k, str(v['ts'])) for k, v in s['secrets'].items()]
    out(text_table(rows))


def secrets_list_acls(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    need(st, s, args[0], 'MANAGE')
    out(jdump([{'permission': a['permission'], 'principal': a['principal']} for a in s['acls']]))


def secrets_put_secret(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    if s['backend'] == 'AZURE_KEYVAULT':
        fail('BAD_REQUEST: Scope %s is backed by Azure Key Vault and is read-only' % args[0])
    need(st, s, args[0], 'WRITE')
    val = opt['--string-value'] if '--string-value' in opt else read_value()
    st['seq'] += 1
    s['secrets'][args[1]] = {'ts': TS + 400 * 86400000 + st['seq'] * 60000, 'value': val}
    save(st)
    log('    -> SAVED %s / %s / %s = %r' % (p['name'], args[0], args[1], val))


def secrets_delete_secret(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    need(st, s, args[0], 'WRITE')
    if args[1] not in s['secrets']:
        fail('RESOURCE_DOES_NOT_EXIST: Secret %s does not exist in scope %s' % (args[1], args[0]))
    del s['secrets'][args[1]]
    save(st)
    log('    -> DELETED secret %s / %s / %s' % (p['name'], args[0], args[1]))


def secrets_put_acl(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    need(st, s, args[0], 'MANAGE')
    prin, perm = args[1], args[2].upper()
    if perm not in ('READ', 'WRITE', 'MANAGE'):
        fail('INVALID_PARAMETER_VALUE: unknown permission %s' % perm)
    cur = next((a for a in s['acls'] if a['principal'] == prin), None)
    if cur and os.environ.get('FAKECLI_ACL_EXISTS'):
        fail('ALREADY_EXISTS: An ACL for principal %s already exists' % prin)
    if cur:
        cur['permission'] = perm
    else:
        s['acls'].append({'principal': prin, 'permission': perm})
    save(st)
    log('    -> ACL %s / %s / %s = %s' % (p['name'], args[0], prin, perm))


def secrets_delete_acl(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    need(st, s, args[0], 'MANAGE')
    cur = next((a for a in s['acls'] if a['principal'] == args[1]), None)
    if not cur:
        fail('RESOURCE_DOES_NOT_EXIST: Failed to get secret acl for principal %s' % args[1])
    s['acls'].remove(cur)
    save(st)
    log('    -> ACL REMOVED %s / %s / %s' % (p['name'], args[0], args[1]))


def secrets_create_scope(st, args, opt):
    p, w = ws(st, opt)
    if args[0] in w['scopes']:
        fail('RESOURCE_ALREADY_EXISTS: Scope %s already exists!' % args[0])
    who = 'users' if opt.get('--initial-manage-principal') == 'users' else st['user']
    w['scopes'][args[0]] = {'backend': 'DATABRICKS', 'secrets': {}, 'acls': acl((who, 'MANAGE'))}
    save(st)
    log('    -> SCOPE CREATED %s / %s' % (p['name'], args[0]))


def secrets_delete_scope(st, args, opt):
    p, w = ws(st, opt)
    s = scope_of(w, args[0])
    need(st, s, args[0], 'MANAGE')
    del w['scopes'][args[0]]
    save(st)
    log('    -> SCOPE DELETED %s / %s' % (p['name'], args[0]))


# ---- catalogs, schemas, tables, warehouses -------------------------------------------------
def catalog_of(w, name):
    c = w['catalogs'].get(name)
    if c is None:
        fail('NOT_FOUND: Catalog \'%s\' does not exist.' % name)
    return c


def schema_of(w, cat, sch):
    s = catalog_of(w, cat)['schemas'].get(sch)
    if s is None:
        fail('NOT_FOUND: Schema \'%s.%s\' does not exist.' % (cat, sch))
    return s


def table_info(cat, sch, t, columns=True):
    o = {'name': t['name'], 'catalog_name': cat, 'schema_name': sch,
         'full_name': '%s.%s.%s' % (cat, sch, t['name']), 'table_type': t['table_type']}
    if 'data_source_format' in t:
        o['data_source_format'] = t['data_source_format']
    if columns:
        o['columns'] = [dict(c, position=i, nullable=True) for i, c in enumerate(t['columns'])]
    for k in ('storage_location', 'comment', 'owner', 'created_at', 'created_by', 'updated_at', 'updated_by'):
        if k in t:
            o[k] = t[k]
    if t['properties']:
        o['properties'] = t['properties']
    o['effective_predictive_optimization_flag'] = {'value': 'ENABLE', 'inherited_from_name': cat,
                                                   'inherited_from_type': 'CATALOG'}
    return o


def catalogs_list(st, args, opt):
    p, w = ws(st, opt)
    out(jdump([{'name': n, 'catalog_type': c['type'], 'owner': st['user'], 'full_name': n}
               for n, c in w['catalogs'].items()]))


def catalogs_get(st, args, opt):
    p, w = ws(st, opt)
    c = catalog_of(w, args[0])
    o = {'name': args[0], 'catalog_type': c['type'], 'owner': st['user']}
    if 'retain_hours' in c:
        o['custom_max_retention_hours'] = c['retain_hours']
    out(jdump(o))


def schemas_list(st, args, opt):
    p, w = ws(st, opt)
    c = catalog_of(w, args[0])
    out(jdump([{'name': n, 'catalog_name': args[0], 'full_name': '%s.%s' % (args[0], n)}
               for n in c['schemas']]))


def schemas_get(st, args, opt):
    p, w = ws(st, opt)
    cat, sch = args[0].split('.', 1)
    s = schema_of(w, cat, sch)
    o = {'name': sch, 'catalog_name': cat, 'full_name': args[0]}
    if 'retain_hours' in s:
        o['custom_max_retention_hours'] = s['retain_hours']
    out(jdump(o))


def tables_list(st, args, opt):
    p, w = ws(st, opt)
    s = schema_of(w, args[0], args[1])
    cols = not opt.get('--omit-columns')
    out(jdump([table_info(args[0], args[1], t, cols) for t in s['tables'].values()]))


def tables_list_summaries(st, args, opt):
    p, w = ws(st, opt)
    c = catalog_of(w, args[0])
    pat = opt.get('--table-name-pattern', '%')
    rx = re.compile('^' + '.*'.join(re.escape(x) for x in pat.split('%')) + '$', re.I)
    res = []
    for sn, s in c['schemas'].items():
        for t in s['tables'].values():
            if rx.match(t['name']):
                res.append({'full_name': '%s.%s.%s' % (args[0], sn, t['name']),
                            'table_type': t['table_type']})
    out(jdump(res))


def find_table(w, full):
    parts = full.replace('`', '').split('.')
    if len(parts) != 3:
        return None, None
    c = w['catalogs'].get(parts[0])
    s = c and c['schemas'].get(parts[1])
    t = s and s['tables'].get(parts[2])
    return parts, t


def tables_get(st, args, opt):
    p, w = ws(st, opt)
    parts, t = find_table(w, args[0])
    if not t:
        fail('TABLE_DOES_NOT_EXIST: Table \'%s\' does not exist.' % args[0])
    out(jdump(table_info(parts[0], parts[1], t)))


def warehouses_list(st, args, opt):
    p, w = ws(st, opt)
    out(jdump([dict(x, cluster_size='2X-Small') for x in w['warehouses']]))


# ---- SQL statements -----------------------------------------------------------------------
def sql_ok(st, cols=None, rows=None):
    st['seq'] += 1
    o = {'statement_id': '01f0-fake-%04d' % st['seq'], 'status': {'state': 'SUCCEEDED'}}
    if cols:
        o['manifest'] = {'format': 'JSON_ARRAY', 'schema': {'column_count': len(cols), 'columns': [
            {'name': c, 'position': i, 'type_name': 'STRING', 'type_text': 'STRING'}
            for i, c in enumerate(cols)]}, 'total_row_count': len(rows or [])}
        o['result'] = {'chunk_index': 0, 'row_count': len(rows or []), 'row_offset': 0}
        if rows:
            o['result']['data_array'] = rows
    save(st)
    out(jdump(o))


def sql_fail(st, msg):
    st['seq'] += 1
    save(st)
    log('    -> SQL FAILED: ' + msg)
    out(jdump({'statement_id': '01f0-fake-%04d' % st['seq'],
               'status': {'state': 'FAILED', 'error': {'error_code': 'BAD_REQUEST', 'message': msg}}}))


def iso(ms):
    return time.strftime('%Y-%m-%dT%H:%M:%S.000Z', time.gmtime(int(ms) / 1000))


def api(st, args, opt):
    p, w = ws(st, opt)
    path = args[0] if args else ''
    if not path.startswith('/api/2.0/sql/statements'):
        fail('fake: unknown api path ' + path)
    if path.endswith('/cancel'):
        out('{}\n')
        return
    if path != '/api/2.0/sql/statements':
        sql_ok(st)
        return
    body = opt.get('--json', '')
    if body.startswith('@'):
        with open(body[1:], encoding='utf-8') as f:
            body = f.read()
    req = json.loads(body)
    if not any(x['id'] == req.get('warehouse_id') and x['state'] != 'DELETED' for x in w['warehouses']):
        fail('RESOURCE_DOES_NOT_EXIST: SQL warehouse %s does not exist.' % req.get('warehouse_id'))
    stmt = req['statement'].strip()
    log('    SQL: ' + stmt)
    n = r'`?([\w-]+)`?'
    full = n + r'\.' + n + r'\.' + n

    m = re.match(r'ALTER TABLE ' + full + r' SET TBLPROPERTIES \((.*)\)$', stmt, re.I)
    if m:
        _, t = find_table(w, '.'.join(m.group(1, 2, 3)))
        if not t:
            return sql_fail(st, '[TABLE_OR_VIEW_NOT_FOUND] The table or view cannot be found.')
        for k, v in re.findall(r"'([^']+)'\s*=\s*'([^']*)'", m.group(4)):
            t['properties'][k] = v
        log('    -> PROPS %s = %s' % ('.'.join(m.group(1, 2, 3)), t['properties']))
        return sql_ok(st)
    m = re.match(r'ALTER TABLE ' + full + r' UNSET TBLPROPERTIES IF EXISTS \((.*)\)$', stmt, re.I)
    if m:
        _, t = find_table(w, '.'.join(m.group(1, 2, 3)))
        if not t:
            return sql_fail(st, '[TABLE_OR_VIEW_NOT_FOUND] The table or view cannot be found.')
        for k in re.findall(r"'([^']+)'", m.group(4)):
            t['properties'].pop(k, None)
        log('    -> PROPS %s = %s' % ('.'.join(m.group(1, 2, 3)), t['properties']))
        return sql_ok(st)
    m = re.match(r'ALTER TABLE ' + full + r' RENAME TO ' + full + '$', stmt, re.I)
    if m:
        c, s, old = m.group(1, 2, 3)
        sch = w['catalogs'][c]['schemas'][s]
        if old not in sch['tables']:
            return sql_fail(st, '[TABLE_OR_VIEW_NOT_FOUND] The table or view `%s` cannot be found.' % old)
        if m.group(6) in sch['tables']:
            return sql_fail(st, '[TABLE_OR_VIEW_ALREADY_EXISTS] Cannot create table or view `%s`.' % m.group(6))
        t = sch['tables'].pop(old)
        t['name'] = m.group(6)
        sch['tables'][t['name']] = t
        log('    -> RENAMED %s.%s.%s to %s' % (c, s, old, t['name']))
        return sql_ok(st)
    m = re.match(r'UNDROP (?:TABLE|MATERIALIZED VIEW) WITH ID \'([0-9a-f-]+)\'$', stmt, re.I)
    if m:
        for cn, c in w['catalogs'].items():
            for sn, s in c['schemas'].items():
                for d in s.get('dropped', []):
                    if d['tableId'] == m.group(1):
                        if d['tableName'] in s['tables']:
                            return sql_fail(st, '[TABLE_OR_VIEW_ALREADY_EXISTS] Cannot create table or '
                                                'view `%s`.`%s`.`%s` because it already exists.'
                                            % (cn, sn, d['tableName']))
                        s['dropped'].remove(d)
                        s['tables'][d['tableName']] = table(d['tableName'])
                        log('    -> UNDROPPED %s.%s.%s' % (cn, sn, d['tableName']))
                        return sql_ok(st)
        return sql_fail(st, '[UC_DROPPED_TABLE_NOT_FOUND] No dropped table with this ID.')
    m = re.match(r'ALTER (SCHEMA|CATALOG) ' + n + r'(?:\.' + n + r')? SET RETAIN DROPPED TO (\d+) (DAYS|HOURS)$',
                 stmt, re.I)
    if m:
        c = w['catalogs'][m.group(2)]
        target = c['schemas'][m.group(3)] if m.group(1).upper() == 'SCHEMA' else c
        h = int(m.group(4)) * (24 if m.group(5).upper() == 'DAYS' else 1)
        target['retain_hours'] = str(h)
        log('    -> RETAIN %s = %s hours' % (m.group(1, 2, 3), h))
        return sql_ok(st)
    m = re.match(r'DESCRIBE DETAIL ' + full + '$', stmt, re.I)
    if m:
        _, t = find_table(w, '.'.join(m.group(1, 2, 3)))
        if not t:
            return sql_fail(st, '[TABLE_OR_VIEW_NOT_FOUND] The table or view cannot be found.')
        return sql_ok(st, ['format', 'id', 'name', 'location', 'createdAt', 'lastModified', 'numFiles',
                           'sizeInBytes', 'properties'],
                      [['delta', 'c0ffee00-1111-2222-3333-444455556666', '.'.join(m.group(1, 2, 3)),
                        'abfss://unity@acmestore.dfs.core.windows.net/x', iso(t['created_at']),
                        iso(t['updated_at']), '12', '3456789', json.dumps(t['properties'])]])
    m = re.match(r'DESCRIBE HISTORY ' + full + r' LIMIT (\d+)$', stmt, re.I)
    if m:
        _, t = find_table(w, '.'.join(m.group(1, 2, 3)))
        if not t:
            return sql_fail(st, '[TABLE_OR_VIEW_NOT_FOUND] The table or view cannot be found.')
        ops = [('WRITE', '{"mode":"Append","partitionBy":"[]"}', '{"numFiles":"1","numOutputRows":"120"}'),
               ('OPTIMIZE', '{"predicate":"[]","zOrderBy":"[]"}', '{"numRemovedFiles":"8","numAddedFiles":"1"}'),
               ('SET TBLPROPERTIES', '{"properties":"{\\"delta.logRetentionDuration\\":\\"interval 60 days\\"}"}', '{}'),
               ('MERGE', '{"predicate":"[\\"(id = id)\\"]"}', '{"numTargetRowsUpdated":"4","numTargetRowsInserted":"2"}'),
               ('CREATE TABLE', '{"isManaged":"true","description":null}', '{}')]
        rows = []
        for i, (op, par, met) in enumerate(ops[:int(m.group(4))]):
            rows.append([str(len(ops) - 1 - i), iso(t['updated_at'] - i * 3600000), '123', st['user'], op, par,
                         None, None, None, str(len(ops) - 2 - i) if i < len(ops) - 1 else None,
                         'WriteSerializable', 'true', met, None, 'Databricks-Runtime/16.4'])
        return sql_ok(st, ['version', 'timestamp', 'userId', 'userName', 'operation', 'operationParameters',
                           'job', 'notebook', 'clusterId', 'readVersion', 'isolationLevel', 'isBlindAppend',
                           'operationMetrics', 'userMetadata', 'engineInfo'], rows)
    m = re.match(r'SHOW TABLES DROPPED IN ' + n + r'\.' + n + r' LIMIT (\d+)$', stmt, re.I)
    if m:
        c = w['catalogs'].get(m.group(1))
        s = c and c['schemas'].get(m.group(2))
        if s is None:
            return sql_fail(st, '[SCHEMA_NOT_FOUND] The schema cannot be found.')
        rows = [[m.group(1), m.group(2), d['tableName'], d['tableId'], d['tableType'], d['deletedAt'],
                 str(TS - 90 * 86400000), st['user'], st['user'], None]
                for d in s.get('dropped', [])][:int(m.group(3))]
        return sql_ok(st, ['catalogName', 'schemaName', 'tableName', 'tableId', 'tableType', 'deletedAt',
                           'createdAt', 'createdBy', 'owner', 'comment'], rows)
    return sql_fail(st, '[PARSE_SYNTAX_ERROR] fake: statement not supported: ' + stmt)


HANDLERS = {
    ('auth', 'profiles'): auth_profiles,
    ('auth', 'switch'): auth_switch,
    ('auth', 'describe'): auth_describe,
    ('auth', 'login'): auth_login,
    ('auth', 'logout'): auth_logout,
    ('current-user', 'me'): current_user_me,
    ('secrets', 'list-scopes'): secrets_list_scopes,
    ('secrets', 'list-secrets'): secrets_list_secrets,
    ('secrets', 'list-acls'): secrets_list_acls,
    ('secrets', 'put-secret'): secrets_put_secret,
    ('secrets', 'delete-secret'): secrets_delete_secret,
    ('secrets', 'put-acl'): secrets_put_acl,
    ('secrets', 'delete-acl'): secrets_delete_acl,
    ('secrets', 'create-scope'): secrets_create_scope,
    ('secrets', 'delete-scope'): secrets_delete_scope,
    ('catalogs', 'list'): catalogs_list,
    ('catalogs', 'get'): catalogs_get,
    ('schemas', 'list'): schemas_list,
    ('schemas', 'get'): schemas_get,
    ('tables', 'list'): tables_list,
    ('tables', 'list-summaries'): tables_list_summaries,
    ('tables', 'get'): tables_get,
    ('warehouses', 'list'): warehouses_list,
    ('api', 'post'): api,
    ('api', 'get'): api,
}


def main():
    argv = sys.argv[1:]
    if argv[:1] == ['--init-state']:
        with open(argv[1], 'w', encoding='utf-8') as f:
            json.dump(initial_state(), f, indent=1)
        return 0
    log('databricks ' + ' '.join(('"%s"' % a) if (' ' in a or not a) else a for a in argv))
    if '--version' in argv:
        out('Databricks CLI %s\n' % VERSION)
        return 0
    for f in (os.environ.get('FAKECLI_FAIL') or '').split('|'):
        if f and f in ' '.join(argv):
            fail('PERMISSION_DENIED: simulated failure for this test')
    st = load()
    pos, opt = parse(argv)
    h = HANDLERS.get(tuple(pos[:2]))
    if not h:
        fail('unknown command "%s" for "databricks"' % ' '.join(pos[:2]))
    h(st, pos[2:], opt)
    return 0


if __name__ == '__main__':
    sys.exit(main())
