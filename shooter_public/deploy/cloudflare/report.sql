-- 최근 7일. 모두 건수이고 사람 수가 아니다(step만 저장 하나에 한 번씩 센다).
-- 1. 어디까지 왔나: open을 100%로 놓고 읽는다. second_flight가 절반, sky_6이 다섯 중 하나면 템포가 통한 것.
SELECT json_extract(bucket,'$.step') AS step,SUM(hits) AS people FROM daily_counts
WHERE event='step' AND day>=date('now','-6 days') GROUP BY step ORDER BY people DESC;

-- 2. 판이 끝난 다음 무엇을 눌렀나: 어떤 선물 뒤에 다음 판을 누르는지.
SELECT json_extract(bucket,'$.result') AS result,json_extract(bucket,'$.gift') AS gift,json_extract(bucket,'$.next') AS next,SUM(hits) AS times
FROM daily_counts WHERE event='after_flight' AND day>=date('now','-6 days') GROUP BY result,gift,next ORDER BY result,gift,times DESC;

-- 2-1. 얼마나 빨리 눌렀나: under_5s가 많을수록 바로 다음 판으로 간 것.
SELECT json_extract(bucket,'$.result') AS result,json_extract(bucket,'$.gift') AS gift,json_extract(bucket,'$.wait') AS wait,SUM(hits) AS times
FROM daily_counts WHERE event='after_flight' AND json_extract(bucket,'$.next')<>'home' AND day>=date('now','-6 days') GROUP BY result,gift,wait ORDER BY result,gift,wait;

-- 2-2. 플레이타임: 화면을 내렸을 때 페이지를 연 지 얼마나 됐나. 한 사람이 여러 번 셀 수 있다.
SELECT json_extract(bucket,'$.minutes') AS since_open,SUM(hits) AS times FROM daily_counts WHERE event='away' AND day>=date('now','-6 days') GROUP BY since_open ORDER BY times DESC;

-- 3. 어디서 졌나: boss 0은 보스를 만나기 전, 1~3은 보스 페이즈.
SELECT json_extract(bucket,'$.level') AS level,json_extract(bucket,'$.place') AS place,json_extract(bucket,'$.result') AS result,
  json_extract(bucket,'$.stage') AS stage,json_extract(bucket,'$.boss') AS boss,SUM(hits) AS flights
FROM daily_counts WHERE event='flight_end' AND day>=date('now','-6 days') GROUP BY level,place,result,stage,boss ORDER BY level,place,result,stage,boss;

-- 4. 어디서 떠났나: 화면, 던전, 스테이지마다 내린 횟수에서 돌아온 횟수를 뺀다. place 0~5가 던전 1~6이다.
SELECT json_extract(bucket,'$.where') AS screen,json_extract(bucket,'$.place') AS place,json_extract(bucket,'$.stage') AS stage,json_extract(bucket,'$.boss') AS boss,
  SUM(CASE event WHEN 'away' THEN hits ELSE -hits END) AS left_for_good
FROM daily_counts WHERE event IN ('away','back') AND day>=date('now','-6 days') GROUP BY screen,place,stage,boss HAVING left_for_good>0 ORDER BY left_for_good DESC LIMIT 30;

-- 5. 후기.
SELECT day,stop,skies,flights,wish FROM notes ORDER BY id DESC LIMIT 100;

-- 랭킹에서 이름 숨기기와 되돌리기, 지우기(한 번에 한 줄).
-- UPDATE rank_players SET hidden=1 WHERE name='이름';
-- UPDATE rank_players SET hidden=0 WHERE name='이름';
-- DELETE FROM rank_players WHERE name='이름';
