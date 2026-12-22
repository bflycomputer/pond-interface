#!/usr/bin/env python3
import json
import os
import sys

from gi.repository import Gio, GLib

FPRINT = 'net.reactivated.Fprint'
DEVICE = FPRINT + '.Device'
PROPERTIES = 'org.freedesktop.DBus.Properties'


def emit(**message):
    print(json.dumps(message), flush=True)


class Reader:
    def __init__(self):
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
        self.loop = GLib.MainLoop()
        self.claimed = False
        self.path = self.call(FPRINT, '/net/reactivated/Fprint/Manager', FPRINT + '.Manager', 'GetDefaultDevice')[0]

    def call(self, name, path, interface, method, args=None, timeout=-1):
        return self.bus.call_sync(name, path, interface, method, args, None,
                                  Gio.DBusCallFlags.NONE, timeout, None).unpack()

    def device(self, method, *args):
        return self.call(FPRINT, self.path, DEVICE, method, GLib.Variant(f'({"s" * len(args)})', args))

    def fingers(self):
        try:
            return self.device('ListEnrolledFingers', '')[0]
        except GLib.Error as error:
            if Gio.DBusError.get_remote_error(error) != FPRINT + '.Error.NoEnrolledPrints':
                raise
            return []

    def authorized(self, interactive):
        subject = ('system-bus-name', {'name': GLib.Variant('s', self.bus.get_unique_name())})
        request = GLib.Variant('((sa{sv})sa{ss}us)', (
            subject, 'net.reactivated.fprint.device.enroll', {}, int(interactive), ''))
        try:
            return self.call('org.freedesktop.PolicyKit1', '/org/freedesktop/PolicyKit1/Authority',
                             'org.freedesktop.PolicyKit1.Authority', 'CheckAuthorization',
                             request, GLib.MAXINT32)[0][0]
        except GLib.Error:
            return False

    def enroll(self, finger):
        if not self.authorized(False):
            emit(prompting=True)
            allowed = self.authorized(True)
            emit(prompting=False)
            if not allowed:
                return
        emit(started=True)
        try:
            self.device('Claim', '')
            self.claimed = True
            emit(stages=self.call(FPRINT, self.path, PROPERTIES, 'Get',
                                  GLib.Variant('(ss)', (DEVICE, 'num-enroll-stages')))[0])
            self.device('EnrollStart', finger)
        except GLib.Error:
            self.finish('enroll-failed')

    def delete(self, finger):
        if self.authorized(True):
            self.device('Claim', '')
            self.device('DeleteEnrolledFinger', finger)
            self.device('Release')

    def stop(self):
        if not self.claimed:
            return
        self.claimed = False
        for method in ('EnrollStop', 'Release'):
            try:
                self.device(method)
            except GLib.Error:
                pass

    def finish(self, result):
        self.stop()
        emit(fingers=self.fingers(), result=result, done=True)

    def status(self, bus, sender, path, interface, signal, args):
        result, done = args.unpack()
        if not self.claimed:
            return
        if done:
            self.finish(result)
        else:
            emit(result=result, done=False)

    def finger(self, bus, sender, path, interface, signal, args):
        if self.claimed and args.unpack()[1].get('finger-present'):
            emit(touching=True)

    def session(self, bus, sender, path, interface, signal, args):
        if self.claimed and args.unpack()[1].get('LockedHint'):
            self.finish('enroll-failed')

    def read(self, fd, condition):
        data = os.read(fd, 4096)
        if not data:
            self.loop.quit()
            return False
        for line in data.decode().splitlines():
            command, _, finger = line.partition(' ')
            if command == 'enroll':
                self.enroll(finger)
            elif command == 'stop':
                self.stop()
            elif command == 'list':
                emit(fingers=self.fingers())
        return True

    def run(self):
        emit(fingers=self.fingers())
        none = Gio.DBusSignalFlags.NONE
        self.bus.signal_subscribe(FPRINT, DEVICE, 'EnrollStatus', self.path, None, none, self.status)
        self.bus.signal_subscribe(FPRINT, PROPERTIES, 'PropertiesChanged', self.path, DEVICE, none, self.finger)
        self.bus.signal_subscribe('org.freedesktop.login1', PROPERTIES, 'PropertiesChanged', None,
                                  'org.freedesktop.login1.Session', none, self.session)
        GLib.io_add_watch(sys.stdin.fileno(), GLib.IO_IN | GLib.IO_HUP, self.read)
        self.loop.run()


if __name__ == '__main__':
    try:
        reader = Reader()
    except GLib.Error:
        emit(fingers=None)
        sys.exit()
    if len(sys.argv) > 1:
        reader.delete(sys.argv[1])
    else:
        reader.run()
