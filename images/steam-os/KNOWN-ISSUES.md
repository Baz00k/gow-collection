# SteamOS Known Issues

Problems in the [SteamOS image](README.md) that the image can't fix yet, and what to do about them.

## Gaming Mode

### MangoHud stats freeze or look wrong

The performance overlay's FPS and frame-time stats stop updating while the game runs normally.
The image's gamescope sends per-display stats that only MangoHud 0.8.5 or newer can read, and the packaged MangoHud is older.
The image will pick up 0.8.5 once Fedora or Terra packages it ([#140](https://github.com/Baz00k/gow-collection/issues/140)).

## Desktop Mode

### Games run worse than in gaming mode

Desktop mode runs KDE Plasma nested inside Wolf's compositor, without gamescope, so every frame takes an extra compositing step.
Add non-Steam games to Steam and launch them from gaming mode.

## Container Limits

SteamOS update, BIOS update, and hardware power-management commands are compatibility stubs, not real host firmware or OS controls.
