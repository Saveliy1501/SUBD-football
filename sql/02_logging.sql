-- ЛР7. Журналирование действий пользователей
--
-- Схема работы:
--  * приложение после входа пользователя выставляет в сессии Oracle
--    CLIENT_IDENTIFIER = логин пользователя приложения;
--  * триггеры на таблицах при каждом INSERT/UPDATE/DELETE пишут строку в AUDIT_LOG,
--    беря логин из SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER');
--  * события входа/выхода (LOGIN, LOGIN_FAILED, LOGOUT) приложение пишет
--    вызовом процедуры audit_pkg.log_event.
-- Запись журнала идёт в той же транзакции, что и изменение данных:
-- если изменение откатилось, запись в журнале тоже не появится.

-- длины строк в символах, а не в байтах (кириллица в UTF-8 занимает 2 байта на символ)
alter session set nls_length_semantics = char;

create or replace package audit_pkg as
   -- текущий пользователь приложения (если изменения сделаны не из приложения —
   -- имя пользователя БД)
   function current_login return varchar2;

   procedure log_event(p_action     in varchar2,
                       p_table_name in varchar2 default null,
                       p_record_id  in number   default null,
                       p_details    in varchar2 default null,
                       p_login      in varchar2 default null);
end audit_pkg;
/

create or replace package body audit_pkg as
   function current_login return varchar2 is
   begin
      return nvl(sys_context('USERENV', 'CLIENT_IDENTIFIER'), user);
   end;

   procedure log_event(p_action     in varchar2,
                       p_table_name in varchar2 default null,
                       p_record_id  in number   default null,
                       p_details    in varchar2 default null,
                       p_login      in varchar2 default null) is
   begin
      insert into audit_log (login, action, table_name, record_id, details)
      values (nvl(p_login, current_login), p_action, p_table_name, p_record_id,
              substr(p_details, 1, 1000));
   end;
end audit_pkg;
/

-- ------------------------------------------------------------
-- Триггеры аудита
-- ------------------------------------------------------------

create or replace trigger trg_audit_teams
after insert or update or delete on teams
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'TEAMS', :new.team_id, 'Команда «' || :new.name || '»');
   elsif updating then
      audit_pkg.log_event('UPDATE', 'TEAMS', :new.team_id,
         'Команда «' || :old.name || '»' ||
         case when :old.name <> :new.name then ' переименована в «' || :new.name || '»' end);
   else
      audit_pkg.log_event('DELETE', 'TEAMS', :old.team_id, 'Команда «' || :old.name || '»');
   end if;
end;
/

create or replace trigger trg_audit_players
after insert or update or delete on players
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'PLAYERS', :new.player_id,
         'Игрок ' || :new.last_name || ' ' || :new.first_name);
   elsif updating then
      audit_pkg.log_event('UPDATE', 'PLAYERS', :new.player_id,
         'Игрок ' || :new.last_name || ' ' || :new.first_name ||
         case when nvl(:old.team_id, -1) <> nvl(:new.team_id, -1)
              then ', команда: ' || nvl(to_char(:old.team_id), '—') || ' -> ' ||
                   nvl(to_char(:new.team_id), '—') end);
   else
      audit_pkg.log_event('DELETE', 'PLAYERS', :old.player_id,
         'Игрок ' || :old.last_name || ' ' || :old.first_name);
   end if;
end;
/

create or replace trigger trg_audit_coaches
after insert or update or delete on coaches
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'COACHES', :new.coach_id,
         'Тренер ' || :new.last_name || ' ' || :new.first_name);
   elsif updating then
      audit_pkg.log_event('UPDATE', 'COACHES', :new.coach_id,
         'Тренер ' || :new.last_name || ' ' || :new.first_name);
   else
      audit_pkg.log_event('DELETE', 'COACHES', :old.coach_id,
         'Тренер ' || :old.last_name || ' ' || :old.first_name);
   end if;
end;
/

create or replace trigger trg_audit_stadiums
after insert or update or delete on stadiums
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'STADIUMS', :new.stadium_id, 'Стадион «' || :new.name || '»');
   elsif updating then
      audit_pkg.log_event('UPDATE', 'STADIUMS', :new.stadium_id, 'Стадион «' || :new.name || '»');
   else
      audit_pkg.log_event('DELETE', 'STADIUMS', :old.stadium_id, 'Стадион «' || :old.name || '»');
   end if;
end;
/

create or replace trigger trg_audit_tournaments
after insert or update or delete on tournaments
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'TOURNAMENTS', :new.tournament_id,
         'Турнир «' || :new.name || '» ' || :new.season);
   elsif updating then
      audit_pkg.log_event('UPDATE', 'TOURNAMENTS', :new.tournament_id,
         'Турнир «' || :new.name || '» ' || :new.season);
   else
      audit_pkg.log_event('DELETE', 'TOURNAMENTS', :old.tournament_id,
         'Турнир «' || :old.name || '» ' || :old.season);
   end if;
