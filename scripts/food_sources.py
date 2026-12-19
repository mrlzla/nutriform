"""Rebuild sparse per-100 g tables from pinned official downloads.
Run uv run --with openpyxl==3.1.5 scripts/food_sources.py [--fetch].
See docs/COMPOSITION.md for attribution, installation and missing-value codes.
"""
import argparse
import collections
import csv
from decimal import Decimal
import hashlib
import json
from pathlib import Path
import re
import subprocess
import zipfile

import openpyxl

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "data/build/foods"
OUT = ROOT / "data/foods"
SR = 'FoodData_Central_sr_legacy_food_json_2018-04.zip'
MEXT = 'https://www.mext.go.jp/content/20201225-mxt_kagsei-mext_01110_'
FILES = {
    SR: ('https://fdc.nal.usda.gov/fdc-datasets/' + SR, '0fe8ae486a2c8eb42cb96413f058deb51863a46c8fb8eeb4b1fb45006dd338ef'),
    '44291252.zip': ('https://ndownloader.figshare.com/files/44291252','c2bd6d3450f6fb362bff05f9c69b47bdfd0f3595f2321fa1738d566078c00f30'),
    '44291261.zip': ('https://ndownloader.figshare.com/files/44291261','a1980b8d8306494f0c361db58c9be42d49111a53eedddceb698781c8405f2671'),
    'Flav.accdb': ('https://ndownloader.figshare.com/files/43636305','12c19c3638b6b8e434824486369069f3b38a9c426d5f726ec7b4deb0248846e3'),
    'retention.csv': ('https://ndownloader.figshare.com/files/44488754','b863e891989020edf3a429af8060523e5dee275699ae08893a5f91ff9a84b1e5'),
    'cofid.xlsx': ('https://assets.publishing.service.gov.uk/media/60538b91e90e07527df82ae4/McCance_Widdowsons_Composition_of_Foods_Integrated_Dataset_2021..xlsx','436e9445ef2adb2a75f3d7edd51302de3adad25385f9795fc94ba58bd030e97d'),
    'jp012.xlsx': (MEXT+'012.xlsx','ae54da2f99900300f9c9834947bb952690c3798d411b9ed5ba95711019410c4d'),
    'jp042.xlsx': (MEXT+'042.xlsx','3cc38ff9eeb94a5f680bd38858cb90270eb5b1b622aac1f27f805618880aecad'),
    'jp043.xlsx': (MEXT+'043.xlsx','a318b811fd0956d5c610e2bf4828781973323f1c9fa05ead6cc255b88f2e70f1'),
    'jp044.xlsx': (MEXT+'044.xlsx','99482c17dbe689fd5b1086be45064e4d450338ae35004a747d5d1130359b922d'),
    'aus.xlsx': ('https://www.foodstandards.gov.au/sites/default/files/2025-12/AFCD%20Release%203%20-%20Nutrient%20profiles.xlsx','14cb3e73dbf58987b440e6299624c0fefd7a4e61591fc1f753995d9534e0efc9')
}
def verify(fetch):
    CACHE.mkdir(parents=True,exist_ok=True)
    for name,(url,digest) in FILES.items():
        path=CACHE/name
        if not path.exists() and fetch:
            subprocess.run(['curl','-fLsS','--retry','2','--max-time','180','-o',str(path),url],check=True)
        if hashlib.sha256(path.read_bytes()).hexdigest()!=digest:
            raise ValueError(f"{name}: source changed, review before import")

def clean(s):
    return ' '.join(str(s).split())

def num(x):
    if x is None: return ''
    s=clean(x).replace('†','').replace('（','(').replace('）',')')
    estimated=s.startswith('(') and s.endswith(')')
    if estimated: s=s[1:-1]
    if s in ('','N','-','*','－'):return ''
    if s.lower()=='tr':return 'T'
    d=Decimal(s)
    if d<0 or not d.is_finite():raise ValueError(s)
    return ('~' if estimated else '') + format(d.normalize(),'f')

