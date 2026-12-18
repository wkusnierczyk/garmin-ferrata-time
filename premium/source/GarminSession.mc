using Toybox.Activity;
using Toybox.ActivityRecording;
using Toybox.FitContributor;

import Toybox.Lang;

// The watch's own activity (ActivityRecording, #53): Mountaineering, named after the route's short name.
// Only in Ferrata Premium (and the development build): Ferrata (Lite) records nothing (#255, #295) and
// Ferrata Demo never records (#140), and neither asks for the Fit permissions. Premium's directory
// keeps it out of Lite, (:nodemo) out of the demo.
(:nodemo)
class GarminSession extends FitSession {

    var session as ActivityRecording.Session;

    function initialize(name as String) {
        FitSession.initialize();
        session = ActivityRecording.createSession({:sport => Activity.SPORT_MOUNTAINEERING, :name => name});
    }

    function start() as Void { session.start(); }

    function stop() as Void { session.stop(); }

    function addLap() as Void { session.addLap(); }

    function save() as Boolean { return session.save(); }

    function discard() as Void { session.discard(); }

    function field(name as String, id as Number, type as Number, mesg as Number, count as Number, units as String) as FitField {
        return new GarminField(session.createField(name, id, type as FitContributor.DataType,
            {:mesgType => mesg, :count => count, :units => units}));
    }
}

(:nodemo)
class GarminField extends FitField {

    var field as FitContributor.Field;

    function initialize(f as FitContributor.Field) {
        FitField.initialize();
        field = f;
    }

    function set(v as Object) as Void {
        FitField.set(v);
        field.setData(v);
    }
}
