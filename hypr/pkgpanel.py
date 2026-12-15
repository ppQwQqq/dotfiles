#!/usr/bin/env python3
"""Frosted-glass package viewer for Super+Y.

Everything installed on the system in one place. yay installs go into
the pacman database too (yay is just a frontend), so pacman queries cover
both: -Qi for the full list, -Qm marks the AUR/foreign packages (what yay
typically built), -Qe explicit installs, -Qdt orphans.

- Launched with no args: shows the panel; if another instance is already
  running it is terminated instead, so the keybinding acts as a toggle.
- Type in the search box to filter (name or description); segmented
  buttons switch All / Explicit / AUR / Orphans; click column headers to
  sort; double-click a row to copy the package name.
- Close with Esc, the header ✕, or Super+Y again.
"""
import os
import re
import subprocess
import threading

from gtk4_panel import Adw, Gdk, Gio, GLib, Gtk, Pango, add_escape_handler, install_css, place_window, setup_prgname

setup_prgname("pkgpanel")

WIDTH, HEIGHT = 780, 560
FONT = '"FiraCode Nerd Font Propo", "Noto Sans CJK SC", sans-serif'

F_EXPLICIT, F_FOREIGN, F_ORPHAN = 1, 2, 4

CSS = f"""
* {{
    font-family: {FONT};
    font-size: 13px;
    outline-width: 0;
}}
window {{ background: transparent; }}
viewport, scrolledwindow {{ background: transparent; }}

.card {{
    background: rgba(22, 24, 33, 0.72);
    border: 1px solid rgba(255, 255, 255, 0.09);
    border-radius: 14px;
    color: #dfe2ee;
    transition: border-color 200ms ease, box-shadow 200ms ease;
}}

/* ---- header ---- */
.hdr {{ padding: 12px 10px 6px 16px; }}
.title {{ font-size: 15px; font-weight: 700; color: #c0caf5; }}
.gear {{
    background: transparent; border: none; border-radius: 8px;
    color: #9aa1b5; padding: 2px 6px; font-size: 15px;
}}
.gear:hover {{ background: rgba(255, 255, 255, 0.10); color: #dfe2ee; }}
separator {{ background: rgba(255, 255, 255, 0.07); min-height: 1px; }}

/* ---- stats + filters + search ---- */
.bar {{ padding: 8px 12px 4px 16px; }}
.stats {{ color: #9aa1b5; font-size: 11.5px; }}
.stats .accent {{ color: #7aa2f7; }}
.seg {{
    background: rgba(255, 255, 255, 0.05);
    border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 9px;
    color: #9aa1b5; font-size: 12px; padding: 4px 12px;
}}
.seg:hover {{ background: rgba(255, 255, 255, 0.10); }}
.seg:checked {{
    background: rgba(122, 162, 247, 0.20);
    border-color: rgba(122, 162, 247, 0.45);
    color: #7aa2f7;
}}
entry {{
    background: rgba(255, 255, 255, 0.05);
    border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 10px;
    color: #dfe2ee; padding: 4px 10px;
    caret-color: #7aa2f7; font-size: 12.5px;
    box-shadow: none;
}}
entry:focus {{ border-color: rgba(122, 162, 247, 0.45); }}
entry image {{ color: #9aa1b5; }}
.hint {{ color: #565f89; font-size: 10.5px; }}

/* ---- package table ---- */
.pkglist {{ padding: 4px 8px; }}
.row {{ padding: 5px 8px; border-radius: 8px; color: #b7bdd1; }}
.row:hover {{ background: rgba(255, 255, 255, 0.06); }}
.row.selected {{ background: rgba(122, 162, 247, 0.25); color: #ffffff; }}
.row.selected label {{ color: #ffffff; }}
.table-head {{ border-radius: 0; color: #9aa1b5; font-weight: 700; font-size: 11px; padding: 5px 8px; }}
.table-head:hover {{ color: #c0caf5; }}

/* ---- detail footer ---- */
.detail {{ padding: 6px 16px 12px; }}
.d-title {{ font-weight: 700; color: #c0caf5; }}
.d-desc {{ color: #9aa1b5; font-size: 12px; }}
.d-meta {{ color: #565f89; font-size: 11px; }}
.card.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.18); }}
.card.light.focused {{ border-color: rgba(122,162,247,.50); box-shadow: 0 0 12px 2px rgba(122,162,247,.15); }}
.focus-indicator {{ font-size: 9px; color: #7aa2f7; padding: 0 4px; opacity: 0; transition: opacity 200ms ease; }}
.focused .focus-indicator {{ opacity: 1; }}
"""


