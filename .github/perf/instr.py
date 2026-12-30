import re,sys
base=sys.argv[1]
T={'scripts/dungeon/dungeon.gd':['_process','_physics_process'],'scripts/dungeon/12b_world.gd':['_world_tick']}
for f,fn in T.items():
    L=open(f'{base}/{f}').read().split('\n'); out=[];cur=None
    for i,l in enumerate(L):
        m=re.match(r'func (\w+)',l)
        if m: cur=m[1]
        elif l and not l[0].isspace() and not l.startswith('#'): cur=None
        nxt=L[i+1] if i+1<len(L) else ''
        c=re.match(r'^(\t+)(?:(?:var )?\w+(?: \w+)? :?= )?(?:call\("(\w+)"|(_\w+)\().*',l)
        if cur in fn and c and not (c[3] or '')=='_pf' and not nxt.startswith(c[1]+'\t') and l.rstrip()[-1] in ')0123456789' and l.count('(')==l.count(')') :
            n=c[2] or c[3]
            out+= [f'{c[1]}_fb()',l,f'{c[1]}_fe("{n}")']
        else: out.append(l)
    s='\n'.join(out)
    if 'dungeon.gd' in f:
        open(f'{base}/scripts/dungeon/02_api.gd','a').write('''
var _fine := {}
var _fst: Array[int] = []
func _fb() -> void: _fst.append(Time.get_ticks_usec())
func _fe(n: String) -> void:
	if _fst.is_empty(): return
	_fine[n] = int(_fine.get(n, 0)) + Time.get_ticks_usec() - _fst.pop_back()
''')
    open(f'{base}/{f}','w').write(s)