# The source identifier, native unit, definition and section travel with each
# column. Column joins are by food code inside a source, never by similar names.
class Table:
    def __init__(self,slug):
        self.slug=slug
        self.columns={}
        self.data={}
    def food(self,key,title,group='-',detail='-'):
        if key not in self.data:
            self.data[key]=(clean(title),clean(group),clean(detail),{})
        return self.data[key][-1]
    def field(self,k,section,unit,label,source):
        unit=unit.replace('μ','µ').replace('ug','µg')
        assert unit in ('g','mg','µg','kcal','kJ','IU'),(k,unit,label)
        item=(section,unit,clean(label),str(source))
        if self.columns.setdefault(k,item)!=item:raise ValueError((k,item,self.columns[k]))
    def save(self):
        keys=list(self.columns)
        assert len(keys)==len(set(keys))
        def line(*v):
            assert all(not any(c in str(x) for c in '\t\n\r') for x in v)
            return '\t'.join(map(str,v))+'\n'
        stats=collections.Counter()
        with (OUT/(self.slug+'.tsv')).open('w',encoding='utf-8') as f:
            for k in keys: f.write(line('@',k,*self.columns[k]))
            for id,(title,group,detail,values) in sorted(self.data.items()):
                assert len(values.keys()-self.columns.keys())==0
                vals=[values.get(k,'') for k in keys]
                stats['values']+=sum(bool(x) for x in vals)
                stats['traces']+=vals.count('T')
                f.write(line(id,title,group,detail,','.join(vals)))
        print(self.slug,len(self.data),'foods',len(keys),'columns',stats)

def flavonoids(name, table, column):
    # mdb-reader is used only as an Access file decoder.
    js="""
import MDB from 'mdb-reader'; import fs from 'node:fs';
const db = new MDB(fs.readFileSync(process.argv[1]));
const tables = ["FOOD_DES","NUTR_DEF",process.argv[2]];
process.stdout.write(JSON.stringify(Object.fromEntries(tables.map(t => [t,db.getTable(t).getData()]))));
"""
    obj=json.loads(subprocess.check_output(['node','--input-type=module','-e',js,name,table],cwd=CACHE))
    entries=collections.defaultdict(dict)
    for row in obj[table]:
        if 'NDB No' in row:row['NDB_No']=row['NDB No']
        if 'Nutr_No' in row:row['Nutr_no']=row['Nutr_No']
        k='f'+row['Nutr_no']
        v=entries[int(row['NDB_No'])]
        assert k not in v
        v[k]=num(row[column])
    return obj,entries

