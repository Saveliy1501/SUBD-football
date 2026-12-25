"""Описание редактируемых администратором таблиц.

По этому описанию строятся страницы списка и формы добавления/изменения
(общий обработчик в app.py). Имена таблиц и столбцов берутся только отсюда,
значения от пользователя передаются в SQL исключительно через bind-переменные.
"""
from dataclasses import dataclass, field


@dataclass
class Field:
    name: str
    label: str
    type: str = "text"          # text | number | date | datetime | select
    required: bool = False
    maxlength: int | None = None
    min: int | None = None
    max: int | None = None
    options_sql: str | None = None                       # для select: id, label
    options: list = field(default_factory=list)          # статичные варианты для select


@dataclass
class Entity:
    title: str
    table: str
    pk: str
    list_sql: str
    columns: list                # (ключ строки list_sql, заголовок)
    fields: list


STADIUM_OPTIONS = "select stadium_id id, name || ' (' || city || ')' label from stadiums order by name"
TEAM_OPTIONS = "select team_id id, name label from teams order by name"
TOURNAMENT_OPTIONS = ("select tournament_id id, name || ' ' || season label "
                      "from tournaments order by season desc, name")

ENTITIES = {
    "teams": Entity(
        title="Команды", table="teams", pk="team_id",
        list_sql="""select t.team_id id, t.name, t.city, t.founded_year, s.name stadium
                      from teams t left join stadiums s on s.stadium_id = t.home_stadium_id
                     order by t.name""",
        columns=[("name", "Название"), ("city", "Город"), ("founded_year", "Основана"),
                 ("stadium", "Стадион")],
        fields=[
            Field("name", "Название", required=True, maxlength=50),
            Field("city", "Город", required=True, maxlength=50),
            Field("founded_year", "Год основания", "number", min=1850, max=2100),
            Field("home_stadium_id", "Домашний стадион", "select", options_sql=STADIUM_OPTIONS),
        ]),
    "players": Entity(
        title="Игроки", table="players", pk="player_id",
        list_sql="""select p.player_id id, p.last_name || ' ' || p.first_name name, p.position,
                           p.shirt_number, p.birth_date, nvl(t.name, '— свободный агент —') team
                      from players p left join teams t on t.team_id = p.team_id
                     order by t.name nulls first, p.shirt_number""",
        columns=[("name", "Игрок"), ("team", "Команда"), ("shirt_number", "Номер"),
                 ("position", "Позиция"), ("birth_date", "Дата рождения")],
        fields=[
            Field("last_name", "Фамилия", required=True, maxlength=30),
            Field("first_name", "Имя", required=True, maxlength=20),
            Field("birth_date", "Дата рождения", "date", required=True),
            Field("position", "Позиция", "select", required=True,
                  options=[(p, p) for p in ("Вратарь", "Защитник", "Полузащитник", "Нападающий")]),
            Field("shirt_number", "Номер", "number", min=1, max=99),
            Field("team_id", "Команда", "select", options_sql=TEAM_OPTIONS),
        ]),
    "coaches": Entity(
        title="Тренеры", table="coaches", pk="coach_id",
        list_sql="""select c.coach_id id, c.last_name || ' ' || c.first_name name, c.role_name,
                           c.category, nvl(t.name, '—') team
                      from coaches c left join teams t on t.team_id = c.team_id
                     order by t.name nulls last, c.last_name""",
        columns=[("name", "Тренер"), ("team", "Команда"), ("role_name", "Должность"),
                 ("category", "Категория")],
        fields=[
            Field("last_name", "Фамилия", required=True, maxlength=30),
            Field("first_name", "Имя", required=True, maxlength=20),
            Field("role_name", "Должность", required=True, maxlength=30),
            Field("category", "Категория", "select", required=True,
                  options=[(c, c) for c in ("UEFA Pro", "UEFA A", "UEFA B", "UEFA C")]),
            Field("team_id", "Команда", "select", options_sql=TEAM_OPTIONS),
        ]),
    "stadiums": Entity(
        title="Стадионы", table="stadiums", pk="stadium_id",
        list_sql="select stadium_id id, name, city, capacity from stadiums order by name",
        columns=[("name", "Название"), ("city", "Город"), ("capacity", "Вместимость")],
        fields=[
            Field("name", "Название", required=True, maxlength=50),
            Field("city", "Город", required=True, maxlength=50),
            Field("capacity", "Вместимость", "number", min=1, max=999999),
        ]),
    "tournaments": Entity(
        title="Турниры", table="tournaments", pk="tournament_id",
        list_sql="""select t.tournament_id id, t.name, t.season,
                           (select count(*) from tournament_teams tt
                             where tt.tournament_id = t.tournament_id) teams_count
                      from tournaments t order by t.season desc, t.name""",
        columns=[("name", "Название"), ("season", "Сезон"), ("teams_count", "Команд")],
        fields=[
            Field("name", "Название", required=True, maxlength=50),
            Field("season", "Сезон", required=True, maxlength=10),
        ]),
    "matches": Entity(
        title="Матчи", table="matches", pk="match_id",
        list_sql="""select m.match_id id, m.match_date, tr.name || ' ' || tr.season tournament,
                           h.name || ' — ' || a.name pair,
                           case when m.status = 'FINISHED'
                                then m.home_goals || ':' || m.away_goals else '—' end score
                      from matches m
                      join tournaments tr on tr.tournament_id = m.tournament_id
                      join teams h on h.team_id = m.home_team_id
                      join teams a on a.team_id = m.away_team_id
                     order by m.match_date desc""",
        columns=[("match_date", "Дата"), ("tournament", "Турнир"), ("pair", "Матч"),
                 ("score", "Счёт")],
        fields=[
            Field("tournament_id", "Турнир", "select", required=True, options_sql=TOURNAMENT_OPTIONS),
            Field("match_date", "Дата и время", "datetime", required=True),
            Field("stadium_id", "Стадион", "select", options_sql=STADIUM_OPTIONS),
            Field("home_team_id", "Хозяева", "select", required=True, options_sql=TEAM_OPTIONS),
            Field("away_team_id", "Гости", "select", required=True, options_sql=TEAM_OPTIONS),
            Field("status", "Статус", "select", required=True,
                  options=[("SCHEDULED", "Запланирован"), ("FINISHED", "Сыгран")]),
            Field("home_goals", "Голы хозяев", "number", min=0, max=99),
            Field("away_goals", "Голы гостей", "number", min=0, max=99),
        ]),
}
