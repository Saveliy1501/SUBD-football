-- ЛР7. Наполнение базы тестовыми данными
-- Выполнять под пользователем FOOTBALL после 01_schema.sql и 02_logging.sql.
-- Справочники вставляются явными INSERT, игроки, матчи и голы генерируются
-- PL/SQL-блоками (генератор случайных чисел инициализирован фиксированным
-- значением, поэтому при каждом запуске получаются одни и те же данные).

-- длины строк в символах, а не в байтах (кириллица в UTF-8 занимает 2 байта на символ)
alter session set nls_length_semantics = char;

-- ============================================================
-- Роли и пользователи приложения
-- Тестовые учётные записи: admin / admin123, user / user123
-- ============================================================
insert into roles (role_id, code, name) values (1, 'ADMIN', 'Администратор');
insert into roles (role_id, code, name) values (2, 'USER',  'Пользователь');

insert into app_users (user_id, login, password_hash, full_name, role_id)
values (1, 'admin',
        'pbkdf2:sha256:1000000$t9JZLQQ08nq9XhFs$4abf8fcfe3b6b291018bd9fb48e6e8817579107bf729d0d636c1c1b26b42b13a',
        'Администратор системы', 1);
insert into app_users (user_id, login, password_hash, full_name, role_id)
values (2, 'user',
        'pbkdf2:sha256:1000000$WEJNHUP9OkwMoleS$98c9e8999bc931bc5c0bbfd0d3a0dcc1c488102197913bf3904a3edcfad31d1a',
        'Тестовый пользователь', 2);

-- ============================================================
-- Стадионы и команды
-- ============================================================
insert into stadiums (stadium_id, name, city, capacity) values (1, 'Борисов-Арена',    'Борисов',   13126);
insert into stadiums (stadium_id, name, city, capacity) values (2, 'Динамо',           'Минск',     22246);
insert into stadiums (stadium_id, name, city, capacity) values (3, 'Строитель',        'Солигорск',  4200);
insert into stadiums (stadium_id, name, city, capacity) values (4, 'Неман',            'Гродно',     8404);
insert into stadiums (stadium_id, name, city, capacity) values (5, 'Центральный',      'Гомель',    14307);
insert into stadiums (stadium_id, name, city, capacity) values (6, 'Торпедо',          'Жодино',     6524);
insert into stadiums (stadium_id, name, city, capacity) values (7, 'Брестский',        'Брест',     10060);
insert into stadiums (stadium_id, name, city, capacity) values (8, 'Футбольный манеж', 'Минск',      3000);

insert into teams (team_id, name, city, founded_year, home_stadium_id) values (1, 'БАТЭ',              'Борисов',   1973, 1);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (2, 'Динамо Минск',      'Минск',     1927, 2);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (3, 'Шахтёр Солигорск',  'Солигорск', 1961, 3);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (4, 'Неман',             'Гродно',    1964, 4);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (5, 'Гомель',            'Гомель',    1959, 5);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (6, 'Торпедо-БелАЗ',     'Жодино',    1961, 6);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (7, 'Динамо Брест',      'Брест',     1960, 7);
insert into teams (team_id, name, city, founded_year, home_stadium_id) values (8, 'Минск',             'Минск',     2006, 8);

-- ============================================================
-- Тренеры
-- ============================================================
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Ковальчук',  'Андрей',   'UEFA Pro', 'Главный тренер', 1);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Лазаренко',  'Виктор',   'UEFA Pro', 'Главный тренер', 2);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Гурский',    'Олег',     'UEFA Pro', 'Главный тренер', 3);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Бондарев',   'Игорь',    'UEFA Pro', 'Главный тренер', 4);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Мельник',    'Сергей',   'UEFA Pro', 'Главный тренер', 5);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Сташевич',   'Юрий',     'UEFA A',   'Главный тренер', 6);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Жуковский',  'Павел',    'UEFA Pro', 'Главный тренер', 7);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Рыбаков',    'Дмитрий',  'UEFA A',   'Главный тренер', 8);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Сидоренко',  'Максим',   'UEFA A',   'Тренер вратарей', 1);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Пашкевич',   'Артём',    'UEFA B',   'Ассистент',       2);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Климович',   'Руслан',   'UEFA B',   'Ассистент',       5);
insert into coaches (last_name, first_name, category, role_name, team_id) values ('Новицкий',   'Евгений',  'UEFA C',   'Ассистент',       null);

