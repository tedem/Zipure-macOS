# Brand assets

- `../logo.png`: the app icon, rendered from `Zipure/Resources/AppIcon.icon` with Icon Composer's `ictool`.
- `banner.html`: the source of `../banner.jpg` (2560x1280, the README banner) and `../social-preview.jpg` (1280x640, GitHub → Settings → Social preview, which takes files under 1 MB).

The banner shows a sample archive, `Brand Kit.zip`, as Zipure's preview lists it with the Recommended profile: a folder zipped in the Finder, with its `.DS_Store` files and `__MACOSX` folder. Its numbers are that archive's.

It uses the system fonts (SF Pro and SF Mono), so render it on a Mac. Render the logo again after changing the icon, from the repository root:

```bash
ICTOOL="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
"$ICTOOL" Zipure/Resources/AppIcon.icon --export-image --output-file .github/assets/logo.png --platform macOS --rendition Default --width 512 --height 512 --scale 1
```

Render the images again after editing, from this folder:

```bash
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
"$CHROME" --headless --hide-scrollbars --allow-file-access-from-files --window-size=1280,640 --force-device-scale-factor=1 --virtual-time-budget=3000 --screenshot=social-preview.png "file://$PWD/banner.html"
sips -s format jpeg -s formatOptions 90 social-preview.png --out ../social-preview.jpg && rm social-preview.png
"$CHROME" --headless --hide-scrollbars --allow-file-access-from-files --window-size=1280,640 --force-device-scale-factor=2 --virtual-time-budget=3000 --screenshot=banner.png "file://$PWD/banner.html"
sips -s format jpeg -s formatOptions 88 banner.png --out ../banner.jpg && rm banner.png
```
