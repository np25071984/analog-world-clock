# Analog World Clock
A KDE Plasma 6 widget that shows a row of analog clocks, one for each time zone you choose, like the clocks on an airport wall.
![Four clocks for Los Angeles, New York, London and Tokyo on the desktop, with Tokyo's dark night face](docs/screenshot.png)
## Features
- Up to 12 clocks, each with its own time zone and an optional custom name
- One row, one column or a grid, and the widget keeps the shape of its clocks when you resize it: drag a side and the other side follows, so there is no empty space around them (the corner handles are hidden for this)
- Looks like Plasma's own Analog Clock, with a choice of face: light by day and dark at night, always light, always dark, or your Plasma theme's clock
- Transparent background on the desktop, like the Analog Clock (turn the background on with **Show Background** in edit mode)
- City name under each clock, and optionally the digital time, with +1 or −1 when the date differs from yours; an optional second hand
- Works on the desktop and in a panel
- Every copy of the widget has its own settings, so you can place several on different desktops or screens
## Install
From Plasma: right-click the desktop, choose **Add or Manage Widgets… → Get New Widgets… → Download New Plasma Widgets**, and search for "Analog World Clock".
From the KDE Store: download the `.plasmoid` file from [store.kde.org/p/2384367](https://store.kde.org/p/2384367/).
From a `.plasmoid` file:
```sh
kpackagetool6 --type Plasma/Applet --install analog-world-clock-1.0.0.plasmoid
```
From this repository:
```sh
./install.sh
```
Then right-click the desktop, choose **Add or Manage Widgets…** and drag **Analog World Clock** onto the desktop or a panel. Right-click the widget and choose **Configure Analog World Clock…** to pick the time zones.
## Update or remove
Run `./install.sh` again to update. To remove it:
```sh
kpackagetool6 --type Plasma/Applet --remove io.github.np25071984.analogworldclock
```
## Build a release
`./build.sh` writes `dist/analog-world-clock-<version>.plasmoid`. Change `Version` in `package/metadata.json` first.
## Requirements
KDE Plasma 6.0 or later. No extra packages are needed.
## License
GPL-2.0-or-later. See [LICENSE](LICENSE).
The light and dark clock images in `package/contents/images/` and `package/contents/ui/Hand.qml` come from KDE Plasma and are LGPL-2.0-or-later. `tools/make-faces.py` rebuilds the images from Plasma's default clock image.