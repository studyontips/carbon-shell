#!/usr/bin/env python3
"""Carbon Focus — Pro-Grade Ultralightweight Focus Timer, Shield & Analytics App."""

import os

os.environ.setdefault("GSK_RENDERER", "cairo")

import json
import math
import shutil
import signal
import socket
import sys
import time
import uuid
from datetime import date, datetime, timedelta

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import carbon_focus_store as store

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
gi.require_version("GLibUnix", "2.0")
from gi.repository import Adw, Gdk, Gio, GLib, GLibUnix, Gtk, Pango, PangoCairo
import cairo


# ============================================================================
# Utilities & Color Helpers
# ============================================================================

def hex_to_rgb(h, default=(0.48, 0.64, 0.97)):
    if not h or not isinstance(h, str):
        return default
    s = h.strip().lstrip("#")
    try:
        if len(s) == 8:
            return int(s[2:4], 16) / 255.0, int(s[4:6], 16) / 255.0, int(s[6:8], 16) / 255.0
        if len(s) == 6:
            return int(s[0:2], 16) / 255.0, int(s[2:4], 16) / 255.0, int(s[4:6], 16) / 255.0
    except Exception:
        pass
    return default


def argb_to_css_rgba(h, alpha_override=None):
    """Convert Carbon theme #AARRGGBB or #RRGGBB string into GTK4 CSS rgba(...)."""
    r, g, b = hex_to_rgb(h)
    s = str(h or "").strip().lstrip("#")
    if alpha_override is not None:
        a = max(0.0, min(1.0, float(alpha_override)))
    elif len(s) == 8:
        a = int(s[0:2], 16) / 255.0
    else:
        a = 1.0
    return f"rgba({int(round(r * 255))}, {int(round(g * 255))}, {int(round(b * 255))}, {a:.3f})"


def fmt_mmss(total_sec, plus_prefix=False):
    sec = max(0, int(round(total_sec)))
    h = sec // 3600
    m = (sec % 3600) // 60
    s = sec % 60
    prefix = "+" if plus_prefix else ""
    if h > 0:
        return f"{prefix}{h}:{m:02d}:{s:02d}"
    return f"{prefix}{m:02d}:{s:02d}"


def run_async_cmd(argv):
    """Fire-and-forget async subprocess via Gio (no blocking, no zombie)."""
    try:
        Gio.Subprocess.new(
            argv,
            Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE,
        )
    except Exception:
        pass


def copy_to_clipboard(text):
    try:
        disp = Gdk.Display.get_default()
        if disp:
            disp.get_clipboard().set(str(text))
            return True
    except Exception:
        pass
    if shutil.which("wl-copy"):
        try:
            proc = Gio.Subprocess.new(["wl-copy"], Gio.SubprocessFlags.STDIN_PIPE)
            proc.communicate_utf8_async(str(text), None, None)
            return True
        except Exception:
            pass
    return False


# ============================================================================
# Notification Shield (Deterministic DND Sync + Clean Restore)
# ============================================================================

class NotificationShield:
    SOCK_PATH = "/tmp/carbon-shell.sock"
    FLAG_PATH = "/tmp/carbon-dnd.on"

    @staticmethod
    def is_dnd_on():
        p = store.get_read_path("carbon-notifications.json")
        if os.path.exists(p):
            try:
                with open(p, "r", encoding="utf-8") as f:
                    d = json.load(f)
                if "dnd" in d:
                    return bool(d["dnd"])
            except Exception:
                pass
        return os.path.exists(NotificationShield.FLAG_PATH)

    @staticmethod
    def _send_shell_ipc(cmd_line):
        try:
            if not os.path.exists(NotificationShield.SOCK_PATH):
                return False
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                sock.settimeout(0.25)
                sock.connect(NotificationShield.SOCK_PATH)
                sock.sendall((cmd_line.strip() + "\n").encode("utf-8"))
            return True
        except Exception:
            return False

    @staticmethod
    def _sync_notif_json(enabled):
        p = store.get_read_path("carbon-notifications.json")
        data = {}
        if os.path.exists(p):
            try:
                with open(p, "r", encoding="utf-8") as f:
                    obj = json.load(f)
                if isinstance(obj, dict):
                    data = obj
            except Exception:
                pass
        if bool(data.get("dnd")) == bool(enabled):
            return
        data["dnd"] = bool(enabled)
        store.atomic_write_json(store.get_write_paths("carbon-notifications.json"), data)

    @classmethod
    def apply_dnd(cls, enabled):
        flag = bool(enabled)
        # 1. Instant IPC to Carbon Shell NotificationService
        cls._send_shell_ipc("dnd-on" if flag else "dnd-off")
        # 2. Sync config JSON + /tmp marker flag
        cls._sync_notif_json(flag)
        try:
            if flag:
                with open(cls.FLAG_PATH, "w", encoding="utf-8") as f:
                    f.write("1")
            elif os.path.exists(cls.FLAG_PATH):
                os.remove(cls.FLAG_PATH)
        except Exception:
            pass
        # 3. Optional swaync fallback if installed
        if shutil.which("swaync-client"):
            run_async_cmd(["swaync-client", "-dn" if flag else "-df"])

    @classmethod
    def engage_for_focus(cls, state):
        if not state.get("autoDnd", True):
            return False
        if not state.get("dndActiveByFocus"):
            state["prevDndState"] = cls.is_dnd_on()
        state["dndActiveByFocus"] = True
        cls.apply_dnd(True)
        return True

    @classmethod
    def restore_pre_focus(cls, state):
        if not state.get("dndActiveByFocus"):
            return None
        prev = state.get("prevDndState")
        restore_to = bool(prev) if prev is not None else False
        cls.apply_dnd(restore_to)
        state["dndActiveByFocus"] = False
        state["prevDndState"] = None
        return restore_to


# ============================================================================
# Cairo Custom Widgets
# ============================================================================

class CarbonSplashWidget(Gtk.DrawingArea):
    """Fast 0.42s Carbon 'C' + 4 valence dots intro, self-cleaning when done."""

    def __init__(self, theme, on_finish=None):
        super().__init__()
        self.set_hexpand(True)
        self.set_vexpand(True)
        self.set_can_target(False)
        self.on_finish = on_finish
        self.start_time = None
        self.elapsed = 0.0
        self.tick_id = None
        self.is_finished = False
        self.bg_rgb = hex_to_rgb(theme["bg"], (0.07, 0.07, 0.08))
        self.accent_rgb = hex_to_rgb(theme["accent"])
        self.lit_rgb = hex_to_rgb(theme["accentLit"], (1.0, 1.0, 1.0))
        self.font_desc = Pango.FontDescription("Valley Sans Bold 42")
        self.layout = None
        self.cw = 0
        self.ch = 0
        self.set_draw_func(self._on_draw)
        self.connect("map", lambda *_: self.start())

    def start(self):
        if self.is_finished or self.tick_id is not None:
            return
        self.start_time = None
        self.elapsed = 0.0
        self.tick_id = self.add_tick_callback(self._on_tick)

    def _on_tick(self, widget, clock):
        t = clock.get_frame_time() / 1_000_000.0
        if self.start_time is None:
            self.start_time = t
        self.elapsed = t - self.start_time
        self.queue_draw()
        if self.elapsed >= 0.42:
            self.is_finished = True
            self.tick_id = None
            self.set_visible(False)
            if self.on_finish:
                self.on_finish()
            return GLib.SOURCE_REMOVE
        return GLib.SOURCE_CONTINUE

    def _on_draw(self, area, cr, w, h):
        if self.is_finished:
            return
        el = max(0.0, self.elapsed)
        cx, cy = w / 2.0, h / 2.0
        bg_a = 1.0 if el <= 0.24 else max(0.0, 1.0 - (el - 0.24) / 0.18)
        cr.set_source_rgba(*self.bg_rgb, bg_a)
        cr.paint()
        if bg_a <= 0.01:
            return
        c_a = min(1.0, el / 0.08) if el < 0.08 else max(0.0, 1.0 - (el - 0.12) / 0.16)
        if c_a > 0.01:
            if self.layout is None:
                self.layout = PangoCairo.create_layout(cr)
                self.layout.set_font_description(self.font_desc)
                self.layout.set_text("C", -1)
                _, log = self.layout.get_pixel_extents()
                self.cw, self.ch = log.width, log.height
            else:
                PangoCairo.update_layout(cr, self.layout)
            cr.set_source_rgba(*self.lit_rgb, c_a * bg_a)
            cr.move_to(cx - self.cw / 2.0, cy - self.ch / 2.0)
            PangoCairo.show_layout(cr, self.layout)

        t_trav = max(0.0, min(1.0, (el - 0.06) / 0.24))
        ease = 1.0 - pow(1.0 - t_trav, 3)
        dot_a = bg_a * (min(1.0, el / 0.08) if t_trav <= 0.7 else max(0.0, 1.0 - (t_trav - 0.7) / 0.3))
        if dot_a > 0.01:
            r0, pad = 36.0, 28.0
            pts = [
                ((cx, cy - r0), (pad, pad)),
                ((cx + r0, cy), (w - pad, pad)),
                ((cx, cy + r0), (w - pad, h - pad)),
                ((cx - r0, cy), (pad, h - pad)),
            ]
            for (sx, sy), (tx, ty) in pts:
                px = sx + (tx - sx) * ease
                py = sy + (ty - sy) * ease
                cr.set_source_rgba(*self.accent_rgb, 0.35 * dot_a)
                cr.arc(px, py, 8.0, 0, 2 * math.pi)
                cr.fill()
                cr.set_source_rgba(*self.lit_rgb, dot_a)
                cr.arc(px, py, 4.5, 0, 2 * math.pi)
                cr.fill()


class CircularTimerWidget(Gtk.DrawingArea):
    """Lightweight Cairo progress dial redrawn only on state/1Hz ticks when visible."""

    def __init__(self, theme, on_scroll_delta=None):
        super().__init__()
        self.set_size_request(252, 252)
        self.set_halign(Gtk.Align.CENTER)
        self.set_valign(Gtk.Align.CENTER)
        self.theme = theme
        self.on_scroll_delta = on_scroll_delta

        self.progress = 1.0
        self.time_str = "25:00"
        self.phase_label = "FOCUS"
        self.sub_label = "Work · Cycle 1/4"
        self.ring_rgb = hex_to_rgb(theme["accent"])
        self.fg_rgb = hex_to_rgb(theme["fg"], (0.95, 0.96, 0.98))
        self.dim_rgb = hex_to_rgb(theme["fgDim"], (0.65, 0.68, 0.75))
        self.surface_rgb = hex_to_rgb(theme["surface"], (0.14, 0.14, 0.17))
        self.is_running = False
        self.is_flow_overtime = False
        self.is_locked = False

        self.fd_time = Pango.FontDescription("JetBrains Mono Bold 34")
        self.fd_phase = Pango.FontDescription("Valley Sans Bold 9")
        self.fd_sub = Pango.FontDescription("Valley Sans Medium 9")
        self.set_draw_func(self._on_draw)

        if self.on_scroll_delta:
            scroll = Gtk.EventControllerScroll.new(Gtk.EventControllerScrollFlags.VERTICAL)
            scroll.connect("scroll", lambda _c, _dx, dy: self._handle_scroll(dy))
            self.add_controller(scroll)

    def _handle_scroll(self, dy):
        if self.on_scroll_delta:
            self.on_scroll_delta(-1 if dy < 0 else 1)
            return True
        return False

    def update_visuals(self, time_str, phase_label, sub_label, progress, ring_hex, is_running, is_flow_overtime=False, is_locked=False):
        self.time_str = time_str
        self.phase_label = phase_label
        self.sub_label = sub_label
        self.progress = max(0.0, min(1.0, float(progress)))
        self.ring_rgb = hex_to_rgb(ring_hex)
        self.is_running = bool(is_running)
        self.is_flow_overtime = bool(is_flow_overtime)
        self.is_locked = bool(is_locked)
        if self.get_visible():
            self.queue_draw()

    def _draw_centered_text(self, cr, text, desc, rgba, cx, y):
        layout = PangoCairo.create_layout(cr)
        layout.set_font_description(desc)
        layout.set_text(text, -1)
        _, log = layout.get_pixel_extents()
        cr.set_source_rgba(*rgba)
        cr.move_to(cx - log.width / 2.0, y - log.height / 2.0)
        PangoCairo.show_layout(cr, layout)

    def _on_draw(self, area, cr, width, height):
        cx = width / 2.0
        cy = height / 2.0
        radius = min(width, height) / 2.0 - 16.0
        if radius <= 10:
            return

        # Subtle dial backdrop
        sr, sg, sb = self.surface_rgb
        cr.set_source_rgba(sr, sg, sb, 0.55)
        cr.arc(cx, cy, radius + 7.0, 0, 2 * math.pi)
        cr.fill()

        # Subtle clock ticks (60 dashes)
        fr, fg, fb = self.fg_rgb
        for i in range(60):
            ang = -math.pi / 2.0 + (i / 60.0) * 2.0 * math.pi
            is_major = (i % 5 == 0)
            r_in = radius - (14.5 if is_major else 11.5)
            r_out = radius - 8.5
            cr.set_line_width(1.6 if is_major else 0.9)
            cr.set_source_rgba(fr, fg, fb, 0.22 if is_major else 0.09)
            cr.move_to(cx + r_in * math.cos(ang), cy + r_in * math.sin(ang))
            cr.line_to(cx + r_out * math.cos(ang), cy + r_out * math.sin(ang))
            cr.stroke()

        # Track circle
        cr.set_line_width(8.0)
        cr.set_line_cap(cairo.LINE_CAP_ROUND)
        cr.set_source_rgba(fr, fg, fb, 0.10)
        cr.arc(cx, cy, radius, 0, 2 * math.pi)
        cr.stroke()

        # Progress arc
        rr, rg, rb = self.ring_rgb
        start_ang = -math.pi / 2.0
        if self.is_flow_overtime:
            # Full luminous ring in flow overtime
            cr.set_line_width(11.0)
            cr.set_source_rgba(rr, rg, rb, 0.24)
            cr.arc(cx, cy, radius, 0, 2 * math.pi)
            cr.stroke()
            cr.set_line_width(7.5)
            cr.set_source_rgba(rr, rg, rb, 0.96)
            cr.arc(cx, cy, radius, 0, 2 * math.pi)
            cr.stroke()
        elif self.progress > 0.002:
            end_ang = start_ang + self.progress * 2.0 * math.pi
            # Soft outer halo
            cr.set_line_width(13.0)
            cr.set_source_rgba(rr, rg, rb, 0.16 if self.is_running else 0.08)
            cr.arc(cx, cy, radius, start_ang, end_ang)
            cr.stroke()
            # Main crisp stroke
            cr.set_line_width(7.5)
            cr.set_source_rgba(rr, rg, rb, 0.96)
            cr.arc(cx, cy, radius, start_ang, end_ang)
            cr.stroke()
            # Glowing head dot
            hx = cx + radius * math.cos(end_ang)
            hy = cy + radius * math.sin(end_ang)
            cr.set_source_rgba(1.0, 1.0, 1.0, 0.95)
            cr.arc(hx, hy, 4.2, 0, 2 * math.pi)
            cr.fill()

        # Center text readout
        phase_txt = ("🔒 " if self.is_locked else "") + self.phase_label
        self._draw_centered_text(cr, phase_txt, self.fd_phase, (rr, rg, rb, 0.96), cx, cy - 38.0)
        self._draw_centered_text(cr, self.time_str, self.fd_time, (fr, fg, fb, 1.0), cx, cy + 1.0)
        dr, dg, db = self.dim_rgb
        self._draw_centered_text(cr, self.sub_label, self.fd_sub, (dr, dg, db, 0.88), cx, cy + 40.0)


