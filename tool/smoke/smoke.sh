# Runs on the CI emulator; everything it saves goes to ci-status/smoke/<api>.
set -x
mkdir -p smoke
P=com.formulasea.planner
shot() { adb exec-out screencap -p > "smoke/$1.png"; }
adb root; sleep 3; adb wait-for-device
adb shell settings put global auto_time 0
adb shell cmd alarm set-timezone Europe/Istanbul
at() { adb shell "date $(TZ=Europe/Istanbul date +%m%d)$1$(TZ=Europe/Istanbul date +%Y).00"; }
at 0958
adb install -r planner-x64.apk > smoke/install.txt 2>&1
adb shell pm grant $P android.permission.POST_NOTIFICATIONS || true
adb logcat -c
adb shell am start -W -n $P/.MainActivity > smoke/start.txt 2>&1
sleep 25
shot 1-today
S=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); W=${S%x*}; H=${S#*x}
i=2
for t in week school work settings; do
  adb shell input tap $((W * (2 * i - 1) / 10)) $((H - H / 20)); sleep 3; shot "$i-$t"; i=$((i + 1))
done
adb shell input keyevent HOME; sleep 2
shade() { adb shell cmd statusbar expand-notifications; sleep 3; shot "$1"; adb shell cmd statusbar collapse; sleep 1; }
tick() { adb shell am broadcast -n $P/.LessonReceiver -a $P.LESSON_TICK; sleep 2; }
tap() { adb shell am broadcast -n $P/.ActionReceiver -a $P.TAP -d "planner://$1/$D/$2/$3"; sleep 2; }
D=$(TZ=Europe/Istanbul date +%F)
tick; shade 6-nowbar-lesson; shot 6-nowbar-chip
adb shell am start -n $P/.TimetableActivity; sleep 3; shot 7-timetable
adb shell am start -f 0x10008000 -n $P/.SmokeHost; sleep 3; shot 8-widgets-lesson
adb shell input keyevent HOME; sleep 1
at 1731; tick; shade 9-nowbar-task
at 2131; tap count "TYT%20mat" 10; shade 9-nowbar-minimum
adb shell dumpsys notification --noredact | grep -A25 "NotificationRecord.*$P" > smoke/notification.txt || true
adb shell am start -f 0x10008000 -n $P/.SmokeHost; sleep 3; shot 8-widgets-evening
adb shell am start -n $P/.MainActivity; sleep 5
adb shell input tap $((W / 10)) $((H - H / 20)); sleep 3; shot 9-today-after-tap
adb shell input keyevent HOME; sleep 1; shade 9-nowbar-still-there
tap done "$D%231" 0; tap done "$D%232" 0
tap count "TYT%20mat" 50; tap count Geometri 50; tap tick "20%20dk%20integral" 0; tap review x 0; shade 9-nowbar-finished
adb shell am start -f 0x10008000 -n $P/.SmokeHost; sleep 3; shot 8-widgets-finished
adb shell am start -n $P/.MainActivity; sleep 5; shot 9-today-finished
adb shell input keyevent HOME; sleep 1
adb shell cmd uimode night no; adb shell input keyevent SLEEP; sleep 1; adb shell input keyevent WAKEUP; sleep 3; shot 9-lock
adb shell dumpsys alarm | grep -c $P > smoke/alarms.txt || true
adb shell pidof $P > smoke/pid.txt 2>&1 || echo "not running" > smoke/pid.txt
adb logcat -d > smoke/logcat-full.txt
grep -E "AndroidRuntime|FATAL|flutter|PLANNER|planner|DEBUG  |libc " smoke/logcat-full.txt | head -400 > smoke/logcat.txt || true
true