def usa():
    table=Table('us')
    for filename,out in [('44291252.zip','iso.accdb'),('44291261.zip','pa.accdb')]:
        with zipfile.ZipFile(CACHE/filename) as z:
            (CACHE/out).write_bytes(z.read(z.namelist()[0]))
    ndb={}
    codes={}
    derivations={}
    with zipfile.ZipFile(CACHE/SR) as archive:
        stream=archive.open(archive.namelist()[0])
        assert stream.readline().strip()==b'{"SRLegacyFoods": ['
        for line in stream:
            row=json.loads(line.strip().removesuffix(b']}').removesuffix(b','),parse_float=Decimal)
            n=int(row['ndbNumber'])
            assert n not in ndb
            ndb[n]=row['fdcId']
            dest=table.food('us'+str(row['fdcId']), row['description'],
                row['foodCategory']['description'],'NDB '+str(n).zfill(5))
            for val in row['foodNutrients']:
                a=val['nutrient'];i=a['id'];k='n'+str(i)
                group='base'
                if 1087<=i<=1103:group='mineral'
                if 1104<=i<=1198 or i in (1242,1246):group='vitamin'
                if 1210<=i<=1228:group='amino'
                if 1250<=i<2000:group='fat'
                if i==1079:group='fiber'
                codes[a['number']]=k
                table.field(k,group,a['unitName'],a['name'],a['number'])
                assert k not in dest
                method=val.get('foodNutrientDerivation',{})
                code=method.get('code','')
                if code:derivations[code]=clean(method['description'])
                dest[k]=num(val['amount'])+('!'+code if code else '')
    assert len(ndb)==7793
    for name,prefix,src,field in [('Flav.accdb','fl','FLAV_DAT','Flav_Val'),
                                   ('iso.accdb','is','ISFL_DAT','Isfl_Val'),
                                   ('pa.accdb','pa','PA_DAT','Flav_Val')]:
        obj,flav=flavonoids(name,src,field)
        for a in obj['NUTR_DEF']:
            k=a.get('Nutr_no') or a['Nutr_No']
            table.field('f'+k,'polyphenol','mg',a.get('Nutrient name') or a['NutrDesc'],k)
        linked=0
        for a in obj['FOOD_DES']:
            code=a.get('NDB_No') or a['NDB No']
            n=int(code)
            if n in ndb:
                key='us'+str(ndb[n]);linked+=1
            else:
                key=prefix+code
                table.food(key,a['Long_Desc'],'Flavonoid-only','NDB '+code)
            table.data[key][-1].update(flav[n])
        assert len(flav)==len(obj['FOOD_DES'])
        print(src,linked,'records linked by NDB')
    (OUT/'us-derivations.tsv').write_text(''.join(f'{k}\t{v}\n' for k,v in sorted(derivations.items())))
    table.save()
    factors={}
    with (CACHE/'retention.csv').open(encoding='cp1252') as stream:
        for x in csv.DictReader(stream):
            code=x['Retn_Code']
            group,title,terms=factors.setdefault(code,(x['FdGrp_CD'],x['RetnDesc'],[]))
            assert (group,title)==(x['FdGrp_CD'],x['RetnDesc'])
            if x['Retn_Factor'].isdigit() and x['Nutr_No'] in codes:
                terms.append(codes[x['Nutr_No']]+'='+x['Retn_Factor'])
    (OUT/'retention.tsv').write_text(''.join(
        f'{k}\t{g}\t{t}\t{",".join(terms)}\n' for k,(g,t,terms) in sorted(factors.items(),key=lambda x:int(x[0]))))
    print(len(factors),'processes',sum(len(t) for _,_,t in factors.values()),'mapped factors')

def book(name):
    return openpyxl.load_workbook(CACHE/name,read_only=True,data_only=True)

def uk():
    t=Table('uk')
    w=book('cofid.xlsx')
    for idx,group in [(3,'base'),(4,'mineral'),(5,'vitamin'),(6,'vitamin'),(8,'fat'),(10,'fat'),(12,'fat'),(13,'fat'),(14,'acid')]:
        it=w.worksheets[idx].values
        h,c,labels=next(it),next(it),next(it)
        fields={}
        for i,key in enumerate(c):
            if not key or (idx==3 and i in range(26,46) and i%2==0):continue
            unit=re.search(r'\(([^()]+)\)\s*$',h[i]).group(1)
            k='k'+re.sub('[^a-z0-9]','',key.lower())
            section='fiber' if key in ['ENGFIB','AOACFIB'] else group
            if idx==3 and i>=26:section='fat'
            t.field(k,section,unit,labels[i] or h[i],key)
            fields[i]=k
        for r in it:
            # The workbook uses 13-669 for both aubergine and watercress.
            key='uk'+r[0]
            if r[0]=='13-669':key+='-'+r[1].split(',')[0].lower()
            d=t.food(key,r[1],r[3],r[2] or '-')
            assert t.data[key][0]==clean(r[1])
            assert not set(fields.values()).intersection(d),key
            for i,k in fields.items():
                v=num(r[i])
                if v:d[k]=v
    assert len(t.data)==2887
    t.save()