class DailyTimelineWidget(Gtk.DrawingArea):
    """Horizontal hourly timeline of focus & break blocks with hover inspection."""

    def __init__(self, theme):
        super().__init__()
        self.set_size_request(-1, 108)
        self.set_hexpand(True)
        self.theme = theme
        self.day_obj = date.today()
        self.sessions = []
        self.tag_colors = {}
        self.hit_rects = []
        self.fg_rgb = hex_to_rgb(theme["fg"], (0.92, 0.94, 0.98))
        self.dim_rgb = hex_to_rgb(theme["fgDim"], (0.62, 0.65, 0.72))
        self.fd_label = Pango.FontDescription("JetBrains Mono 8")
        self.set_has_tooltip(True)
        self.connect("query-tooltip", self._on_query_tooltip)
        self.set_draw_func(self._on_draw)

    def set_data(self, day_obj, sessions, tag_colors):
        self.day_obj = day_obj
        self.sessions = list(sessions or [])
        self.tag_colors = dict(tag_colors or {})
        self.queue_draw()

    def _on_query_tooltip(self, widget, x, y, keyboard_mode, tooltip):
        for rx, ry, rw, rh, tip in self.hit_rects:
            if rx <= x <= rx + rw and ry <= y <= ry + rh:
                tooltip.set_text(tip)
                return True
        return False

    def _on_draw(self, area, cr, w, h):
        self.hit_rects = []
        pad_l, pad_r = 16.0, 16.0
        track_w = max(40.0, w - pad_l - pad_r)
        track_y = 26.0
        track_h = 44.0

        day_start = datetime(self.day_obj.year, self.day_obj.month, self.day_obj.day, 0, 0, 0).timestamp()
        # Smart span: default 06:00-24:00 unless night work before 06:00 exists
        min_hr = 6
        for s in self.sessions:
            st = max(day_start, float(s.get("started_at", day_start)))
            hr = datetime.fromtimestamp(st).hour
            if hr < min_hr:
                min_hr = 0
                break
        span_start = day_start + min_hr * 3600.0
        span_end = day_start + 24 * 3600.0
        total_span = max(3600.0, span_end - span_start)

        fr, fg, fb = self.fg_rgb
        dr, dg, db = self.dim_rgb

        # Track groove
        cr.set_source_rgba(fr, fg, fb, 0.05)
        cr.rectangle(pad_l, track_y, track_w, track_h)
        cr.fill()

        # Hour markers
        step_h = 3 if min_hr == 0 else 2
        for hr in range(min_hr, 25, step_h):
            t_hr = day_start + hr * 3600.0
            x = pad_l + ((t_hr - span_start) / total_span) * track_w
            cr.set_line_width(1.0)
            cr.set_source_rgba(fr, fg, fb, 0.09)
            cr.move_to(x, track_y)
            cr.line_to(x, track_y + track_h + 6)
            cr.stroke()

            if hr < 24:
                lay = PangoCairo.create_layout(cr)
                lay.set_font_description(self.fd_label)
                lay.set_text(f"{hr:02d}", -1)
                _, log = lay.get_pixel_extents()
                cr.set_source_rgba(dr, dg, db, 0.78)
                cr.move_to(x - log.width / 2.0, track_y + track_h + 10)
                PangoCairo.show_layout(cr, lay)

        if not self.sessions:
            lay = PangoCairo.create_layout(cr)
            lay.set_font_description(Pango.FontDescription("Valley Sans 10"))
            lay.set_text("No logged focus blocks on this date", -1)
            _, log = lay.get_pixel_extents()
            cr.set_source_rgba(dr, dg, db, 0.65)
            cr.move_to(pad_l + (track_w - log.width) / 2.0, track_y + (track_h - log.height) / 2.0)
            PangoCairo.show_layout(cr, lay)
            return

        # Focus & break blocks
        for s in self.sessions:
            st = max(span_start, float(s["started_at"]))
            en = min(span_end, float(s["ended_at"]))
            if en <= st:
                continue
            bx = pad_l + ((st - span_start) / total_span) * track_w
            bw = max(5.0, ((en - st) / total_span) * track_w)
            by = track_y + 5.0
            bh = track_h - 10.0

            col_hex = self.tag_colors.get(s.get("tag", "Work"), self.theme["accent"])
            rr, rg, rb = hex_to_rgb(col_hex)
            is_aborted = (s.get("status") == "aborted")

            if is_aborted:
                cr.set_source_rgba(0.97, 0.46, 0.56, 0.25)
                cr.rectangle(bx, by + 4, bw, bh - 8)
                cr.fill()
                cr.set_line_width(1.2)
                cr.set_source_rgba(0.97, 0.46, 0.56, 0.85)
                cr.rectangle(bx, by + 4, bw, bh - 8)
                cr.stroke()
            else:
                cr.set_source_rgba(rr, rg, rb, 0.85)
                cr.rectangle(bx, by, bw, bh)
                cr.fill()

            t1 = datetime.fromtimestamp(float(s["started_at"])).strftime("%H:%M")
            t2 = datetime.fromtimestamp(float(s["ended_at"])).strftime("%H:%M")
            dur = store.fmt_duration_human(int(s.get("actual_sec", 0)))
            status_lbl = "Aborted" if is_aborted else "Completed"
            tip = f"{t1}–{t2} ({dur}) · {s.get('task', 'Focus')} [{s.get('tag', 'Work')}] · {status_lbl}"
            if s.get("note"):
                tip += f"\nNote: {s['note']}"
            self.hit_rects.append((bx, by, bw, bh, tip))

            # Optional break block right after
            bsec = int(s.get("break_sec") or 0)
            if bsec >= 30:
                b_start = en
                b_end = min(span_end, b_start + bsec)
                if b_end > b_start:
                    kbx = pad_l + ((b_start - span_start) / total_span) * track_w
                    kbw = max(3.0, ((b_end - b_start) / total_span) * track_w)
                    cr.set_source_rgba(0.62, 0.81, 0.42, 0.42)
                    cr.rectangle(kbx, track_y + track_h - 11.0, kbw, 6.0)
                    cr.fill()
                    self.hit_rects.append(
                        (kbx, track_y + track_h - 14.0, kbw, 12.0, f"Break · {store.fmt_duration_human(bsec)}")
                    )


class StreakHeatmapWidget(Gtk.DrawingArea):
    """Clickable 16-week daily intensity heatmap in Carbon theme accent."""

    def __init__(self, theme, on_select_day=None):
        super().__init__()
        self.set_size_request(-1, 132)
        self.set_hexpand(True)
        self.theme = theme
        self.on_select_day = on_select_day
        self.day_totals = {}
        self.selected_day = date.today()
        self.cells = []
        self.accent_rgb = hex_to_rgb(theme["accent"])
        self.fg_rgb = hex_to_rgb(theme["fg"], (0.92, 0.94, 0.98))
        self.dim_rgb = hex_to_rgb(theme["fgDim"], (0.62, 0.65, 0.72))
        self.fd_small = Pango.FontDescription("Valley Sans 8")

        self.set_has_tooltip(True)
        self.connect("query-tooltip", self._on_query_tooltip)
        click = Gtk.GestureClick.new()
        click.connect("pressed", self._on_pressed)
        self.add_controller(click)
        self.set_draw_func(self._on_draw)

    def set_data(self, day_totals, selected_day):
        self.day_totals = dict(day_totals or {})
        self.selected_day = selected_day
        self.queue_draw()

    def _on_query_tooltip(self, _w, x, y, _km, tooltip):
        for cx, cy, sz, day_obj, sec in self.cells:
            if cx <= x <= cx + sz and cy <= y <= cy + sz:
                lbl = store.fmt_duration_human(sec) if sec > 0 else "No focus logged"
                tooltip.set_text(f"{day_obj.isoformat()} ({day_obj.strftime('%a')}) · {lbl}")
                return True
        return False

    def _on_pressed(self, _g, _n, x, y):
        for cx, cy, sz, day_obj, _sec in self.cells:
            if cx <= x <= cx + sz and cy <= y <= cy + sz:
                self.selected_day = day_obj
                self.queue_draw()
                if self.on_select_day:
                    self.on_select_day(day_obj)
                break

    def _on_draw(self, _area, cr, w, h):
        self.cells = []
        today = date.today()
        weeks = 16
        # Align grid so column 15 has today's week
        end_sunday_offset = 6 - today.weekday()
        grid_end = today + timedelta(days=end_sunday_offset)
        grid_start = grid_end - timedelta(days=weeks * 7 - 1)

        pad_l = 30.0
        pad_t = 18.0
        gap = 4.0
        avail_w = max(80.0, w - pad_l - 12.0)
        avail_h = max(40.0, h - pad_t - 8.0)
        cell = max(8.0, min(14.0, min((avail_w - gap * (weeks - 1)) / weeks, (avail_h - gap * 6) / 7)))

        grid_x0 = pad_l + max(0.0, (avail_w - (weeks * cell + (weeks - 1) * gap)) / 2.0)
        ar, ag, ab = self.accent_rgb
        fr, fg, fb = self.fg_rgb
        dr, dg, db = self.dim_rgb

        # Weekday labels
        for row, lbl in ((0, "Mon"), (2, "Wed"), (4, "Fri")):
            lay = PangoCairo.create_layout(cr)
            lay.set_font_description(self.fd_small)
            lay.set_text(lbl, -1)
            cr.set_source_rgba(dr, dg, db, 0.72)
            cr.move_to(grid_x0 - 26.0, pad_t + row * (cell + gap))
            PangoCairo.show_layout(cr, lay)

        last_month = -1
        for col in range(weeks):
            col_day0 = grid_start + timedelta(days=col * 7)
            if col_day0.month != last_month and col_day0 <= today:
                last_month = col_day0.month
                lay = PangoCairo.create_layout(cr)
                lay.set_font_description(self.fd_small)
                lay.set_text(col_day0.strftime("%b"), -1)
                cr.set_source_rgba(dr, dg, db, 0.78)
                cr.move_to(grid_x0 + col * (cell + gap), 1.0)
                PangoCairo.show_layout(cr, lay)

            for row in range(7):
                d = col_day0 + timedelta(days=row)
                if d > today:
                    continue
                x = grid_x0 + col * (cell + gap)
                y = pad_t + row * (cell + gap)
                sec = int(self.day_totals.get(d.isoformat(), 0))
                if sec <= 0:
                    cr.set_source_rgba(fr, fg, fb, 0.07)
                elif sec < 1800:
                    cr.set_source_rgba(ar, ag, ab, 0.28)
                elif sec < 5400:
                    cr.set_source_rgba(ar, ag, ab, 0.52)
                elif sec < 10800:
                    cr.set_source_rgba(ar, ag, ab, 0.78)
                else:
                    cr.set_source_rgba(ar, ag, ab, 0.98)
                cr.rectangle(x, y, cell, cell)
                cr.fill()

                if d == self.selected_day:
                    cr.set_line_width(1.6)
                    cr.set_source_rgba(fr, fg, fb, 0.92)
                    cr.rectangle(x - 1, y - 1, cell + 2, cell + 2)
                    cr.stroke()

                self.cells.append((x, y, cell, d, sec))


class TagAllocationBar(Gtk.DrawingArea):
    """Compact proportional segmented bar by tag."""

    def __init__(self, theme):
        super().__init__()
        self.set_size_request(-1, 14)
        self.set_hexpand(True)
        self.theme = theme
        self.rows = []
        self.fg_rgb = hex_to_rgb(theme["fg"], (0.92, 0.94, 0.98))
        self.set_draw_func(self._on_draw)

    def set_rows(self, rows):
        self.rows = list(rows or [])
        self.queue_draw()

    def _on_draw(self, _a, cr, w, h):
        total = sum(r["total_sec"] for r in self.rows)
        if total <= 0:
            cr.set_source_rgba(*self.fg_rgb, 0.08)
            cr.rectangle(0, 2, w, h - 4)
            cr.fill()
            return
        x = 0.0
        gap = 2.0
        usable = max(10.0, w - gap * max(0, len(self.rows) - 1))
        for idx, r in enumerate(self.rows):
            seg_w = max(4.0, (r["total_sec"] / total) * usable)
            cr.set_source_rgba(*hex_to_rgb(r["color"], hex_to_rgb(self.theme["accent"])), 0.92)
            cr.rectangle(x, 2, seg_w, h - 4)
            cr.fill()
            x += seg_w + (gap if idx < len(self.rows) - 1 else 0.0)


# ============================================================================
# Floating PiP Mini Timer (Zero-Chrome Draggable Wayland Pill)
# ============================================================================

class FloatingPipWindow(Gtk.Window):
    def __init__(self, app):
        super().__init__(application=app)
        self.app_ref = app
        self.set_title("Carbon Focus Mini")
        self.set_decorated(False)
        self.set_resizable(False)
        self.add_css_class("pip-window")

        outer = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        outer.set_margin_top(8)
        outer.set_margin_bottom(8)
        outer.set_margin_start(12)
        outer.set_margin_end(10)

        # Native Wayland drag handle covering dot + text area
        handle = Gtk.WindowHandle()
        drag_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        drag_box.set_valign(Gtk.Align.CENTER)

        self.lbl_dot = Gtk.Label(label="●")
        self.lbl_dot.add_css_class("pip-dot")
        drag_box.append(self.lbl_dot)

        text_col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        text_col.set_valign(Gtk.Align.CENTER)
        self.lbl_time = Gtk.Label(label="25:00", xalign=0.0)
        self.lbl_time.add_css_class("pip-time")
        self.lbl_task = Gtk.Label(label="General Focus", xalign=0.0)
        self.lbl_task.set_max_width_chars(18)
        self.lbl_task.set_ellipsize(Pango.EllipsizeMode.END)
        self.lbl_task.add_css_class("pip-task")
        text_col.append(self.lbl_time)
        text_col.append(self.lbl_task)
        drag_box.append(text_col)
        handle.set_child(drag_box)
        outer.append(handle)

        btn_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        btn_box.set_valign(Gtk.Align.CENTER)

        self.btn_toggle = Gtk.Button(icon_name="media-playback-start-symbolic")
        self.btn_toggle.set_tooltip_text("Start / Pause")
        self.btn_toggle.add_css_class("pip-btn")
        self.btn_toggle.connect("clicked", lambda *_: self.app_ref.toggle_start_pause())
        btn_box.append(self.btn_toggle)

        self.btn_add5 = Gtk.Button(label="+5m")
        self.btn_add5.set_tooltip_text("Add 5 minutes")
        self.btn_add5.add_css_class("pip-btn")
        self.btn_add5.connect("clicked", lambda *_: self.app_ref.adjust_minutes(5))
        btn_box.append(self.btn_add5)

        btn_restore = Gtk.Button(icon_name="view-fullscreen-symbolic")
        btn_restore.set_tooltip_text("Open Carbon Focus")
        btn_restore.add_css_class("pip-btn")
        btn_restore.connect("clicked", lambda *_: self.app_ref.present_main_window())
        btn_box.append(btn_restore)

        outer.append(btn_box)
        self.set_child(outer)
        self.connect("close-request", self._on_close_req)

    def _on_close_req(self, *_args):
        self.set_visible(False)
        if self.app_ref.state.get("running"):
            self.app_ref.present_main_window()
        else:
            self.app_ref.shutdown_clean()
        return True

    def update_ui(self, time_str, task_text, tag_text, is_running, is_flow_overtime, phase, lock_in):
        self.lbl_time.set_text(time_str)
        self.lbl_task.set_text(f"{task_text} · #{tag_text}")
        is_brk = phase in ("short_break", "long_break")
        self.btn_toggle.set_icon_name(
            "media-playback-pause-symbolic" if is_running else "media-playback-start-symbolic"
        )
        locked = bool(lock_in and is_running and not is_brk)
        self.btn_toggle.set_sensitive(not locked)
        if is_flow_overtime:
            self.lbl_dot.set_markup("<span foreground='#e0af68'>●</span>")
        elif is_brk:
            self.lbl_dot.set_markup("<span foreground='#9ece6a'>●</span>")
        elif is_running:
            self.lbl_dot.set_markup("<span foreground='#7dcfff'>●</span>")
        else:
            self.lbl_dot.set_markup("<span foreground='#787c99'>●</span>")


# ============================================================================
# Main Window
# ============================================================================

