#!/usr/bin/env python3
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

from PyQt6.QtCore import QDateTime, QLocale, QTimeZone

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from kdl import atomic_write, get_properties, set_properties

INPUT = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'niri/cfg/input.kdl'
ENGLISH = QLocale('en_US')


def run(*args, timeout=15):
    p = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
    if p.returncode: raise RuntimeError(p.stderr.strip() or 'Could not change system settings')
    return p.stdout


def layouts():
    result = {}
    for rules in ('evdev.xml', 'evdev.extras.xml'):
        for layout in ET.parse(f'/usr/share/X11/xkb/rules/{rules}').iterfind('layoutList/layout'):
            name = layout.findtext('configItem/name')
            if name == 'custom': continue
            result.setdefault(name, {'id': name, 'label': layout.findtext('configItem/description'),
                                     'listed': rules == 'evdev.xml'})
            for variant in layout.iterfind('variantList/variant'):
                identifier = f"{name}({variant.findtext('configItem/name')})"
                result[identifier] = {'id': identifier, 'label': variant.findtext('configItem/description')}
    return list(result.values())


def languages(names=()):
    result = [item for item in layouts() if item.get('listed') or item['id'] == 'us(colemak_dh)' or item['label'] in names]
    return sorted(result, key=lambda item: item['label'].casefold())


def keyboard():
    return json.loads(run('niri', 'msg', '-j', 'keyboard-layouts'))


def zone(identifier, now):
    tz = QTimeZone(identifier.encode())
    offset = tz.offsetFromUtc(now)
    label = tz.displayName(now, QTimeZone.NameType.LongName, ENGLISH)
    return {'id': identifier, 'label': label, 'minutes': offset // 60,
            'offset': f'GMT{"-" if offset < 0 else "+"}{abs(offset) // 3600:02}:{abs(offset) // 60 % 60:02}',
            'search': label + ' ' + tz.abbreviation(now)}


def timezones(current):
    with open('/usr/share/zoneinfo/zone.tab') as table:
        identifiers = sorted(line.split('\t')[2].strip() for line in table if not line.startswith('#'))
    with open('/usr/share/zoneinfo/zonenow.tab') as table:
        identifiers = [line.split('\t')[2].strip() for line in table if not line.startswith('#')] + identifiers
    now = QDateTime.currentDateTimeUtc()
    groups = {}
    for i in [current, 'UTC', *identifiers]:
        z = zone(i, now)
        changes = [(t.atUtc.toSecsSinceEpoch(), t.offsetFromUtc) for t in QTimeZone(i.encode()).transitions(now, now.addYears(1))]
        groups.setdefault((z['label'], z['minutes'], *changes), z)
    labels = [z['label'] for z in groups.values()]
    for z in groups.values():
        if labels.count(z['label']) > 1: z['label'] += ' – ' + z['id'].rpartition('/')[2].replace('_', ' ')
    return sorted(groups.values(), key=lambda z: (z['minutes'], z['label']))


def pointer_settings(text, device):
    values = get_properties(text, ('input', device))
    return {'speed': (values.get('accel-speed', 0) + 1) / 2, 'scroll': values.get('scroll-factor', 1),
            'acceleration': values.get('accel-profile') != 'flat',
            'natural': 'natural-scroll' in values}


def status():
    ids = {item['label']: item['id'] for item in layouts()}
    names = keyboard()['names']
    timezone = bytes(QTimeZone.systemTimeZoneId()).decode()
    text = INPUT.read_text()
    devices = subprocess.run(['udevadm', 'info', '--export-db', '--subsystem-match=input'], capture_output=True, text=True).stdout
    return {'selectedLanguages': [ids.get(name, name) for name in names], 'languageNames': names,
            'timezone': timezone, 'timezoneLabel': zone(timezone, QDateTime.currentDateTimeUtc())['label'],
            'pointers': {device: pointer_settings(text, device) for device in ('mouse', 'touchpad')},
            'pointerDevice': 'touchpad' if 'ID_INPUT_TOUCHPAD=1' in devices else 'mouse'}


def load():
    result = status()
    return dict(result, languages=languages(result['languageNames']), timezones=timezones(result['timezone']))


def apply_languages(text, names):
    atomic_write(INPUT, text)
    run('niri', 'msg', 'action', 'load-config-file')
    for _ in range(30):
        if keyboard()['names'] == names: return
        time.sleep(.1)
    raise RuntimeError('Niri did not apply the keyboard languages')


def toggle_language(identifier):
    catalog = layouts()
    labels = {item['id']: item['label'] for item in catalog}
    ids = {item['label']: item['id'] for item in catalog}
    current = keyboard()
    unknown = [name for name in current['names'] if name not in ids]
    if unknown: raise ValueError('Unknown keyboard language: ' + unknown[0])
    if identifier not in labels: raise ValueError('Unknown keyboard language')
    chosen = [ids[name] for name in current['names']]
    if identifier in chosen: chosen.remove(identifier)
    else: chosen.append(identifier)
    if not chosen: raise ValueError('Keep at least one keyboard language')
    names = [labels[value] for value in chosen]
    layout, variant = zip(*(value.rstrip(')').partition('(')[::2] for value in chosen))
    previous = INPUT.read_text()
    try: apply_languages(set_properties(previous, ('input', 'keyboard', 'xkb'),
                                        {'layout': ','.join(layout), 'variant': ','.join(variant)}), names)
    except Exception:
        apply_languages(previous, current['names'])
        raise
    active = current['names'][current['current_idx']]
    if active in names: run('niri', 'msg', 'action', 'switch-layout', str(names.index(active)))
    return status()


def set_timezone(identifier):
    run('sudo', '-n', '/usr/bin/timedatectl', 'set-timezone', identifier)
    return status()


def set_mouse(pointers):
    text = INPUT.read_text()
    pointers = json.loads(pointers)
    for device in ('mouse', 'touchpad'):
        values = pointers[device]
        text = set_properties(text, ('input', device), {
            'accel-speed': round(values['speed'] * 2 - 1, 2), 'scroll-factor': round(max(values['scroll'], .1), 2),
            'accel-profile': 'adaptive' if values['acceleration'] else 'flat',
            'natural-scroll': values['natural']})
    atomic_write(INPUT, text)
    run('niri', 'msg', 'action', 'load-config-file')
    return status()


if __name__ == '__main__':
    try:
        action, *args = sys.argv[1:]
        print(json.dumps({'load': load, 'keyboard': toggle_language, 'timezone': set_timezone, 'mouse': set_mouse}[action](*args)))
    except Exception as error:
        print(json.dumps({'error': str(error)}))
        sys.exit(1)
