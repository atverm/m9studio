"""store.py plays the ICOS ObsPack store for test/curvetail.sh.

It serves a small store of CO2 on a free port of this machine, as it was
on one of several days, and logs what it is asked for.  GET /set/NAME
chooses the day (or how /query behaves); the answers' shapes are those of
https://zarr.icos-cp.eu (seen on 2027-01-01).

    python3 -I store.py PORTFILE LOGFILE
"""
import calendar, http.server, json, math, struct, sys, time, urllib.parse

H = 3600
NOW = int(time.time()) // H * H
START = NOW - 1100 * 24 * H
DAY = 24

# station: (class, latitude)
STATIONS = {'AAA20': '1', 'AAA10': '', 'BBB100': '1', 'CCC50': '2', 'DDD25': '2', 'DDD5': ''}


def value(k, h, release):
    """the value of station k at hour h: a trend, a season, a day, a wobble"""
    d = h / 24
    x = 420 + k + 0.007 * d + 4 * math.cos(2 * math.pi * d / 365.25) + 1.5 * math.sin(2 * math.pi * h / 24)
    x += ((h * 7919 + k * 104729) % 1000) / 500 + (0.25 if release == 2 and h < 20000 else 0)
    return '%.3f' % x


def hours(day):
    """the store on that day: station -> [(seconds, value text, flag)]"""
    release = 2 if day == 'release' else 1
    end = (NOW - START) // H - (4 * DAY if day == 'one' else 0)
    out = {}
    for k, name in enumerate(STATIONS):
        rows = []
        for h in range(0, end):
            ago = (NOW - START) // H - h          # hours before now
            if name == 'AAA20' and 300 * DAY < ago < 400 * DAY: continue        # a gap AAA10 fills
            if name == 'DDD25' and ago < 50 * DAY: continue                     # silent: DDD5 goes on
            if name == 'CCC50' and day == 'one' and 30 * DAY < ago < 31 * DAY: continue   # comes late
            flag = 'O' if ago > 200 * DAY else 'U'
            if h % 97 == 0: flag = 'N'
            if h % 1009 == 0: flag = 'K'
            v = value(k, h, release)
            if name == 'BBB100' and h % 50 < 3: v, flag = 'nan', 'N'             # an hour without a value
            if day == 'one' and h == end - 1: v = '399.125'                     # the last hour is corrected later
            rows.append((START + h * H + H // 2, v, flag))
        out[name] = rows
    return out


DAYS = {}
state = {'day': 'one', 'cut': False}


def store():
    if state['day'] not in DAYS: DAYS[state['day']] = hours(state['day'])
    return DAYS[state['day']]


def zarray(n, dtype):
    return {'zarr_format': 2, 'shape': [n], 'chunks': [n], 'dtype': dtype, 'compressor': None,
            'fill_value': None, 'order': 'C', 'filters': None}


def group(name):
    return {'station_class': STATIONS[name], 'station_name': name.title(), 'country': 'SE', 'latitude': 50.5,
            'longitude': 10.25, 'site_elevation': 100.0, 'station_landing_page': 'https://example.org/' + name}


ARRAYS = {'co2': '<f4', 'time_co2': '<i4', 'co2_qc_flag': '|S1'}


def answer(path, query):
    if path == '/store/.zattrs':
        r = '2' if state['day'] == 'release' else '1'
        # how the data are cited, in the real store's words
        return json.dumps({'gas_release_names': {'co2': 'release_' + r},
                           'license': 'CC-BY-4.0',
                           'release_doi': 'https://doi.org/10.18160/TEST-REL' + r,
                           'gas_dois': {'co2': 'https://doi.org/10.18160/TEST-CO2' + r},
                           '_build_manifest': {'store': {'entity_groups': len(STATIONS)}}}).encode()
    if path == '/store/.zmetadata':
        md = {}
        for name, rows in store().items():
            md[name + '/.zattrs'] = group(name)
            for a, t in ARRAYS.items(): md[f'{name}/{a}/.zarray'] = zarray(len(rows), t)
        return json.dumps({'zarr_consolidated_format': 1, 'metadata': md}).encode()
    p = path.split('/')
    if len(p) == 5 and p[1] == 'store' and p[2] in STATIONS and p[3] in ARRAYS:
        rows = store()[p[2]]
        if p[4] == '.zarray': return json.dumps(zarray(len(rows), ARRAYS[p[3]])).encode()
        if p[4] == '0':
            if p[3] == 'co2': return struct.pack('<%df' % len(rows), *(float(r[1]) for r in rows))
            if p[3] == 'time_co2': return struct.pack('<%di' % len(rows), *(r[0] for r in rows))
            return ''.join(r[2] for r in rows).encode()
    if path == '/query' and query.get('id') == 'icos-obspack.co2.co2' and query.get('format') == 'csv':
        sec = lambda s: calendar.timegm(time.strptime(s, '%Y-%m-%d'))
        a, b = sec(query['start']), sec(query['end'])
        lines = ['"station","time_co2","co2","latitude","longitude","co2_qc_flag","sampling_height"']
        for name in sorted(query['station'].split(',')):
            for t, v, f in store()[name]:
                if a <= t < b and v != 'nan':          # the service leaves those hours out
                    when = time.strftime('%Y-%m-%d %H:%M:%S', time.gmtime(t))
                    lines.append(f'"{name}",{when}.000000000,{v},50.5,10.25,"{f}",{name[3:]}')
        if state['cut']: lines = lines[:200]
        return ('\n'.join(lines) + '\n').encode()
    return None


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_GET(self):
        u = urllib.parse.urlsplit(self.path)
        if u.path.startswith('/set/'):
            what = u.path[5:]
            if what in ('cut', 'uncut'): state['cut'] = what == 'cut'
            else: state['day'] = what
            body = b'ok'
        else:
            body = answer(u.path, dict(urllib.parse.parse_qsl(u.query)))
            with open(sys.argv[2], 'a') as log: log.write(f'{len(body or b"")} {self.path}\n')
        self.send_response(200 if body is not None else 404)
        if u.path == '/query' and state['cut']: self.send_header('x-data-truncated', 'true; rows=199')
        self.send_header('Content-Length', str(len(body or b'')))
        self.end_headers()
        self.wfile.write(body or b'')

    def log_message(self, *a): pass


server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
with open(sys.argv[1], 'w') as f: f.write(str(server.server_address[1]))
server.serve_forever()
