import re
import secrets
from datetime import datetime, timedelta
from functools import wraps

import oracledb
from flask import (Flask, abort, flash, g, redirect, render_template, request,
                   session, url_for)
from werkzeug.security import check_password_hash, generate_password_hash

import config
import db
from entities import ENTITIES

app = Flask(__name__)
app.secret_key = config.SECRET_KEY
app.teardown_appcontext(db.close_conn)

LOG_PAGE_SIZE = 100
LOGIN_RE = re.compile(r"^[A-Za-z0-9_.-]{3,30}$")



@app.before_request
def load_user():
    g.user = None
    if "csrf" not in session:
        session["csrf"] = secrets.token_hex(16)
    if request.method == "POST" and request.form.get("csrf_token") != session["csrf"]:
        abort(400)

    user_id = session.get("user_id")
    if user_id is None:
        return
    g.user = db.query_one(
        """select u.user_id, u.login, u.full_name, u.is_active, r.code role
             from app_users u join roles r on r.role_id = u.role_id
            where u.user_id = :id""", {"id": user_id})
    if g.user is None or g.user["is_active"] != "Y":
        session.clear()
        g.user = None


@app.context_processor
def inject_globals():
    return {
        "current_user": g.get("user"),
        "is_admin": bool(g.get("user")) and g.user["role"] == "ADMIN",
        "csrf_token": session.get("csrf", ""),
        "entities": ENTITIES,
    }


def login_required(view):
    @wraps(view)
    def wrapper(*args, **kwargs):
        if g.user is None:
            return redirect(url_for("login", next=request.path))
        return view(*args, **kwargs)
    return wrapper


def admin_required(view):
    @wraps(view)
    @login_required
    def wrapper(*args, **kwargs):
        if g.user["role"] != "ADMIN":
            abort(403)
        return view(*args, **kwargs)
    return wrapper


@app.template_filter("dt")
def format_datetime(value):
    return value.strftime("%d.%m.%Y %H:%M") if value else ""


@app.template_filter("d")
def format_date(value):
    return value.strftime("%d.%m.%Y") if value else ""


@app.errorhandler(403)
def forbidden(_):
    return render_template("error.html", code=403, message="Недостаточно прав."), 403


@app.errorhandler(404)
def not_found(_):
    return render_template("error.html", code=404, message="Страница не найдена."), 404



@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        login_value = request.form.get("login", "").strip()[:30]
        password = request.form.get("password", "")
        user = db.query_one(
            "select user_id, login, password_hash, is_active from app_users where login = :login",
            {"login": login_value})

        if user is None or not check_password_hash(user["password_hash"], password):
            db.log_event("LOGIN_FAILED", "Неверный логин или пароль", login=login_value or None)
            flash("Неверный логин или пароль.", "error")
        elif user["is_active"] != "Y":
            db.log_event("LOGIN_FAILED", "Учётная запись заблокирована", login=login_value)
            flash("Учётная запись заблокирована. Обратитесь к администратору.", "error")
        else:
            csrf = session.get("csrf")
            session.clear()
            session["csrf"] = csrf
            session["user_id"] = user["user_id"]
            session["login"] = user["login"]
            db.get_conn().client_identifier = user["login"]
            db.log_event("LOGIN", request.remote_addr)
            next_url = request.args.get("next", "")
            if not next_url.startswith("/") or next_url.startswith("//"):
                next_url = url_for("index")
            return redirect(next_url)
    return render_template("login.html")


@app.route("/logout", methods=["POST"])
def logout():
    if g.user:
        db.log_event("LOGOUT")
    session.clear()
    return redirect(url_for("login"))




def tournaments_list():
    return db.query("""select tournament_id, name || ' ' || season title
                         from tournaments order by season desc, name""")


