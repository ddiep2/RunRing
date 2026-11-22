# RunSplitField

A custom Garmin Connect IQ data field for the Forerunner 55, built because I was tired of pressing buttons mid run to flip between heart rate, pace, and time.

RunSplitField puts everything I check on one screen:

1. **Heart rate** with a heart icon colored by my current HR zone
2. **Current pace**, using the watch's mile or km setting
3. **Time left in the current workout step** during structured workouts, or total time on a normal run

## How it works

The field is written in Monkey C using Garmin's Connect IQ SDK. During a structured workout, it reads the current step's planned duration from the Activity API. The API doesn't expose how long you've been in a step, so the field detects step changes itself and tracks the time from there.

## Problems I ran into

Testing on real runs turned up bugs the simulator couldn't show:

1. **Crash at workout start.** Garmin reports step duration as a decimal, and the time formatting code assumed a whole number. Fixed by converting the value before formatting.
2. **Countdown resetting mid step.** The field reset its countdown on every lap, but Garmin's Auto Lap fires every mile, not just on step changes. Fixed by relying only on step change detection.

## Roadmap

1. Progress ring around the screen: fills through the current mile on normal runs, or the current step during workouts
2. Halfway alert that buzzes at the midpoint of a workout, so I know when to turn around on out and back routes

## Running it

Requires the Connect IQ SDK and the Monkey C extension for VS Code. Build for the Forerunner 55 with "Monkey C: Build for Device," then copy the .prg file into GARMIN/APPS on the watch.