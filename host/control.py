"""Allowlisted desktop operations, reachable only by the desktop account."""
from contextlib import contextmanager
import hashlib
import json
import os
import pathlib
import pwd
import re
import socket
import socketserver
import struct
import subprocess
import threading
import time
import uuid

SOCKET = pathlib.Path('/run/atelier-desktop/control')
KEY = re.compile(r'[a-z][a-z0-9-]{0,20}')
CPU_SAMPLE = None
CACHE = (0, [])
CACHE_LOCK = threading.Lock()


def command(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=70).strip()


def records():
    rows = command('docker', 'ps', '-a', '--filter', 'label=atelier', '--format', '{{json .}}')
    result = {}
    for line in rows.splitlines():
        row = json.loads(line)
        key = row['Names'].removeprefix('atelier-')
        labels = dict(item.split('=', 1) for item in row['Labels'].split(',') if '=' in item)
        if key != 'hub' and KEY.fullmatch(key) and labels.get('atelier') == key:
            result[key] = row['State']
    return result


def display_name(key, state):
    if state.get('label'):
        return state['label']
    if state.get('project'):
        return state['project']
    if key.startswith(('auto-', 'desk-')):
        number = int(hashlib.sha256(key.encode()).hexdigest()[:5], 16)
        return f'Agent {number:05d}'
    return key.replace('-', ' ').capitalize()


def label(value):
    if not isinstance(value, str):
        raise ValueError('Nom attendu')
    value = ' '.join(value.split())
    if not value or len(value) > 48 or not value.isprintable():
        raise ValueError('Nom attendu, de 1 à 48 caractères imprimables')
    return value


def resources(keys):
    global CACHE
    now = time.monotonic()
    with CACHE_LOCK:
        stamp, cached = CACHE
        if now - stamp >= 15:
            rows = command('docker', 'stats', '--no-stream', '--format', '{{json .}}',
                           *('atelier-' + key for key in keys)) if keys else ''
            cached = [json.loads(row) for row in rows.splitlines()]
            CACHE = now, cached
        return {row['Name'].removeprefix('atelier-'): {
            'cpu': row['CPUPerc'], 'ram': row['MemUsage'].split(' / ')[0]
        } for row in cached}


def host_stats():
    global CPU_SAMPLE
    fields = [int(x) for x in pathlib.Path('/proc/stat').read_text().splitlines()[0].split()[1:9]]
    new = (sum(fields), fields[3] + fields[4])
    old, CPU_SAMPLE = CPU_SAMPLE, new
    cpu = None
    if old and new[0] > old[0]:
        cpu = round(100 * (1 - (new[1] - old[1]) / (new[0] - old[0])), 1)
    mem = dict((line.split(':', 1)[0], int(line.split()[1])) for line in
               pathlib.Path('/proc/meminfo').read_text().splitlines() if ':' in line)
    disk = os.statvfs('/var/lib/docker')
    return dict(cpu=cpu, used=mem['MemTotal']-mem['MemAvailable'], available=mem['MemAvailable'],
                disk_free=disk.f_bavail*disk.f_frsize, disk_total=disk.f_blocks*disk.f_frsize)


@contextmanager
def available_agent(pool, key):
    lock = pool['mutex'](key)
    if not lock.acquire(timeout=2):
        raise RuntimeError('Une commande est en cours dans ce bureau. Réessayer après sa fin.')
    try:
        yield
    finally:
        lock.release()


def handle(pool, request):
    op = request.get('op')
    ctl = pool['CTL']
    if op == 'list':
        rows = records()
        agents = []
        for key, status in sorted(rows.items()):
            state = pool['load'](key)
            agents.append(dict(key=key, name=display_name(key, state), status=status, pin=state['pin']))
        try:
            stats = resources([item['key'] for item in agents if item['status'] in ('running', 'paused')])
        except (subprocess.SubprocessError, ValueError):
            stats = {}
        for item in agents:
            item.update(stats.get(item['key'], {}))
        return dict(agents=agents, host=host_stats())
    if op == 'create':
        title = label(request.get('name'))
        key = 'desk-' + uuid.uuid4().hex[:15]
        with available_agent(pool, key):
            pool['ensure'](key)
            pool['save'](key, dict(label=title, active=False, pin=False, last=time.time()))
        return key
    key = request.get('key')
    if not isinstance(key, str) or not KEY.fullmatch(key) or key in ('all', 'term', 'hub'):
        raise ValueError('Bureau inconnu')
    with available_agent(pool, key):
        status = records().get(key)
        if status is None:
            raise ValueError('Bureau inconnu')
        state = pool['load'](key)
        if op == 'rename':
            state['label'] = label(request.get('name'))
        elif op == 'pin':
            state['pin'] = not state['pin']
        elif op == 'suspend' and status == 'running':
            command('docker', 'pause', 'atelier-' + key)
        elif op in ('resume', 'restart'):
            if status == 'paused':
                command('docker', 'unpause', 'atelier-' + key)
                status = 'running'
            if op == 'restart' and status == 'running':
                command(ctl, 'stop', key)
                status = 'exited'
            if status != 'running':
                pool['ensure'](key)
            elif op == 'resume':
                command(ctl, 'audio', key)
        elif op in ('terminal', 'browser') and status == 'running':
            command(ctl, op, key)
        elif op in ('stop', 'delete'):
            if op == 'delete' and request.get('confirm') != key:
                raise ValueError('Confirmation explicite requise')
            if status == 'paused':
                command('docker', 'unpause', 'atelier-' + key)
            if status in ('running', 'paused', 'restarting'):
                command(ctl, 'stop', key)
            if op == 'delete':
                command('docker', 'rm', 'atelier-' + key)
                (pool['DB'] / key).unlink(missing_ok=True)
                return
        else:
            raise ValueError('Action indisponible pour ce bureau')
        state['last'] = time.time()
        pool['save'](key, state)


def server(pool):
    account = pwd.getpwnam('atelier')

    class Handler(socketserver.StreamRequestHandler):
        def handle(self):
            _, uid, _ = struct.unpack('3i', self.connection.getsockopt(
                socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
            if uid != account.pw_uid:
                return
            self.connection.settimeout(4)
            try:
                reply = {'result': handle(pool, json.loads(self.rfile.readline(4096)))}
            except (AttributeError, OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
                message = getattr(error, 'output', None) or str(error)
                reply = {'error': message.strip()[-1000:]}
            self.wfile.write(json.dumps(reply).encode() + b'\n')

    SOCKET.parent.mkdir(mode=0o755, exist_ok=True)
    SOCKET.parent.chmod(0o755)
    SOCKET.unlink(missing_ok=True)
    service = socketserver.ThreadingUnixStreamServer(str(SOCKET), Handler)
    service.daemon_threads = True
    os.chown(SOCKET, 0, account.pw_gid)
    SOCKET.chmod(0o660)
    return service