@app.route("/")
@login_required
def index():
    tournaments = tournaments_list()
    if not tournaments:
        return render_template("index.html", tournaments=[], tournament_id=None)
    default_id = next((t["tournament_id"] for t in tournaments
                       if not t["title"].startswith("Кубок")), tournaments[0]["tournament_id"])
    tournament_id = request.args.get("t", default_id, type=int)

    standings = db.query(
        """select rank() over (order by points desc, goal_diff desc, goals_for desc) place,
                  team_id, team_name, played, won, drawn, lost,
                  goals_for, goals_against, goal_diff, points
             from v_standings
            where tournament_id = :t
            order by place, team_name""", {"t": tournament_id})
    scorers = db.query(
        """select p.player_id, p.last_name || ' ' || p.first_name player, t.name team,
                  count(*) goals,
                  count(case when g.goal_type = 'Пенальти' then 1 end) penalties
             from goals g
             join matches m on m.match_id  = g.match_id
             join players p on p.player_id = g.player_id
             left join teams t on t.team_id = p.team_id
            where m.tournament_id = :t and g.goal_type <> 'Автогол'
            group by p.player_id, p.last_name, p.first_name, t.name
            order by goals desc, player
            fetch first 10 rows only""", {"t": tournament_id})
    upcoming = db.query(MATCH_SELECT + """ where m.tournament_id = :t and m.status = 'SCHEDULED'
                                           order by m.match_date fetch first 5 rows only""",
                        {"t": tournament_id})
    recent = db.query(MATCH_SELECT + """ where m.tournament_id = :t and m.status = 'FINISHED'
                                         order by m.match_date desc fetch first 5 rows only""",
                      {"t": tournament_id})
    return render_template("index.html", tournaments=tournaments, tournament_id=tournament_id,
                           standings=standings, scorers=scorers, upcoming=upcoming, recent=recent)


MATCH_SELECT = """
    select m.match_id, m.match_date, m.status, m.home_goals, m.away_goals,
           m.home_team_id, h.name home_team, m.away_team_id, a.name away_team,
           tr.name || ' ' || tr.season tournament, s.name stadium
      from matches m
      join teams h        on h.team_id        = m.home_team_id
      join teams a        on a.team_id        = m.away_team_id
      join tournaments tr on tr.tournament_id = m.tournament_id
      left join stadiums s on s.stadium_id    = m.stadium_id"""


@app.route("/teams")
@login_required
def teams():
    rows = db.query(
        """select t.team_id, t.name, t.city, t.founded_year, s.name stadium,
                  (select count(*) from players p where p.team_id = t.team_id) players_count,
                  (select c.last_name || ' ' || c.first_name from coaches c
                    where c.team_id = t.team_id and c.role_name = 'Главный тренер'
                    fetch first 1 row only) head_coach
             from teams t left join stadiums s on s.stadium_id = t.home_stadium_id
            order by t.name""")
    return render_template("teams.html", teams=rows)


@app.route("/teams/<int:team_id>")
@login_required
def team(team_id):
    team_row = db.query_one(
        """select t.*, s.name stadium, s.city stadium_city, s.capacity
             from teams t left join stadiums s on s.stadium_id = t.home_stadium_id
            where t.team_id = :id""", {"id": team_id})
    if team_row is None:
        abort(404)
    players = db.query(
        """select p.player_id, p.shirt_number, p.last_name, p.first_name, p.position, p.birth_date,
                  trunc(months_between(sysdate, p.birth_date) / 12) age,
                  (select count(*) from goals g where g.player_id = p.player_id
                      and g.goal_type <> 'Автогол') goals
             from players p
            where p.team_id = :id
            order by decode(p.position, 'Вратарь', 1, 'Защитник', 2, 'Полузащитник', 3, 4),
                     p.shirt_number""", {"id": team_id})
    coaches = db.query(
        """select last_name, first_name, role_name, category from coaches
            where team_id = :id
            order by case role_name when 'Главный тренер' then 0 else 1 end, last_name""",
        {"id": team_id})
    stats = db.query(
        """select tr.name || ' ' || tr.season tournament, s.*
             from v_standings s join tournaments tr on tr.tournament_id = s.tournament_id
            where s.team_id = :id order by tr.season desc, tr.name""", {"id": team_id})
    matches = db.query(MATCH_SELECT + """ where :id in (m.home_team_id, m.away_team_id)
                                          order by m.match_date desc fetch first 10 rows only""",
                       {"id": team_id})
    return render_template("team.html", team=team_row, players=players, coaches=coaches,
                           stats=stats, matches=matches)


@app.route("/players")
@login_required
def players():
    q = request.args.get("q", "").strip()
    team_id = request.args.get("team", type=int)
    position = request.args.get("position", "")
    rows = db.query(
        """select p.player_id, p.last_name, p.first_name, p.position, p.shirt_number,
                  p.birth_date, t.team_id, t.name team,
                  (select count(*) from goals g where g.player_id = p.player_id
                      and g.goal_type <> 'Автогол') goals
             from players p left join teams t on t.team_id = p.team_id
            where (:q is null or upper(p.last_name) like upper(:q) || '%')
              and (:team is null or p.team_id = :team)
              and (:pos is null or p.position = :pos)
            order by p.last_name, p.first_name""",
        {"q": q or None, "team": team_id, "pos": position or None})
    teams_options = db.query("select team_id, name from teams order by name")
    return render_template("players.html", players=rows, teams=teams_options,
                           q=q, team_id=team_id, position=position)


