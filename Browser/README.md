# Room-view edition

[Download Reconsecration.html](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.10.0-playtest.1/Reconsecration.html) and open it in a browser. The complete project ZIP also includes the file in this folder.

This is the earlier room-view game. It keeps progress in the browser. The [first-person Godot playtest](../README.md) has its own version 7 save, exploration, equipment and restoration systems.

To rebuild the single file from the media archive and templates, run the following command from the root of a Git checkout with Python 3.11 or later.

```sh
python3 Distribution/refresh_browser.py Source/Web/embedded.archive Browser/Reconsecration.html
```
