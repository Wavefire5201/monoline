#!/usr/bin/env python3
"""A minimal MPRIS player for tests: fake-mpris.py STATUS [TITLE] [ARTIST]. STATUS is Playing, Paused, or
PlayThenPause (plays for 1 s, then pauses: monoline shows only players that have played)."""

import os
import sys
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

mode = sys.argv[1] if len(sys.argv) > 1 else "Playing"
state = {"status": "Playing" if mode == "PlayThenPause" else mode}
title = sys.argv[2] if len(sys.argv) > 2 else "aruarian dance"
artist = sys.argv[3] if len(sys.argv) > 3 else "nujabes"
P, ROOT = "org.mpris.MediaPlayer2.Player", "org.mpris.MediaPlayer2"


class Player(dbus.service.Object):
    def props(self, iface):
        if iface == ROOT:
            return {"Identity": "fake", "CanQuit": False, "CanRaise": False, "HasTrackList": False}
        return {
            "PlaybackStatus": state["status"],
            "Position": dbus.Int64(161_000_000),
            "CanPlay": True,
            "CanPause": True,
            "CanGoNext": True,
            "CanGoPrevious": True,
            "CanControl": True,
            "CanSeek": False,
            "Rate": 1.0,
            "Volume": 1.0,
            "Metadata": dbus.Dictionary(
                {
                    "mpris:trackid": dbus.ObjectPath("/t/1"),
                    "xesam:title": title,
                    "xesam:artist": dbus.Array([artist], signature="s"),
                    "mpris:length": dbus.Int64(247_000_000),
                },
                signature="sv",
            ),
        }

    @dbus.service.method(dbus.PROPERTIES_IFACE, in_signature="ss", out_signature="v")
    def Get(self, iface, prop):
        return self.props(iface)[prop]

    @dbus.service.method(dbus.PROPERTIES_IFACE, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface):
        return self.props(iface)

    @dbus.service.signal(dbus.PROPERTIES_IFACE, signature="sa{sv}as")
    def PropertiesChanged(self, iface, changed, invalidated):
        pass

    def pause(self):
        state["status"] = "Paused"
        self.PropertiesChanged(P, {"PlaybackStatus": state["status"]}, [])
        return False

    @dbus.service.method(dbus.PROPERTIES_IFACE, in_signature="ssv")
    def Set(self, iface, prop, value):
        pass


DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
name = dbus.service.BusName(f"org.mpris.MediaPlayer2.fake{os.getpid()}", bus)
player = Player(bus, "/org/mpris/MediaPlayer2")
if mode == "PlayThenPause":
    GLib.timeout_add(1000, player.pause)
GLib.MainLoop().run()
