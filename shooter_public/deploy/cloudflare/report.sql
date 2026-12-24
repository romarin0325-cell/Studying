-- 최근 7일. 모두 건수이고 사람 수가 아니다(step만 저장 하나에 한 번씩 센다).
-- 1. 어디까지 왔나: open을 100%로 놓고 읽는다. second_flight가 절반, sky_6이 다섯 중 하나면 템포가 통한 것.
SELECT json_extract(bucket,'$.step') AS step,SUM(hits) AS people FROM daily_counts
WHERE event='step' AND day>=date('now','-6 days') GROUP BY step ORDER BY people DESC;

-- 2. 판이 끝난 다음 무엇을 눌렀나: 어떤 선물 뒤에 다음 판을 누르는지.
SELECT json_extract(bucket,'$.result') AS result,json_extract(bucket,'$.gift') AS gift,json_extract(bucket,'$.next') AS next,SUM(hits) AS times
FROM daily_counts WHERE event='after_flight' AND day>=date('now','-6 days') GROUP BY result,gift,next ORDER BY result,gift,times DESC;

-- 3. 어디서 졌나: boss 0은 보스를 만나기 전, 1~3은 보스 페이즈.
SELECT json_extract(bucket,'$.level') AS level,json_extract(bucket,'$.place') AS place,json_extract(bucket,'$.result') AS result,
  json_extract(bucket,'$.stage') AS stage,json_extract(bucket,'$.boss') AS boss,SUM(hits) AS flights
FROM daily_counts WHERE event='flight_end' AND day>=date('now','-6 days') GROUP BY level,place,result,stage,boss ORDER BY level,place,result,stage,boss;

-- 4. 어디서 떠났나: 화면을 내린 횟수에서 돌아온 횟수를 뺀다.
SELECT place_name AS where_left,SUM(n) AS left_for_good FROM (
  SELECT json_extract(bucket,'$.where') AS place_name,hits AS n FROM daily_counts WHERE event='away' AND day>=date('now','-6 days')
  UNION ALL SELECT json_extract(bucket,'$.where'),-hits FROM daily_counts WHERE event='back' AND day>=date('now','-6 days'))
GROUP BY place_name ORDER BY left_for_good DESC;

-- 5. 후기.
SELECT day,stop,skies,flights,wish FROM notes ORDER BY id DESC LIMIT 100;

-- 랭킹에서 이름 숨기기와 되돌리기, 지우기(한 번에 한 줄).
-- UPDATE rank_players SET hidden=1 WHERE name='이름';
-- UPDATE rank_players SET hidden=0 WHERE name='이름';
-- DELETE FROM rank_players WHERE name='이름';