class FocusMainWindow(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app)
        self.app_ref = app
        self.theme = app.theme
        self.db = app.db

        self.set_title("Carbon Focus")
        self.set_default_size(780, 690)

        self.tag_buttons = {}
        self.suggestion_buttons = []
        self.hold_timer_id = None
        self.hold_start_mono = 0.0
        self.abort_dialog = None
        self.selected_analytics_date = date.today()
        self.last_logged_session_id = None
        self.pending_afk_sec = 0
        self.guard_dismissed_window = ""
        self._suppress_entry_change = False

        # Keyboard shortcuts
        key_ctrl = Gtk.EventControllerKey.new()
        key_ctrl.connect("key-pressed", self._on_key_pressed)
        self.add_controller(key_ctrl)

        self._build_ui()
        self.connect("close-request", self._on_close_request)

    def _on_key_pressed(self, _ctrl, keyval, _keycode, state):
        focus = self.get_focus()
        in_text = isinstance(focus, (Gtk.Text, Gtk.Entry, Gtk.SearchEntry))
        ctrl = bool(state & Gdk.ModifierType.CONTROL_MASK)

        if ctrl and keyval == Gdk.KEY_f:
            self.stack.set_visible_child_name("focus")
            self.entry_intent.grab_focus()
            return True
        if ctrl and keyval == Gdk.KEY_m:
            self.app_ref.show_pip_only()
            return True
        if ctrl and keyval in (Gdk.KEY_1, Gdk.KEY_2, Gdk.KEY_3):
            tabs = {Gdk.KEY_1: "focus", Gdk.KEY_2: "analytics", Gdk.KEY_3: "rules"}
            self.stack.set_visible_child_name(tabs[keyval])
            return True
        if keyval == Gdk.KEY_Escape and in_text:
            self.set_focus(None)
            self.suggestion_revealer.set_reveal_child(False)
            return True
        if keyval == Gdk.KEY_space and not in_text and self.stack.get_visible_child_name() == "focus":
            self.app_ref.toggle_start_pause()
            return True
        return False

    def _on_close_request(self, *_args):
        if self.app_ref.state.get("running"):
            self.app_ref.show_pip_only()
            return True
        self.app_ref.prepare_exit(destroy_windows=False)
        return False

    # ------------------------------------------------------------------ UI Build

    def _build_ui(self):
        toolbar = Adw.ToolbarView()
        header = Adw.HeaderBar()

        # Left status pill
        title_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.hdr_dot = Gtk.Label(label="●")
        self.hdr_dot.add_css_class("accent-dot")
        hdr_title = Gtk.Label(label="Carbon Focus")
        hdr_title.add_css_class("hdr-title")
        title_box.append(self.hdr_dot)
        title_box.append(hdr_title)
        header.pack_start(title_box)

        # Center stack switcher
        self.stack = Adw.ViewStack()
        self.stack.connect("notify::visible-child-name", self._on_tab_changed)
        switcher = Adw.ViewSwitcher()
        switcher.set_stack(self.stack)
        switcher.set_policy(Adw.ViewSwitcherPolicy.WIDE)
        header.set_title_widget(switcher)

        # Right DND Shield pill + PiP button
        self.lbl_dnd_pill = Gtk.Label(label="DND Off")
        self.lbl_dnd_pill.add_css_class("dnd-pill")
        self.lbl_dnd_pill.set_valign(Gtk.Align.CENTER)
        header.pack_end(self.lbl_dnd_pill)

        btn_pip = Gtk.Button(icon_name="view-restore-symbolic")
        btn_pip.set_tooltip_text("Float Mini PiP (Ctrl+M)")
        btn_pip.add_css_class("flat")
        btn_pip.connect("clicked", lambda *_: self.app_ref.show_pip_only())
        header.pack_end(btn_pip)

        toolbar.add_top_bar(header)

        # Build Focus tab immediately; lazy-build Analytics & Rules on first visit
        self.analytics_host = Adw.Bin()
        self.rules_host = Adw.Bin()
        self.stack.add_titled_with_icon(self._build_focus_tab(), "focus", "Focus", "alarm-symbolic")
        self.stack.add_titled_with_icon(self.analytics_host, "analytics", "Analytics", "view-list-symbolic")
        self.stack.add_titled_with_icon(self.rules_host, "rules", "Guard & Rules", "preferences-system-symbolic")

        toolbar.set_content(self.stack)
        self.set_content(toolbar)

    def _ensure_analytics_built(self):
        if self.analytics_host.get_child() is None:
            self.analytics_host.set_child(self._build_analytics_tab())

    def _ensure_rules_built(self):
        if self.rules_host.get_child() is None:
            self.rules_host.set_child(self._build_rules_tab())

    def _on_tab_changed(self, stack, _pspec):
        name = stack.get_visible_child_name()
        if name == "analytics":
            self._ensure_analytics_built()
            self.refresh_analytics()
        elif name == "rules":
            self._ensure_rules_built()
            self.refresh_rules_tab()
        elif name == "focus":
            self.app_ref.refresh_all_views()

    # ------------------------------------------------------------------ Tab 1: Focus

    def _build_focus_tab(self):
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)

        root_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        root_box.set_margin_top(14)
        root_box.set_margin_bottom(18)
        root_box.set_margin_start(18)
        root_box.set_margin_end(18)
        scroll.set_child(root_box)

        # --- Banners Stack (Recovery / AFK / Guard / Quick Note / Digest) ---
        self.banner_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        root_box.append(self.banner_box)

        # 1. Crash recovery banner
        self.banner_recovery = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        self.banner_recovery.add_css_class("alert-card")
        self.lbl_recovery = Gtk.Label(label="", xalign=0.0, hexpand=True, wrap=True)
        btn_rec_resume = Gtk.Button(label="Resume")
        btn_rec_resume.add_css_class("suggested-action")
        btn_rec_resume.connect("clicked", lambda *_: self.app_ref.resolve_crash_recovery("resume"))
        btn_rec_log = Gtk.Button(label="Log Done")
        btn_rec_log.connect("clicked", lambda *_: self.app_ref.resolve_crash_recovery("log"))
        btn_rec_drop = Gtk.Button(label="Discard")
        btn_rec_drop.connect("clicked", lambda *_: self.app_ref.resolve_crash_recovery("discard"))
        for w in (self.lbl_recovery, btn_rec_resume, btn_rec_log, btn_rec_drop):
            self.banner_recovery.append(w)
        self.banner_recovery.set_visible(False)
        self.banner_box.append(self.banner_recovery)

        # 2. AFK / Sleep exclusion banner
        self.banner_afk = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        self.banner_afk.add_css_class("warn-card")
        self.lbl_afk = Gtk.Label(label="", xalign=0.0, hexpand=True, wrap=True)
        btn_afk_excl = Gtk.Button(label="Exclude Idle")
        btn_afk_excl.add_css_class("suggested-action")
        btn_afk_excl.connect("clicked", lambda *_: self.app_ref.resolve_afk(True))
        btn_afk_keep = Gtk.Button(label="Keep All")
        btn_afk_keep.connect("clicked", lambda *_: self.app_ref.resolve_afk(False))
        for w in (self.lbl_afk, btn_afk_excl, btn_afk_keep):
            self.banner_afk.append(w)
        self.banner_afk.set_visible(False)
        self.banner_box.append(self.banner_afk)

        # 3. Distraction Guard Nudge Banner
        self.banner_guard = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        self.banner_guard.add_css_class("warn-card")
        self.lbl_guard = Gtk.Label(label="", xalign=0.0, hexpand=True, wrap=True)
        btn_guard_dismiss = Gtk.Button(label="Dismiss")
        btn_guard_dismiss.connect("clicked", lambda *_: self._dismiss_guard_banner())
        self.banner_guard.append(self.lbl_guard)
        self.banner_guard.append(btn_guard_dismiss)
        self.banner_guard.set_visible(False)
        self.banner_box.append(self.banner_guard)

        # 4. Quick Outcome Note Banner (after session ends)
        self.banner_note = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.banner_note.add_css_class("glass-card")
        note_top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.lbl_note_prompt = Gtk.Label(label="What got finished?", xalign=0.0, hexpand=True)
        self.lbl_note_prompt.add_css_class("section-title")
        btn_note_close = Gtk.Button(icon_name="window-close-symbolic")
        btn_note_close.add_css_class("flat")
        btn_note_close.connect("clicked", lambda *_: self.banner_note.set_visible(False))
        note_top.append(self.lbl_note_prompt)
        note_top.append(btn_note_close)
        note_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.entry_outcome_note = Gtk.Entry(placeholder_text="Optional 1-line outcome note (Enter to save)...")
        self.entry_outcome_note.set_hexpand(True)
        self.entry_outcome_note.connect("activate", lambda *_: self._save_outcome_note())
        btn_save_note = Gtk.Button(label="Save Note")
        btn_save_note.add_css_class("suggested-action")
        btn_save_note.connect("clicked", lambda *_: self._save_outcome_note())
        note_row.append(self.entry_outcome_note)
        note_row.append(btn_save_note)
        self.banner_note.append(note_top)
        self.banner_note.append(note_row)
        self.banner_note.set_visible(False)
        self.banner_box.append(self.banner_note)

        # 5. Held Notification Digest Card (shown only after break starts if suppressed notifs arrived)
        self.banner_digest = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.banner_digest.add_css_class("glass-card")
        self.expander_digest = Gtk.Expander(label="Notification Digest")
        self.digest_list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.digest_list_box.set_margin_top(6)
        self.expander_digest.set_child(self.digest_list_box)
        dig_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.expander_digest.set_hexpand(True)
        btn_clear_digest = Gtk.Button(label="Clear")
        btn_clear_digest.add_css_class("flat")
        btn_clear_digest.connect("clicked", lambda *_: self._clear_digest_banner())
        dig_hdr.append(self.expander_digest)
        dig_hdr.append(btn_clear_digest)
        self.banner_digest.append(dig_hdr)
        self.banner_digest.set_visible(False)
        self.banner_box.append(self.banner_digest)

        # --- Mode Bar + Today KPI Strip ---
        top_strip = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        mode_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        mode_box.add_css_class("segmented-box")
        self.mode_buttons = {}
        for key, lbl in (("pomodoro", "Pomodoro"), ("flow", "Flow"), ("stopwatch", "Stopwatch")):
            b = Gtk.ToggleButton(label=lbl)
            b.add_css_class("seg-btn")
            b.connect("clicked", self._on_mode_clicked, key)
            mode_box.append(b)
            self.mode_buttons[key] = b
        top_strip.append(mode_box)

        spacer = Gtk.Box(hexpand=True)
        top_strip.append(spacer)

        self.lbl_today_pill = Gtk.Label(label="Today 0/8 · 0m · 🔥 0d")
        self.lbl_today_pill.add_css_class("stat-pill")
        top_strip.append(self.lbl_today_pill)
        root_box.append(top_strip)

        # --- Intention + Tag Selector Card ---
        intent_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        intent_card.add_css_class("glass-card")

        intent_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.entry_intent = Gtk.Entry(placeholder_text="What are you working on? (Ctrl+F)")
        self.entry_intent.set_hexpand(True)
        self.entry_intent.add_css_class("intent-entry")
        self.entry_intent.connect("changed", self._on_intent_changed)
        self.entry_intent.connect("activate", lambda *_: self._on_intent_activate())
        intent_row.append(self.entry_intent)

        focus_ctrl = Gtk.EventControllerFocus.new()
        focus_ctrl.connect("enter", lambda *_: self._update_suggestions(True))
        self.entry_intent.add_controller(focus_ctrl)
        intent_card.append(intent_row)

        # Lightweight inline recent-task suggestion strip (no deprecated EntryCompletion)
        self.suggestion_revealer = Gtk.Revealer()
        self.suggestion_revealer.set_transition_type(Gtk.RevealerTransitionType.SLIDE_DOWN)
        self.suggestion_flow = Gtk.FlowBox()
        self.suggestion_flow.set_selection_mode(Gtk.SelectionMode.NONE)
        self.suggestion_flow.set_max_children_per_line(4)
        self.suggestion_flow.set_row_spacing(4)
        self.suggestion_flow.set_column_spacing(6)
        self.suggestion_revealer.set_child(self.suggestion_flow)
        intent_card.append(self.suggestion_revealer)

        # Project/Category Tag Pills
        tag_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.tags_flow = Gtk.FlowBox()
        self.tags_flow.set_selection_mode(Gtk.SelectionMode.NONE)
        self.tags_flow.set_hexpand(True)
        self.tags_flow.set_row_spacing(6)
        self.tags_flow.set_column_spacing(6)
        tag_row.append(self.tags_flow)
        intent_card.append(tag_row)
        self.rebuild_tag_pills()

        root_box.append(intent_card)

        # --- Core Timer Dial + Controls Card ---
        timer_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        timer_card.add_css_class("glass-card")

        self.dial = CircularTimerWidget(self.theme, on_scroll_delta=self.app_ref.adjust_minutes)
        timer_card.append(self.dial)

        # Flow / Status Hint Line
        self.lbl_flow_hint = Gtk.Label(label="")
        self.lbl_flow_hint.add_css_class("flow-hint")
        self.lbl_flow_hint.set_visible(False)
        timer_card.append(self.lbl_flow_hint)

        # Quick Presets Row
        self.preset_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.preset_box.set_halign(Gtk.Align.CENTER)
        self.preset_buttons = {}
        for label, w_m, b_m, l_m in (
            ("25 / 5", 25, 5, 15),
            ("50 / 10", 50, 10, 20),
            ("90 / 20", 90, 20, 30),
        ):
            pb = Gtk.Button(label=label)
            pb.add_css_class("chip-btn")
            pb.connect("clicked", lambda _b, wm=w_m, bm=b_m, lm=l_m: self.app_ref.apply_preset(wm, bm, lm))
            self.preset_box.append(pb)
            self.preset_buttons[(w_m, b_m)] = pb
        btn_custom_pre = Gtk.Button(label="Custom…")
        btn_custom_pre.add_css_class("chip-btn")
        btn_custom_pre.connect("clicked", lambda *_: self.stack.set_visible_child_name("rules"))
        self.preset_box.append(btn_custom_pre)
        timer_card.append(self.preset_box)

        # Primary Controls Row
        ctrl_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        ctrl_row.set_halign(Gtk.Align.CENTER)

        self.btn_main_action = Gtk.Button(label="Start Focus")
        self.btn_main_action.add_css_class("primary-pill")
        self.btn_main_action.connect("clicked", lambda *_: self.app_ref.toggle_start_pause())
        ctrl_row.append(self.btn_main_action)

        self.btn_flow_finish = Gtk.Button(label="Finish & Break")
        self.btn_flow_finish.add_css_class("emerald-pill")
        self.btn_flow_finish.connect("clicked", lambda *_: self.app_ref.finish_flow_or_stopwatch())
        self.btn_flow_finish.set_visible(False)
        ctrl_row.append(self.btn_flow_finish)

        self.btn_add5 = Gtk.Button(label="+5m")
        self.btn_add5.add_css_class("action-pill")
        self.btn_add5.connect("clicked", lambda *_: self.app_ref.adjust_minutes(5))
        ctrl_row.append(self.btn_add5)

        self.btn_skip = Gtk.Button(label="Skip")
        self.btn_skip.add_css_class("action-pill")
        self.btn_skip.connect("clicked", lambda *_: self.app_ref.skip_phase())
        ctrl_row.append(self.btn_skip)

        self.btn_reset = Gtk.Button(label="Reset")
        self.btn_reset.add_css_class("action-pill")
        self.btn_reset.connect("clicked", lambda *_: self.app_ref.reset_phase())
        ctrl_row.append(self.btn_reset)
        timer_card.append(ctrl_row)

        # Lock-In Hold-to-Abort Button (shown only during locked active work)
        self.hold_abort_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.hold_abort_box.set_halign(Gtk.Align.CENTER)
        self.btn_hold_abort = Gtk.Button(label="Hold 1.5s to Abort Session")
        self.btn_hold_abort.add_css_class("danger-pill")
        self.pb_hold_abort = Gtk.ProgressBar()
        self.pb_hold_abort.set_size_request(210, 4)
        self.pb_hold_abort.set_fraction(0.0)
        self.hold_abort_box.append(self.btn_hold_abort)
        self.hold_abort_box.append(self.pb_hold_abort)
        self.hold_abort_box.set_visible(False)

        press = Gtk.GestureClick.new()
        press.connect("pressed", self._on_hold_abort_press)
        press.connect("released", self._on_hold_abort_cancel)
        press.connect("stopped", self._on_hold_abort_cancel)
        self.btn_hold_abort.add_controller(press)
        motion = Gtk.EventControllerMotion.new()
        motion.connect("leave", lambda *_: self._on_hold_abort_cancel())
        self.btn_hold_abort.add_controller(motion)
        timer_card.append(self.hold_abort_box)

        # Inline Session Switches (Soft End / Lock-In / Auto Break / Auto Focus)
        sw_wrap = Gtk.FlowBox()
        sw_wrap.set_selection_mode(Gtk.SelectionMode.NONE)
        sw_wrap.set_max_children_per_line(4)
        sw_wrap.set_row_spacing(6)
        sw_wrap.set_column_spacing(10)
        sw_wrap.set_halign(Gtk.Align.CENTER)

        self.sw_soft_end = self._make_inline_switch("Soft End (+Flow)", "softEndEnabled", "Allow focus to continue past 00:00 with proportional break")
        self.sw_lock_in = self._make_inline_switch("Lock-In", "lockIn", "Disable pause/skip during focus; require 1.5s hold to abort")
        self.sw_auto_brk = self._make_inline_switch("Auto Break", "autoStartBreak", "Automatically start break countdown when focus ends")
        self.sw_auto_foc = self._make_inline_switch("Auto Focus", "autoStartFocus", "Automatically start next focus block when break ends")
        for w, sw in (self.sw_soft_end, self.sw_lock_in, self.sw_auto_brk, self.sw_auto_foc):
            sw_wrap.append(w)
        timer_card.append(sw_wrap)

        root_box.append(timer_card)

        # --- Synced Tasks Queue (carbon-todos.json) ---
        todo_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        todo_card.add_css_class("glass-card")

        todo_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        lbl_th = Gtk.Label(label="Focus Queue (Synced with Carbon Shell)", xalign=0.0, hexpand=True)
        lbl_th.add_css_class("section-title")
        btn_clr_done = Gtk.Button(label="Clear Done")
        btn_clr_done.add_css_class("flat")
        btn_clr_done.connect("clicked", lambda *_: self.app_ref.clear_done_todos())
        todo_hdr.append(lbl_th)
        todo_hdr.append(btn_clr_done)
        todo_card.append(todo_hdr)

        add_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.entry_todo = Gtk.Entry(placeholder_text="Queue next task + Enter…")
        self.entry_todo.set_hexpand(True)
        self.entry_todo.connect("activate", lambda *_: self._add_todo_clicked())
        btn_add_todo = Gtk.Button(label="Queue")
        btn_add_todo.add_css_class("action-pill")
        btn_add_todo.connect("clicked", lambda *_: self._add_todo_clicked())
        add_row.append(self.entry_todo)
        add_row.append(btn_add_todo)
        todo_card.append(add_row)

        self.todo_list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        todo_card.append(self.todo_list_box)
        root_box.append(todo_card)

        return scroll

    def _make_inline_switch(self, label_text, state_key, tip):
        box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        box.set_tooltip_text(tip)
        lbl = Gtk.Label(label=label_text)
        lbl.add_css_class("muted-lbl")
        sw = Gtk.Switch()
        sw.set_valign(Gtk.Align.CENTER)
        sw.connect("state-set", lambda _s, val, k=state_key: self._on_switch_toggled(k, bool(val)))
        box.append(lbl)
        box.append(sw)
        return box, sw

    def _on_switch_toggled(self, key, val):
        if self.app_ref._syncing_ui:
            return False
        if self.app_ref.state.get(key) != val:
            self.app_ref.state[key] = val
            self.app_ref.persist_state()
            self.app_ref.refresh_all_views()
        return False

    def _on_mode_clicked(self, btn, mode_key):
        if self.app_ref._syncing_ui:
            return
        if not btn.get_active():
            if self.app_ref.state["mode"] == mode_key:
                btn.set_active(True)
            return
        if self.app_ref.state["mode"] != mode_key:
            self.app_ref.switch_mode(mode_key)

    def _on_intent_changed(self, entry):
        if self._suppress_entry_change:
            return
        txt = entry.get_text().strip()
        self.app_ref.state["activeTask"] = txt or "General Focus"
        self.app_ref.persist_state_debounced()
        self._update_suggestions(bool(entry.has_focus()))

    def _on_intent_activate(self):
        self.suggestion_revealer.set_reveal_child(False)
        self.set_focus(None)
        if not self.app_ref.state.get("running"):
            self.app_ref.toggle_start_pause()

    def _update_suggestions(self, show):
        if not show:
            self.suggestion_revealer.set_reveal_child(False)
            return
        query = self.entry_intent.get_text().strip().lower()
        recent = self.db.recent_distinct_tasks(limit=30)
        matches = []
        for task, tag in recent:
            if not query or query in task.lower():
                if task != self.entry_intent.get_text().strip():
                    matches.append((task, tag))
            if len(matches) >= 6:
                break

        child = self.suggestion_flow.get_first_child()
        while child:
            nxt = child.get_next_sibling()
            self.suggestion_flow.remove(child)
            child = nxt

        if not matches:
            self.suggestion_revealer.set_reveal_child(False)
            return

        for task, tag in matches:
            b = Gtk.Button(label=f"{task} · #{tag}")
            b.add_css_class("chip-btn")
            b.connect("clicked", lambda _b, t=task, tg=tag: self._pick_suggestion(t, tg))
            self.suggestion_flow.append(b)
        self.suggestion_revealer.set_reveal_child(True)

    def _pick_suggestion(self, task, tag):
        self._suppress_entry_change = True
        self.entry_intent.set_text(task)
        self._suppress_entry_change = False
        self.app_ref.set_task_and_tag(task, tag)
        self.suggestion_revealer.set_reveal_child(False)

    def rebuild_tag_pills(self):
        child = self.tags_flow.get_first_child()
        while child:
            nxt = child.get_next_sibling()
            self.tags_flow.remove(child)
            child = nxt
        self.tag_buttons.clear()

        cur_tag = self.app_ref.state.get("activeTag", "Work")
        for name, color in self.db.list_tags():
            btn = Gtk.ToggleButton()
            btn.add_css_class("tag-pill")
            box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=5)
            dot = Gtk.Label(label="●")
            dot.set_markup(f"<span foreground='{GLib.markup_escape_text(color)}'>●</span>")
            lbl = Gtk.Label(label=name)
            box.append(dot)
            box.append(lbl)
            btn.set_child(box)
            btn.set_active(name == cur_tag)
            btn.connect("clicked", self._on_tag_pill_clicked, name)
            self.tags_flow.append(btn)
            self.tag_buttons[name] = btn

        plus_btn = Gtk.Button(label="+ Tag")
        plus_btn.add_css_class("chip-btn")
        plus_btn.connect("clicked", lambda *_: self.stack.set_visible_child_name("rules"))
        self.tags_flow.append(plus_btn)

    def _on_tag_pill_clicked(self, btn, name):
        if self.app_ref._syncing_ui:
            return
        self.app_ref.set_tag(name)

    def _add_todo_clicked(self):
        txt = self.entry_todo.get_text().strip()
        if not txt:
            return
        self.entry_todo.set_text("")
        self.app_ref.add_todo(txt, self.app_ref.state.get("activeTag", "Work"))

    def rebuild_todo_list(self, todos):
        child = self.todo_list_box.get_first_child()
        while child:
            nxt = child.get_next_sibling()
            self.todo_list_box.remove(child)
            child = nxt

        if not todos:
            empty = Gtk.Label(label="Queue is empty — add tasks above to queue rapid focus sprints.", xalign=0.0)
            empty.add_css_class("muted-lbl")
            self.todo_list_box.append(empty)
            return

        tag_colors = self.db.tag_color_map()
        active_task = self.app_ref.state.get("activeTask", "")
        for item in todos:
            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            row.add_css_class("todo-row")
            if item.get("text") == active_task:
                row.add_css_class("todo-row-active")

            chk = Gtk.CheckButton()
            chk.set_active(bool(item.get("done")))
            chk.connect("toggled", lambda c, tid=item["id"]: self.app_ref.toggle_todo_done(tid, c.get_active()))
            row.append(chk)

            lbl = Gtk.Label(label=item.get("text", ""), xalign=0.0, hexpand=True)
            lbl.set_ellipsize(Pango.EllipsizeMode.END)
            if item.get("done"):
                lbl.add_css_class("todo-done")
            row.append(lbl)

            tg = item.get("tag", "Work")
            col = tag_colors.get(tg, self.theme["accent"])
            tg_lbl = Gtk.Label()
            tg_lbl.set_markup(f"<span foreground='{GLib.markup_escape_text(col)}'>#{GLib.markup_escape_text(tg)}</span>")
            tg_lbl.add_css_class("muted-lbl")
            row.append(tg_lbl)

            btn_focus = Gtk.Button(label="Focus")
            btn_focus.add_css_class("chip-btn")
            btn_focus.connect("clicked", lambda _b, it=item: self._focus_todo_item(it))
            row.append(btn_focus)

            btn_del = Gtk.Button(icon_name="user-trash-symbolic")
            btn_del.add_css_class("flat")
            btn_del.connect("clicked", lambda _b, tid=item["id"]: self.app_ref.delete_todo(tid))
            row.append(btn_del)

            self.todo_list_box.append(row)

    def _focus_todo_item(self, item):
        self._suppress_entry_change = True
        self.entry_intent.set_text(item.get("text", ""))
        self._suppress_entry_change = False
        self.app_ref.set_task_and_tag(item.get("text", "General Focus"), item.get("tag", "Work"))

    # --- Lock-In 1.5s Hold-to-Abort ---

    def _on_hold_abort_press(self, *_args):
        self._on_hold_abort_cancel()
        self.hold_start_mono = time.monotonic()
        self.hold_timer_id = GLib.timeout_add(40, self._on_hold_tick)

    def _on_hold_tick(self):
        elapsed = time.monotonic() - self.hold_start_mono
        frac = min(1.0, elapsed / 1.5)
        self.pb_hold_abort.set_fraction(frac)
        if frac >= 1.0:
            self.hold_timer_id = None
            self.pb_hold_abort.set_fraction(0.0)
            self._open_abort_reason_dialog()
            return GLib.SOURCE_REMOVE
        return GLib.SOURCE_CONTINUE

    def _on_hold_abort_cancel(self, *_args):
        if self.hold_timer_id is not None:
            GLib.source_remove(self.hold_timer_id)
            self.hold_timer_id = None
        self.pb_hold_abort.set_fraction(0.0)

    def _open_abort_reason_dialog(self):
        if self.abort_dialog is not None:
            self.abort_dialog.present()
            return
        win = Adw.Window(transient_for=self, modal=True, title="Abort Locked Focus Session")
        win.set_default_size(400, 260)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_margin_top(18)
        box.set_margin_bottom(18)
        box.set_margin_start(18)
        box.set_margin_end(18)

        lbl = Gtk.Label(label="Ending early logs this block as Aborted in Work History.\nChoose or type a quick reason:", xalign=0.0, wrap=True)
        box.append(lbl)

        entry_reason = Gtk.Entry(placeholder_text="Custom reason (optional)…")
        flow = Gtk.FlowBox()
        flow.set_selection_mode(Gtk.SelectionMode.NONE)
        flow.set_row_spacing(6)
        flow.set_column_spacing(6)
        for reason in ("Meeting", "Urgent interruption", "Lost focus", "Done early"):
            b = Gtk.Button(label=reason)
            b.add_css_class("chip-btn")
            b.connect("clicked", lambda _b, r=reason: entry_reason.set_text(r))
            flow.append(b)
        box.append(flow)
        box.append(entry_reason)

        act_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        act_row.set_halign(Gtk.Align.END)
        btn_keep = Gtk.Button(label="Keep Focusing")
        btn_keep.connect("clicked", lambda *_: win.close())
        btn_abort = Gtk.Button(label="Log Aborted & Stop")
        btn_abort.add_css_class("destructive-action")

        def do_confirm(*_a):
            reason = entry_reason.get_text().strip() or "Interrupted"
            win.close()
            self.app_ref.confirm_abort_session(reason)

        btn_abort.connect("clicked", do_confirm)
        act_row.append(btn_keep)
        act_row.append(btn_abort)
        box.append(act_row)

        win.set_content(box)
        win.connect("close-request", lambda *_: setattr(self, "abort_dialog", None) or False)
        self.abort_dialog = win
        win.present()

    # --- Post-Session Banners ---

    def show_outcome_note_banner(self, sess_id, task_name):
        self.last_logged_session_id = sess_id
        self.lbl_note_prompt.set_text(f"What got finished in '{task_name}'?")
        self.entry_outcome_note.set_text("")
        self.banner_note.set_visible(True)

    def _save_outcome_note(self):
        txt = self.entry_outcome_note.get_text().strip()
        if self.last_logged_session_id and txt:
            self.db.update_session_note(self.last_logged_session_id, txt)
            if self.stack.get_visible_child_name() == "analytics":
                self.refresh_analytics()
        self.banner_note.set_visible(False)

    def show_digest_banner(self, entries):
        child = self.digest_list_box.get_first_child()
        while child:
            nxt = child.get_next_sibling()
            self.digest_list_box.remove(child)
            child = nxt
        if not entries:
            self.banner_digest.set_visible(False)
            return
        self.expander_digest.set_label(f"{len(entries)} notification{'s' if len(entries) != 1 else ''} held silently during focus")
        for item in entries[:25]:
            ts_ms = int(item.get("ts", 0) or 0)
            t_str = datetime.fromtimestamp(ts_ms / 1000.0).strftime("%H:%M") if ts_ms else "--:--"
            app_name = item.get("app", "App")
            summary = item.get("summary", "")
            body = item.get("body", "")
            line = f"[{t_str}] {app_name}: {summary}" + (f" — {body}" if body else "")
            lbl = Gtk.Label(label=line, xalign=0.0, wrap=True)
            lbl.add_css_class("digest-row")
            self.digest_list_box.append(lbl)
        self.expander_digest.set_expanded(False)
        self.banner_digest.set_visible(True)

    def _clear_digest_banner(self):
        store.clear_notif_digest()
        self.banner_digest.set_visible(False)

    def show_guard_nudge(self, app_title):
        if app_title == self.guard_dismissed_window:
            return
        self.lbl_guard.set_text(f"Distraction Guard: active window '{app_title}' matches focus guard rules.")
        self.banner_guard.set_visible(True)

    def _dismiss_guard_banner(self):
        self.guard_dismissed_window = self.app_ref.last_flagged_guard_title
        self.banner_guard.set_visible(False)

    # ------------------------------------------------------------------ Tab 2: Analytics

    def _build_analytics_tab(self):
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_margin_top(14)
        box.set_margin_bottom(18)
        box.set_margin_start(18)
        box.set_margin_end(18)
        scroll.set_child(box)

        # KPI Cards Grid
        kpi_grid = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        kpi_grid.set_homogeneous(True)
        self.kpi_cards = {}
        for key, title in (
            ("today", "Today"),
            ("week", "This Week"),
            ("avg", "Avg Block"),
            ("ratio", "Completion"),
            ("streak", "Streak"),
        ):
            card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
            card.add_css_class("kpi-card")
            t_lbl = Gtk.Label(label=title, xalign=0.0)
            t_lbl.add_css_class("muted-lbl")
            v_lbl = Gtk.Label(label="--", xalign=0.0)
            v_lbl.add_css_class("kpi-val")
            s_lbl = Gtk.Label(label="", xalign=0.0)
            s_lbl.add_css_class("muted-lbl")
            card.append(t_lbl)
            card.append(v_lbl)
            card.append(s_lbl)
            kpi_grid.append(card)
            self.kpi_cards[key] = (v_lbl, s_lbl)
        box.append(kpi_grid)

        # Timeline Card + Date Navigation + Export Buttons
        tl_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        tl_card.add_css_class("glass-card")
        tl_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        lbl_tl = Gtk.Label(label="Daily Timeline", xalign=0.0, hexpand=True)
        lbl_tl.add_css_class("section-title")

        btn_prev = Gtk.Button(icon_name="go-previous-symbolic")
        btn_prev.add_css_class("flat")
        btn_prev.connect("clicked", lambda *_: self._shift_analytics_day(-1))
        self.lbl_day_title = Gtk.Label(label=date.today().isoformat())
        self.lbl_day_title.add_css_class("stat-pill")
        btn_next = Gtk.Button(icon_name="go-next-symbolic")
        btn_next.add_css_class("flat")
        btn_next.connect("clicked", lambda *_: self._shift_analytics_day(1))
        btn_today = Gtk.Button(label="Today")
        btn_today.add_css_class("chip-btn")
        btn_today.connect("clicked", lambda *_: self._set_analytics_day(date.today()))

        for w in (lbl_tl, btn_prev, self.lbl_day_title, btn_next, btn_today):
            tl_hdr.append(w)
        tl_card.append(tl_hdr)

        self.timeline_widget = DailyTimelineWidget(self.theme)
        tl_card.append(self.timeline_widget)
        box.append(tl_card)

        # 16-Week Streak Heatmap
        hm_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        hm_card.add_css_class("glass-card")
        hm_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        lbl_hm = Gtk.Label(label="16-Week Focus Consistency (Click a day to inspect)", xalign=0.0, hexpand=True)
        lbl_hm.add_css_class("section-title")
        hm_hdr.append(lbl_hm)
        hm_card.append(hm_hdr)
        self.heatmap_widget = StreakHeatmapWidget(self.theme, on_select_day=self._set_analytics_day)
        hm_card.append(self.heatmap_widget)
        box.append(hm_card)

        # Tag Breakdown Card
        tb_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        tb_card.add_css_class("glass-card")
        lbl_tb = Gtk.Label(label="Tag Breakdown & Quality (Last 30 Days)", xalign=0.0)
        lbl_tb.add_css_class("section-title")
        tb_card.append(lbl_tb)
        self.tag_bar_widget = TagAllocationBar(self.theme)
        tb_card.append(self.tag_bar_widget)
        self.tag_rows_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        tb_card.append(self.tag_rows_box)
        box.append(tb_card)

        # Work History Log + Search + Filter + Export
        log_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        log_card.add_css_class("glass-card")
        log_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        lbl_log = Gtk.Label(label="Work History Log", xalign=0.0, hexpand=True)
        lbl_log.add_css_class("section-title")
        btn_exp_md = Gtk.Button(label="Export .md")
        btn_exp_md.add_css_class("chip-btn")
        btn_exp_md.connect("clicked", lambda *_: self._do_export("md"))
        btn_exp_csv = Gtk.Button(label="Export .csv")
        btn_exp_csv.add_css_class("chip-btn")
        btn_exp_csv.connect("clicked", lambda *_: self._do_export("csv"))
        for w in (lbl_log, btn_exp_md, btn_exp_csv):
            log_hdr.append(w)
        log_card.append(log_hdr)

        self.lbl_export_status = Gtk.Label(label="", xalign=0.0, wrap=True)
        self.lbl_export_status.add_css_class("muted-lbl")
        self.lbl_export_status.set_visible(False)
        log_card.append(self.lbl_export_status)

        filter_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.search_history = Gtk.SearchEntry(placeholder_text="Search tasks or notes…")
        self.search_history.set_hexpand(True)
        self.search_history.connect("search-changed", lambda *_: self._refresh_history_rows())

        self.dd_tag_filter = Gtk.DropDown.new_from_strings(["All"])
        self.dd_tag_filter.connect("notify::selected", lambda *_: self._refresh_history_rows())
        self.chk_only_selected_day = Gtk.CheckButton(label="Selected Day Only")
        self.chk_only_selected_day.connect("toggled", lambda *_: self._refresh_history_rows())
        for w in (self.search_history, self.dd_tag_filter, self.chk_only_selected_day):
            filter_row.append(w)
        log_card.append(filter_row)

        self.history_list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        log_card.append(self.history_list_box)
        box.append(log_card)

        return scroll

    def _shift_analytics_day(self, delta):
        target = self.selected_analytics_date + timedelta(days=delta)
        if target <= date.today():
            self._set_analytics_day(target)

    def _set_analytics_day(self, day_obj):
        self.selected_analytics_date = day_obj
        self.lbl_day_title.set_text(day_obj.isoformat())
        self.refresh_analytics()

    def _do_export(self, fmt):
        out_dir = os.path.expanduser("~/Documents")
        if not os.path.isdir(out_dir):
            out_dir = os.path.expanduser("~")
        path, text = self.db.export_sessions(fmt=fmt, days=30, out_dir=out_dir)
        copied = copy_to_clipboard(text)
        msg = f"Exported 30d history → {path}" + (" (and copied to clipboard)" if copied else "")
        self.lbl_export_status.set_text(msg)
        self.lbl_export_status.set_visible(True)

    def refresh_analytics(self):
        st = self.app_ref.state
        kpis = self.db.summary_kpis(target_sessions=st.get("targetSessions", 8))
        self.kpi_cards["today"][0].set_text(store.fmt_duration_human(kpis["today_sec"]))
        self.kpi_cards["today"][1].set_text(f"{kpis['today_completed']}/{kpis['target_sessions']} goal")
        self.kpi_cards["week"][0].set_text(store.fmt_duration_human(kpis["week_sec"]))
        self.kpi_cards["week"][1].set_text(f"{kpis['week_completed']} completed")
        self.kpi_cards["avg"][0].set_text(store.fmt_duration_human(kpis["avg_block_sec"]) if kpis["avg_block_sec"] else "0m")
        self.kpi_cards["avg"][1].set_text("avg uninterrupted")
        self.kpi_cards["ratio"][0].set_text(f"{kpis['completion_pct']:.0f}%")
        self.kpi_cards["ratio"][1].set_text(f"{kpis['week_aborted']} aborted (7d)")
        self.kpi_cards["streak"][0].set_text(f"{kpis['current_streak']}d")
        self.kpi_cards["streak"][1].set_text(f"best {kpis['longest_streak']}d")

        tag_colors = self.db.tag_color_map()
        day_sessions = self.db.sessions_for_date(self.selected_analytics_date)
        self.timeline_widget.set_data(self.selected_analytics_date, day_sessions, tag_colors)
        self.heatmap_widget.set_data(self.db.heatmap_days(112), self.selected_analytics_date)

        # Tag Breakdown
        breakdown = self.db.tag_breakdown(days=30)
        self.tag_bar_widget.set_rows(breakdown)
        c = self.tag_rows_box.get_first_child()
        while c:
            n = c.get_next_sibling()
            self.tag_rows_box.remove(c)
            c = n
        if not breakdown:
            lbl = Gtk.Label(label="No tag data recorded in the past 30 days.", xalign=0.0)
            lbl.add_css_class("muted-lbl")
            self.tag_rows_box.append(lbl)
        else:
            for r in breakdown:
                row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
                dot = Gtk.Label()
                dot.set_markup(f"<span foreground='{GLib.markup_escape_text(r['color'])}'>●</span>")
                name = Gtk.Label(label=r["tag"], xalign=0.0, hexpand=True)
                meta = Gtk.Label(
                    label=f"{store.fmt_duration_human(r['total_sec'])} · {r['completed']} blocks · avg {store.fmt_duration_human(r['avg_sec'])} · {r['completion_pct']:.0f}% done",
                    xalign=1.0,
                )
                meta.add_css_class("muted-lbl")
                row.append(dot)
                row.append(name)
                row.append(meta)
                self.tag_rows_box.append(row)

        # Update Tag dropdown items safely
        tag_names = ["All"] + [name for name, _c in self.db.list_tags()]
        cur_sel_obj = self.dd_tag_filter.get_selected_item()
        cur_sel = cur_sel_obj.get_string() if cur_sel_obj else "All"
        self.dd_tag_filter.set_model(Gtk.StringList.new(tag_names))
        if cur_sel in tag_names:
            self.dd_tag_filter.set_selected(tag_names.index(cur_sel))

        self._refresh_history_rows()

    def _refresh_history_rows(self):
        c = self.history_list_box.get_first_child()
        while c:
            n = c.get_next_sibling()
            self.history_list_box.remove(c)
            c = n

        query = self.search_history.get_text().strip()
        sel_item = self.dd_tag_filter.get_selected_item()
        tag_filter = sel_item.get_string() if sel_item else "All"
        day_filter = self.selected_analytics_date if self.chk_only_selected_day.get_active() else None
        sessions = self.db.list_sessions(search=query, tag_filter=tag_filter, day_filter=day_filter, limit=80)
        tag_colors = self.db.tag_color_map()

        if not sessions:
            lbl = Gtk.Label(label="No matching history entries.", xalign=0.0)
            lbl.add_css_class("muted-lbl")
            self.history_list_box.append(lbl)
            return

        for s in sessions:
            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            row.add_css_class("todo-row")

            st_dt = datetime.fromtimestamp(int(s["started_at"]))
            en_dt = datetime.fromtimestamp(int(s["ended_at"]))
            col_hex = tag_colors.get(s["tag"], self.theme["accent"])
            is_aborted = (s["status"] == "aborted")

            left = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
            left.set_hexpand(True)

            top_line = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
            dot = Gtk.Label()
            dot.set_markup(f"<span foreground='{GLib.markup_escape_text(col_hex)}'>●</span>")
            task_lbl = Gtk.Label(label=s["task"], xalign=0.0)
            task_lbl.set_ellipsize(Pango.EllipsizeMode.END)
            tag_lbl = Gtk.Label(label=f"#{s['tag']}")
            tag_lbl.add_css_class("muted-lbl")
            status_lbl = Gtk.Label(label="ABORTED" if is_aborted else "DONE")
            status_lbl.add_css_class("badge-aborted" if is_aborted else "badge-done")
            for w in (dot, task_lbl, tag_lbl, status_lbl):
                top_line.append(w)

            sub_txt = f"{st_dt.strftime('%Y-%m-%d %H:%M')}–{en_dt.strftime('%H:%M')} · {store.fmt_duration_human(s['actual_sec'])}"
            if int(s.get("break_sec") or 0) > 0:
                sub_txt += f" · break {store.fmt_duration_human(s['break_sec'])}"
            if s.get("note"):
                sub_txt += f" · “{s['note']}”"
            sub_lbl = Gtk.Label(label=sub_txt, xalign=0.0)
            sub_lbl.set_ellipsize(Pango.EllipsizeMode.END)
            sub_lbl.add_css_class("muted-lbl")

            left.append(top_line)
            left.append(sub_lbl)
            row.append(left)

            btn_edit = Gtk.Button(icon_name="document-edit-symbolic")
            btn_edit.add_css_class("flat")
            btn_edit.set_tooltip_text("Edit session entry")
            btn_edit.connect("clicked", lambda _b, rec=s: self._open_edit_session_dialog(rec))
            row.append(btn_edit)

            btn_del = Gtk.Button(icon_name="user-trash-symbolic")
            btn_del.add_css_class("flat")
            btn_del.set_tooltip_text("Delete entry")
            btn_del.connect("clicked", lambda _b, sid=s["id"]: self._delete_history_entry(sid))
            row.append(btn_del)

            self.history_list_box.append(row)

    def _delete_history_entry(self, sess_id):
        self.db.delete_session(sess_id)
        self.app_ref.sync_streak_from_db()
        self.refresh_analytics()

    def _open_edit_session_dialog(self, rec):
        win = Adw.Window(transient_for=self, modal=True, title="Edit Session Entry")
        win.set_default_size(400, 320)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        box.set_margin_top(16)
        box.set_margin_bottom(16)
        box.set_margin_start(16)
        box.set_margin_end(16)

        e_task = Gtk.Entry(text=rec["task"])
        tags = [n for n, _c in self.db.list_tags()]
        if rec["tag"] not in tags:
            tags.append(rec["tag"])
        dd_tag = Gtk.DropDown.new_from_strings(tags)
        dd_tag.set_selected(tags.index(rec["tag"]))

        spin_min = Gtk.SpinButton.new_with_range(1, 720, 1)
        spin_min.set_value(max(1, round(rec["actual_sec"] / 60.0)))

        dd_status = Gtk.DropDown.new_from_strings(["completed", "aborted"])
        dd_status.set_selected(1 if rec["status"] == "aborted" else 0)

        e_note = Gtk.Entry(text=rec.get("note", ""), placeholder_text="Outcome note…")

        for cap, w in (
            ("Task", e_task),
            ("Tag", dd_tag),
            ("Focused Minutes", spin_min),
            ("Status", dd_status),
            ("Outcome Note", e_note),
        ):
            r = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            lbl = Gtk.Label(label=cap, xalign=0.0)
            lbl.set_size_request(120, -1)
            w.set_hexpand(True)
            r.append(lbl)
            r.append(w)
            box.append(r)

        act = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        act.set_halign(Gtk.Align.END)
        btn_cancel = Gtk.Button(label="Cancel")
        btn_cancel.connect("clicked", lambda *_: win.close())
        btn_save = Gtk.Button(label="Save")
        btn_save.add_css_class("suggested-action")

        def save_edit(*_a):
            new_tag = dd_tag.get_selected_item().get_string()
            new_status = dd_status.get_selected_item().get_string()
            self.db.update_session(
                rec["id"],
                e_task.get_text(),
                new_tag,
                int(spin_min.get_value()) * 60,
                new_status,
                e_note.get_text(),
            )
            win.close()
            self.app_ref.sync_streak_from_db()
            self.refresh_analytics()

        btn_save.connect("clicked", save_edit)
        act.append(btn_cancel)
        act.append(btn_save)
        box.append(act)
        win.set_content(box)
        win.present()

    # ------------------------------------------------------------------ Tab 3: Guard & Rules

    def _build_rules_tab(self):
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_margin_top(14)
        box.set_margin_bottom(18)
        box.set_margin_start(18)
        box.set_margin_end(18)
        scroll.set_child(box)

        # 1. Timers & Flow Ratios
        t_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        t_card.add_css_class("glass-card")
        t_card.append(self._sec_lbl("Cycle & Flow Durations"))

        grid = Gtk.Grid(column_spacing=12, row_spacing=8)
        self.spin_work = Gtk.SpinButton.new_with_range(1, 180, 1)
        self.spin_brk = Gtk.SpinButton.new_with_range(1, 60, 1)
        self.spin_lbrk = Gtk.SpinButton.new_with_range(5, 90, 5)
        self.spin_rounds = Gtk.SpinButton.new_with_range(1, 10, 1)
        self.spin_goal = Gtk.SpinButton.new_with_range(1, 20, 1)
        self.spin_flow_ratio = Gtk.SpinButton.new_with_range(2, 10, 1)

        items = [
            ("Focus Block (min)", self.spin_work),
            ("Short Break (min)", self.spin_brk),
            ("Long Break (min)", self.spin_lbrk),
            ("Rounds before Long Break", self.spin_rounds),
            ("Daily Session Goal", self.spin_goal),
            ("Flow Break Ratio (1 : N)", self.spin_flow_ratio),
        ]
        for idx, (cap, w) in enumerate(items):
            lbl = Gtk.Label(label=cap, xalign=0.0, hexpand=True)
            grid.attach(lbl, 0, idx, 1, 1)
            grid.attach(w, 1, idx, 1, 1)
        t_card.append(grid)

        btn_apply_timings = Gtk.Button(label="Apply Timer Lengths")
        btn_apply_timings.add_css_class("suggested-action")
        btn_apply_timings.set_halign(Gtk.Align.END)
        btn_apply_timings.connect("clicked", lambda *_: self._apply_timings_clicked())
        t_card.append(btn_apply_timings)
        box.append(t_card)

        # 2. Shield & Sensory Cues
        s_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        s_card.add_css_class("glass-card")
        s_card.append(self._sec_lbl("Notification Shield & Audio"))

        self.sw_auto_dnd = Gtk.Switch()
        self.sw_digest = Gtk.Switch()
        self.sw_sound = Gtk.Switch()

        for cap, sw, state_key in (
            ("Enable System Do Not Disturb during Focus (restores prior state)", self.sw_auto_dnd, "autoDnd"),
            ("Collect Held Notification Digest to view at Break", self.sw_digest, "digestEnabled"),
            ("Gentle Chime Sound on Sprint / Break Transitions", self.sw_sound, "soundEnabled"),
        ):
            r = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            l = Gtk.Label(label=cap, xalign=0.0, hexpand=True, wrap=True)
            sw.set_valign(Gtk.Align.CENTER)
            sw.connect("state-set", lambda _s, val, k=state_key: self._on_switch_toggled(k, bool(val)))
            r.append(l)
            r.append(sw)
            s_card.append(r)

        btn_test_sound = Gtk.Button(label="Test Gentle Chime")
        btn_test_sound.add_css_class("chip-btn")
        btn_test_sound.set_halign(Gtk.Align.END)
        btn_test_sound.connect("clicked", lambda *_: self.app_ref.play_chime("work_done", force=True))
        s_card.append(btn_test_sound)
        box.append(s_card)

        # 3. AFK & Distraction Guard (Focus-Only)
        g_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        g_card.add_css_class("glass-card")
        g_card.append(self._sec_lbl("AFK & Focus-Only Distraction Guard"))

        afk_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        afk_lbl = Gtk.Label(label="Prompt to exclude idle/sleep time after", xalign=0.0, hexpand=True)
        self.dd_afk = Gtk.DropDown.new_from_strings(["Off", "5 minutes", "10 minutes", "15 minutes", "20 minutes"])
        self.dd_afk.connect("notify::selected", lambda *_: self._on_afk_changed())
        afk_row.append(afk_lbl)
        afk_row.append(self.dd_afk)
        g_card.append(afk_row)

        guard_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        guard_lbl = Gtk.Label(label="Active-Window Distraction Guard (checked every 5s ONLY during focus)", xalign=0.0, hexpand=True, wrap=True)
        self.sw_guard = Gtk.Switch()
        self.sw_guard.set_valign(Gtk.Align.CENTER)
        self.sw_guard.connect("state-set", lambda _s, val: self._on_switch_toggled("distractionGuard", bool(val)))
        guard_row.append(guard_lbl)
        guard_row.append(self.sw_guard)
        g_card.append(guard_row)

        self.entry_guard_patterns = Gtk.Entry(placeholder_text="Comma-separated window/site keywords (e.g. youtube, reddit, discord)")
        btn_save_guard = Gtk.Button(label="Save Guard Keywords")
        btn_save_guard.add_css_class("chip-btn")
        btn_save_guard.set_halign(Gtk.Align.END)
        btn_save_guard.connect("clicked", lambda *_: self._save_guard_patterns())
        g_card.append(self.entry_guard_patterns)
        g_card.append(btn_save_guard)
        box.append(g_card)

        # 4. Manage Tags
        tg_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        tg_card.add_css_class("glass-card")
        tg_card.append(self._sec_lbl("Project & Category Tags"))

        add_tg_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.entry_new_tag = Gtk.Entry(placeholder_text="New tag name…")
        self.entry_new_tag.set_hexpand(True)
        self.dd_tag_color = Gtk.DropDown.new_from_strings([
            "#7aa2f7 (Blue)", "#7dcfff (Cyan)", "#bb9af7 (Violet)",
            "#9ece6a (Green)", "#e0af68 (Amber)", "#f7768e (Rose)",
        ])
        btn_add_tag = Gtk.Button(label="Add Tag")
        btn_add_tag.add_css_class("suggested-action")
        btn_add_tag.connect("clicked", lambda *_: self._add_custom_tag())
        add_tg_row.append(self.entry_new_tag)
        add_tg_row.append(self.dd_tag_color)
        add_tg_row.append(btn_add_tag)
        tg_card.append(add_tg_row)

        self.manage_tags_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        tg_card.append(self.manage_tags_box)
        box.append(tg_card)

        return scroll

    def _sec_lbl(self, text):
        l = Gtk.Label(label=text, xalign=0.0)
        l.add_css_class("section-title")
        return l

    def refresh_rules_tab(self):
        st = self.app_ref.state
        self.app_ref._syncing_ui = True
        try:
            self.spin_work.set_value(max(1, round(st["workSec"] / 60)))
            self.spin_brk.set_value(max(1, round(st["breakSec"] / 60)))
            self.spin_lbrk.set_value(max(5, round(st["longBreakSec"] / 60)))
            self.spin_rounds.set_value(int(st.get("roundsBeforeLong", 4)))
            self.spin_goal.set_value(int(st.get("targetSessions", 8)))
            self.spin_flow_ratio.set_value(int(st.get("flowBreakRatio", 5)))

            self.sw_auto_dnd.set_active(bool(st.get("autoDnd", True)))
            self.sw_digest.set_active(bool(st.get("digestEnabled", True)))
            self.sw_sound.set_active(bool(st.get("soundEnabled", True)))
            self.sw_guard.set_active(bool(st.get("distractionGuard", False)))
            self.entry_guard_patterns.set_text(", ".join(st.get("distractionPatterns", store.DEFAULT_DISTRACTION_PATTERNS)))

            afk_opts = [0, 5, 10, 15, 20]
            cur_afk = int(st.get("afkThresholdMin", 10))
            self.dd_afk.set_selected(afk_opts.index(cur_afk) if cur_afk in afk_opts else 2)
        finally:
            self.app_ref._syncing_ui = False

        # Rebuild tag management rows
        c = self.manage_tags_box.get_first_child()
        while c:
            n = c.get_next_sibling()
            self.manage_tags_box.remove(c)
            c = n
        for name, color in self.db.list_tags():
            r = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            dot = Gtk.Label()
            dot.set_markup(f"<span foreground='{GLib.markup_escape_text(color)}'>●</span>")
            lbl = Gtk.Label(label=f"{name} ({color})", xalign=0.0, hexpand=True)
            r.append(dot)
            r.append(lbl)
            if name != "Work":
                btn_rm = Gtk.Button(icon_name="user-trash-symbolic")
                btn_rm.add_css_class("flat")
                btn_rm.connect("clicked", lambda _b, tg=name: self._delete_tag_clicked(tg))
                r.append(btn_rm)
            self.manage_tags_box.append(r)

    def _apply_timings_clicked(self):
        self.app_ref.apply_custom_settings(
            work_m=int(self.spin_work.get_value()),
            brk_m=int(self.spin_brk.get_value()),
            lbrk_m=int(self.spin_lbrk.get_value()),
            rounds=int(self.spin_rounds.get_value()),
            goal=int(self.spin_goal.get_value()),
            flow_ratio=int(self.spin_flow_ratio.get_value()),
        )

    def _on_afk_changed(self):
        if self.app_ref._syncing_ui:
            return
        afk_opts = [0, 5, 10, 15, 20]
        idx = self.dd_afk.get_selected()
        if 0 <= idx < len(afk_opts):
            self.app_ref.state["afkThresholdMin"] = afk_opts[idx]
            self.app_ref.persist_state()

    def _save_guard_patterns(self):
        raw = self.entry_guard_patterns.get_text()
        pats = [p.strip().lower() for p in raw.split(",") if p.strip()]
        self.app_ref.state["distractionPatterns"] = pats or list(store.DEFAULT_DISTRACTION_PATTERNS)
        self.app_ref.persist_state()

    def _add_custom_tag(self):
        name = self.entry_new_tag.get_text().strip()
        if not name:
            return
        sel = self.dd_tag_color.get_selected_item().get_string()
        color = sel.split()[0]
        self.db.upsert_tag(name, color)
        self.entry_new_tag.set_text("")
        self.rebuild_tag_pills()
        self.refresh_rules_tab()

    def _delete_tag_clicked(self, tag_name):
        self.db.delete_tag(tag_name)
        if self.app_ref.state.get("activeTag") == tag_name:
            self.app_ref.state["activeTag"] = "Work"
            self.app_ref.persist_state()
        self.rebuild_tag_pills()
        self.refresh_rules_tab()


