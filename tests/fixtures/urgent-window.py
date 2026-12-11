# A Wayland window (GTK) that asks for attention after DELAY seconds the way a browser does when it
# opens a tab: it asks to be activated (xdg-activation), and Hyprland, which doesn't hand focus over,
# marks it urgent. Usage: urgent-window.py CLASS [DELAY]
import os
import sys

os.environ["GDK_BACKEND"] = "wayland"
import gi  # noqa: E402

gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk  # noqa: E402

GLib.set_prgname(sys.argv[1])  # the Wayland app id
w = Gtk.Window(title=sys.argv[1])
w.set_default_size(300, 200)
w.connect("destroy", Gtk.main_quit)
w.show_all()
GLib.timeout_add(int(float(sys.argv[2] if len(sys.argv) > 2 else 2) * 1000), lambda: w.present() or False)
Gtk.main()
