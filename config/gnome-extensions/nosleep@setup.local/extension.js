// Top-bar toggle: when ON, blocks idle lock/blank, suspend and lid-close suspend.
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';


export default class NoSleepExtension extends Extension {
    enable() {
        this._lid = null;      // logind inhibitor fd (as stream)
        this._cookie = 0;      // gnome-session inhibit cookie
        this._button = new PanelMenu.Button(0.0, 'No Sleep', true);
        const icon = name => new Gio.FileIcon({file: Gio.File.new_for_path(`${this.path}/icons/${name}-symbolic.svg`)});
        this._iconOff = icon('zzz');    // sleep works normally
        this._iconOn = icon('coffee');  // staying awake
        this._icon = new St.Icon({gicon: this._iconOff, style_class: 'system-status-icon'});
        this._button.add_child(this._icon);
        this._button.connect('button-release-event', () => this._toggle());
        this._button.connect('touch-event', (_a, ev) => {
            if (ev.type() === Clutter.EventType.TOUCH_END)
                return this._toggle();
            return Clutter.EVENT_PROPAGATE;
        });
        Main.panel.addToStatusArea(this.uuid, this._button, 0, 'right');
        this._update();
    }

    disable() {
        this._release();
        this._button?.destroy();
        this._button = null;
        this._icon = null;
    }

    get _active() {
        return this._lid !== null || this._cookie !== 0;
    }

    _toggle() {
        if (this._active) {
            this._release();
            Main.notify('Sleep enabled', 'Normal lock and suspend restored');
        } else {
            try {
                this._acquire();
                Main.notify('Sleep disabled', 'No lock, screen-off or suspend (lid close included)');
            } catch (e) {
                this._release();
                Main.notify('No Sleep: failed', e.message);
            }
        }
        this._update();
        return Clutter.EVENT_STOP;
    }

    _acquire() {
        // logind: block system sleep and lid-switch handling
        const [res, fdList] = Gio.DBus.system.call_with_unix_fd_list_sync(
            'org.freedesktop.login1', '/org/freedesktop/login1',
            'org.freedesktop.login1.Manager', 'Inhibit',
            new GLib.Variant('(ssss)', ['sleep:handle-lid-switch', 'No Sleep Toggle',
                'User disabled sleep', 'block']),
            new GLib.VariantType('(h)'), Gio.DBusCallFlags.NONE, -1, null, null);
        const fd = fdList.steal_fds()[res.deep_unpack()[0]];
        this._lid = Gio.UnixInputStream.new(fd, true);

        // gnome-session: block idle (lock/blank) and suspend (4 = suspend, 8 = idle)
        const r = Gio.DBus.session.call_sync(
            'org.gnome.SessionManager', '/org/gnome/SessionManager',
            'org.gnome.SessionManager', 'Inhibit',
            new GLib.Variant('(susu)', ['nosleep', 0, 'User disabled sleep', 4 | 8]),
            new GLib.VariantType('(u)'), Gio.DBusCallFlags.NONE, -1, null);
        this._cookie = r.deep_unpack()[0];
    }

    _release() {
        if (this._cookie) {
            try {
                Gio.DBus.session.call_sync(
                    'org.gnome.SessionManager', '/org/gnome/SessionManager',
                    'org.gnome.SessionManager', 'Uninhibit',
                    new GLib.Variant('(u)', [this._cookie]),
                    null, Gio.DBusCallFlags.NONE, -1, null);
            } catch (e) {
                logError(e, 'nosleep: Uninhibit failed');
            }
            this._cookie = 0;
        }
        if (this._lid) {
            this._lid.close(null);
            this._lid = null;
        }
    }

    _update() {
        if (!this._icon)
            return;
        this._icon.gicon = this._active ? this._iconOn : this._iconOff;
        this._icon.style = this._active ? 'color: #e5a50a;' : '';
    }
}
