# Logo

`../logo.png` is the app icon, rendered from `Zipure/Resources/AppIcon.icon` with `ictool`, which comes with Icon Composer. Render it again after changing the icon, from the root of the repository:

```bash
ICTOOL="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
"$ICTOOL" Zipure/Resources/AppIcon.icon --export-image --output-file .github/assets/logo.png --platform macOS --rendition Default --width 512 --height 512 --scale 1
```
