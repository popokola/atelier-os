import runpy,subprocess,pathlib,tempfile,threading,unittest.mock as mock,os,json,sys
from concurrent.futures import ThreadPoolExecutor
P=pathlib.Path
for f in ['host/pool','image/atelier']:compile(P(f).read_text(),f,'exec')
subprocess.run(['bash','-n','image/hub'],check=True)
d=runpy.run_path('host/pool')
g=d['handle'].__globals__
def check():
    live=set(); calls=[]
    def fake(cmd,**kwargs):
        assert cmd[1]=='start'
        calls.append(cmd[2]);live.add('atelier-'+cmd[2])
    with tempfile.TemporaryDirectory(dir='.') as tmp,mock.patch.object(subprocess,'run',fake):
        g.update(DB=P(tmp),running=lambda:live)
        def turn(sid,op='begin'):
            out=bytearray()
            d['handle'](dict(session=sid,op=op),out.extend)
            return out.decode().strip()
        with ThreadPoolExecutor(5) as ex:
            a,b,c,e,f=ex.map(turn,['session-a','session-b','session-a','session-a','session-b'])
        assert a==c==e and b==f and a!=b and len(live)==len(calls)==2
        turn('session-a','end')
        s=d['load'](a)
        assert not d['expired'](s,s['last']+1199) and d['expired'](s,s['last']+1200)
        t=d['load'](b)
        assert not d['expired'](t,t['last']+1200)
        live.remove('atelier-'+a);assert turn('session-a')==a and calls.count(a)==2
        turn('session-a','pin')
        assert not d['expired'](d['load'](a),10**12)
        for bad in ['../bad',';id;12345','',None]:
            try:turn(bad)
            except ValueError:continue
            raise AssertionError('identifiant invalide accepté')
        assert len(live)==2
check()
print('Simulation : concurrence, réutilisation, délais, réveil, maintien et validation OK')
import socket
with tempfile.TemporaryDirectory(dir='.') as tmp:
    client=P(tmp)/'atelier'
    client.write_text(P('image/atelier').read_text().replace('socket.socket(socket.AF_UNIX)','socket.socket(fileno=int(os.environ["PAIR"]))').replace("s.connect('/run/atelier-pool/api')","pass"))
    g.update(DB=P(tmp),running=lambda:{'atelier-'+d['name']('session-12')})
    for event in ('UserPromptSubmit','Stop','wake'):
        with __import__('contextlib').ExitStack() as stack:
            a,b=socket.socketpair();stack.enter_context(a);stack.enter_context(b)
            th=threading.Thread(target=d['Handler'],args=(a,None,None),daemon=True);th.start()
            r=subprocess.run([sys.executable,str(client),'hook' if event!='wake' else 'wake'],pass_fds=(b.fileno(),),env=dict(os.environ,CODEX_THREAD_ID='session-12',PAIR=str(b.fileno())),input=json.dumps(dict(session_id='session-12',hook_event_name=event)),capture_output=True,text=True,check=True,timeout=5)
            if event=='UserPromptSubmit':assert d['name']('session-12') in json.loads(r.stdout)['hookSpecificOutput']['additionalContext']
            if event=='wake':assert r.stdout.strip()==d['name']('session-12')
            th.join(1)
print('Client CLI et protocole sur socketpair, événements Codex simulés OK')