-- ============================================================
-- Турниры и участники
-- ============================================================
insert into tournaments (tournament_id, name, season) values (1, 'Высшая лига',    '2025');
insert into tournaments (tournament_id, name, season) values (2, 'Высшая лига',    '2026');
insert into tournaments (tournament_id, name, season) values (3, 'Кубок Беларуси', '2025/26');

insert into tournament_teams (tournament_id, team_id)
select t.tournament_id, tm.team_id
  from tournaments t cross join teams tm;

-- ============================================================
-- Игроки: по 18 на команду (2 вратаря, 6 защитников, 6 полузащитников,
-- 4 нападающих) + 2 свободных агента
-- ============================================================
declare
   type t_names is table of varchar2(30);
   last_names t_names := t_names(
      'Иванов','Петров','Козлов','Новик','Шевченко','Мороз','Ковалёв','Лис',
      'Сокол','Жук','Карпович','Белый','Гончар','Савицкий','Яковлев','Зайцев',
      'Головач','Бородич','Климов','Тарасевич','Остапенко','Рудько','Савченко','Марченко',
      'Корж','Сорока','Павленко','Ничипор','Лукашевич','Дроздов','Кривец','Волков',
      'Шарапов','Гаврилюк','Ткачук','Юрченко','Нестеренко','Белоус','Шпак','Рогач',
      'Довнар','Кот','Хатеев','Мартинович','Полевой','Акулич','Веремей','Филипенко');
   first_names t_names := t_names(
      'Александр','Дмитрий','Максим','Сергей','Андрей','Алексей','Артём','Илья',
      'Кирилл','Михаил','Никита','Евгений','Денис','Павел','Владислав','Иван',
      'Егор','Роман','Глеб','Виталий','Антон','Тимофей','Даниил','Станислав');
   type t_nums is table of number;
   numbers t_nums := t_nums(1, 12, 2, 3, 4, 5, 6, 15, 8, 10, 14, 16, 17, 18, 7, 9, 11, 19);
   v_pos   varchar2(20);
   v_idx   pls_integer;
   v_last  varchar2(30);
   v_first varchar2(20);
   v_num   number;
begin
   for t in 1 .. 8 loop
      for p in 1 .. 18 loop
         v_pos := case
                     when p <= 2  then 'Вратарь'
                     when p <= 8  then 'Защитник'
                     when p <= 14 then 'Полузащитник'
                     else 'Нападающий'
                  end;
         v_idx   := (t - 1) * 18 + p;
         v_last  := last_names(mod(v_idx * 7, last_names.count) + 1);
         v_first := first_names(mod(v_idx * 5 + t, first_names.count) + 1);
         v_num   := numbers(p);
         insert into players (last_name, first_name, birth_date, position, shirt_number, team_id)
         values (v_last, v_first, date '1990-01-01' + mod(t * 37 + p * 113, 4000), v_pos, v_num, t);
      end loop;
   end loop;

   insert into players (last_name, first_name, birth_date, position, shirt_number, team_id)
   values ('Свободный', 'Агент', date '1996-05-17', 'Полузащитник', null, null);
   insert into players (last_name, first_name, birth_date, position, shirt_number, team_id)
   values ('Безклубный', 'Олег', date '1999-11-02', 'Нападающий', null, null);
end;
/

