#!/usr/bin/env python3
"""
Local SQLite persistence, crash/DND metadata, notification digest reader,
task sync, analytics queries, and Markdown/CSV exporters for Carbon Focus.
"""

import csv
import io
import json
import os
import sqlite3
import time
from datetime import date, datetime, timedelta

DEFAULT_TAGS = [
    ("Work", "#7aa2f7"),
    ("Code", "#7dcfff"),
    ("Study", "#bb9af7"),
    ("Writing", "#9ece6a"),
    ("Design", "#f7768e"),
    ("Deep", "#e0af68"),
]

DEFAULT_DISTRACTION_PATTERNS = [
    "discord",
    "vesktop",
    "telegram",
    "slack",
    "reddit",
    "youtube",
    "twitch",
    "twitter",
    "x.com",
    "steam",
]


def resolve_config_dirs():
    dirs = []
    env_dir = os.environ.get("CARBON_CONFIG_DIR")
    if env_dir:
        dirs.append(os.path.abspath(os.path.expanduser(env_dir)))
    for p in ("~/.config/carbon", "~/.config/hypr"):
        full = os.path.abspath(os.path.expanduser(p))
        if full not in dirs:
            dirs.append(full)
    return dirs


CONFIG_DIRS = resolve_config_dirs()
DATA_DIR = os.path.abspath(
    os.path.expanduser(os.environ.get("XDG_DATA_HOME", "~/.local/share"))
)
FOCUS_DB_PATH = os.path.join(DATA_DIR, "carbon", "focus_history.db")


def get_read_path(filename):
    for d in CONFIG_DIRS:
        p = os.path.join(d, filename)
        if os.path.exists(p):
            return p
    for d in CONFIG_DIRS:
        if os.path.isdir(d):
            return os.path.join(d, filename)
    return os.path.join(CONFIG_DIRS[0], filename)


def get_write_paths(filename):
    paths = []
    for d in CONFIG_DIRS:
        if os.path.isdir(d):
            paths.append(os.path.join(d, filename))
    if not paths:
        paths.append(os.path.expanduser(f"~/.config/carbon/{filename}"))
    return paths


def atomic_write_json(paths, payload):
    latest_mtime = 0.0
    data = json.dumps(payload, indent=2)
    for p in paths:
        try:
            d = os.path.dirname(p)
            os.makedirs(d, exist_ok=True)
            tmp = p + ".tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                f.write(data)
            os.replace(tmp, p)
            latest_mtime = max(latest_mtime, os.path.getmtime(p))
        except Exception:
            pass
    return latest_mtime


def load_theme():
    theme = {}
    p = get_read_path("theme.json")
    if os.path.exists(p):
        try:
            with open(p, "r", encoding="utf-8") as f:
                theme = json.load(f)
        except Exception:
            pass
    return {
        "bg": theme.get("bg", "#121214"),
        "surface": theme.get("surface", theme.get("bgAlt", "#1b1c20")),
        "accent": theme.get("accent", "#7aa2f7"),
        "accentLit": theme.get("accentLit", "#c0caf5"),
        "fg": theme.get("fg", "#e5e7eb"),
        "fgDim": theme.get("fgDim", "#9ca3af"),
        "fgFaint": theme.get("fgFaint", "#6b7280"),
        "isDark": bool(theme.get("isDark", True)),
    }


def load_todos():
    p = get_read_path("carbon-todos.json")
    if os.path.exists(p):
        try:
            with open(p, "r", encoding="utf-8") as f:
                data = json.load(f)
                if isinstance(data, list):
                    return data
        except Exception:
            pass
    return []


def save_todos(todos):
    atomic_write_json(get_write_paths("carbon-todos.json"), todos)


def read_suppressed_digest(since_ts_sec, limit=100):
    """Read suppressed notifications recorded by Carbon Shell while DND was active."""
    since_ms = int(since_ts_sec * 1000)
    entries = []
    seen = set()
    for p in (
        os.path.join(CONFIG_DIRS[0], "carbon-notif-digest.jsonl"),
        os.path.expanduser("~/.config/carbon/carbon-notif-digest.jsonl"),
    ):
        if not os.path.exists(p):
            continue
        try:
            with open(p, "r", encoding="utf-8") as f:
                for line in f:
                    line = line.strip()
                    if not line:
                        continue
                    try:
                        obj = json.loads(line)
                    except Exception:
                        continue
                    ts = int(obj.get("ts", 0) or 0)
                    if ts < since_ms:
                        continue
                    key = (ts, obj.get("app", ""), obj.get("summary", ""))
                    if key in seen:
                        continue
                    seen.add(key)
                    entries.append(obj)
        except Exception:
            pass
    entries.sort(key=lambda x: int(x.get("ts", 0)), reverse=True)
    return entries[:limit]


