import oracledb
from flask import g, session

import config

_pool = None


def init_pool():
    global _pool
    _pool = oracledb.create_pool(user=config.DB_USER, password=config.DB_PASSWORD,
                                 dsn=config.DB_DSN, min=1, max=5, increment=1)


def get_conn():
    
    if "db" not in g:
        g.db = _pool.acquire()
        g.db.client_identifier = session.get("login") or "anonymous"
    return g.db


def close_conn(exc=None):
    conn = g.pop("db", None)
    if conn is not None:
        if exc is not None:
            conn.rollback()
        _pool.release(conn)


def _dict_rows(cursor):
    cols = [d[0].lower() for d in cursor.description]
    cursor.rowfactory = lambda *row: dict(zip(cols, row))


def query(sql, params=None):
    with get_conn().cursor() as cur:
        cur.execute(sql, params or {})
        _dict_rows(cur)
        return cur.fetchall()


def query_one(sql, params=None):
    rows = query(sql, params)
    return rows[0] if rows else None


def execute(sql, params=None, commit=True):
    conn = get_conn()
    with conn.cursor() as cur:
        cur.execute(sql, params or {})
        count = cur.rowcount
    if commit:
        conn.commit()
    return count


def log_event(action, details=None, login=None):
    conn = get_conn()
    with conn.cursor() as cur:
        cur.callproc("audit_pkg.log_event", [action, None, None, details, login])
    conn.commit()


ORACLE_ERRORS = {
    1: "Запись с таким значением уже существует.",
    1400: "Не заполнено обязательное поле.",
    2290: "Значение не удовлетворяет ограничениям (проверьте введённые данные).",
    2291: "Указана несуществующая связанная запись.",
    2292: "Нельзя удалить: на запись ссылаются другие данные.",
    12899: "Слишком длинное значение.",
}


def error_message(exc):
    err = exc.args[0] if exc.args else None
    code = getattr(err, "code", None)
    return ORACLE_ERRORS.get(code, f"Ошибка базы данных: {getattr(err, 'message', exc)}")
