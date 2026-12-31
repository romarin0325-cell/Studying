#!/bin/bash
# 가져오기 + 문법 확인. 첫 원인만 보여준다.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}
if [ "$1" != "-n" ]; then timeout 300 tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path $G --import > work/import.log 2>&1; grep -E "SHADER ERROR|Shader compil" -A3 work/import.log | head -12; fi
timeout 120 tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path $G --script res://tools/parse_all.gd > work/parse.log 2>&1
python - <<'P'
L=open('work/parse.log',encoding='utf-8',errors='replace').read().split('\n')
n=0;seen=set()
for i,l in enumerate(L):
    if 'Error' in l and not any(k in l for k in ['Could not resolve','Could not parse','Failed to load script','Failed to instantiate']):
        t=l.strip()+' | '+(L[i+1].strip() if i+1<len(L) else '')
        if t in seen: continue
        seen.add(t); print(t); n+=1
        if n>24: break
print([l for l in L if l.startswith('scripts=')])
P
