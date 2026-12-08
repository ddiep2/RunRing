# Run Ring

**[Get it on the Connect IQ Store](https://apps.garmin.com/apps/467421ff-b996-4081-b24d-6433b1cc81bf)**

A custom Garmin Connect IQ data field for the Forerunner 55, built because I was tired of pressing buttons mid run to flip between heart rate, pace, and time.

<p align="center">
  <img src="images/wrist.jpeg" width="320" alt="Run Ring on a Forerunner 55 during a workout">
  <img src="images/simulator.png" width="260" alt="Run Ring in the Connect IQ simulator">
</p>

Run Ring puts everything I check on one screen:

1. **Heart rate** with a heart icon: filled in my current HR zone color, hollow when I'm below zone 1
2. **Current pace**, using the watch's mile or km setting
3. **Time left in the current workout step** during structured workouts, or total time on a normal run
4. **A progress ring** around the edge that fills through the current workout step, or through the current mile on a normal run
5. **A halfway turnaround alert** that beeps, vibrates, and flashes TURN at the midpoint of a planned workout, so I know when to head back on out and back routes

Tested on 15+ real runs.

## How it works

The field is written in Monkey C using Garmin's Connect IQ SDK. During a structured workout, it reads the current step's planned duration from the Activity API. The API doesn't expose how long you've been in a step, so the field detects step changes itself and tracks the time from there. The same timing drives both the countdown and the ring.

The halfway alert reads the planned workout length from the app's settings and fires once when the activity timer passes the midpoint. Setting it to 0 turns it off.

## Problems I ran into

Testing on real runs turned up bugs the simulator couldn't show:

1. **Crash at workout start.** Garmin reports step duration as a decimal, and the time formatting code assumed a whole number. Fixed by converting the value before formatting.
2. **Countdown resetting mid step.** The field reset its countdown on every lap, but Garmin's Auto Lap fires every mile, not just on step changes. Fixed by relying only on step change detection.

## Testing

The simulator can't load real workouts, so the field has a `FAKE_WORKOUT` switch that runs a short 4 step workout (30, 60, 45, and 30 seconds) for testing the countdown and ring on desktop. A red TEST label shows whenever it's on, so it can't accidentally ship to the watch.

## Running it

Requires the Connect IQ SDK and the Monkey C extension for VS Code. Build for the Forerunner 55 with "Monkey C: Build for Device," then copy the .prg file into GARMIN/APPS on the watch.

Sideloaded apps can't receive settings from the phone, so to use the halfway alert, set `halfwayMinutes` in `resources/settings/properties.xml` to the workout's total minutes before building.