def run(cmd, timeout=20):
    try:
        return subprocess.run(cmd, capture_output=True, text=True,
                              timeout=timeout).stdout
    except Exception:
        return ""


def sh(*cmd):
    return run(cmd, timeout=5).strip()


def set_class(widget, name, on):
    if on:
        widget.add_css_class(name)
    else:
        widget.remove_css_class(name)


def human(b):
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if b < 1024 or unit == "TiB":
            return f"{b:.2f} {unit}" if unit != "B" else f"{int(b)} B"
        b /= 1024


def to_bytes(s):
    m = re.match(r"([\d.]+)\s*(B|KiB|MiB|GiB)", s or "")
    if not m:
        return 0.0
    return float(m.group(1)) * {"B": 1, "KiB": 1024, "MiB": 1024 ** 2,
                                "GiB": 1024 ** 3}[m.group(2)]


def place_centered():
    """Center the panel on the monitor the cursor is on (self-positioned,
    like the sibling panels — Lua move rules don't apply in 0.56)."""
    import json
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    if not sig:
        return

    def attempt(retries=10):
        try:
            def ask(*cmd):
                return json.loads(sh("hyprctl", "-i", sig, *cmd))
            mon = next((m for m in ask("monitors", "-j") if m.get("focused")),
                       None)
            me = next((c for c in ask("clients", "-j")
                       if c.get("pid") == os.getpid()), None)
            if mon and me:
                # monitors -j is physical pixels; window coords are logical.
                mscale = mon.get("scale") or 1
                x = mon["x"] + int((mon["width"] / mscale - w) // 2)
                y = mon["y"] + int((mon["height"] / mscale - h) // 2)
                lua = (f'hl.dsp.window.move({{ window = "address:'
                       f'{me["address"]}", x = {x}, y = {y} }})')
                sh("hyprctl", "-i", sig, "dispatch", lua)
            elif retries:
                GLib.timeout_add(150, attempt, retries - 1)
        except Exception:
            pass

    GLib.timeout_add(150, attempt, 10)


# ---- pacman data ----------------------------------------------------------

def parse_qi(text):
    """Parse `pacman -Qi` blocks into dicts (continuation lines are
    indented to the value column and have no field name)."""
    pkgs, cur, last = [], {}, None
    for ln in text.splitlines():
        if not ln.strip():
            if cur.get("Name"):
                pkgs.append(cur)
            cur, last = {}, None
            continue
        if ln.startswith("          "):        # continuation line
            if last:
                cur[last] += " " + ln.strip()
            continue
        m = re.match(r"^([A-Za-z][\w /]*?)\s*:\s(.*)$", ln)
        if m:
            last = m.group(1).strip()
            cur[last] = m.group(2).strip()
    if cur.get("Name"):
        pkgs.append(cur)
    return pkgs


def name_set(*flag):
    """Installed-package name sets; pacman -Qx prints "name version" per
    line, so take the first field."""
    names = set()
    for ln in sh("pacman", "-Q" + "".join(flag)).splitlines():
        parts = ln.split()
        if parts:
            names.add(parts[0])
    return names


def collect():
    pkgs = parse_qi(run(["pacman", "-Qi"]))
    explicit = name_set("e")
    foreign = name_set("m")
    orphans = name_set("dt")
    rows, total = [], 0.0
    for p in pkgs:
        name = p.get("Name", "")
        bytes_ = to_bytes(p.get("Installed Size", ""))
        total += bytes_
        flags = ((F_EXPLICIT if name in explicit else 0)
                 | (F_FOREIGN if name in foreign else 0)
                 | (F_ORPHAN if name in orphans else 0))
        rows.append((name,
                     p.get("Version", ""),
                     human(bytes_),
                     ("<span foreground='#e0af68'>AUR</span>"
                      if flags & F_FOREIGN else "repo"),
                     "explicit" if flags & F_EXPLICIT else "dependency",
                     bytes_,
                     p.get("Description", ""),
                     p.get("Install Date", ""),
                     flags,
                     p.get("Depends On", "None")))
    rows.sort(key=lambda r: r[0])
    return rows, total, len(explicit), len(foreign), len(orphans)


# name, version, size_disp, origin, reason, bytes, desc, date, flags, depends

class Panel(Adw.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="Packages")
        self.set_decorated(False); self.set_default_size(WIDTH, HEIGHT)
        self.query=""; self.mode=0; self.rows=[]; self.visible_rows=[]; self.sort_key=0; self.sort_reverse=False; self.selected_name=None; self._changing_seg=False
        add_escape_handler(self)
        card=Gtk.Box(orientation=Gtk.Orientation.VERTICAL); card.add_css_class("card")
        hdr=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=4); hdr.add_css_class("hdr")
        title=Gtk.Label(label="󰏖  Packages",xalign=0); title.add_css_class("title"); title.set_hexpand(True); hdr.append(title)
        self.refresh_btn=Gtk.Button(label="󰑐"); self.refresh_btn.add_css_class("gear"); self.refresh_btn.set_tooltip_text("Reload package list"); self.refresh_btn.connect("clicked",lambda *_:self.start_load()); hdr.append(self.refresh_btn)
        focus_dot=Gtk.Label(label="●"); focus_dot.add_css_class("focus-indicator"); focus_dot.set_tooltip_text("Window focused"); hdr.append(focus_dot)
        close=Gtk.Button(label="󰅖"); close.add_css_class("gear"); close.connect("clicked",lambda *_:self.close()); hdr.append(close); card.append(hdr); card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        bar=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=10); bar.add_css_class("bar")
        self.stats=Gtk.Label(label="loading packages…",xalign=0); self.stats.add_css_class("stats"); self.stats.set_hexpand(True); bar.append(self.stats)
        self.segs=[]
        for mode_val,label in ((0,"All"),(F_EXPLICIT,"Explicit"),(F_FOREIGN,"AUR"),(F_ORPHAN,"Orphans")):
            b=Gtk.ToggleButton(label=label); b.add_css_class("seg"); b.connect("toggled",lambda btn,m=mode_val:self._pick_seg(btn,m)); bar.append(b); self.segs.append((b,mode_val))
        self.entry=Gtk.Entry(); self.entry.set_placeholder_text("Search name or description…"); self.entry.set_width_chars(22); self.entry.connect("changed",self._on_search); bar.append(self.entry); card.append(bar)
        heads=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=8); heads.add_css_class("table-head")
        for idx,label,expand in ((0,"Name",True),(1,"Version",False),(2,"Size",False),(3,"Origin",False),(4,"Reason",False)):
            b=Gtk.Button(label=label); b.add_css_class("gear"); b.set_hexpand(expand); b.connect("clicked",lambda _,i=idx:self._sort(i)); heads.append(b)
        card.append(heads)
        self.list=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=1); self.list.add_css_class("pkglist")
        self.segs[0][0].set_active(True)
        scroll=Gtk.ScrolledWindow(); scroll.set_policy(Gtk.PolicyType.AUTOMATIC,Gtk.PolicyType.AUTOMATIC); scroll.set_child(self.list); scroll.set_vexpand(True); card.append(scroll)
        self.detail=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=2); self.detail.add_css_class("detail"); self.d_title=Gtk.Label(label="Select a package · double-click copies the name",xalign=0); self.d_title.add_css_class("d-title"); self.d_desc=Gtk.Label(xalign=0); self.d_desc.add_css_class("d-desc"); self.d_desc.set_ellipsize(Pango.EllipsizeMode.END); self.d_meta=Gtk.Label(xalign=0); self.d_meta.add_css_class("d-meta"); self.detail.append(self.d_title); self.detail.append(self.d_desc); self.detail.append(self.d_meta); card.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)); card.append(self.detail); self.set_content(card)
        self.connect("notify::is-active", self._on_active_changed)
        self._on_active_changed(self, None)

    def _on_active_changed(self, window, _pspec):
        set_class(self.get_content(), "focused", window.is_active())

    def start_load(self):
        self.stats.set_text("loading packages…"); self.refresh_btn.set_sensitive(False); threading.Thread(target=lambda:GLib.idle_add(self._populate,collect()),daemon=True).start()
    def _populate(self,data):
        rows,total,n_explicit,n_foreign,n_orphan=data; self.rows=rows; self.stats.set_markup(f"<span foreground='#c0caf5'>{len(rows)}</span> packages · <span foreground='#c0caf5'>{n_explicit}</span> explicit · <span foreground='#e0af68'>{n_foreign}</span> AUR · {n_orphan} orphans · <span foreground='#7aa2f7'>{human(total)}</span> total"); self.refresh_btn.set_sensitive(True); self._rebuild(); return False
    def _pick_seg(self,button,mode):
        if self._changing_seg:
            return
        if button.get_active():
            self.mode=mode
            self._changing_seg=True
            for other,_mode in self.segs:
                if other is not button and other.get_active():
                    other.set_active(False)
            self._changing_seg=False
            self._rebuild()
        else:
            self._changing_seg=True
            button.set_active(True)
            self._changing_seg=False
    def _on_search(self,entry): self.query=entry.get_text().strip().lower(); self._rebuild()
    def _sort(self,key):
        self.sort_reverse=not self.sort_reverse if self.sort_key==key else False; self.sort_key=key; self._rebuild()
    def _rebuild(self):
        for child in list_children(self.list): self.list.remove(child)
        rows=[r for r in self.rows if (not self.mode or r[8]&self.mode) and (not self.query or self.query in r[0].lower() or self.query in (r[6] or '').lower())]
        key_fn = (lambda r: r[5]) if self.sort_key == 2 else (lambda r: r[self.sort_key])
        rows.sort(key=key_fn, reverse=self.sort_reverse); self.visible_rows=rows
        for row in rows: self.list.append(self._row_widget(row))
        if self.selected_name not in {row[0] for row in rows}: self.selected_name=None
        self.stats.set_tooltip_text(f"{len(rows)} shown")
    def _row_widget(self,row):
        box=Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL,spacing=8); box.add_css_class("row")
        vals=(row[0],row[1],row[2],"AUR" if row[8]&F_FOREIGN else "repo",row[4])
        for i,val in enumerate(vals):
            label=Gtk.Label(label=str(val),xalign=0 if i!=2 else 1); label.set_hexpand(i==0); label.set_ellipsize(Pango.EllipsizeMode.END); box.append(label)
        click=Gtk.GestureClick()
        click.connect("pressed",lambda _gesture,n_press,_x,_y:self._activate_row(row, box, n_press))
        box.add_controller(click)
        if row[0] == self.selected_name: box.add_css_class("selected")
        return box
    def _activate_row(self,row, box, n_press):
        self._select(row)
        for child in list_children(self.list): child.remove_css_class("selected")
        box.add_css_class("selected")
        if n_press == 2: self._copy(row)
    def _select(self,row):
        self.selected_name=row[0]
        name,ver,_sz,_origin,reason,bytes_,desc,date,flags,dep=row; self.d_title.set_text(name); self.d_desc.set_text(desc or ''); self.d_meta.set_text(f"{ver} · {'AUR' if flags&F_FOREIGN else 'repo'} · {reason} · {human(bytes_)} · {date} · depends: {dep}")
    def _copy(self,row):
        display=Gdk.Display.get_default()
        if display: display.get_clipboard().set(row[0])
    @staticmethod
    def _on_key(_c,keyval,_keycode,_state): return keyval==Gdk.KEY_Escape

def list_children(widget):
    child=widget.get_first_child()
    while child:
        nxt=child.get_next_sibling(); yield child; child=nxt

def other_panels():
    me=os.getpid(); out=[]
    for entry in os.listdir('/proc'):
        if not entry.isdigit() or int(entry)==me: continue
        try: argv=open(f'/proc/{entry}/cmdline','rb').read().decode(errors='replace').split('\0')
        except OSError: continue
        if argv and 'python' in argv[0] and any(a.endswith('pkgpanel.py') for a in argv[1:]): out.append(int(entry))
    return out

def main():
    others=other_panels()
    if others:
        for pid in others:
            try: os.kill(pid,15)
            except OSError: pass
        return
    install_css(CSS); app=Adw.Application(application_id='org.hyprland.pkgpanel',flags=Gio.ApplicationFlags.NON_UNIQUE)
    def activate(application):
        panel=Panel(application); panel.present(); place_window(panel,WIDTH,HEIGHT,mode='center'); panel.start_load()
    app.connect('activate',activate); app.run(None)
if __name__=='__main__': main()
