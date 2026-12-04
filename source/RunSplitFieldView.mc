import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.UserProfile;
import Toybox.WatchUi;
import Toybox.Application;
import Toybox.Attention;

// One full-screen data field: heart rate (colored by zone) on top,
// pace in the middle, and time left in the current workout step on the bottom.
// If no timed workout step is active, the bottom shows total timer instead.
class RunSplitFieldView extends WatchUi.DataField {
    hidden var mHeartRate as Number? = null;
    hidden var mSpeed as Float? = null; // meters per second
    hidden var mTimerMs as Number = 0; // total activity timer in ms
    hidden var mStepStartMs as Number = 0; // timer value when the current step began
    hidden var mStepDurationSec as Number? = null; // planned length of the current step
    hidden var mStepKey as String = ""; // used to detect when the step changes
    hidden var mZones as Array<Number>? = null; // [z1 min, z1 max, z2 max, z3 max, z4 max, z5 max]
    hidden var mDistanceM as Float = 0.0; // total distance in meters
    hidden var mHalfwayFired as Boolean = false; // so the alert only fires once
    hidden var mTurnUntilMs as Number = 0; // show "TURN" until this timer value
    // Set to true to fake a short workout in the simulator.
    // MUST be false before building for the watch.
    const FAKE_WORKOUT = false;

    function initialize() {
        DataField.initialize();
        mZones = UserProfile.getHeartRateZones(UserProfile.getCurrentSport());
    }

    // Called about once per second with the latest activity data.
    function compute(info as Activity.Info) as Void {
        mHeartRate = info.currentHeartRate;
        mSpeed = info.currentSpeed;
        var d = info.elapsedDistance;
        mDistanceM = d != null ? d : 0.0;
        var t = info.timerTime;
        mTimerMs = t != null ? t : 0;
        updateStep();
        checkHalfway();
    }

    // The API gives the current step's planned duration but not how long
    // we've been in it, so we record the timer value whenever the step changes.
    hidden function updateStep() as Void {
        mStepDurationSec = null;
        if (FAKE_WORKOUT) {
            updateFakeStep();
            return;
        }
        if (!(Activity has :getCurrentWorkoutStep)) {
            return;
        }
        var stepInfo = Activity.getCurrentWorkoutStep();
        if (stepInfo == null) {
            mStepKey = "";
            return;
        }

        var raw = stepInfo.step;
        var step = null;
        if (raw instanceof Activity.WorkoutIntervalStep) {
            step = raw.activeStep;
        } else if (raw instanceof Activity.WorkoutStep) {
            step = raw;
        }

        if (
            step != null &&
            step.durationType == Activity.WORKOUT_STEP_DURATION_TIME
        ) {
            mStepDurationSec = step.durationValue.toNumber();
        }

        var key =
            "" +
            stepInfo.name +
            "|" +
            stepInfo.intensity +
            "|" +
            mStepDurationSec;
        if (!key.equals(mStepKey)) {
            mStepKey = key;
            mStepStartMs = mTimerMs;
            // Check the Debug Console to confirm durationValue is in seconds.
            System.println("New step: " + key);
        }
    }

    // Pretends to be a short 4 step workout so the step countdown
    // and ring can be tested in the simulator.
    hidden function updateFakeStep() as Void {
        var steps = [30, 60, 45, 30]; // seconds: warm up, run, push, cool down
        var elapsed = mTimerMs / 1000;
        var start = 0;
        for (var i = 0; i < steps.size(); i++) {
            if (elapsed < start + steps[i]) {
                mStepDurationSec = steps[i];
                var key = "fake|" + i;
                if (!key.equals(mStepKey)) {
                    mStepKey = key;
                    mStepStartMs = start * 1000;
                    System.println("New step: " + key);
                }
                return;
            }
            start += steps[i];
        }
        mStepKey = ""; // fake workout is over
    }

    // Beeps, vibrates, and flashes TURN once when the timer passes half
    // of the planned workout length from settings (0 turns it off).
    hidden function checkHalfway() as Void {
        if (mHalfwayFired) {
            return;
        }
        var total = Application.Properties.getValue("halfwayMinutes");
        if (!(total instanceof Number) || total <= 0) {
            return;
        }
        if (mTimerMs >= (total * 60000) / 2) {
            mHalfwayFired = true;
            mTurnUntilMs = mTimerMs + 10000;
            if (Attention has :playTone) {
                Attention.playTone(Attention.TONE_ALERT_HI);
            }
            if (Attention has :vibrate) {
                Attention.vibrate([new Attention.VibeProfile(100, 1000)]);
            }
        }
    }

    function onTimerReset() as Void {
        mStepStartMs = 0;
        mStepKey = "";
        mHalfwayFired = false;
        mTurnUntilMs = 0;
    }

