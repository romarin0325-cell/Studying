# 이음새 앞뒤 7초를 붙인 파일을 만든다: seam.py 이름… → seam_이름.wav
import sys,json,os
sys.path.insert(0,os.path.abspath(os.path.join(os.path.dirname(__file__),'../../work/py')))
import numpy as np, soundfile as sf
T=json.load(open('loops.json'))
for n in sys.argv[1:]:
    x,sr=sf.read('cut_%s.wav'%n,always_2d=True); s=int(T[n]['loop']*sr); k=7*sr
    sf.write('seam_%s.wav'%n,np.concatenate([x[-k:],x[s:s+k]]),sr)