end;
/

create or replace trigger trg_audit_tournament_teams
after insert or delete on tournament_teams
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'TOURNAMENT_TEAMS', :new.team_id,
         'Команда ' || :new.team_id || ' добавлена в турнир ' || :new.tournament_id);
   else
      audit_pkg.log_event('DELETE', 'TOURNAMENT_TEAMS', :old.team_id,
         'Команда ' || :old.team_id || ' исключена из турнира ' || :old.tournament_id);
   end if;
end;
/

create or replace trigger trg_audit_matches
after insert or update or delete on matches
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'MATCHES', :new.match_id,
         'Матч ' || :new.home_team_id || ' - ' || :new.away_team_id ||
         ' от ' || to_char(:new.match_date, 'DD.MM.YYYY HH24:MI'));
   elsif updating then
      audit_pkg.log_event('UPDATE', 'MATCHES', :new.match_id,
         'Матч ' || :new.home_team_id || ' - ' || :new.away_team_id ||
         ', счёт: ' ||
         case when :old.home_goals is null then '—'
              else :old.home_goals || ':' || :old.away_goals end || ' -> ' ||
         case when :new.home_goals is null then '—'
              else :new.home_goals || ':' || :new.away_goals end);
   else
      audit_pkg.log_event('DELETE', 'MATCHES', :old.match_id,
         'Матч ' || :old.home_team_id || ' - ' || :old.away_team_id ||
         ' от ' || to_char(:old.match_date, 'DD.MM.YYYY HH24:MI'));
   end if;
end;
/

create or replace trigger trg_audit_goals
after insert or update or delete on goals
for each row
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'GOALS', :new.goal_id,
         'Гол: матч ' || :new.match_id || ', игрок ' || :new.player_id || ', ' || :new.minute || ' мин.');
   elsif updating then
      audit_pkg.log_event('UPDATE', 'GOALS', :new.goal_id,
         'Гол: матч ' || :new.match_id || ', игрок ' || :new.player_id || ', ' || :new.minute || ' мин.');
   else
      audit_pkg.log_event('DELETE', 'GOALS', :old.goal_id,
         'Гол: матч ' || :old.match_id || ', игрок ' || :old.player_id || ', ' || :old.minute || ' мин.');
   end if;
end;
/

-- Пользователи: хэш пароля в журнал не пишется, фиксируется только факт смены
create or replace trigger trg_audit_app_users
after insert or update or delete on app_users
for each row
declare
   v_details varchar2(1000);
begin
   if inserting then
      audit_pkg.log_event('INSERT', 'APP_USERS', :new.user_id,
         'Пользователь ' || :new.login || ', роль ' || :new.role_id);
   elsif updating then
      v_details := 'Пользователь ' || :new.login;
      if :old.role_id <> :new.role_id then
         v_details := v_details || ', роль: ' || :old.role_id || ' -> ' || :new.role_id;
      end if;
      if :old.is_active <> :new.is_active then
         v_details := v_details || case :new.is_active when 'Y' then ', разблокирован'
                                                        else ', заблокирован' end;
      end if;
      if :old.password_hash <> :new.password_hash then
         v_details := v_details || ', изменён пароль';
      end if;
      audit_pkg.log_event('UPDATE', 'APP_USERS', :new.user_id, v_details);
   else
      audit_pkg.log_event('DELETE', 'APP_USERS', :old.user_id, 'Пользователь ' || :old.login);
   end if;
end;
/

-- ============================================================
-- Запросы к журналу
-- ============================================================

-- Последние 50 событий
select log_time, login, action, table_name, record_id, details
  from audit_log
 order by log_time desc
 fetch first 50 rows only;

-- Все действия заданного пользователя за период
select log_time, action, table_name, record_id, details
  from audit_log
 where login = 'admin'
   and log_time >= timestamp '2025-01-01 00:00:00'
 order by log_time;

-- Неудачные попытки входа за последние сутки, сгруппированные по логину
select login, count(*) attempts, max(log_time) last_attempt
  from audit_log
 where action = 'LOGIN_FAILED'
   and log_time >= systimestamp - interval '1' day
 group by login
 order by attempts desc;

-- Активность пользователей: число изменений данных по каждому
select login,
       count(case when action = 'INSERT' then 1 end) inserts,
       count(case when action = 'UPDATE' then 1 end) updates,
       count(case when action = 'DELETE' then 1 end) deletes,
       max(log_time)                                 last_action
  from audit_log
 where action in ('INSERT', 'UPDATE', 'DELETE')
 group by login
 order by login;

-- История изменений конкретной записи (например, матча с id = 1)
select log_time, login, action, details
  from audit_log
 where table_name = 'MATCHES' and record_id = 1
 order by log_time;
