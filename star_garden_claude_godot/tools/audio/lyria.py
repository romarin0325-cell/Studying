# 리라 4 곡 생성. lyria.py <이름> <프롬프트 파일> [--prev <이전 이름>] [--ref <wav>] [--model lyria-4]
# 모든 요청 비용을 spend.csv에 적고 합계가 2.90달러를 넘으면 멈춘다. 키는 환경 변수에서만 읽고 출력하지 않는다.
import os,sys,json,base64,time,urllib.request,urllib.error,csv
H=os.path.dirname(os.path.abspath(__file__))
KEY=os.environ['GEMINI_API_KEY']; ROOT='https://generativelanguage.googleapis.com/v1beta/'
PRICE={'lyria-4':.10,'lyria-3.5':.08,'lyria-3-clip-preview':.04}; CAP=2.90
def total():
    p=H+'/spend.csv'
    return sum(float(r[2]) for r in csv.reader(open(p,encoding='utf-8'))) if os.path.exists(p) else 0.
def spend(name,what,cost):
    with open(H+'/spend.csv','a',encoding='utf-8',newline='') as f:csv.writer(f).writerow([name,what,'%.5f'%cost])
def post(path,body,timeout=420):
    r=urllib.request.Request(ROOT+path,data=json.dumps(body).encode(),headers={'x-goog-api-key':KEY,'Content-Type':'application/json'})
    try:return json.load(urllib.request.urlopen(r,timeout=timeout))
    except urllib.error.HTTPError as e:
        t=e.read().decode('utf-8','replace').replace(KEY,'***'); print('HTTP',e.code,t[:900]); return None
def main():
    a=sys.argv[1:]; name,pf=a[0],a[1]
    opt=dict(zip(a[2::2],a[3::2])); model=opt.get('--model','lyria-4')
    if total()+PRICE[model]>CAP:print('예산 상한에 걸려 멈춤',total());return 3
    prompt=open(pf,encoding='utf-8').read().strip()
    inp=prompt
    if '--ref' in opt:
        inp=[{'type':'text','text':prompt},{'type':'audio','data':base64.b64encode(open(opt['--ref'],'rb').read()).decode(),'mime_type':'audio/mpeg' if opt['--ref'].endswith('.mp3') else 'audio/wav'}]
    body={'model':model,'input':inp}
    if model!='lyria-3-clip-preview':body['response_format']={'type':'audio','mime_type':'audio/wav'}
    if '--prev' in opt:
        body['previous_interaction_id']=[json.loads(l) for l in open(H+'/log.jsonl',encoding='utf-8') if json.loads(l)['name']==opt['--prev']][-1]['id']
    t=time.time(); d=post('interactions',body)
    if not d:return 1
    text=[];audio=None;mime=''
    for s in d.get('steps',[]):
        for c in s.get('content',[]) if isinstance(s.get('content'),list) else []:
            if c.get('type')=='audio':audio=base64.b64decode(c['data']);mime=c.get('mime_type','')
            elif c.get('type')=='text':text.append(c['text'])
    if not audio:print('소리 없음',json.dumps(d)[:600]);return 2
    ext='wav' if 'wav' in mime else 'mp3'
    out='%s/raw/%s.%s'%(H,name,ext); open(out,'wb').write(audio)
    spend(name,model,PRICE[model])
    open(H+'/log.jsonl','a',encoding='utf-8').write(json.dumps({'name':name,'id':d.get('id'),'model':model,'prompt':prompt,'plan':'\n'.join(text)},ensure_ascii=False)+'\n')
    print('ok',out,len(audio)//1024,'KiB','%.0fs'%(time.time()-t),'누적 $%.2f'%total()); print('\n'.join(text)[:1500])
if __name__=='__main__':sys.exit(main())
