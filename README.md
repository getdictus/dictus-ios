# Microphone selection · #1287

The Settings captures use simulator build db5a7e94. The keyboard captures and audio logs come from earlier simulator runs of the feature. No physical Bluetooth device was involved.

| Automatic | Picker | iPhone | Bluetooth |
| --- | --- | --- | --- |
| ![Automatic](01-picker-automatic.png) | ![Picker](02-picker-open.png) | ![iPhone](03-picker-iphone.png) | ![Bluetooth](04-picker-bluetooth.png) |

[Settings map capture](app.settings.png) · [Audio session logs for all three choices](log-each-mode.txt)

## Keyboard with a simulated headset

| Dictus opens to switch input | Text arrives in Safari |
| --- | --- |
| ![Start](05-keyboard-start-opens-dictus.png) | ![Delivery](06-keyboard-text-delivered.png) |

[Route log](log-simulated-bluetooth.txt) · [Simulator injection source](fake-bluetooth-route.m)

## Tests

[Temporary mutation in iPhone mode](red.txt) · [Restored implementation](green.txt) · [After merging develop at 00d4eb93](merged.txt)

The mutation returned the wrong port when the built-in microphone was available. Three assertions caught it. The mutation was removed before committing.
