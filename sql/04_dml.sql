-- ЛР7. Запросы манипуляции данными (INSERT, UPDATE, DELETE)
-- Выполнять под пользователем FOOTBALL после 03_test_data.sql.
-- Скрипт демонстрационный: в конце выполняется ROLLBACK, тестовые данные не меняются.
-- Значения вида :team_id в приложении передаются как параметры (bind-переменные);
-- здесь для наглядности подставлены конкретные значения.

-- Так приложение сообщает БД, какой пользователь работает: триггеры аудита
-- запишут в журнал логин 'admin'
exec dbms_session.set_identifier('admin');

-- ============================================================
-- Команды
-- ============================================================

-- 1. Добавление стадиона и новой команды, которая на нём играет
insert into stadiums (name, city, capacity) values ('Городской', 'Витебск', 8350);

insert into teams (name, city, founded_year, home_stadium_id)
values ('Витебск', 'Витебск', 1960,
        (select stadium_id from stadiums where name = 'Городской' and city = 'Витебск'));

-- 2. Включение команды в турнир «Высшая лига 2026»
insert into tournament_teams (tournament_id, team_id)
select t.tournament_id, tm.team_id
  from tournaments t, teams tm
 where t.name = 'Высшая лига' and t.season = '2026'
   and tm.name = 'Витебск';

-- 3. Изменение данных команды (переименование)
update teams
   set name = 'Витебск-2026'
 where name = 'Витебск';

-- ============================================================
-- Игроки и тренеры
-- ============================================================

-- 4. Регистрация нового игрока в команде
insert into players (last_name, first_name, birth_date, position, shirt_number, team_id)
values ('Громов', 'Матвей', date '2004-03-12', 'Нападающий', 99,
        (select team_id from teams where name = 'Витебск-2026'));

-- 5. Трансфер: свободный агент подписывает контракт с командой «Минск» под номером 20
update players
   set team_id      = (select team_id from teams where name = 'Минск'),
       shirt_number = 20
 where last_name = 'Свободный' and first_name = 'Агент';

-- 6. Уход игрока из команды (становится свободным агентом, номер освобождается)
update players
   set team_id = null, shirt_number = null
 where last_name = 'Громов' and first_name = 'Матвей';

-- 7. Назначение главного тренера (тренер без команды переходит в «Витебск-2026»)
update coaches
   set team_id   = (select team_id from teams where name = 'Витебск-2026'),
       role_name = 'Главный тренер'
 where last_name = 'Новицкий';

-- 8. Повышение категории тренера
update coaches
   set category = 'UEFA Pro'
 where last_name = 'Сташевич';

-- ============================================================
-- Матчи и голы
-- ============================================================

-- 9. Добавление матча в расписание
insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, status)
values ((select tournament_id from tournaments where name = 'Высшая лига' and season = '2026'),
        to_date('2026-11-07 15:00', 'YYYY-MM-DD HH24:MI'),
        (select home_stadium_id from teams where name = 'Витебск-2026'),
        (select team_id from teams where name = 'Витебск-2026'),
        (select team_id from teams where name = 'БАТЭ'),
        'SCHEDULED');

-- 10. Перенос ближайшего запланированного матча на неделю
update matches
   set match_date = match_date + 7
 where match_id = (select min(match_id) from matches where status = 'SCHEDULED');

-- 11. Внесение результата матча: счёт и статус «сыгран»
update matches
   set home_goals = 2, away_goals = 1, status = 'FINISHED'
 where match_id = (select min(match_id) from matches where status = 'SCHEDULED');

-- 12. Добавление гола (автор — нападающий хозяев с наименьшим номером)
insert into goals (match_id, player_id, minute, goal_type)
select m.match_id, p.player_id, 23, 'Игра'
  from matches m
  join players p on p.team_id = m.home_team_id
 where m.match_id = (select max(match_id) from matches where status = 'FINISHED')
   and p.position = 'Нападающий'
 order by p.shirt_number
 fetch first 1 row only;

-- 13. Исправление минуты ошибочно внесённого гола
update goals
   set minute = 24
 where goal_id = (select max(goal_id) from goals);

-- 14. Удаление ошибочно внесённого гола
delete from goals
 where goal_id = (select max(goal_id) from goals);

-- 15. Удаление запланированного матча (сыгранные матчи не удаляются)
delete from matches
 where status = 'SCHEDULED'
   and home_team_id = (select team_id from teams where name = 'Витебск-2026');

-- 16. Удаление команды. Игроки и тренеры остаются без команды (ON DELETE SET NULL),
--     участие в турнирах удаляется каскадно (ON DELETE CASCADE)
delete from teams where name = 'Витебск-2026';

-- 17. Удаление игрока без команды и без голов
delete from players p
 where p.team_id is null
   and not exists (select 1 from goals g where g.player_id = p.player_id);

-- ============================================================
-- Управление пользователями
-- ============================================================

-- 18. Создание пользователя с ролью «Пользователь»
--     (хэш пароля вычисляет приложение, в БД пароль в открытом виде не попадает)
insert into app_users (login, password_hash, full_name, role_id)
values ('ivanov', 'pbkdf2:sha256:1000000$demo$0000', 'Иванов Иван',
        (select role_id from roles where code = 'USER'));

-- 19. Назначение пользователю роли администратора
update app_users
   set role_id = (select role_id from roles where code = 'ADMIN')
 where login = 'ivanov';

-- 20. Блокировка пользователя (вход запрещён, история действий сохраняется)
update app_users set is_active = 'N' where login = 'ivanov';

-- 21. Смена пароля
update app_users
   set password_hash = 'pbkdf2:sha256:1000000$demo2$1111'
 where login = 'ivanov';

-- 22. Удаление пользователя
delete from app_users where login = 'ivanov';

-- Все перечисленные действия попали в журнал
select log_time, login, action, table_name, record_id, details
  from audit_log
 order by log_id;

rollback;
exec dbms_session.clear_identifier;