def japan():
    t=Table('jp')
    sections=[
      (5,'base','kJ','Energy'),(6,'base','kcal','Energy'),(7,'base','g','Water'),
      (9,'base','g','Protein'),(11,'fat','mg','Cholesterol'),(12,'base','g','Fat'),
      (13,'base','g','Available carbohydrate (monosaccharide equivalents)'),
      (15,'base','g','Available carbohydrate by mass'),(16,'base','g','Available carbohydrate by difference'),
      (18,'fiber','g','Dietary fiber'),(19,'base','g','Sugar alcohols'),(20,'base','g','Total carbohydrate'),
      (21,'acid','g','Total organic acids'),(22,'base','g','Ash'),(59,'base','g','Alcohol'),(60,'base','g','Salt equivalents')]
    for start,group,unit,names in [
      (23,'mineral','mg','Sodium Potassium Calcium Magnesium Phosphorus Iron Zinc Copper Manganese'),
      (33,'mineral','µg','Iodine Selenium Chromium Molybdenum'),
      (37,'vitamin','µg','Retinol Alpha-carotene Beta-carotene Beta-cryptoxanthin Beta-carotene-equivalents Vitamin-A-RAE Vitamin-D'),
      (44,'vitamin','mg','Alpha-tocopherol Beta-tocopherol Gamma-tocopherol Delta-tocopherol'),
      (48,'vitamin','µg','Vitamin-K'), (49,'vitamin','mg','Thiamin Riboflavin Niacin Niacin-equivalents B6'),
      (54,'vitamin','µg','B12 Folate'),(56,'vitamin','mg','Pantothenic-acid'),
      (57,'vitamin','µg','Biotin'),(58,'vitamin','mg','Vitamin-C')]:
        sections.extend((start+j,group,unit,n) for j,n in enumerate(names.split()))
    sheets=[('012',12,sections),('042',6,[(i,'base','g',n) for i,n in enumerate(
      'Starch Glucose Fructose Galactose Sucrose Maltose Lactose Trehalose Available-carb-mass Sorbitol Mannitol'.split(),6) if i!=14]),
      ('043',8,[(i,'fiber','g',n) for i,n in enumerate(
      'Soluble-Prosky Insoluble-Prosky Total-Prosky Low-MW-soluble High-MW-soluble Insoluble-AOAC Resistant-starch Total-AOAC'.split(),5)]),
      ('044',6,[(i,'polyphenol' if 19<=i<=22 else 'acid','mg' if 19<=i<=22 else 'g',n+' acid')
         for i,n in enumerate('Formic Acetic Glycolic Lactic Gluconic Oxalic Malonic Succinic Fumaric Malic Tartaric Alpha-ketoglutaric Citric Salicylic p-Coumaric Caffeic Ferulic Chlorogenic Quinic Orotic Pyroglutamic Propionic'.split(),5)])]
    for code,header,columns in sheets:
        it=book('jp'+code+'.xlsx').worksheets[0].values
        rows=[next(it) for _ in range(header)]
        names=rows[11 if code=='012' else header-2]
        for i,group,unit,name in columns:
            t.field(f'j{code}-{i}',group,unit,name,names[i].strip())
        for r in it:
            if not str(r[1]).isdigit():continue
            id='jp'+str(r[1]).zfill(5)
            if code!='012':assert id in t.data,id
            d=t.food(id,r[3],r[0],r[1])
            for i,*_ in columns:
                value=num(r[i])
                if value:d[f'j{code}-{i}']=value
    t.save()

def australia():
    t=Table('au')
    w=book('aus.xlsx')
    rows=w.worksheets[1].values
    next(rows);next(rows);h=next(rows)
    columns=[]
    for i in [*range(4,113),*range(173,236),*range(254,272)]:
        label=clean(h[i])
        match=re.fullmatch(r'(.+?)\s*\((g|mg|ug|kJ)\)',label)
        name,unit=match.groups()
        grp='base'
        if i in (11,26,33,37):grp='fiber'
        elif 40<=i<=50:grp='acid'
        elif 51<=i<=75:grp='mineral'
        elif 76<=i<=112:grp='vitamin'
        elif 173<=i<=233:grp='fat'
        elif i>=254:grp='amino'
        t.field('a'+str(i),grp,unit,name,'column '+str(i+1))
        columns.append(i)
    for row in rows:
        k='au'+row[0]
        assert k not in t.data
        d=t.food(k,row[3],row[1],row[2])
        for i in columns:
            value=num(row[i])
            if value:d['a'+str(i)]=value
    t.save()

if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('--fetch',action='store_true')
    args.add_argument('--source',choices=['us','uk','jp','au','all'],default='all')
    opt=args.parse_args()
    verify(opt.fetch)
    OUT.mkdir(exist_ok=True,parents=True)
    for code,run in [('uk',uk),('jp',japan),('au',australia),('us',usa)]:
        if opt.source in (code,'all'):run()
