# 오디오를 듣는 모델에게 평가를 맡긴다. listen.py <질문 파일> 소리1 [소리2 …]
import sys,os,json,base64,subprocess,tempfile
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import lyria as L
MODEL=os.environ.get('EAR','gemini-3.8-flash'); IN,OUT=(.75e-6,3.75e-6) if '3.8' in os.environ.get('EAR','3.8') else (4e-6,20e-6) if 'carbon' in os.environ['EAR'] else (1.5e-6,7.5e-6)
FF=os.path.abspath(os.path.join(os.path.dirname(__file__),'../../work/ffmpeg.exe'))
def main():
    q=open(sys.argv[1],encoding='utf-8').read(); parts=[]
    for i,p in enumerate(sys.argv[2:]):
        t=os.path.join(tempfile.gettempdir(),'ear%d.mp3'%i)
        subprocess.run([FF,'-y','-loglevel','error','-i',p,'-b:a','128k',t],check=True)
        parts+= [{'text':'Audio %s (%s):'%(chr(65+i),os.path.basename(p))},{'inlineData':{'mimeType':'audio/mp3','data':base64.b64encode(open(t,'rb').read()).decode()}}]
    parts.append({'text':q})
    if L.total()>L.CAP:print('예산 상한');return
    d=L.post('models/%s:generateContent'%MODEL,{'contents':[{'role':'user','parts':parts}],'generationConfig':dict({'temperature':.3},**({'thinkingConfig':{'thinkingLevel':os.environ.get('THINK','low')}} if 'helium' in MODEL else {}))})
    if not d:return
    u=d.get('usageMetadata',{}); c=u.get('promptTokenCount',0)*IN+(u.get('candidatesTokenCount',0)+u.get('thoughtsTokenCount',0))*OUT
    L.spend('listen',MODEL,c)
    print(''.join(p.get('text','') for p in d['candidates'][0]['content']['parts'] if not p.get('thought')))
    print('--- 토큰',u.get('promptTokenCount'),u.get('candidatesTokenCount'),u.get('thoughtsTokenCount'),'비용 $%.4f 누적 $%.3f'%(c,L.total()))
if __name__=='__main__':main()