@app.route("/matches")
@login_required
def matches():
    tournament_id = request.args.get("t", type=int)
    team_id = request.args.get("team", type=int)
    status = request.args.get("status", "")
    rows = db.query(MATCH_SELECT + """
             where (:t is null or m.tournament_id = :t)
               and (:team is null or :team in (m.home_team_id, m.away_team_id))
               and (:status is null or m.status = :status)
             order by m.match_date desc""",
                    {"t": tournament_id, "team": team_id, "status": status or None})
    return render_template("matches.html", matches=rows, tournaments=tournaments_list(),
                           teams=db.query("select team_id, name from teams order by name"),
                           tournament_id=tournament_id, team_id=team_id, status=status)


@app.route("/matches/<int:match_id>")
@login_required
def match(match_id):
    match_row = db.query_one(MATCH_SELECT + " where m.match_id = :id", {"id": match_id})
    if match_row is None:
        abort(404)
    goals = db.query(
        """select g.goal_id, g.minute, g.goal_type, p.player_id,
                  p.last_name || ' ' || p.first_name player, p.team_id
             from goals g join players p on p.player_id = g.player_id
            where g.match_id = :id order by g.minute""", {"id": match_id})
    match_players = db.query(
        """select p.player_id, t.name || ': ' || p.last_name || ' ' || p.first_name ||
                  nvl2(p.shirt_number, ' (' || p.shirt_number || ')', '') label
             from players p join teams t on t.team_id = p.team_id
            where p.team_id in (:home, :away)
            order by t.name, p.last_name""",
        {"home": match_row["home_team_id"], "away": match_row["away_team_id"]})
    return render_template("match.html", match=match_row, goals=goals, match_players=match_players)


@app.route("/matches/<int:match_id>/goals", methods=["POST"])
@admin_required
def add_goal(match_id):
    try:
        db.execute("""insert into goals (match_id, player_id, minute, goal_type)
                      values (:m, :p, :minute, :type)""",
                   {"m": match_id, "p": int(request.form["player_id"]),
                    "minute": int(request.form["minute"]), "type": request.form["goal_type"]})
        flash("Гол добавлен.", "ok")
    except (ValueError, KeyError):
        flash("Заполните все поля гола.", "error")
    except oracledb.DatabaseError as e:
        flash(db.error_message(e), "error")
    return redirect(url_for("match", match_id=match_id))


@app.route("/goals/<int:goal_id>/delete", methods=["POST"])
@admin_required
def delete_goal(goal_id):
    row = db.query_one("select match_id from goals where goal_id = :id", {"id": goal_id})
    if row is None:
        abort(404)
    db.execute("delete from goals where goal_id = :id", {"id": goal_id})
    flash("Гол удалён.", "ok")
    return redirect(url_for("match", match_id=row["match_id"]))



def get_entity(name):
    entity = ENTITIES.get(name)
    if entity is None:
        abort(404)
    return entity


def field_options(field):
    if field.options_sql:
        return [(r["id"], r["label"]) for r in db.query(field.options_sql)]
    return field.options


def parse_form(entity):
    values = {}
    for f in entity.fields:
        raw = request.form.get(f.name, "").strip()
        if raw == "":
            if f.required:
                raise ValueError(f"Поле «{f.label}» обязательно.")
            values[f.name] = None
        elif f.type == "number":
            try:
                values[f.name] = int(raw)
            except ValueError:
                raise ValueError(f"Поле «{f.label}» должно быть целым числом.")
        elif f.type == "date":
            values[f.name] = datetime.strptime(raw, "%Y-%m-%d")
        elif f.type == "datetime":
            values[f.name] = datetime.strptime(raw, "%Y-%m-%dT%H:%M")
        elif f.type == "select" and f.options_sql:
            values[f.name] = int(raw)
        else:
            values[f.name] = raw
    return values


def form_value(field, value):
    """Значение из БД -> строка для поля HTML-формы."""
    if value is None:
        return ""
    if field.type == "date":
        return value.strftime("%Y-%m-%d")
    if field.type == "datetime":
        return value.strftime("%Y-%m-%dT%H:%M")
    return str(value)


@app.route("/admin/<name>")
@admin_required
def admin_list(name):
    entity = get_entity(name)
    return render_template("admin_list.html", name=name, entity=entity,
                           rows=db.query(entity.list_sql))


