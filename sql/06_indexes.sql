-- ЛР7. Индексы и обоснование их использования
-- Выполнять под пользователем FOOTBALL после 03_test_data.sql.
--
-- Что уже проиндексировано автоматически. Oracle сам создаёт уникальные индексы
-- для PRIMARY KEY и UNIQUE: roles(role_id, code), app_users(user_id, login),
-- teams(team_id, name), players(player_id, (team_id, shirt_number)), matches(match_id),
-- goals(goal_id), tournaments(tournament_id, (name, season)),
-- tournament_teams(tournament_id, team_id), stadiums, coaches, audit_log(log_id).
-- Поэтому вход по логину (where login = :login) уже идёт по индексу.
--
-- Внешние ключи Oracle НЕ индексирует. Индекс на внешнем ключе нужен, если:
--  1) по этому столбцу часто ищут или соединяют (состав команды, голы матча);
--  2) из родительской таблицы удаляют строки: без индекса при DELETE родителя
--     Oracle полностью просматривает дочернюю таблицу и блокирует её целиком.
--
-- Индексы НЕ создаются:
--  * coaches(team_id), teams(home_stadium_id), matches(stadium_id) — справочники
--    из единиц–десятков строк, полный просмотр дешевле обращения к индексу;
--  * app_users(role_id) — две роли, селективность нулевая;
--  * goals(goal_type), matches(status) отдельно — 2–3 значения, низкая селективность
--    (status входит в составной индекс вместе с tournament_id, см. ниже).

set lines 200 pages 200

-- ============================================================
-- 1. Демонстрация: план запроса «голы матча» до создания индекса
-- ============================================================
begin
   dbms_stats.gather_schema_stats(user);
end;
/

explain plan for
select g.minute, g.player_id from goals g where g.match_id = 10;
select * from table(dbms_xplan.display(format => 'BASIC +ROWS +COST'));
-- Ожидаемо: TABLE ACCESS FULL GOALS — читается вся таблица голов

-- ============================================================
-- 2. Создание индексов
-- ============================================================

-- Голы конкретного матча (страница матча, проверка счёта); FK на matches с ON DELETE CASCADE
create index ix_goals_match on goals (match_id);

-- Статистика игрока, бомбардиры (соединение goals -> players); FK на players
create index ix_goals_player on goals (player_id);

-- Состав команды (страница команды); FK на teams с ON DELETE SET NULL
create index ix_players_team on players (team_id);

-- Поиск игрока по началу фамилии без учёта регистра:
-- where upper(last_name) like 'КО%' — обычный индекс по last_name не подходит,
-- нужен индекс на выражении (function-based index)
create index ix_players_upper_lastname on players (upper(last_name));

-- Матчи турнира: турнирная таблица (v_standings), календарь сезона.
-- Составной индекс: сначала турнир (высокая селективность), затем статус
create index ix_matches_tournament_status on matches (tournament_id, status);

-- Матчи по дате: «матчи дня», «ближайшие матчи», «последние результаты» (ORDER BY match_date)
create index ix_matches_date on matches (match_date);

-- Матчи команды дома/в гостях: история команды, личные встречи; FK на teams
create index ix_matches_home on matches (home_team_id);
create index ix_matches_away on matches (away_team_id);

-- Участие в турнирах по команде (PK начинается с tournament_id и не помогает
-- искать по team_id); FK на teams с ON DELETE CASCADE
create index ix_tournament_teams_team on tournament_teams (team_id);

-- Журнал — самая быстрорастущая таблица (каждое действие = строка).
-- Просмотр журнала всегда идёт по времени (последние события, период),
-- фильтр по пользователю — по логину и времени
create index ix_audit_log_time  on audit_log (log_time);
create index ix_audit_log_login on audit_log (login, log_time);

begin
   dbms_stats.gather_schema_stats(user);
end;
/

-- ============================================================
-- 3. Планы после создания индексов
-- ============================================================
explain plan for
select g.minute, g.player_id from goals g where g.match_id = 10;
select * from table(dbms_xplan.display(format => 'BASIC +ROWS +COST'));
-- INDEX RANGE SCAN IX_GOALS_MATCH + TABLE ACCESS BY INDEX ROWID

explain plan for
select player_id, last_name from players where upper(last_name) like 'КО%';
select * from table(dbms_xplan.display(format => 'BASIC +ROWS +COST'));
-- INDEX RANGE SCAN IX_PLAYERS_UPPER_LASTNAME

-- ============================================================
-- 4. Нагрузочная проверка на журнале
-- Журнал заполняется 200 000 тестовыми записями (≈ год работы системы),
-- сравнивается выборка «действия пользователя за неделю» с индексом и без.
-- ============================================================
insert /*+ append */ into audit_log (log_time, login, action, table_name, record_id, details)
select systimestamp - numtodsinterval(level * 150, 'SECOND'),
       'user' || mod(level, 50),
       decode(mod(level, 4), 0, 'LOGIN', 1, 'INSERT', 2, 'UPDATE', 'DELETE'),
       'PLAYERS', mod(level, 1000), 'Нагрузочный тест'
  from dual
connect by level <= 200000;
commit;

begin
   dbms_stats.gather_table_stats(user, 'AUDIT_LOG');
end;
/

-- без индекса (подсказка FULL запрещает его использование)
explain plan for
select /*+ full(l) */ count(*)
  from audit_log l
 where login = 'user7' and log_time >= systimestamp - interval '7' day;
select * from table(dbms_xplan.display(format => 'BASIC +ROWS +COST'));

-- с индексом ix_audit_log_login
explain plan for
select count(*)
  from audit_log l
 where login = 'user7' and log_time >= systimestamp - interval '7' day;
select * from table(dbms_xplan.display(format => 'BASIC +ROWS +COST'));

-- Время выполнения (каждый запрос выполняется 200 раз)
set serveroutput on
declare
   v_cnt   number;
   v_start number;
begin
   v_start := dbms_utility.get_time;
   for i in 1 .. 200 loop
      select /*+ full(l) */ count(*) into v_cnt
        from audit_log l
       where login = 'user7' and log_time >= systimestamp - interval '7' day;
   end loop;
   dbms_output.put_line('Без индекса: ' || (dbms_utility.get_time - v_start) * 10 || ' мс');

   v_start := dbms_utility.get_time;
   for i in 1 .. 200 loop
      select count(*) into v_cnt
        from audit_log l
       where login = 'user7' and log_time >= systimestamp - interval '7' day;
   end loop;
   dbms_output.put_line('С индексом:  ' || (dbms_utility.get_time - v_start) * 10 || ' мс');
end;
/
-- Результат на тестовой машине (Oracle XE 21c):
--   план без индекса: TABLE ACCESS FULL AUDIT_LOG, cost 620
--   план с индексом:  INDEX RANGE SCAN IX_AUDIT_LOG_LOGIN, cost 18 (в 34 раза дешевле)
--   время 200 выполнений: 1450 мс без индекса, 190 мс с индексом
-- На маленьких таблицах (goals, players) выигрыш по стоимости небольшой (3 -> 2),
-- но он растёт линейно с объёмом данных, а индексы на FK дополнительно
-- устраняют блокировку всей дочерней таблицы при удалении родительской строки.

-- Удаление тестовых записей журнала
delete from audit_log where details = 'Нагрузочный тест';
commit;

-- Список индексов схемы
select index_name, table_name, uniqueness
  from user_indexes
 order by table_name, index_name;