    function onUpdate(dc as Dc) as Void {
        var bg = getBackgroundColor();
        var fg =
            bg == Graphics.COLOR_BLACK
                ? Graphics.COLOR_WHITE
                : Graphics.COLOR_BLACK;
        dc.setColor(fg, bg);
        dc.clear();
        drawRing(dc, fg);

        var cx = dc.getWidth() / 2;
        var h = dc.getHeight();
        var center =
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var smallFont = Graphics.FONT_NUMBER_MILD;
        var bigFont = Graphics.FONT_NUMBER_MEDIUM;

        // Heart rate with a heart to its left: filled in the zone color,
        // or hollow when below zone 1.
        var hr = mHeartRate;
        var hrText = hr == null ? "--" : hr.toString();
        var hrY = h * 0.26;
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, hrY, smallFont, hrText, center);
        var heartR = 5;
        var textW = dc.getTextWidthInPixels(hrText, smallFont);

        var heartX = cx - textW / 2 - 2 * heartR - 6;
        var heartY = hrY - 3;
        var zc = zoneColor(hr, Graphics.COLOR_TRANSPARENT);
        if (zc == Graphics.COLOR_TRANSPARENT) {
            // Below zone 1 or no HR yet: hollow heart outline
            dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
            drawHeart(dc, heartX, heartY, heartR);
            dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
            drawHeart(dc, heartX, heartY, heartR - 2);
        } else {
            // In a zone: filled heart in that zone's color
            dc.setColor(zc, Graphics.COLOR_TRANSPARENT);
            drawHeart(dc, heartX, heartY, heartR);
        }

        // Pace, the biggest number on the screen
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.5, bigFont, formatPace(mSpeed), center);

        // Step time left, or total time when there's no timed step
        var secs = mTimerMs / 1000;
        var stepDur = mStepDurationSec;
        if (stepDur != null) {
            secs = stepDur - (mTimerMs - mStepStartMs) / 1000;
        }
        dc.drawText(cx, h * 0.74, smallFont, formatTime(secs), center);

        // Halfway alert: flash TURN for 10 seconds
        if (mTimerMs < mTurnUntilMs) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.88, Graphics.FONT_XTINY, "TURN", center);
        }

        // Warning label for fake workout constant active
        if (FAKE_WORKOUT) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.9, Graphics.FONT_XTINY, "TEST", center);
        }
    }

    hidden function zoneColor(hr as Number?, fallback as Number) as Number {
        var zones = mZones;
        if (hr == null || zones == null || hr < zones[0]) {
            return fallback;
        }
        if (hr <= zones[1]) {
            return Graphics.COLOR_DK_GRAY;
        } // zone 1
        if (hr <= zones[2]) {
            return Graphics.COLOR_BLUE;
        } // zone 2
        if (hr <= zones[3]) {
            return Graphics.COLOR_GREEN;
        } // zone 3
        if (hr <= zones[4]) {
            return Graphics.COLOR_ORANGE;
        } // zone 4
        return Graphics.COLOR_RED; // zone 5
    }

    // Two circles on top plus a triangle underneath make a heart shape.
    hidden function drawHeart(
        dc as Dc,
        x as Numeric,
        y as Numeric,
        r as Number
    ) as Void {
        dc.fillCircle(x - r, y - r / 2, r);
        dc.fillCircle(x + r, y - r / 2, r);
        dc.fillPolygon([
            [x - 2 * r, y],
            [x + 2 * r, y],
            [x, y + 2 * r + 2],
        ]);
    }

    // Ring around the edge showing progress through the current mile (or km).
    // Ring around the edge. In a workout it fills through the current step;
    // on a normal run it fills through the current mile (or km).
    hidden function drawRing(dc as Dc, color as Number) as Void {
        var progress = 0.0;
        var stepDur = mStepDurationSec;
        if (stepDur != null && stepDur > 0) {
            progress = (mTimerMs - mStepStartMs) / 1000.0 / stepDur;
        } else {
            var unit =
                System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE
                    ? 1609.344
                    : 1000.0;
            // No % here: % on a decimal is what crashed the watch before.
            var units = mDistanceM / unit;
            progress = units - units.toNumber();
        }

        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var pen = 8;
        var r = cx - pen / 2 - 1;

        // Thin full circle as the track
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(cx, cy, r);

        // Thick arc from 12 o'clock, clockwise, for progress.
        // Capped at 359 so a full ring never wraps into a zero length arc.
        var deg = (360 * progress).toNumber();
        if (deg > 359) {
            deg = 359;
        }
        if (deg > 0) {
            var end = (90 - deg + 360) % 360;
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pen);
            dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 90, end);
        }
        dc.setPenWidth(1);
    }

    hidden function formatPace(speed as Float?) as String {
        if (speed == null || speed < 0.5) {
            return "--:--";
        }
        var meters =
            System.getDeviceSettings().paceUnits == System.UNIT_STATUTE
                ? 1609.344
                : 1000.0;
        var secPerUnit = (meters / speed).toNumber();
        return (
            (secPerUnit / 60).format("%d") +
            ":" +
            (secPerUnit % 60).format("%02d")
        );
    }

    hidden function formatTime(secs as Number) as String {
        if (secs < 0) {
            secs = 0;
        }
        var hrs = secs / 3600;
        var mins = (secs % 3600) / 60;
        var s = secs % 60;
        if (hrs > 0) {
            return (
                hrs.format("%d") +
                ":" +
                mins.format("%02d") +
                ":" +
                s.format("%02d")
            );
        }
        return mins.format("%d") + ":" + s.format("%02d");
    }
}