@app.route("/admin/<name>/new", methods=["GET", "POST"])
@app.route("/admin/<name>/<int:item_id>/edit", methods=["GET", "POST"])
@admin_required
def admin_edit(name, item_id=None):
    entity = get_entity(name)
    if request.method == "POST":
        try:
            values = parse_form(entity)
            cols = [f.name for f in entity.fields]
            if item_id is None:
                db.execute(f"insert into {entity.table} ({', '.join(cols)}) "
                           f"values ({', '.join(':' + c for c in cols)})", values)
                flash("Запись добавлена.", "ok")
            else:
                values["pk"] = item_id
                db.execute(f"update {entity.table} set {', '.join(f'{c} = :{c}' for c in cols)} "
                           f"where {entity.pk} = :pk", values)
                flash("Изменения сохранены.", "ok")
            return redirect(url_for("admin_list", name=name))
        except ValueError as e:
            flash(str(e), "error")
        except oracledb.DatabaseError as e:
            db.get_conn().rollback()
            flash(db.error_message(e), "error")
        current = {f.name: request.form.get(f.name, "") for f in entity.fields}
    elif item_id is not None:
        row = db.query_one(f"select * from {entity.table} where {entity.pk} = :id", {"id": item_id})
        if row is None:
            abort(404)
        current = {f.name: form_value(f, row[f.name]) for f in entity.fields}
    else:
        current = {f.name: "" for f in entity.fields}

    options = {f.name: field_options(f) for f in entity.fields if f.type == "select"}
    return render_template("admin_form.html", name=name, entity=entity, item_id=item_id,
                           current=current, options=options)


@app.route("/admin/<name>/<int:item_id>/delete", methods=["POST"])
@admin_required
def admin_delete(name, item_id):
    entity = get_entity(name)
    try:
        db.execute(f"delete from {entity.table} where {entity.pk} = :id", {"id": item_id})
        flash("Запись удалена.", "ok")
    except oracledb.DatabaseError as e:
        db.get_conn().rollback()
        flash(db.error_message(e), "error")
    return redirect(url_for("admin_list", name=name))


@app.route("/admin/tournaments/<int:tournament_id>/teams", methods=["GET", "POST"])
@admin_required
def tournament_teams(tournament_id):
    tournament = db.query_one("select tournament_id, name, season from tournaments "
                              "where tournament_id = :id", {"id": tournament_id})
    if tournament is None:
        abort(404)
    if request.method == "POST":
        selected = {int(x) for x in request.form.getlist("team_id")}
        current = {r["team_id"] for r in db.query(
            "select team_id from tournament_teams where tournament_id = :t", {"t": tournament_id})}
        try:
            for team_id in selected - current:
                db.execute("insert into tournament_teams (tournament_id, team_id) values (:t, :team)",
                           {"t": tournament_id, "team": team_id}, commit=False)
            for team_id in current - selected:
                db.execute("delete from tournament_teams where tournament_id = :t and team_id = :team",
                           {"t": tournament_id, "team": team_id}, commit=False)
            db.get_conn().commit()
            flash("Состав участников сохранён.", "ok")
        except oracledb.DatabaseError as e:
            db.get_conn().rollback()
            flash(db.error_message(e), "error")
        return redirect(url_for("tournament_teams", tournament_id=tournament_id))
    teams_rows = db.query(
        """select t.team_id, t.name,
                  case when tt.team_id is null then 0 else 1 end selected
             from teams t
             left join tournament_teams tt on tt.team_id = t.team_id and tt.tournament_id = :t
            order by t.name""", {"t": tournament_id})
    return render_template("tournament_teams.html", tournament=tournament, teams=teams_rows)


# ============================================================
# Управление пользователями
# ============================================================

@app.route("/admin/users")
@admin_required
def users():
    rows = db.query(
        """select u.user_id, u.login, u.full_name, u.is_active, u.created_at,
                  r.name role_name, r.code role,
                  (select max(l.log_time) from audit_log l
                    where l.login = u.login and l.action = 'LOGIN') last_login
             from app_users u join roles r on r.role_id = u.role_id
            order by u.login""")
    return render_template("users.html", users=rows)


