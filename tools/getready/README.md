# /ls getready

A small add-on for whoever records LevelSmith's clips. It is never part of a release: `.pkgmeta` leaves `tools` out.

It places LevelSmith's windows inside the strip a vertical clip keeps (the middle of the screen, 9/16 of its height wide), sets the
camera, hides chat and names, and shows the next step at the left edge, outside that strip. Everything goes back at the end, and also
at a /reload or logout partway.

Build: `cd tools/getready && zip -r LevelSmith_GetReady.zip LevelSmith_GetReady`. Tests: `tests/desktop/test_getready.py`.
