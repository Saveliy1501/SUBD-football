-- ЛР7. Запросы выборки данных
-- Выполнять под пользователем FOOTBALL после 03_test_data.sql.
-- Первые 10 запросов — перечень из ЛР1, далее — запросы, которые использует приложение.

-- 1. Игроки заданной команды (состав по позициям и номерам)
select p.shirt_number, p.last_name, p.first_name, p.position,
       trunc(months_between(sysdate, p.birth_date) / 12) age
  from players p
  join teams t on t.team_id = p.team_id
 where t.name = 'БАТЭ'
 order by decode(p.position, 'Вратарь', 1, 'Защитник', 2, 'Полузащитник', 3, 4),
          p.shirt_number;

-- 2. Команды, участвующие в заданном турнире
select t.name, t.city
  from tournament_teams tt
  join teams       t  on t.team_id        = tt.team_id
  join tournaments tr on tr.tournament_id = tt.tournament_id
 where tr.name = 'Высшая лига' and tr.season = '2026'
 order by t.name;

-- 3. Матчи, проведённые в заданную дату
select to_char(m.match_date, 'HH24:MI') kickoff,
       h.name home_team, a.name away_team,
       m.home_goals || ':' || m.away_goals score,
       s.name stadium
  from matches m
  join teams h on h.team_id = m.home_team_id
  join teams a on a.team_id = m.away_team_id
  left join stadiums s on s.stadium_id = m.stadium_id
 where m.match_date >= date '2025-04-05'
   and m.match_date <  date '2025-04-05' + 1
 order by m.match_date;

-- 4. Счёт заданного матча
select h.name home_team, m.home_goals, m.away_goals, a.name away_team
  from matches m
  join teams h on h.team_id = m.home_team_id
  join teams a on a.team_id = m.away_team_id
 where m.match_id = 1;

-- 5. Авторы голов в заданном матче
select g.minute, p.last_name || ' ' || p.first_name scorer,
       t.name team, g.goal_type
  from goals g
  join players p on p.player_id = g.player_id
  left join teams t on t.team_id = p.team_id
 where g.match_id = 1
 order by g.minute;

-- 6. Сколько голов забил заданный игрок (по турнирам)
select tr.name || ' ' || tr.season tournament, count(*) goals
  from goals g
  join matches     m  on m.match_id       = g.match_id
  join tournaments tr on tr.tournament_id = m.tournament_id
 where g.player_id = 15
 group by tr.name, tr.season
 order by tr.season;

-- 7. Тренерский штаб заданной команды
select c.last_name, c.first_name, c.role_name, c.category
  from coaches c
  join teams t on t.team_id = c.team_id
 where t.name = 'Динамо Минск'
 order by case c.role_name when 'Главный тренер' then 0 else 1 end, c.last_name;

-- 8. Матчи, выигранные заданной командой
select m.match_date, tr.name || ' ' || tr.season tournament,
       h.name || ' ' || m.home_goals || ':' || m.away_goals || ' ' || a.name result
  from matches m
  join teams h        on h.team_id        = m.home_team_id
  join teams a        on a.team_id        = m.away_team_id
  join tournaments tr on tr.tournament_id = m.tournament_id
 where m.status = 'FINISHED'
   and ((m.home_team_id = 1 and m.home_goals > m.away_goals) or
        (m.away_team_id = 1 and m.away_goals > m.home_goals))
 order by m.match_date;

-- 9. Турниры заданного сезона (сезон кубка «2025/26» тоже относится к 2025 году)
select name, season
  from tournaments
 where season like '2025%'
 order by name;

-- 10. Лучший бомбардир заданного турнира (с учётом дележа первого места)
select p.last_name, p.first_name, t.name team, count(*) goals
  from goals g
  join matches m on m.match_id  = g.match_id
  join players p on p.player_id = g.player_id
  left join teams t on t.team_id = p.team_id
 where m.tournament_id = 1
   and g.goal_type <> 'Автогол'
 group by p.player_id, p.last_name, p.first_name, t.name
 order by goals desc
 fetch first 1 rows with ties;

-- ============================================================
-- Запросы приложения
-- ============================================================

-- 11. Турнирная таблица (представление v_standings из 01_schema.sql)
select rank() over (order by points desc, goal_diff desc, goals_for desc) place,
       team_name, played, won, drawn, lost,
       goals_for || '-' || goals_against goals, goal_diff, points
  from v_standings
 where tournament_id = 2
 order by place, team_name;