@app.route("/admin/users/new", methods=["GET", "POST"])
@app.route("/admin/users/<int:user_id>/edit", methods=["GET", "POST"])
@admin_required
def user_edit(user_id=None):
    roles = db.query("select role_id, name from roles order by role_id")
    user = None
    if user_id is not None:
        user = db.query_one("select user_id, login, full_name, role_id, is_active "
                            "from app_users where user_id = :id", {"id": user_id})
        if user is None:
            abort(404)
    is_self = user_id == g.user["user_id"]

    if request.method == "POST":
        form = request.form
        full_name = form.get("full_name", "").strip()
        password = form.get("password", "")
        role_id = form.get("role_id", type=int)
        is_active = "Y" if form.get("is_active") else "N"
        error = None
        if not full_name:
            error = "Укажите ФИО."
        elif user is None and not LOGIN_RE.match(form.get("login", "")):
            error = "Логин: 3–30 символов, латинские буквы, цифры, «_», «.», «-»."
        elif (user is None or password) and len(password) < 6:
            error = "Пароль должен содержать не менее 6 символов."
        elif is_self and (role_id != user["role_id"] or is_active != "Y"):
            error = "Нельзя изменить собственную роль или заблокировать себя."

        if error is None:
            try:
                if user is None:
                    db.execute("""insert into app_users (login, password_hash, full_name, role_id)
                                  values (:login, :hash, :name, :role)""",
                               {"login": form["login"], "hash": generate_password_hash(password),
                                "name": full_name, "role": role_id})
                    flash("Пользователь создан.", "ok")
                else:
                    db.execute("""update app_users
                                     set full_name = :name, role_id = :role, is_active = :active,
                                         password_hash = nvl(:hash, password_hash)
                                   where user_id = :id""",
                               {"name": full_name, "role": role_id, "active": is_active,
                                "hash": generate_password_hash(password) if password else None,
                                "id": user_id})
                    flash("Изменения сохранены.", "ok")
                return redirect(url_for("users"))
            except oracledb.DatabaseError as e:
                db.get_conn().rollback()
                error = db.error_message(e)
        flash(error, "error")
        user = {"user_id": user_id, "login": form.get("login", user["login"] if user else ""),
                "full_name": full_name, "role_id": role_id, "is_active": is_active}

    return render_template("user_form.html", user=user, roles=roles, is_self=is_self)


@app.route("/admin/users/<int:user_id>/delete", methods=["POST"])
@admin_required
def user_delete(user_id):
    if user_id == g.user["user_id"]:
        flash("Нельзя удалить собственную учётную запись.", "error")
    else:
        db.execute("delete from app_users where user_id = :id", {"id": user_id})
        flash("Пользователь удалён.", "ok")
    return redirect(url_for("users"))


# ============================================================
# Журнал действий
# ============================================================

@app.route("/admin/log")
@admin_required
def audit_log():
    f = {
        "login": request.args.get("login", "").strip() or None,
        "action": request.args.get("action", "") or None,
        "table_name": request.args.get("table_name", "") or None,
        "date_from": request.args.get("date_from", "") or None,
        "date_to": request.args.get("date_to", "") or None,
    }
    page = max(request.args.get("page", 1, type=int), 1)

    # в условие попадают только заполненные фильтры
    conditions, params = [], {}
    if f["login"]:
        conditions.append("login = :login")
        params["login"] = f["login"]
    if f["action"]:
        conditions.append("action = :action")
        params["action"] = f["action"]
    if f["table_name"]:
        conditions.append("table_name = :tbl")
        params["tbl"] = f["table_name"]
    try:
        if f["date_from"]:
            params["dfrom"] = datetime.strptime(f["date_from"], "%Y-%m-%d")
            conditions.append("log_time >= :dfrom")
        if f["date_to"]:
            params["dto"] = datetime.strptime(f["date_to"], "%Y-%m-%d") + timedelta(days=1)
            conditions.append("log_time < :dto")
    except ValueError:
        abort(400)
    where = (" where " + " and ".join(conditions)) if conditions else ""
    total = db.query_one("select count(*) cnt from audit_log" + where, params)["cnt"]
    rows = db.query("select log_id, log_time, login, action, table_name, record_id, details "
                    "from audit_log" + where +
                    " order by log_id desc offset :off rows fetch next :lim rows only",
                    {**params, "off": (page - 1) * LOG_PAGE_SIZE, "lim": LOG_PAGE_SIZE})
    tables = [r["table_name"] for r in db.query(
        "select distinct table_name from audit_log where table_name is not null order by 1")]
    pages = max((total + LOG_PAGE_SIZE - 1) // LOG_PAGE_SIZE, 1)
    return render_template("log.html", rows=rows, f=f, tables=tables, page=page, pages=pages,
                           total=total)


db.init_pool()

if __name__ == "__main__":
    app.run(debug=True)
