"""Regression tests for the compositor command and privilege boundaries."""
import pathlib
import runpy
import tempfile
from unittest.mock import patch

wm = runpy.run_path('host/view')
control = runpy.run_path('host/control.py')
pool = runpy.run_path('host/pool')['handle'].__globals__


def node(identifier, name, **fields):
    return dict(id=identifier, name=name, type='con', app_id='foot', visible=True,
                nodes=[], floating_nodes=[], marks=[], **fields)


agent = node(10, 'Firefox', focused=True)
agent['marks'] = ['ag-auto-000000000000000a']
application = node(11, 'Terminal')
scratch = node(12, 'Hidden')
scratch['marks'] = ['ag-hidden']
root = dict(type='root', nodes=[
    dict(type='workspace', name='1', nodes=[agent, application]),
    dict(type='workspace', name='__i3_scratch', floating_nodes=[scratch]),
])
commands = []
with patch.dict(wm['action'].__globals__, tree=lambda: root, cmd=commands.append):
    wm['action']('close')
    assert commands == ['[con_id=10] fullscreen disable, move scratchpad']
    commands.clear()
    with patch.dict(wm['action'].__globals__, close_child=commands.append):
        wm['action']('close-active')
    assert commands == ['auto-000000000000000a']
    commands.clear()
    wm['action']('close', '11')
    assert commands == ['[con_id=11] kill']
    commands.clear()
    wm['action']('next')
    assert commands == ['[con_id=11] focus']
    commands.clear()
    wm['action']('show', 'hidden')
    assert commands == ['[con_id=12] move container to workspace current, floating disable', '[con_id=12] focus']
    commands.clear()
    wm['action']('all')
    assert commands == ['workspace number 1; layout splith',
                        '[con_id=12] move container to workspace number 1, floating disable']
    commands.clear()
    wm['action']('zoom', 'auto-000000000000000a')
    assert 'move container to workspace Atelier-max' in commands[0]
    assert commands[-1] == '[con_id=10] focus'
assert wm['quote']('"; kill,%title') == '"   kill ％title"'

key = 'auto-000000000000000a'
calls = []
with tempfile.TemporaryDirectory() as temp, patch.dict(pool, DB=pathlib.Path(temp)):
    api = control['handle']
    with patch.dict(api.__globals__, records=lambda: {key: 'running'}, command=lambda *args: calls.append(args)):
        api(pool, dict(op='rename', key=key, name='  Interface web '))
        api(pool, dict(op='pin', key=key))
        assert pool['load'](key)['label'] == 'Interface web'
        assert pool['load'](key)['pin']
        try:
            api(pool, dict(op='delete', key=key))
        except ValueError:
            pass
        else:
            raise AssertionError('Suppression sans confirmation')
        assert not calls
        api(pool, dict(op='suspend', key=key))
        assert calls == [('docker', 'pause', 'atelier-' + key)]
        calls.clear()
        api(pool, dict(op='delete', key=key, confirm=key))
        assert calls == [(pool['CTL'], 'stop', key), ('docker', 'rm', 'atelier-' + key)]
        assert not (pathlib.Path(temp) / key).exists()

print('Fenêtres, masquage sûr, sélection, restauration et contrôle des actions testés en simulation')


admin = runpy.run_path('host/agentctl')
audio_calls = []
def fake_audio(*args, **kwargs):
    audio_calls.append(args)
    return 1 if args[0] == 'systemctl' else 0

with tempfile.TemporaryDirectory() as temp:
    host = pathlib.Path(temp)
    (host / 'audio-agent.sh').touch()
    with patch.dict(admin['queue_audio'].__globals__, HOST=host, run=fake_audio):
        admin['queue_audio']('beta')
        assert audio_calls[-1] == (
            'systemd-run', '--collect', '--unit=atelier-audio-setup-beta.service',
            '--property=Type=exec', '--property=RuntimeMaxSec=180',
            str(host / 'audio-agent.sh'), 'start', 'beta'
        )
        audio_calls.clear()
        with patch.dict(admin['queue_audio'].__globals__, run=lambda *a, **k: audio_calls.append(a) or 0):
            admin['queue_audio']('beta')
        assert audio_calls == [('systemctl', 'is-active', '--quiet', 'atelier-audio-beta.service')]

print('Activation audio asynchrone et non-duplication du relais testées en simulation')