def clear_notif_digest():
    for p in get_write_paths("carbon-notif-digest.jsonl"):
        try:
            if os.path.exists(p):
                with open(p, "w", encoding="utf-8") as f:
                    f.write("")
        except Exception:
            pass


def fmt_duration_human(sec):
    sec = max(0, int(sec))
    if sec == 0:
        return "0m"
    h = sec // 3600
    m = (sec % 3600) // 60
    s = sec % 60
    if h > 0:
        return f"{h}h {m:02d}m"
    if m > 0:
        return f"{m}m"
    return f"{s}s"


class FocusDatabase:
    """Thin WAL-mode SQLite store for focus sessions, tags, and settings."""

    def __init__(self, db_path=FOCUS_DB_PATH):
        self.db_path = db_path
        os.makedirs(os.path.dirname(self.db_path), exist_ok=True)
        self.conn = sqlite3.connect(self.db_path, check_same_thread=False)
        self.conn.row_factory = sqlite3.Row
        self.conn.execute("PRAGMA journal_mode=WAL;")
        self.conn.execute("PRAGMA synchronous=NORMAL;")
        self._init_schema()
        self._maybe_migrate_legacy_json()

    def _init_schema(self):
        cur = self.conn.cursor()
        cur.execute(
            """
            CREATE TABLE IF NOT EXISTS sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                task TEXT NOT NULL,
                tag TEXT NOT NULL,
                mode TEXT NOT NULL,
                planned_sec INTEGER NOT NULL,
                actual_sec INTEGER NOT NULL,
                started_at INTEGER NOT NULL,
                ended_at INTEGER NOT NULL,
                status TEXT NOT NULL,
                break_sec INTEGER NOT NULL DEFAULT 0,
                note TEXT NOT NULL DEFAULT ''
            )
            """
        )
        cur.execute("CREATE INDEX IF NOT EXISTS idx_sessions_started ON sessions(started_at)")
        cur.execute("CREATE INDEX IF NOT EXISTS idx_sessions_tag ON sessions(tag)")
        cur.execute(
            """
            CREATE TABLE IF NOT EXISTS tags (
                name TEXT PRIMARY KEY,
                color TEXT NOT NULL
            )
            """
        )
        cur.execute(
            """
            CREATE TABLE IF NOT EXISTS kv (
                k TEXT PRIMARY KEY,
                v TEXT NOT NULL
            )
            """
        )
        for name, col in DEFAULT_TAGS:
            cur.execute("INSERT OR IGNORE INTO tags(name, color) VALUES (?, ?)", (name, col))
        self.conn.commit()

    def _maybe_migrate_legacy_json(self):
        row = self.conn.execute("SELECT v FROM kv WHERE k = 'migrated_legacy_v1'").fetchone()
        if row:
            return
        read_path = get_read_path("carbon-pomodoro.json")
        if os.path.exists(read_path):
            try:
                with open(read_path, "r", encoding="utf-8") as f:
                    data = json.load(f)
                hist = data.get("history", [])
                if isinstance(hist, list):
                    for h in hist:
                        ended = int(h.get("timestamp", time.time()))
                        dur = max(1, int(h.get("duration", 1500)))
                        task = str(h.get("task", "General Focus") or "General Focus")
                        self.conn.execute(
                            """
                            INSERT INTO sessions(task, tag, mode, planned_sec, actual_sec, started_at, ended_at, status, break_sec, note)
                            VALUES (?, 'Work', 'pomo', ?, ?, ?, ?, 'completed', 0, '')
                            """,
                            (task, dur, dur, max(0, ended - dur), ended),
                        )
            except Exception:
                pass
        self.conn.execute("INSERT OR REPLACE INTO kv(k, v) VALUES ('migrated_legacy_v1', '1')")
        self.conn.commit()

    def close(self):
        try:
            self.conn.close()
        except Exception:
            pass

    def get_setting(self, key, default=None):
        row = self.conn.execute("SELECT v FROM kv WHERE k = ?", (key,)).fetchone()
        if not row:
            return default
        try:
            return json.loads(row["v"])
        except Exception:
            return default

    def set_setting(self, key, val):
        self.conn.execute("INSERT OR REPLACE INTO kv(k, v) VALUES (?, ?)", (key, json.dumps(val)))
        self.conn.commit()

    def list_tags(self):
        rows = self.conn.execute("SELECT name, color FROM tags ORDER BY rowid ASC").fetchall()
        return [(r["name"], r["color"]) for r in rows]

    def tag_color_map(self):
        return dict(self.list_tags())

    def upsert_tag(self, name, color="#7aa2f7"):
        clean = str(name).strip()[:24]
        if not clean:
            return
        self.conn.execute("INSERT OR REPLACE INTO tags(name, color) VALUES (?, ?)", (clean, color))
        self.conn.commit()

    def delete_tag(self, name):
        self.conn.execute("DELETE FROM tags WHERE name = ?", (name,))
        self.conn.commit()

    def log_session(self, task, tag, mode, planned_sec, actual_sec, started_at, ended_at, status="completed", break_sec=0, note=""):
        clean_task = str(task or "General Focus").strip() or "General Focus"
        clean_tag = str(tag or "Work").strip() or "Work"
        cur = self.conn.execute(
            """
            INSERT INTO sessions(task, tag, mode, planned_sec, actual_sec, started_at, ended_at, status, break_sec, note)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                clean_task,
                clean_tag,
                str(mode or "pomo"),
                max(0, int(planned_sec)),
                max(1, int(actual_sec)),
                int(started_at),
                int(ended_at),
                str(status),
                max(0, int(break_sec)),
                str(note or "").strip(),
            ),
        )
        self.conn.commit()
        return cur.lastrowid

    def update_session_note(self, sess_id, note):
        self.conn.execute("UPDATE sessions SET note = ? WHERE id = ?", (str(note or "").strip(), int(sess_id)))
        self.conn.commit()

    def update_session(self, sess_id, task, tag, actual_sec, status, note):
        row = self.conn.execute("SELECT started_at FROM sessions WHERE id = ?", (int(sess_id),)).fetchone()
        ended_at = (int(row["started_at"]) + max(1, int(actual_sec))) if row else int(time.time())
        self.conn.execute(
            """
            UPDATE sessions
            SET task = ?, tag = ?, actual_sec = ?, ended_at = ?, status = ?, note = ?
            WHERE id = ?
            """,
            (
                str(task or "General Focus").strip() or "General Focus",
                str(tag or "Work").strip() or "Work",
                max(1, int(actual_sec)),
                ended_at,
                str(status or "completed"),
                str(note or "").strip(),
                int(sess_id),
            ),
        )
        self.conn.commit()

    def update_session_break(self, sess_id, break_sec):
        self.conn.execute("UPDATE sessions SET break_sec = ? WHERE id = ?", (max(0, int(break_sec)), int(sess_id)))
        self.conn.commit()

    def delete_session(self, sess_id):
        self.conn.execute("DELETE FROM sessions WHERE id = ?", (int(sess_id),))
        self.conn.commit()

    def recent_distinct_tasks(self, limit=60):
        rows = self.conn.execute(
            """
            SELECT task, tag, MAX(ended_at) as last_ts
            FROM sessions
            GROUP BY LOWER(task)
            ORDER BY last_ts DESC
            LIMIT ?
            """,
            (int(limit),),
        ).fetchall()
        return [(r["task"], r["tag"]) for r in rows]

    def _day_bounds(self, day_obj):
        start_dt = datetime(day_obj.year, day_obj.month, day_obj.day, 0, 0, 0)
        end_dt = start_dt + timedelta(days=1)
        return int(start_dt.timestamp()), int(end_dt.timestamp())

    def sessions_for_date(self, day_obj):
        s_ts, e_ts = self._day_bounds(day_obj)
        rows = self.conn.execute(
            """
            SELECT * FROM sessions
            WHERE started_at < ? AND ended_at > ?
            ORDER BY started_at ASC
            """,
            (e_ts, s_ts),
        ).fetchall()
        return [dict(r) for r in rows]

    def heatmap_days(self, num_days=112):
        end_d = date.today()
        start_d = end_d - timedelta(days=num_days - 1)
        s_ts, _ = self._day_bounds(start_d)
        rows = self.conn.execute(
            """
            SELECT date(started_at, 'unixepoch', 'localtime') AS d_str,
                   SUM(actual_sec) AS sec
            FROM sessions
            WHERE started_at >= ?
            GROUP BY d_str
            """,
            (s_ts,),
        ).fetchall()
        return {r["d_str"]: int(r["sec"] or 0) for r in rows}

    def streaks(self, min_day_sec=300):
        rows = self.conn.execute(
            """
            SELECT date(started_at, 'unixepoch', 'localtime') AS d_str,
                   SUM(CASE WHEN status = 'completed' THEN actual_sec ELSE 0 END) AS comp_sec,
                   SUM(actual_sec) AS all_sec
            FROM sessions
            GROUP BY d_str
            ORDER BY d_str ASC
            """
        ).fetchall()
        qualifying = {
            r["d_str"]
            for r in rows
            if int(r["comp_sec"] or 0) > 0 or int(r["all_sec"] or 0) >= min_day_sec
        }
        if not qualifying:
            return 0, 0

        # Longest streak across history
        sorted_days = sorted(date.fromisoformat(d) for d in qualifying)
        longest = 1
        run = 1
        for i in range(1, len(sorted_days)):
            if (sorted_days[i] - sorted_days[i - 1]).days == 1:
                run += 1
                longest = max(longest, run)
            else:
                run = 1

        # Current streak ending today or yesterday
        today_d = date.today()
        cur_streak = 0
        probe = today_d if today_d.isoformat() in qualifying else (today_d - timedelta(days=1))
        while probe.isoformat() in qualifying:
            cur_streak += 1
            probe -= timedelta(days=1)
        return cur_streak, longest

    def summary_kpis(self, target_sessions=8):
        today_d = date.today()
        today_s, today_e = self._day_bounds(today_d)
        week_start_s, _ = self._day_bounds(today_d - timedelta(days=6))

        t_row = self.conn.execute(
            """
            SELECT COALESCE(SUM(actual_sec), 0) AS sec,
                   COALESCE(SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END), 0) AS comp,
                   COALESCE(SUM(CASE WHEN status='aborted' THEN 1 ELSE 0 END), 0) AS abrt
            FROM sessions
            WHERE started_at >= ? AND started_at < ?
            """,
            (today_s, today_e),
        ).fetchone()

        w_row = self.conn.execute(
            """
            SELECT COALESCE(SUM(actual_sec), 0) AS sec,
                   COALESCE(SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END), 0) AS comp,
                   COALESCE(SUM(CASE WHEN status='aborted' THEN 1 ELSE 0 END), 0) AS abrt,
                   COALESCE(AVG(CASE WHEN status='completed' THEN actual_sec END), 0) AS avg_comp
            FROM sessions
            WHERE started_at >= ?
            """,
            (week_start_s,),
        ).fetchone()

        w_comp = int(w_row["comp"])
        w_abrt = int(w_row["abrt"])
        comp_ratio = (w_comp / (w_comp + w_abrt) * 100.0) if (w_comp + w_abrt) > 0 else 100.0
        cur_streak, best_streak = self.streaks()

        return {
            "today_sec": int(t_row["sec"]),
            "today_completed": int(t_row["comp"]),
            "today_aborted": int(t_row["abrt"]),
            "target_sessions": int(target_sessions),
            "week_sec": int(w_row["sec"]),
            "week_completed": w_comp,
            "week_aborted": w_abrt,
            "avg_block_sec": int(round(float(w_row["avg_comp"] or 0))),
            "completion_pct": comp_ratio,
            "current_streak": cur_streak,
            "longest_streak": best_streak,
        }

    def tag_breakdown(self, days=30):
        start_s, _ = self._day_bounds(date.today() - timedelta(days=max(1, days - 1)))
        colors = self.tag_color_map()
        rows = self.conn.execute(
            """
            SELECT tag,
                   SUM(actual_sec) AS sec,
                   COUNT(*) AS cnt,
                   SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END) AS comp_cnt,
                   SUM(CASE WHEN status='aborted' THEN 1 ELSE 0 END) AS abrt_cnt,
                   COALESCE(AVG(CASE WHEN status='completed' THEN actual_sec END), AVG(actual_sec)) AS avg_sec
            FROM sessions
            WHERE started_at >= ?
            GROUP BY tag
            ORDER BY sec DESC
            """,
            (start_s,),
        ).fetchall()
        out = []
        for r in rows:
            comp = int(r["comp_cnt"] or 0)
            tot = int(r["cnt"] or 0)
            out.append(
                {
                    "tag": r["tag"],
                    "color": colors.get(r["tag"], "#7aa2f7"),
                    "total_sec": int(r["sec"] or 0),
                    "count": tot,
                    "completed": comp,
                    "aborted": int(r["abrt_cnt"] or 0),
                    "avg_sec": int(round(float(r["avg_sec"] or 0))),
                    "completion_pct": (comp / tot * 100.0) if tot > 0 else 100.0,
                }
            )
        return out

    def list_sessions(self, search="", tag_filter="All", day_filter=None, limit=120):
        clauses = ["1=1"]
        params = []
        if search:
            q = f"%{search.strip()}%"
            clauses.append("(task LIKE ? OR tag LIKE ? OR note LIKE ?)")
            params.extend([q, q, q])
        if tag_filter and tag_filter != "All":
            clauses.append("tag = ?")
            params.append(tag_filter)
        if day_filter is not None:
            s_ts, e_ts = self._day_bounds(day_filter)
            clauses.append("started_at >= ? AND started_at < ?")
            params.extend([s_ts, e_ts])
        sql = f"SELECT * FROM sessions WHERE {' AND '.join(clauses)} ORDER BY started_at DESC LIMIT ?"
        params.append(int(limit))
        rows = self.conn.execute(sql, params).fetchall()
        return [dict(r) for r in rows]

    def export_sessions(self, fmt="md", days=30, out_dir=None):
        out_dir = out_dir or os.path.expanduser("~/Documents")
        os.makedirs(out_dir, exist_ok=True)
        stamp = date.today().isoformat()
        start_s, _ = self._day_bounds(date.today() - timedelta(days=max(1, days - 1)))
        rows = self.conn.execute(
            "SELECT * FROM sessions WHERE started_at >= ? ORDER BY started_at DESC",
            (start_s,),
        ).fetchall()
        recs = [dict(r) for r in rows]

        if fmt == "csv":
            path = os.path.join(out_dir, f"carbon-focus-export-{stamp}.csv")
            buf = io.StringIO()
            w = csv.writer(buf)
            w.writerow(
                [
                    "id",
                    "date",
                    "start",
                    "end",
                    "task",
                    "tag",
                    "mode",
                    "planned_sec",
                    "actual_sec",
                    "break_sec",
                    "status",
                    "note",
                ]
            )
            for r in recs:
                s_dt = datetime.fromtimestamp(r["started_at"])
                e_dt = datetime.fromtimestamp(r["ended_at"])
                w.writerow(
                    [
                        r["id"],
                        s_dt.strftime("%Y-%m-%d"),
                        s_dt.strftime("%H:%M"),
                        e_dt.strftime("%H:%M"),
                        r["task"],
                        r["tag"],
                        r["mode"],
                        r["planned_sec"],
                        r["actual_sec"],
                        r["break_sec"],
                        r["status"],
                        r["note"],
                    ]
                )
            text = buf.getvalue()
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)
            return path, text

        # Markdown export grouped by date
        path = os.path.join(out_dir, f"carbon-focus-export-{stamp}.md")
        lines = [f"# Carbon Focus Log (Last {days} Days — {stamp})", ""]
        by_day = {}
        for r in recs:
            d_key = datetime.fromtimestamp(r["started_at"]).strftime("%Y-%m-%d (%a)")
            by_day.setdefault(d_key, []).append(r)
        for d_key, items in by_day.items():
            tot_sec = sum(x["actual_sec"] for x in items)
            comp = sum(1 for x in items if x["status"] == "completed")
            lines.append(f"## {d_key} — {fmt_duration_human(tot_sec)} ({comp}/{len(items)} completed)")
            for x in reversed(items):
                s_str = datetime.fromtimestamp(x["started_at"]).strftime("%H:%M")
                e_str = datetime.fromtimestamp(x["ended_at"]).strftime("%H:%M")
                mark = "✓" if x["status"] == "completed" else "✕"
                note_part = f" — _{x['note']}_" if x["note"] else ""
                lines.append(
                    f"- {mark} `{s_str}–{e_str}` ({fmt_duration_human(x['actual_sec'])}) **[{x['tag']}]** {x['task']}{note_part}"
                )
            lines.append("")
        text = "\n".join(lines)
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        return path, text
