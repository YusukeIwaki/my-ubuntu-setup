// GNOME ties the 3-finger vertical gesture direction to the touchpad "natural-scroll" setting.
// With natural scroll OFF, swipe DOWN opens the overview. This flips only the overview gesture
// so swipe UP opens it, without touching 2-finger scroll direction.
import Gio from 'gi://Gio';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class SwipeUpOverviewExtension extends Extension {
    enable() {
        const gesture = Main.overview._swipeTracker?._touchpadGesture;
        if (!gesture) {
            console.warn('swipe-up-overview: overview touchpad gesture not found');
            return;
        }
        const real = new Gio.Settings({schema_id: 'org.gnome.desktop.peripherals.touchpad'});
        this._gesture = gesture;
        this._original = gesture._touchpadSettings;
        // TouchpadSwipeGesture reads natural-scroll on every event; report it inverted.
        gesture._touchpadSettings = {
            get_boolean: key => key === 'natural-scroll' ? !real.get_boolean(key) : real.get_boolean(key),
        };
    }

    disable() {
        if (this._gesture && this._original)
            this._gesture._touchpadSettings = this._original;
        this._gesture = null;
        this._original = null;
    }
}