-- 12. Топ-10 бомбардиров турнира
select p.player_id, p.last_name || ' ' || p.first_name player, t.name team,
       count(*) goals,
       count(case when g.goal_type = 'Пенальти' then 1 end) penalties
  from goals g
  join matches m on m.match_id  = g.match_id
  join players p on p.player_id = g.player_id
  left join teams t on t.team_id = p.team_id
 where m.tournament_id = 2
   and g.goal_type <> 'Автогол'
 group by p.player_id, p.last_name, p.first_name, t.name
 order by goals desc, player
 fetch first 10 rows only;

-- 13. Ближайшие запланированные матчи
select m.match_date, tr.name || ' ' || tr.season tournament,
       h.name home_team, a.name away_team, s.name stadium
  from matches m
  join teams h        on h.team_id        = m.home_team_id
  join teams a        on a.team_id        = m.away_team_id
  join tournaments tr on tr.tournament_id = m.tournament_id
  left join stadiums s on s.stadium_id    = m.stadium_id
 where m.status = 'SCHEDULED'
 order by m.match_date
 fetch first 5 rows only;

-- 14. Последние сыгранные матчи
select m.match_date, h.name home_team, m.home_goals || ':' || m.away_goals score, a.name away_team
  from matches m
  join teams h on h.team_id = m.home_team_id
  join teams a on a.team_id = m.away_team_id
 where m.status = 'FINISHED'
 order by m.match_date desc
 fetch first 5 rows only;

-- 15. Поиск игрока по началу фамилии (без учёта регистра)
select p.player_id, p.last_name, p.first_name, p.position, t.name team
  from players p
  left join teams t on t.team_id = p.team_id
 where upper(p.last_name) like upper('ко') || '%'
 order by p.last_name, p.first_name;

-- 16. Статистика команды по всем турнирам: матчи, победы, ничьи, поражения
select tr.name || ' ' || tr.season tournament, s.played, s.won, s.drawn, s.lost,
       s.goals_for, s.goals_against, s.points
  from v_standings s
  join tournaments tr on tr.tournament_id = s.tournament_id
 where s.team_id = 2
 order by tr.tournament_id;

-- 17. Средний возраст и количество игроков по командам
select t.name, count(p.player_id) players,
       round(avg(months_between(sysdate, p.birth_date) / 12), 1) avg_age
  from teams t
  left join players p on p.team_id = t.team_id
 group by t.name
 order by avg_age;

-- 18. Самые результативные матчи (больше всего голов)
select m.match_date, h.name || ' - ' || a.name match,
       m.home_goals || ':' || m.away_goals score,
       m.home_goals + m.away_goals total_goals
  from matches m
  join teams h on h.team_id = m.home_team_id
  join teams a on a.team_id = m.away_team_id
 where m.status = 'FINISHED'
 order by total_goals desc, m.match_date
 fetch first 5 rows with ties;

-- 19. Личные встречи двух команд
select m.match_date, tr.name || ' ' || tr.season tournament,
       h.name || ' ' || nvl(m.home_goals || ':' || m.away_goals, '-:-') || ' ' || a.name result
  from matches m
  join teams h        on h.team_id        = m.home_team_id
  join teams a        on a.team_id        = m.away_team_id
  join tournaments tr on tr.tournament_id = m.tournament_id
 where (m.home_team_id, m.away_team_id) in ((1, 2), (2, 1))
 order by m.match_date;

-- 20. Игроки, не забившие ни одного гола (кроме вратарей)
select p.last_name, p.first_name, p.position, t.name team
  from players p
  left join teams t on t.team_id = p.team_id
 where p.position <> 'Вратарь'
   and not exists (select 1 from goals g where g.player_id = p.player_id)
 order by t.name, p.last_name;

-- 21. Распределение голов по таймам и отрезкам матча
select case when minute <= 15 then '01-15'
            when minute <= 30 then '16-30'
            when minute <= 45 then '31-45'
            when minute <= 60 then '46-60'
            when minute <= 75 then '61-75'
            else '76-90+' end period,
       count(*) goals
  from goals
 group by case when minute <= 15 then '01-15'
               when minute <= 30 then '16-30'
               when minute <= 45 then '31-45'
               when minute <= 60 then '46-60'
               when minute <= 75 then '61-75'
               else '76-90+' end
 order by period;

-- 22. Пользователи приложения с ролями и датой последнего входа
select u.login, u.full_name, r.name role, u.is_active, u.created_at,
       (select max(l.log_time) from audit_log l
         where l.login = u.login and l.action = 'LOGIN') last_login
  from app_users u
  join roles r on r.role_id = u.role_id
 order by u.login;
