#!/bin/bash
# run.sh <이름> <프롬프트 이름> [옵션…] : 본문 뒤에 공통 조건을 붙여 생성
cd "$(dirname "$0")"; n=$1; p=$2; shift 2
cat p/$p.txt <(echo) p/tail.txt > /tmp/ly_$n.txt; python -X utf8 lyria.py $n $(cygpath -m /tmp/ly_$n.txt) "$@"