# ============================================================================
# Application Controller (Zero-Idle Wall-Clock Engine + CLI IPC)
# ============================================================================

class CarbonFocusApp(Adw.Application):
    def __init__(self):
        super().__init__(
            application_id="org.carbon.pomodoro",
            flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE,
        )
        self.theme = store.load_theme()
        self.db = store.FocusDatabase()
        self.main_win = None
        self.pip_win = None

        self.tick_source_id = None
        self.watcher_source_id = None
        self.persist_debounce_id = None

        self.last_tick_wall = 0.0
        self.last_activity_sig = None
        self.last_activity_wall = 0.0
        self.last_flagged_guard_title = ""
        self.afk_prompted_for_block = False
        self.crashed_recovery_payload = None
        self._syncing_ui = False
        self._hud_held = False
        self._css_applied = False
        self.last_logged_session_id = None

        self.state = self._load_initial_state()
        self.connect("startup", self.on_startup)
        self.connect("activate", self.on_activate)
        self.connect("command-line", self.on_command_line)

    def _default_state(self):
        return {
            "running": False,
            "mode": "pomodoro",
            "phase": "work",
            "remaining": 1500,
            "workSec": 1500,
            "breakSec": 300,
            "longBreakSec": 900,
            "cycles": 0,
            "roundsBeforeLong": 4,
            "todayDate": date.today().isoformat(),
            "todaySessions": 0,
            "todayFocusSeconds": 0,
            "targetSessions": 8,
            "streakDays": 0,
            "activeTask": "General Focus",
            "activeTag": "Work",
            "targetEndEpoch": 0.0,
            "overtimeSec": 0,
            "flowOvertime": False,
            "softEndEnabled": False,
            "flowBreakRatio": 5,
            "lockIn": False,
            "autoStartBreak": False,
            "autoStartFocus": False,
            "autoDnd": True,
            "digestEnabled": True,
            "soundEnabled": True,
            "distractionGuard": False,
            "distractionPatterns": list(store.DEFAULT_DISTRACTION_PATTERNS),
            "afkThresholdMin": 10,
            "dndActiveByFocus": False,
            "prevDndState": None,
            "activeSession": None,
        }

    def _load_initial_state(self):
        st = self._default_state()
        p = store.get_read_path("carbon-pomodoro.json")
        if os.path.exists(p):
            try:
                with open(p, "r", encoding="utf-8") as f:
                    saved = json.load(f)
                if isinstance(saved, dict):
                    for k in st:
                        if k in saved and saved[k] is not None:
                            st[k] = saved[k]
            except Exception:
                pass

        # Midnight check
        today_str = date.today().isoformat()
        if st.get("todayDate") != today_str:
            st["todayDate"] = today_str
            st["todaySessions"] = 0
            st["todayFocusSeconds"] = 0

        # Streak & today totals backed accurately by SQLite
        cur_streak, _ = self.db.streaks()
        st["streakDays"] = cur_streak

        # Normalize modes & crash recovery detection
        if st.get("mode") in ("pomo",):
            st["mode"] = "pomodoro"
        if st.get("mode") not in ("pomodoro", "flow", "stopwatch"):
            st["mode"] = "pomodoro"
        if st.get("phase") not in ("work", "short_break", "long_break"):
            st["phase"] = "work"

        # If previously crashed while running, restore DND immediately and prepare crash recovery banner
        if st.get("running"):
            NotificationShield.restore_pre_focus(st)
            st["running"] = False
            sess = st.get("activeSession")
            if isinstance(sess, dict) and st.get("phase") == "work":
                now = time.time()
                seg_start = float(sess.get("segment_start") or sess.get("started_at") or now)
                accum = int(sess.get("accumulated_sec") or 0)
                if st["mode"] == "pomodoro" and float(st.get("targetEndEpoch") or 0) > 0:
                    est_elapsed = accum + max(0, int(min(now, float(st["targetEndEpoch"])) - seg_start))
                    rem = max(0, int(float(st["targetEndEpoch"]) - now))
                else:
                    est_elapsed = accum + max(0, int(now - seg_start))
                    rem = st.get("remaining", 0)
                self.crashed_recovery_payload = {
                    "task": sess.get("task", st.get("activeTask", "General Focus")),
                    "tag": sess.get("tag", st.get("activeTag", "Work")),
                    "mode": st["mode"],
                    "planned_sec": int(sess.get("planned_sec") or st["workSec"]),
                    "started_at": int(sess.get("started_at") or now),
                    "est_elapsed": min(est_elapsed, 8 * 3600),
                    "rem_at_now": rem,
                }
            st["activeSession"] = None
            st["targetEndEpoch"] = 0.0
            store.atomic_write_json(store.get_write_paths("carbon-pomodoro.json"), st)

        return st

    def on_startup(self, _app):
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self._on_unix_signal)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self._on_unix_signal)

    def _ensure_css(self):
        if not self._css_applied:
            self._apply_css()
            self._css_applied = True

    def _ensure_main_win(self):
        self._ensure_css()
        if self.main_win is None:
            self.main_win = FocusMainWindow(self)
            self.main_win._suppress_entry_change = True
            self.main_win.entry_intent.set_text(self.state.get("activeTask", "General Focus"))
            self.main_win._suppress_entry_change = False
            self.main_win.last_logged_session_id = self.last_logged_session_id
            if self.crashed_recovery_payload:
                rec = self.crashed_recovery_payload
                dur_txt = store.fmt_duration_human(rec["est_elapsed"])
                self.main_win.lbl_recovery.set_text(
                    f"Interrupted session recovered: “{rec['task']}” (~{dur_txt} focused)."
                )
                self.main_win.banner_recovery.set_visible(True)
            self.refresh_all_views()
        return self.main_win

    def _ensure_pip_win(self):
        self._ensure_css()
        if self.pip_win is None:
            self.pip_win = FloatingPipWindow(self)
        return self.pip_win

    def on_activate(self, _app):
        self.present_main_window()

    def _on_unix_signal(self, *_args):
        self.shutdown_clean()
        return GLib.SOURCE_REMOVE

    def _set_hud_hold(self, hold_flag):
        if hold_flag and not self._hud_held:
            self.hold()
            self._hud_held = True
        elif not hold_flag and self._hud_held:
            self.release()
            self._hud_held = False

    def _finish_headless_command_if_idle(self):
        has_win = (self.main_win and self.main_win.get_visible()) or (self.pip_win and self.pip_win.get_visible())
        if has_win:
            self._set_hud_hold(False)
            return
        if self.state["running"]:
            self._set_hud_hold(True)
        else:
            self._set_hud_hold(False)
            GLib.idle_add(self.shutdown_clean)

    def on_command_line(self, _app, cmd_line):
        args = cmd_line.get_arguments()[1:]
        hud_mode = "--hud" in args
        args = [a for a in args if a != "--hud"]

        if not args or "--open" in args:
            self.present_main_window()
            return 0
        if "--quit" in args:
            self.shutdown_clean()
            return 0

        # Parameterized configuration updates from Hyper-Tunnel / CLI
        i = 0
        while i < len(args):
            a = args[i]
            if a == "--set-task" and i + 1 < len(args):
                txt = args[i + 1].strip() or "General Focus"
                self.state["activeTask"] = txt
                sess = self.state.get("activeSession")
                if isinstance(sess, dict):
                    sess["task"] = txt
                if self.main_win:
                    self.main_win._suppress_entry_change = True
                    self.main_win.entry_intent.set_text(txt)
                    self.main_win._suppress_entry_change = False
                self.persist_state()
                self.refresh_all_views()
                i += 2
                continue
            elif a == "--set-tag" and i + 1 < len(args):
                self.set_tag(args[i + 1].strip() or "Work")
                i += 2
                continue
            elif a == "--preset" and i + 2 < len(args):
                try:
                    wm = max(1, int(args[i + 1]))
                    bm = max(1, int(args[i + 2]))
                    lm = max(1, int(args[i + 3])) if (i + 3 < len(args) and args[i + 3].isdigit()) else bm * 3
                    self.apply_preset(wm, bm, lm)
                    i += 4 if (i + 3 < len(args) and args[i + 3].isdigit()) else 3
                    continue
                except Exception:
                    pass
            elif a == "--mode" and i + 1 < len(args):
                m = args[i + 1].strip()
                if m in ("pomodoro", "flow", "stopwatch"):
                    self.switch_mode(m)
                i += 2
                continue
            elif a == "--todo-add" and i + 1 < len(args):
                txt = args[i + 1].strip()
                if txt:
                    self.add_todo(txt, self.state.get("activeTag", "Work"))
                i += 2
                continue
            elif a == "--todo-toggle" and i + 1 < len(args):
                tid = args[i + 1]
                todos = store.load_todos()
                for t in todos:
                    if str(t.get("id")) == str(tid):
                        t["done"] = not bool(t.get("done"))
                store.save_todos(todos)
                if self.main_win:
                    self.main_win.rebuild_todo_list(todos)
                i += 2
                continue
            elif a == "--todo-del" and i + 1 < len(args):
                self.delete_todo(args[i + 1])
                i += 2
                continue
            elif a == "--toggle-flow":
                self.state["softEndEnabled"] = not bool(self.state.get("softEndEnabled", False))
                self.persist_state()
                self.refresh_all_views()
            elif a == "--toggle-lock":
                self.state["lockIn"] = not bool(self.state.get("lockIn", False))
                self.persist_state()
                self.refresh_all_views()
            elif a == "--toggle-dnd":
                self.state["autoDnd"] = not bool(self.state.get("autoDnd", True))
                if not self.state["autoDnd"] and self.state.get("dndActiveByFocus"):
                    NotificationShield.restore_pre_focus(self.state)
                elif self.state["autoDnd"] and self.state.get("running") and self.state.get("phase") == "work":
                    NotificationShield.engage_for_focus(self.state)
                self.persist_state()
                self.refresh_all_views()
            elif a == "--add5":
                self.adjust_minutes(5)
            elif a == "--sub5":
                self.adjust_minutes(-5)
            elif a == "--start":
                if not self.state["running"]:
                    self.toggle_start_pause()
            elif a == "--start-break":
                if not self.state["running"]:
                    if self.state["phase"] == "work":
                        self.skip_phase()
                    self.toggle_start_pause()
            elif a == "--pause":
                if self.state["running"]:
                    self.toggle_start_pause()
            elif a == "--toggle":
                self.toggle_start_pause()
            elif a == "--finish":
                self.finish_flow_or_stopwatch()
            elif a == "--skip":
                self.skip_phase()
            elif a == "--reset":
                self.reset_phase()
            elif a == "--clear-digest":
                store.clear_notif_digest()
                if self.main_win:
                    self.main_win.banner_digest.set_visible(False)
            elif a == "--pip":
                if self.pip_win and self.pip_win.get_visible():
                    self.present_main_window()
                else:
                    self.show_pip_only()
                return 0
            elif a == "--abort":
                if self.state["running"]:
                    self.present_main_window()
                    if self.state["lockIn"] and self.state["phase"] == "work":
                        self.main_win._open_abort_reason_dialog()
                    else:
                        self.confirm_abort_session("Aborted via CLI")
                return 0
            i += 1

        if hud_mode:
            self._finish_headless_command_if_idle()
        elif not (self.main_win and self.main_win.get_visible()):
            if self.state["running"]:
                self._ensure_pip_win().present()
            elif not (self.pip_win and self.pip_win.get_visible()):
                self.shutdown_clean()
        return 0

    def _apply_css(self):
        t = self.theme
        accent = argb_to_css_rgba(t["accent"], 1.0)
        accent_tint = argb_to_css_rgba(t["accent"], 0.18)
        bg = argb_to_css_rgba(t["bg"], 0.99)
        surf = argb_to_css_rgba(t["surface"], 0.95)
        fg = argb_to_css_rgba(t["fg"], 1.0)
        dim = argb_to_css_rgba(t["fgDim"])
        faint = argb_to_css_rgba(t["fgFaint"])
        border = "rgba(255,255,255,0.09)" if t["isDark"] else "rgba(0,0,0,0.09)"
        card_bg = "rgba(255,255,255,0.045)" if t["isDark"] else "rgba(0,0,0,0.04)"
        css = f"""
        window, .background, headerbar, viewport, scrolledwindow {{
            background-color: {bg};
            color: {fg};
            font-family: 'Valley Sans', sans-serif;
            font-size: 13px;
        }}
        headerbar {{
            border-bottom: 1px solid {border};
        }}
        .pip-window {{
            background-color: {bg};
            border: 1px solid {border};
            border-radius: 16px;
        }}
        .pip-time {{
            font-family: 'JetBrains Mono', monospace;
            font-size: 17px;
            font-weight: 700;
            color: {fg};
        }}
        .pip-task {{
            font-size: 11px;
            color: {dim};
        }}
        .pip-btn {{
            min-height: 28px;
            min-width: 28px;
            padding: 3px 8px;
            border-radius: 9px;
            background-color: {card_bg};
            border: 1px solid {border};
            color: {fg};
            font-size: 11px;
            font-weight: 600;
        }}
        .hdr-title {{
            font-weight: 700;
            font-size: 14px;
            color: {fg};
        }}
        .accent-dot {{
            color: {accent};
            font-size: 12px;
        }}
        .dnd-pill, .stat-pill {{
            padding: 4px 10px;
            border-radius: 999px;
            background-color: {card_bg};
            border: 1px solid {border};
            font-size: 11px;
            font-weight: 600;
            color: {dim};
        }}
        .dnd-pill-active {{
            background-color: rgba(158, 206, 106, 0.16);
            border: 1px solid rgba(158, 206, 106, 0.45);
            color: #9ece6a;
        }}
        .glass-card, .kpi-card {{
            background-color: {surf};
            border: 1px solid {border};
            border-radius: 14px;
            padding: 12px 14px;
        }}
        .alert-card {{
            background-color: rgba(122, 162, 247, 0.12);
            border: 1px solid rgba(122, 162, 247, 0.40);
            border-radius: 12px;
            padding: 10px 12px;
        }}
        .warn-card {{
            background-color: rgba(224, 175, 104, 0.14);
            border: 1px solid rgba(224, 175, 104, 0.45);
            border-radius: 12px;
            padding: 10px 12px;
        }}
        .section-title {{
            font-size: 12px;
            font-weight: 700;
            letter-spacing: 0.4px;
            color: {fg};
        }}
        .muted-lbl {{
            font-size: 11px;
            color: {dim};
        }}
        .kpi-val {{
            font-family: 'JetBrains Mono', monospace;
            font-size: 18px;
            font-weight: 700;
            color: {fg};
        }}
        .segmented-box {{
            background-color: {card_bg};
            border: 1px solid {border};
            border-radius: 10px;
            padding: 3px;
        }}
        .seg-btn {{
            border-radius: 7px;
            padding: 4px 12px;
            font-size: 12px;
            font-weight: 600;
            background: transparent;
            border: none;
            color: {dim};
        }}
        .seg-btn:checked {{
            background-color: {accent};
            color: #0e1015;
        }}
        .intent-entry {{
            font-size: 14px;
            font-weight: 600;
            padding: 7px 10px;
            border-radius: 10px;
        }}
        .tag-pill, .chip-btn {{
            padding: 4px 10px;
            border-radius: 999px;
            font-size: 11px;
            font-weight: 600;
            background-color: {card_bg};
            border: 1px solid {border};
            color: {fg};
            min-height: 24px;
        }}
        .tag-pill:checked {{
            background-color: {accent_tint};
            border: 1px solid {accent};
        }}
        .primary-pill {{
            background-color: {accent};
            color: #0e1015;
            font-weight: 700;
            font-size: 13px;
            padding: 8px 22px;
            border-radius: 999px;
            border: none;
        }}
        .emerald-pill {{
            background-color: #9ece6a;
            color: #0e1015;
            font-weight: 700;
            font-size: 13px;
            padding: 8px 20px;
            border-radius: 999px;
            border: none;
        }}
        .action-pill {{
            background-color: {card_bg};
            border: 1px solid {border};
            color: {fg};
            font-weight: 600;
            font-size: 12px;
            padding: 7px 14px;
            border-radius: 999px;
        }}
        .danger-pill {{
            background-color: rgba(247, 118, 142, 0.16);
            border: 1px solid rgba(247, 118, 142, 0.55);
            color: #f7768e;
            font-weight: 700;
            font-size: 12px;
            padding: 7px 18px;
            border-radius: 999px;
        }}
        .flow-hint {{
            font-size: 12px;
            font-weight: 600;
            color: #e0af68;
        }}
        .todo-row {{
            padding: 6px 10px;
            border-radius: 10px;
            background-color: {card_bg};
            border: 1px solid {border};
        }}
        .todo-row-active {{
            border: 1px solid {accent};
        }}
        .todo-done {{
            text-decoration: line-through;
            color: {faint};
        }}
        .badge-done {{
            background-color: rgba(158, 206, 106, 0.16);
            color: #9ece6a;
            border-radius: 6px;
            padding: 1px 6px;
            font-size: 10px;
            font-weight: 700;
        }}
        .badge-aborted {{
            background-color: rgba(247, 118, 142, 0.16);
            color: #f7768e;
            border-radius: 6px;
            padding: 1px 6px;
            font-size: 10px;
            font-weight: 700;
        }}
        .digest-row {{
            font-size: 12px;
            color: {dim};
            padding: 3px 6px;
            border-radius: 6px;
            background-color: {card_bg};
        }}
        """
        prov = Gtk.CssProvider()
        prov.load_from_string(css)
        disp = Gdk.Display.get_default()
        if disp:
            Gtk.StyleContext.add_provider_for_display(
                disp, prov, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            )

    # ------------------------------------------------------------------ Navigation & Lifecycle

    def present_main_window(self):
        self._set_hud_hold(False)
        if self.pip_win:
            self.pip_win.set_visible(False)
        mw = self._ensure_main_win()
        mw.set_visible(True)
        mw.present()
        self.refresh_all_views()

    def show_pip_only(self):
        self._set_hud_hold(False)
        if self.main_win:
            self.main_win.set_visible(False)
        pw = self._ensure_pip_win()
        pw.set_visible(True)
        pw.present()
        self.refresh_all_views()

    def prepare_exit(self, destroy_windows=True):
        if self.tick_source_id is not None:
            GLib.source_remove(self.tick_source_id)
            self.tick_source_id = None
        if self.watcher_source_id is not None:
            GLib.source_remove(self.watcher_source_id)
            self.watcher_source_id = None
        if self.persist_debounce_id is not None:
            GLib.source_remove(self.persist_debounce_id)
            self.persist_debounce_id = None

        # Freeze elapsed into remaining cleanly & restore DND if paused/closing
        self._pause_elapsed_snapshot()
        self.state["running"] = False
        NotificationShield.restore_pre_focus(self.state)
        self.persist_state()
        try:
            self.db.close()
        except Exception:
            pass
        if destroy_windows:
            if self.pip_win:
                self.pip_win.destroy()
                self.pip_win = None
            if self.main_win:
                self.main_win.destroy()
                self.main_win = None
        else:
            if self.pip_win:
                self.pip_win.destroy()
                self.pip_win = None

    def shutdown_clean(self):
        self.prepare_exit(destroy_windows=True)
        self.quit()

    # ------------------------------------------------------------------ Persistence & Audio

    def persist_state(self):
        try:
            self.state["tags"] = [{"name": n, "color": c} for n, c in self.db.list_tags()]
        except Exception:
            pass
        store.atomic_write_json(store.get_write_paths("carbon-pomodoro.json"), self.state)

    def persist_state_debounced(self):
        if self.persist_debounce_id is not None:
            GLib.source_remove(self.persist_debounce_id)
        self.persist_debounce_id = GLib.timeout_add(350, self._flush_debounced_state)

    def _flush_debounced_state(self):
        self.persist_debounce_id = None
        self.persist_state()
        return GLib.SOURCE_REMOVE

    def sync_streak_from_db(self):
        cur_s, _ = self.db.streaks()
        self.state["streakDays"] = cur_s
        self.persist_state()

    def play_chime(self, kind="work_done", force=False):
        if not force and not self.state.get("soundEnabled", True):
            return
        snd = (
            "/usr/share/sounds/freedesktop/stereo/complete.oga"
            if kind == "work_done"
            else "/usr/share/sounds/freedesktop/stereo/bell.oga"
        )
        if not os.path.exists(snd):
            return
        if shutil.which("paplay"):
            run_async_cmd(["paplay", snd])
        elif shutil.which("pw-play"):
            run_async_cmd(["pw-play", snd])

    def send_gentle_alert(self, title, body):
        """Send non-intrusive notification only if user didn't have manual DND enabled beforehand."""
        if NotificationShield.is_dnd_on():
            return
        if shutil.which("notify-send"):
            run_async_cmd(["notify-send", "-a", "Carbon Focus", "-u", "normal", title, body])

    # ------------------------------------------------------------------ Wall-Clock Timer Engine

    def _current_elapsed_work_sec(self, now=None):
        now = now if now is not None else time.time()
        sess = self.state.get("activeSession")
        if not isinstance(sess, dict):
            if self.state["mode"] == "pomodoro" and self.state["phase"] == "work":
                return max(0, self.state["workSec"] - int(self.state.get("remaining", 0)))
            return 0
        accum = int(sess.get("accumulated_sec") or 0)
        seg_start = float(sess.get("segment_start") or 0.0)
        if self.state["running"] and seg_start > 0:
            accum += max(0, int(round(now - seg_start)))
        return accum

    def _pause_elapsed_snapshot(self):
        now = time.time()
        if self.state["running"]:
            self._sync_wall_clock_state(now)
            sess = self.state.get("activeSession")
            if isinstance(sess, dict) and float(sess.get("segment_start") or 0) > 0:
                sess["accumulated_sec"] = int(sess.get("accumulated_sec") or 0) + max(
                    0, int(round(now - float(sess["segment_start"])))
                )
                sess["segment_start"] = 0.0
        self.state["targetEndEpoch"] = 0.0

    def _schedule_next_tick(self):
        if self.tick_source_id is not None:
            GLib.source_remove(self.tick_source_id)
            self.tick_source_id = None
        if not self.state["running"]:
            return
        now = time.time()
        ms = max(20, int((math.floor(now) + 1.0 - now) * 1000.0) + 5)
        self.tick_source_id = GLib.timeout_add(ms, self._on_aligned_tick)

    def _update_watcher_state(self):
        should_watch = (
            self.state["running"]
            and self.state["phase"] == "work"
            and (int(self.state.get("afkThresholdMin", 10)) > 0 or bool(self.state.get("distractionGuard", False)))
        )
        if should_watch and self.watcher_source_id is None:
            self.last_activity_sig = None
            self.last_activity_wall = time.time()
            self.watcher_source_id = GLib.timeout_add_seconds(5, self._on_focus_watcher)
        elif not should_watch and self.watcher_source_id is not None:
            GLib.source_remove(self.watcher_source_id)
            self.watcher_source_id = None

    def _sync_wall_clock_state(self, now):
        mode = self.state["mode"]
        phase = self.state["phase"]
        end_ep = float(self.state.get("targetEndEpoch") or 0.0)

        if phase in ("short_break", "long_break") or mode == "pomodoro":
            if end_ep <= 0:
                return False
            diff = int(round(end_ep - now))
            if diff > 0:
                self.state["remaining"] = diff
                self.state["overtimeSec"] = 0
                self.state["flowOvertime"] = False
                return False
            if phase == "work" and self.state.get("softEndEnabled", False):
                just_entered_flow = not self.state.get("flowOvertime", False)
                self.state["remaining"] = 0
                self.state["overtimeSec"] = max(0, -diff)
                self.state["flowOvertime"] = True
                if just_entered_flow:
                    self.play_chime("work_done")
                    self.persist_state()
                return False
            # Natural phase completion!
            self.state["remaining"] = 0
            self.state["overtimeSec"] = 0
            self.state["flowOvertime"] = False
            return True
        else:
            # Flow or Stopwatch counting UP
            elapsed = self._current_elapsed_work_sec(now)
            self.state["remaining"] = elapsed
            self.state["overtimeSec"] = elapsed
            self.state["flowOvertime"] = False
            return False

    def _on_aligned_tick(self):
        self.tick_source_id = None
        if not self.state["running"]:
            return GLib.SOURCE_REMOVE

        now = time.time()
        # Suspend / wake gap check (>90s jump while running work)
        afk_sec_limit = max(90, int(self.state.get("afkThresholdMin", 10)) * 60)
        if (
            self.state["phase"] == "work"
            and int(self.state.get("afkThresholdMin", 10)) > 0
            and self.last_tick_wall > 0
            and (now - self.last_tick_wall) > afk_sec_limit
            and not self.afk_prompted_for_block
        ):
            away_sec = int(now - self.last_tick_wall)
            self._trigger_afk_prompt(away_sec)
        self.last_tick_wall = now

        completed = self._sync_wall_clock_state(now)
        if completed:
            self._handle_phase_completed()
            return GLib.SOURCE_REMOVE

        self.refresh_countdown_visuals()
        self._schedule_next_tick()
        return GLib.SOURCE_REMOVE

    # ------------------------------------------------------------------ Actions

    def toggle_start_pause(self):
        st = self.state
        if st["running"] and st["lockIn"] and st["phase"] == "work":
            # Lock-In blocks casual pause! Present main window to show hold-to-abort if needed.
            self.present_main_window()
            return

        now = time.time()
        if st["running"]:
            # Pause cleanly
            self._pause_elapsed_snapshot()
            st["running"] = False
            if st["phase"] == "work":
                NotificationShield.restore_pre_focus(st)
            if self.tick_source_id is not None:
                GLib.source_remove(self.tick_source_id)
                self.tick_source_id = None
        else:
            # Start / Resume
            st["running"] = True
            self.last_tick_wall = now
            self.afk_prompted_for_block = False
            self.last_flagged_guard_title = ""
            if st["phase"] == "work":
                NotificationShield.engage_for_focus(st)
                if not isinstance(st.get("activeSession"), dict):
                    planned = st["workSec"] if st["mode"] == "pomodoro" else 0
                    if st["mode"] == "pomodoro" and st["remaining"] <= 0:
                        st["remaining"] = st["workSec"]
                    st["activeSession"] = {
                        "task": st.get("activeTask", "General Focus"),
                        "tag": st.get("activeTag", "Work"),
                        "mode": st["mode"],
                        "planned_sec": planned,
                        "started_at": int(now),
                        "accumulated_sec": 0,
                        "segment_start": now,
                        "focus_start_digest_ts": now,
                    }
                else:
                    st["activeSession"]["segment_start"] = now
                    st["activeSession"]["task"] = st.get("activeTask", "General Focus")
                    st["activeSession"]["tag"] = st.get("activeTag", "Work")
            else:
                # Starting break
                st["breakStartWall"] = now

            if st["phase"] in ("short_break", "long_break") or st["mode"] == "pomodoro":
                if st.get("flowOvertime"):
                    st["targetEndEpoch"] = now - int(st.get("overtimeSec") or 0)
                else:
                    if st["remaining"] <= 0:
                        st["remaining"] = self._default_duration_for_phase(st["phase"])
                    st["targetEndEpoch"] = now + int(st["remaining"])
            else:
                st["targetEndEpoch"] = 0.0

            self._schedule_next_tick()

        self._update_watcher_state()
        self.persist_state()
        self.refresh_all_views()

    def _default_duration_for_phase(self, phase):
        if phase == "short_break":
            return self.state["breakSec"]
        if phase == "long_break":
            return self.state["longBreakSec"]
        return self.state["workSec"]

    def adjust_minutes(self, delta_min):
        st = self.state
        if st["phase"] == "work" and st["mode"] in ("flow", "stopwatch"):
            return
        if st["flowOvertime"]:
            return
        delta_sec = int(delta_min) * 60
        if st["running"] and float(st.get("targetEndEpoch") or 0) > 0:
            new_end = float(st["targetEndEpoch"]) + delta_sec
            min_end = time.time() + 60
            st["targetEndEpoch"] = max(min_end, new_end)
            st["remaining"] = int(round(st["targetEndEpoch"] - time.time()))
        else:
            st["remaining"] = max(60, int(st["remaining"]) + delta_sec)
            if not st["running"] and st["phase"] == "work" and st.get("activeSession") is None:
                # Update default preview when idle? Keep remaining cleanly for this sprint
                pass
        self.persist_state()
        self.refresh_all_views()

    def apply_preset(self, work_m, brk_m, lbrk_m):
        if self.state["running"] and self.state["lockIn"] and self.state["phase"] == "work":
            return
        self.state["workSec"] = work_m * 60
        self.state["breakSec"] = brk_m * 60
        self.state["longBreakSec"] = lbrk_m * 60
        if self.state["mode"] != "pomodoro":
            self.state["mode"] = "pomodoro"
        if not self.state["running"]:
            self.state["phase"] = "work"
            self.state["remaining"] = self.state["workSec"]
            self.state["overtimeSec"] = 0
            self.state["flowOvertime"] = False
            self.state["activeSession"] = None
        self.persist_state()
        self.refresh_all_views()

    def apply_custom_settings(self, work_m, brk_m, lbrk_m, rounds, goal, flow_ratio):
        self.state["workSec"] = work_m * 60
        self.state["breakSec"] = brk_m * 60
        self.state["longBreakSec"] = lbrk_m * 60
        self.state["roundsBeforeLong"] = rounds
        self.state["targetSessions"] = goal
        self.state["flowBreakRatio"] = flow_ratio
        if not self.state["running"] and self.state.get("activeSession") is None:
            self.state["remaining"] = self._default_duration_for_phase(self.state["phase"])
        self.persist_state()
        self.refresh_all_views()

    def switch_mode(self, mode_key):
        if self.state["running"]:
            self._pause_elapsed_snapshot()
            self.state["running"] = False
            NotificationShield.restore_pre_focus(self.state)
            self._schedule_next_tick()
            self._update_watcher_state()

        self.state["mode"] = mode_key
        self.state["phase"] = "work"
        self.state["activeSession"] = None
        self.state["overtimeSec"] = 0
        self.state["flowOvertime"] = False
        self.state["remaining"] = self.state["workSec"] if mode_key == "pomodoro" else 0
        self.persist_state()
        self.refresh_all_views()

    def reset_phase(self):
        if self.state["running"] and self.state["lockIn"] and self.state["phase"] == "work":
            return
        self.state["running"] = False
        self.state["targetEndEpoch"] = 0.0
        self.state["overtimeSec"] = 0
        self.state["flowOvertime"] = False
        if self.state["phase"] == "work":
            self.state["activeSession"] = None
            NotificationShield.restore_pre_focus(self.state)
            self.state["remaining"] = self.state["workSec"] if self.state["mode"] == "pomodoro" else 0
        else:
            self.state["remaining"] = self._default_duration_for_phase(self.state["phase"])
        self._schedule_next_tick()
        self._update_watcher_state()
        self.persist_state()
        self.refresh_all_views()

    def skip_phase(self):
        if self.state["running"] and self.state["lockIn"] and self.state["phase"] == "work":
            return
        now = time.time()
        if self.state["phase"] == "work":
            # Skipping active work with > 60s focused offers clean completion or abandon -> logs partial if >=60s only on explicit Finish; skip discards partial or moves to break
            NotificationShield.restore_pre_focus(self.state)
            self.state["running"] = False
            self.state["targetEndEpoch"] = 0.0
            self.state["overtimeSec"] = 0
            self.state["flowOvertime"] = False
            self.state["activeSession"] = None
            self.state["phase"] = "short_break"
            self.state["remaining"] = self.state["breakSec"]
        else:
            # Record partial break duration if one ran
            self._finalize_break_duration(now)
            self.state["running"] = False
            self.state["targetEndEpoch"] = 0.0
            self.state["phase"] = "work"
            self.state["remaining"] = self.state["workSec"] if self.state["mode"] == "pomodoro" else 0
        self._schedule_next_tick()
        self._update_watcher_state()
        self.persist_state()
        self.refresh_all_views()

    def finish_flow_or_stopwatch(self):
        """Log active flow/overtime/stopwatch work block cleanly."""
        if self.state["phase"] != "work":
            return
        self._complete_work_session_and_transition(now=time.time(), proportional_break=True)

    def confirm_abort_session(self, reason):
        st = self.state
        now = time.time()
        elapsed = max(1, self._current_elapsed_work_sec(now))
        sess = st.get("activeSession") or {}
        started_at = int(sess.get("started_at") or (now - elapsed))
        planned = int(sess.get("planned_sec") or st["workSec"])
        task = sess.get("task") or st.get("activeTask", "General Focus")
        tag = sess.get("tag") or st.get("activeTag", "Work")
        digest_ts = float(sess.get("focus_start_digest_ts") or started_at)

        st["running"] = False
        st["targetEndEpoch"] = 0.0
        st["overtimeSec"] = 0
        st["flowOvertime"] = False
        st["activeSession"] = None

        if elapsed >= 15:
            self.db.log_session(
                task=task,
                tag=tag,
                mode=st["mode"],
                planned_sec=planned,
                actual_sec=elapsed,
                started_at=started_at,
                ended_at=int(now),
                status="aborted",
                break_sec=0,
                note=reason,
            )

        restored_dnd = NotificationShield.restore_pre_focus(st)
        self._schedule_next_tick()
        self._update_watcher_state()
        st["remaining"] = st["workSec"] if st["mode"] == "pomodoro" else 0
        self.sync_streak_from_db()
        self.persist_state()

        if st.get("digestEnabled", True) and not restored_dnd and self.main_win:
            held = store.read_suppressed_digest(digest_ts)
            if held:
                self.main_win.show_digest_banner(held)

        self.refresh_all_views()

    def _finalize_break_duration(self, now):
        if self.last_logged_session_id and self.state.get("breakStartWall"):
            elapsed_brk = max(0, int(round(now - float(self.state["breakStartWall"]))))
            if elapsed_brk >= 10:
                self.db.update_session_break(self.last_logged_session_id, elapsed_brk)
        self.state.pop("breakStartWall", None)

    def _handle_phase_completed(self):
        now = time.time()
        if self.state["phase"] == "work":
            self._complete_work_session_and_transition(now=now, proportional_break=False)
        else:
            # Break finished
            self._finalize_break_duration(now)
            self.play_chime("break_done")
            self.send_gentle_alert("Break Complete", "Ready for your next focus sprint.")
            self.state["phase"] = "work"
            self.state["remaining"] = self.state["workSec"] if self.state["mode"] == "pomodoro" else 0
            self.state["running"] = False
            self.state["targetEndEpoch"] = 0.0
            self.persist_state()
            self.refresh_all_views()
            if self.state.get("autoStartFocus", False):
                self.toggle_start_pause()
        self._finish_headless_command_if_idle() if self._hud_held else None

    def _complete_work_session_and_transition(self, now, proportional_break=False):
        st = self.state
        sess = st.get("activeSession") or {}
        elapsed = max(1, self._current_elapsed_work_sec(now))
        if not proportional_break and st["mode"] == "pomodoro" and not st.get("flowOvertime"):
            elapsed = max(elapsed, int(st["workSec"]))

        started_at = int(sess.get("started_at") or (now - elapsed))
        planned = int(sess.get("planned_sec") or (st["workSec"] if st["mode"] == "pomodoro" else 0))
        task = sess.get("task") or st.get("activeTask", "General Focus")
        tag = sess.get("tag") or st.get("activeTag", "Work")
        digest_ts = float(sess.get("focus_start_digest_ts") or started_at)

        sess_id = self.db.log_session(
            task=task,
            tag=tag,
            mode="flow" if (st.get("flowOvertime") or st["mode"] == "flow") else st["mode"],
            planned_sec=planned,
            actual_sec=elapsed,
            started_at=started_at,
            ended_at=int(now),
            status="completed",
            break_sec=0,
            note="",
        )
        self.last_logged_session_id = sess_id

        st["todaySessions"] = int(st.get("todaySessions", 0)) + 1
        st["todayFocusSeconds"] = int(st.get("todayFocusSeconds", 0)) + elapsed
        st["cycles"] = int(st.get("cycles", 0)) + 1
        st["running"] = False
        st["targetEndEpoch"] = 0.0
        st["overtimeSec"] = 0
        st["flowOvertime"] = False
        st["activeSession"] = None

        restored_dnd = NotificationShield.restore_pre_focus(st)
        self._schedule_next_tick()
        self._update_watcher_state()

        # Play sound + gentle desktop toast AFTER restoring DND
        self.play_chime("work_done")
        self.send_gentle_alert("Focus Complete", f"Logged {store.fmt_duration_human(elapsed)} on {task}.")

        if self.main_win:
            self.main_win.show_outcome_note_banner(sess_id, task)
            if st.get("digestEnabled", True) and not restored_dnd:
                held = store.read_suppressed_digest(digest_ts)
                if held:
                    self.main_win.show_digest_banner(held)

        if st["mode"] == "stopwatch":
            st["phase"] = "work"
            st["remaining"] = 0
        elif proportional_break or st["mode"] == "flow":
            ratio = max(2, int(st.get("flowBreakRatio", 5)))
            calc_brk = max(60, int(round((elapsed / ratio) / 30.0) * 30))
            st["phase"] = "short_break"
            st["remaining"] = calc_brk
        else:
            rounds = max(1, int(st.get("roundsBeforeLong", 4)))
            if st["cycles"] % rounds == 0:
                st["phase"] = "long_break"
                st["remaining"] = st["longBreakSec"]
            else:
                st["phase"] = "short_break"
                st["remaining"] = st["breakSec"]

        self.sync_streak_from_db()
        self.persist_state()
        self.refresh_all_views()

        if st["phase"] in ("short_break", "long_break") and st.get("autoStartBreak", False):
            self.toggle_start_pause()

    # ------------------------------------------------------------------ Crash / AFK / Focus Watcher

    def resolve_crash_recovery(self, action):
        rec = self.crashed_recovery_payload
        self.crashed_recovery_payload = None
        self.main_win.banner_recovery.set_visible(False)
        if not rec:
            return
        if action == "resume":
            self.main_win._suppress_entry_change = True
            self.main_win.entry_intent.set_text(rec["task"])
            self.main_win._suppress_entry_change = False
            self.state["activeTask"] = rec["task"]
            self.state["activeTag"] = rec["tag"]
            self.state["mode"] = rec["mode"]
            self.state["phase"] = "work"
            rem = rec["rem_at_now"] if rec["rem_at_now"] >= 30 else max(60, self.state["workSec"] - rec["est_elapsed"])
            self.state["remaining"] = rem
            self.state["activeSession"] = {
                "task": rec["task"],
                "tag": rec["tag"],
                "mode": rec["mode"],
                "planned_sec": rec["planned_sec"],
                "started_at": rec["started_at"],
                "accumulated_sec": rec["est_elapsed"],
                "segment_start": 0.0,
                "focus_start_digest_ts": rec["started_at"],
            }
            self.toggle_start_pause()
        elif action == "log":
            dur = max(60, rec["est_elapsed"])
            self.db.log_session(
                task=rec["task"],
                tag=rec["tag"],
                mode=rec["mode"],
                planned_sec=rec["planned_sec"],
                actual_sec=dur,
                started_at=rec["started_at"],
                ended_at=rec["started_at"] + dur,
                status="completed",
                note="Recovered after unexpected close",
            )
            self.sync_streak_from_db()
            self.refresh_all_views()
        else:
            self.persist_state()

    def _on_focus_watcher(self):
        if not self.state["running"] or self.state["phase"] != "work":
            self.watcher_source_id = None
            return GLib.SOURCE_REMOVE
        try:
            proc = Gio.Subprocess.new(
                ["hyprctl", "--batch", "j/activewindow;j/cursorpos"],
                Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE,
            )
            proc.communicate_utf8_async(None, None, self._on_hypr_probe_done)
        except Exception:
            pass
        return GLib.SOURCE_CONTINUE

    def _on_hypr_probe_done(self, proc, res):
        try:
            ok, out, _err = proc.communicate_utf8_finish(res)
            if not ok or not out:
                return
            dec = json.JSONDecoder()
            idx = 0
            objs = []
            text = out.strip()
            while idx < len(text):
                while idx < len(text) and text[idx].isspace():
                    idx += 1
                if idx >= len(text):
                    break
                obj, nxt = dec.raw_decode(text, idx)
                objs.append(obj)
                idx = nxt
            win_obj = objs[0] if len(objs) > 0 and isinstance(objs[0], dict) else {}
            cur_obj = objs[1] if len(objs) > 1 and isinstance(objs[1], dict) else {}

            title = str(win_obj.get("title") or "")
            wclass = str(win_obj.get("class") or "")
            sig = (wclass, title, cur_obj.get("x"), cur_obj.get("y"))
            now = time.time()

            # 1. Idle / AFK check
            afk_min = int(self.state.get("afkThresholdMin", 10))
            if self.last_activity_sig == sig:
                if afk_min > 0 and not self.afk_prompted_for_block and (now - self.last_activity_wall) >= afk_min * 60:
                    self._trigger_afk_prompt(int(now - self.last_activity_wall))
            else:
                self.last_activity_sig = sig
                self.last_activity_wall = now

            # 2. Focus-only Distraction Guard check
            if self.state.get("distractionGuard", False) and self.main_win:
                haystack = f"{wclass} {title}".lower()
                matched = any(p in haystack for p in self.state.get("distractionPatterns", []) if p)
                if matched and "carbon focus" not in haystack:
                    desc = f"{title or wclass}"
                    self.last_flagged_guard_title = desc
                    self.main_win.show_guard_nudge(desc)
                elif self.main_win.banner_guard.get_visible():
                    self.main_win.banner_guard.set_visible(False)
        except Exception:
            pass

    def _trigger_afk_prompt(self, idle_sec):
        self.afk_prompted_for_block = True
        if self.main_win:
            self.main_win.pending_afk_sec = idle_sec
            self.main_win.lbl_afk.set_text(
                f"Inactive for ~{store.fmt_duration_human(idle_sec)} while focusing. Exclude idle time from stats?"
            )
            self.main_win.banner_afk.set_visible(True)

    def resolve_afk(self, exclude_idle):
        if not self.main_win:
            return
        self.main_win.banner_afk.set_visible(False)
        idle_sec = int(self.main_win.pending_afk_sec or 0)
        self.main_win.pending_afk_sec = 0
        if not exclude_idle or idle_sec <= 0:
            return
        # Roll back idle_sec cleanly
        sess = self.state.get("activeSession")
        if isinstance(sess, dict):
            accum = max(0, int(sess.get("accumulated_sec") or 0) - idle_sec)
            sess["accumulated_sec"] = accum
        if self.state["mode"] == "pomodoro" and float(self.state.get("targetEndEpoch") or 0) > 0:
            self.state["targetEndEpoch"] = float(self.state["targetEndEpoch"]) + idle_sec
            self._sync_wall_clock_state(time.time())
        self.persist_state()
        self.refresh_all_views()

    # ------------------------------------------------------------------ Tasks / Tags Sync

    def set_tag(self, tag_name):
        self.state["activeTag"] = tag_name
        sess = self.state.get("activeSession")
        if isinstance(sess, dict):
            sess["tag"] = tag_name
        if self.main_win:
            self._syncing_ui = True
            try:
                for name, btn in self.main_win.tag_buttons.items():
                    if btn.get_active() != (name == tag_name):
                        btn.set_active(name == tag_name)
            finally:
                self._syncing_ui = False
        self.persist_state()
        self.refresh_countdown_visuals()

    def set_task_and_tag(self, task_text, tag_name):
        self.state["activeTask"] = task_text or "General Focus"
        self.set_tag(tag_name)
        self.refresh_all_views()

    def add_todo(self, text, tag):
        todos = store.load_todos()
        todos.insert(0, {"id": str(uuid.uuid4())[:8], "text": text, "tag": tag, "done": False})
        store.save_todos(todos)
        if self.main_win:
            self.main_win.rebuild_todo_list(todos)

    def toggle_todo_done(self, tid, done):
        todos = store.load_todos()
        for t in todos:
            if t.get("id") == tid:
                t["done"] = bool(done)
        store.save_todos(todos)
        if self.main_win:
            self.main_win.rebuild_todo_list(todos)

    def delete_todo(self, tid):
        todos = [t for t in store.load_todos() if t.get("id") != tid]
        store.save_todos(todos)
        if self.main_win:
            self.main_win.rebuild_todo_list(todos)

    def clear_done_todos(self):
        todos = [t for t in store.load_todos() if not t.get("done")]
        store.save_todos(todos)
        if self.main_win:
            self.main_win.rebuild_todo_list(todos)

    # ------------------------------------------------------------------ UI Refresh

    def refresh_countdown_visuals(self):
        st = self.state
        mode = st["mode"]
        phase = st["phase"]
        is_running = bool(st["running"])
        is_over = bool(st.get("flowOvertime"))
        is_locked = bool(st["lockIn"] and is_running and phase == "work")

        tag_colors = self.db.tag_color_map()
        tag_hex = tag_colors.get(st.get("activeTag", "Work"), self.theme["accent"])

        if phase == "short_break":
            ring_hex = "#9ece6a"
            phase_lbl = "SHORT BREAK"
            denom = max(1, st["breakSec"])
            prog = st["remaining"] / denom
            time_str = fmt_mmss(st["remaining"])
        elif phase == "long_break":
            ring_hex = "#bb9af7"
            phase_lbl = "LONG BREAK"
            denom = max(1, st["longBreakSec"])
            prog = st["remaining"] / denom
            time_str = fmt_mmss(st["remaining"])
        elif is_over:
            ring_hex = "#e0af68"
            phase_lbl = "FLOW OVERTIME"
            prog = 1.0
            time_str = fmt_mmss(st.get("overtimeSec", 0), plus_prefix=True)
        elif mode in ("flow", "stopwatch"):
            ring_hex = tag_hex
            phase_lbl = "DEEP FLOW" if mode == "flow" else "STOPWATCH"
            elapsed = self._current_elapsed_work_sec() if is_running else int(st.get("remaining", 0))
            prog = (elapsed % 3600) / 3600.0
            time_str = fmt_mmss(elapsed)
        else:
            ring_hex = tag_hex
            phase_lbl = "FOCUS"
            denom = max(1, st["workSec"])
            prog = st["remaining"] / denom
            time_str = fmt_mmss(st["remaining"])

        rounds = max(1, int(st.get("roundsBeforeLong", 4)))
        cyc = (int(st.get("cycles", 0)) % rounds) + 1
        sub_lbl = f"#{st.get('activeTag', 'Work')} · Round {cyc}/{rounds}"

        if self.main_win:
            self.main_win.dial.update_visuals(
                time_str, phase_lbl, sub_lbl, prog, ring_hex, is_running, is_over, is_locked
            )

            # Flow Hint Label
            if is_over or (phase == "work" and mode == "flow" and is_running):
                elapsed = self._current_elapsed_work_sec()
                ratio = max(2, int(st.get("flowBreakRatio", 5)))
                earned = max(60, int(round((elapsed / ratio) / 30.0) * 30))
                self.main_win.lbl_flow_hint.set_text(
                    f"Proportional Break Earned: {store.fmt_duration_human(earned)} (1:{ratio} ratio)"
                )
                self.main_win.lbl_flow_hint.set_visible(True)
                self.main_win.btn_flow_finish.set_label(f"Finish & Break ({store.fmt_duration_human(earned)})")
                self.main_win.btn_flow_finish.set_visible(True)
            elif phase == "work" and mode == "stopwatch" and is_running:
                self.main_win.lbl_flow_hint.set_visible(False)
                self.main_win.btn_flow_finish.set_label("Finish & Log")
                self.main_win.btn_flow_finish.set_visible(True)
            else:
                self.main_win.lbl_flow_hint.set_visible(False)
                self.main_win.btn_flow_finish.set_visible(False)

        if self.pip_win and self.pip_win.get_visible():
            self.pip_win.update_ui(
                time_str,
                st.get("activeTask", "General Focus"),
                st.get("activeTag", "Work"),
                is_running,
                is_over,
                phase,
                st["lockIn"],
            )

    def refresh_all_views(self):
        st = self.state
        w = self.main_win
        if not w:
            return

        # DND header badge
        dnd_now = bool(st.get("dndActiveByFocus")) or NotificationShield.is_dnd_on()
        w.lbl_dnd_pill.remove_css_class("dnd-pill-active")
        if st.get("dndActiveByFocus"):
            w.lbl_dnd_pill.set_text("DND Shield Active")
            w.lbl_dnd_pill.add_css_class("dnd-pill-active")
        elif dnd_now:
            w.lbl_dnd_pill.set_text("DND On (Manual)")
        else:
            w.lbl_dnd_pill.set_text("DND Off")

        # Today pill
        w.lbl_today_pill.set_text(
            f"Today {st['todaySessions']}/{st['targetSessions']} · {store.fmt_duration_human(st['todayFocusSeconds'])} · 🔥 {st['streakDays']}d"
        )

        # Mode buttons & inline switches synced without re-emitting signals
        self._syncing_ui = True
        try:
            for k, b in w.mode_buttons.items():
                if b.get_active() != (k == st["mode"]):
                    b.set_active(k == st["mode"])

            w.sw_soft_end[1].set_active(bool(st.get("softEndEnabled", False)))
            w.sw_lock_in[1].set_active(bool(st.get("lockIn", False)))
            w.sw_auto_brk[1].set_active(bool(st.get("autoStartBreak", False)))
            w.sw_auto_foc[1].set_active(bool(st.get("autoStartFocus", False)))
        finally:
            self._syncing_ui = False

        # Controls sensitivity & labels
        is_brk = st["phase"] in ("short_break", "long_break")
        locked_active = bool(st["lockIn"] and st["running"] and not is_brk)

        if st["running"]:
            w.btn_main_action.set_label("Locked In" if locked_active else "Pause")
        else:
            if is_brk:
                w.btn_main_action.set_label("Start Break")
            elif st["mode"] == "pomodoro" and st["remaining"] < st["workSec"]:
                w.btn_main_action.set_label("Resume Focus")
            else:
                w.btn_main_action.set_label("Start Focus")

        w.btn_main_action.set_sensitive(not locked_active)
        w.btn_skip.set_sensitive(not locked_active)
        w.btn_reset.set_sensitive(not locked_active)
        w.btn_add5.set_visible(st["mode"] == "pomodoro" or is_brk)
        w.preset_box.set_visible(st["mode"] == "pomodoro" and not is_brk)
        w.hold_abort_box.set_visible(locked_active)

        w.rebuild_todo_list(store.load_todos())
        self.refresh_countdown_visuals()


if __name__ == "__main__":
    app = CarbonFocusApp()
    sys.exit(app.run(sys.argv))
