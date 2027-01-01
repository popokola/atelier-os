import pathlib,runpy,subprocess,json,struct,socket
root=pathlib.Path(__file__).resolve().parent
for f in 'host/agentctl host/desktop host/control.py host/view image/desk image/desktop-mcp'.split():
    compile((root/f).read_text(),f,'exec')
for f in 'install.sh update.sh host/install-desktop host/image-revision smoke.sh smoke-pool.sh smoke-video.sh audio-agent.sh measure.sh host/nest host/ready image/boot image/browser'.split():
    subprocess.run(['bash','-n',root/f],check=True)
m=runpy.run_path(str(root/'host/agentctl'))
assert m['valid']('test-a') and not any(map(m['valid'],['../run','all','term','$(id)','a;b','-x','a "b"']))
d=runpy.run_path(str(root/'image/desk'))
a,b=socket.socketpair()
d['send'](a,2,0,d['pack'](12)+d['string']('zwlr_virtual_pointer_manager_v1')+d['pack'](1))
d['send'](a,3,0,d['pack'](1))
assert d['sync'](b,3)==12
a.close();b.close()
req=[{'id':i,'method':n,'params':p,'jsonrpc':'2.0'} for i,(n,p) in enumerate([('initialize',{'protocolVersion':'2025-06-18'}),('tools/list',{}),('tools/call',{'name':'exec'})])]
result=subprocess.check_output(['python3',root/'image/desktop-mcp'],input=''.join(json.dumps(q)+'\n' for q in req),text=True)
a,b,c=[json.loads(line)['result'] for line in result.splitlines()]
assert a['serverInfo']['name']=='atelier' and len(b['tools'])==5 and c['isError']
print('Syntaxe, identifiants, décodage du registre Wayland simulé et dialogue MCP local OK')
subprocess.run(['bash','-n',root/'image/atelier-ssh'],check=True)
src=(root/'host/agentctl').read_text()
assert '--cpus=' not in src and '--memory=' not in src and '--cgroup-parent=atelierpool.slice' in src
import unittest.mock as mock
import io,contextlib
def fake(*args,**kw):
    if args[0]=='id':return '1001'
    if args[0]=='docker':return '172.21.0.2' if 'IPAddress' in str(args) else 'front'
    raise AssertionError(args)
buf=io.StringIO()
with mock.patch.dict(m['main'].__globals__,{'run':fake}),mock.patch('os.getuid',return_value=0),mock.patch('subprocess.run') as cmd,contextlib.redirect_stdout(buf):
    m['main']('ssh','front','ssh-ed25519 '+'A'*68)
    assert cmd.call_count==2
assert 'Host atelier-front' in buf.getvalue() and 'ProxyJump atelier-vps' in buf.getvalue()
print('Paramètres de ressources et sortie SSH simulée OK')