-- ============================================================
-- Матчи и голы
-- Чемпионат: двухкруговой турнир (14 туров по 4 матча), расписание —
-- круговой метод. Сезон 2025 сыгран полностью, в сезоне 2026 матчи
-- после 01.10.2026 ещё не сыграны (status = 'SCHEDULED').
-- ============================================================
declare
   type t_ids is table of number index by pls_integer;
   v_rot      t_ids;           -- текущая расстановка команд для кругового метода
   v_home     number;
   v_away     number;
   v_date     date;
   v_mdate    date;
   v_match_id number;
   v_hg       number;
   v_ag       number;
   c_cutoff   constant date := date '2026-10-01';

   procedure add_goals(p_match_id number, p_team_id number, p_count number) is
      v_player number;
   begin
      for i in 1 .. p_count loop
         -- нападающие и полузащитники забивают чаще защитников, вратари не забивают
         select player_id into v_player
           from (select player_id
                   from players
                  where team_id = p_team_id
                    and position <> 'Вратарь'
                  order by dbms_random.value *
                           case position when 'Нападающий' then 1
                                         when 'Полузащитник' then 2 else 5 end)
          where rownum = 1;
         insert into goals (match_id, player_id, minute, goal_type)
         values (p_match_id, v_player, trunc(dbms_random.value(1, 91)),
                 case when dbms_random.value < 0.1 then 'Пенальти' else 'Игра' end);
      end loop;
   end;

   procedure play_season(p_tournament number, p_start date, p_days_between number) is
      v_tmp number;
   begin
      for i in 1 .. 8 loop v_rot(i) := i; end loop;
      for round in 1 .. 14 loop
         v_date := p_start + (round - 1) * p_days_between;
         for k in 1 .. 4 loop
            -- туры 1–7 — первый круг; тур r+7 содержит те же пары, что тур r,
            -- а так как чётность r и r+7 разная, хозяева и гости меняются местами
            v_home := v_rot(k); v_away := v_rot(9 - k);
            if mod(round, 2) = 0 then
               v_tmp := v_home; v_home := v_away; v_away := v_tmp;
            end if;
            v_mdate := v_date + (15 + 2 * (k - 1)) / 24;

            if v_mdate < c_cutoff then
               v_hg := trunc(dbms_random.value(0, 4.3));   -- небольшое преимущество хозяев
               v_ag := trunc(dbms_random.value(0, 3.4));
               insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id,
                                    home_goals, away_goals, status)
               values (p_tournament, v_mdate,
                       (select home_stadium_id from teams where team_id = v_home),
                       v_home, v_away, v_hg, v_ag, 'FINISHED')
               returning match_id into v_match_id;
               add_goals(v_match_id, v_home, v_hg);
               add_goals(v_match_id, v_away, v_ag);
            else
               insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, status)
               values (p_tournament, v_mdate,
                       (select home_stadium_id from teams where team_id = v_home),
                       v_home, v_away, 'SCHEDULED');
            end if;
         end loop;

         -- после 7-го тура расстановка возвращается к исходной (второй круг)
         if round = 7 then
            for i in 1 .. 8 loop v_rot(i) := i; end loop;
         else
            -- круговой метод: команда 1 на месте, остальные сдвигаются по кругу
            v_tmp := v_rot(8);
            for i in reverse 3 .. 8 loop v_rot(i) := v_rot(i - 1); end loop;
            v_rot(2) := v_tmp;
         end if;
      end loop;
   end;
begin
   dbms_random.seed(2025);
   play_season(1, date '2025-04-05', 7);
   play_season(2, date '2026-05-02', 14);

   -- Кубок: четвертьфиналы сыграны, полуфиналы запланированы
   insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, home_goals, away_goals, status)
   values (3, timestamp '2026-03-14 16:00:00', 1, 1, 8, 2, 0, 'FINISHED') returning match_id into v_match_id;
   add_goals(v_match_id, 1, 2);
   insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, home_goals, away_goals, status)
   values (3, timestamp '2026-03-14 18:00:00', 2, 2, 7, 1, 1, 'FINISHED') returning match_id into v_match_id;
   add_goals(v_match_id, 2, 1); add_goals(v_match_id, 7, 1);
   insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, home_goals, away_goals, status)
   values (3, timestamp '2026-03-15 16:00:00', 3, 3, 6, 3, 1, 'FINISHED') returning match_id into v_match_id;
   add_goals(v_match_id, 3, 3); add_goals(v_match_id, 6, 1);
   insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, home_goals, away_goals, status)
   values (3, timestamp '2026-03-15 18:00:00', 4, 4, 5, 0, 2, 'FINISHED') returning match_id into v_match_id;
   add_goals(v_match_id, 5, 2);
   insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, status)
   values (3, timestamp '2026-10-21 18:00:00', 1, 1, 3, 'SCHEDULED');
   insert into matches (tournament_id, match_date, stadium_id, home_team_id, away_team_id, status)
   values (3, timestamp '2026-10-22 18:00:00', 2, 2, 5, 'SCHEDULED');
end;
/

-- Счётчики identity продолжаются после максимальных вставленных значений,
-- иначе первая вставка из приложения получила бы уже занятый id
alter table app_users   modify user_id       generated by default as identity (start with limit value);
alter table stadiums    modify stadium_id    generated by default as identity (start with limit value);
alter table teams       modify team_id       generated by default as identity (start with limit value);
alter table tournaments modify tournament_id generated by default as identity (start with limit value);

-- Записи журнала, созданные триггерами при загрузке тестовых данных, не нужны
delete from audit_log;

commit;

-- Проверка объёма данных
select 'teams' tbl, count(*) cnt from teams
union all select 'players', count(*) from players
union all select 'coaches', count(*) from coaches
union all select 'matches', count(*) from matches
union all select 'goals', count(*) from goals
union all select 'app_users', count(*) from app_users;
