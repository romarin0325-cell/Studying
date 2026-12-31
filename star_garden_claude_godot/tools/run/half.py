# .half (w,h,half RGBA linear) -> PNG sRGB
import sys,glob,os
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0,os.path.join(ROOT,"work","py"))  # 여기에 numpy와 Pillow가 있으면 쓴다
import numpy as np
from PIL import Image
for f in glob.glob(os.path.join(sys.argv[1],"*.half")):
    b=open(f,'rb').read(); w,h=np.frombuffer(b[:8],'<u4')
    a=np.frombuffer(b[8:8+int(w)*int(h)*8],'<f2').reshape(h,w,4)[...,:3].astype('f4')
    a=np.clip(np.nan_to_num(a),0,1)
    s=np.where(a<=.0031308,a*12.92,1.055*np.power(a,1/2.4)-.055)
    Image.fromarray((s*255+.5).astype('u1')).save(f[:-5]+'.png'); os.remove(f)
