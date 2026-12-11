## 명세: 탄 하나가 점수 별을 두 개 준다

### 배경
탄을 지우면 별(`this.cancels`의 원소)이 되어 플레이어에게 날아가 점수가 된다. 무기나 특성이 탄을 지우면 `dead = true`로 표시만 하고, 배열에서는 나중에 `updateBullets()`가 걸러 낸다.

### 증상
무기가 탄을 지운 뒤 같은 프레임에 정예 적이 죽으면 `cancelBullets()`가 불린다. 이때 이미 지워진 탄이 다시 별이 되고, `stats.cancelled`도 두 번 오른다.

### 바라는 동작
1. 탄 하나는 별을 하나만 준다. 이미 `dead`인 탄은 **어느 경로로 다시 지워져도** 별을 주지 않고, `stats.cancelled`, `cancel` 이벤트의 `count`, `cancelBullets()`의 반환값에 세지 않는다.
2. 새로 지워진 탄이 하나도 없으면 `cancel` 이벤트를 내지 않는다.
3. 별은 어느 경로로 생기든 화면에 320개를 넘지 않는다(지금은 한 곳에 이 제한이 빠져 있다).

### 바꾸면 안 되는 것
- 살아 있는 탄을 지울 때의 별 개수, `stats.cancelled`, 이벤트.
- `cancelBullets(false)`는 별 없이 탄만 지우고 `stats.cancelled`를 올리지 않는다.
- `area`를 주면 그 원 밖의 살아 있는 탄은 그대로 남는다.

### 고쳐도 되는 파일
engine.js, arsenal.js
