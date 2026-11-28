import re,sys,collections,os
F=sys.argv[1]
ok=collections.OrderedDict(); fail=collections.Counter(); wr=collections.OrderedDict(); dirs=collections.Counter()
stat_ok=set(); stat_fail=collections.Counter(); other=collections.Counter()
for l in open(F,errors='replace'):
    m=re.match(r'\d+\s+(\w+)\((.*)\)\s+=\s+(-?\d+|\?)(.*)',l)
    if not m: continue
    sc,args,ret,rest=m.groups()
    if sc in('openat','open'):
        p=re.search(r'"([^"]*)"',args)
        if not p: continue
        p=p.group(1); flags=args
        if ret.startswith('-'): fail[p]+=1; continue
        if 'O_DIRECTORY' in flags: dirs[p]+=1; continue
        if re.search(r'O_(WRONLY|RDWR|CREAT)',flags): wr[p]=flags.split(',')[1].strip()
        ok[p]=ok.get(p,0)+1
    elif sc in('statx','stat64','lstat64','readlink','access','mkdir','chdir','getcwd','unlink','rename'):
        other[sc]+=1
def cls(p):
    if p.startswith('/data/'): 
        r=p[6:].split('/')
        return '/data/'+r[0]+'/'+(r[1] if len(r)>2 else '')
    if p.startswith('/csjs/cstrike/addons/'): 
        r=p.split('/'); return '/'.join(r[:6])
    if p.startswith('/csjs/'): return '/csjs/(root)' if p.count('/')==2 else '/'.join(p.split('/')[:4])
    return '/'.join(p.split('/')[:3])
c=collections.Counter(cls(p) for p in ok)
print('unique files opened OK:',len(ok),' unique failed-open paths:',len(fail),' failed opens total:',sum(fail.values()))
print('unique dirs opened:',len(dirs))
for k,v in sorted(c.items(),key=lambda x:-x[1])[:40]: print(f'  {v:5d}  {k}')
print('FILES OPENED FOR WRITE/CREATE:'); 
for p,f in wr.items(): print('  ',p,f[:60])
print('shared objects opened:'); 
for p in ok:
    if re.search(r'\.so(\.|$)',p): print('  ',p)
ext=collections.Counter(os.path.splitext(p)[1].lower() for p in ok if p.startswith('/data'))
print('/data files by ext:',dict(ext.most_common(12)))
print('failed-open top dirs:',collections.Counter(os.path.dirname(p) for p in fail).most_common(8))
print('other:',dict(other))
