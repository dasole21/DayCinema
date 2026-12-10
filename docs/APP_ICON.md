# 앱 아이콘: 검정 배경과 DayCinema 로고

- 도구: 내장 `image_gen`, 이미지 합성 모드. CLI 미사용.
- 입력: `LogoDay`, `LogoFilmC`, `LogoInema`의 기존 로고 PNG 3장.
- 앱 아이콘: `DayCinema/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
- 규격: 1024 × 1024 PNG, 불투명. 생성본을 `sips`로 최종 크기에 맞췄다.
- 구성: 검정 배경 중앙에 아이보리 Day / 빨강 필름 C / 아이보리 inema를 한 줄로 배치.

## 생성 프롬프트

Use case: compositing. Asset type: final iOS app icon, exact 1024x1024 square, fully opaque. Input image 1 is the existing ivory Day lettering, input image 2 is the existing red perforated-film C letter, input image 3 is existing ivory inema lettering. Compose these three supplied original logo pieces in exact order Day + C + inema to spell DayCinema as ONE SINGLE HORIZONTAL WORDMARK. Preserve the exact original letterforms, ivory and red colors, film perforations, and original relative proportions. Do not redesign, reinterpret, embellish, or replace any lettering. Original pieces dimensions are 518x280, 240x280, 744x280; use the same scaling factor on all three and align their top and bottom image bounds as in a zero-spacing horizontal stack. Join the original images seamlessly; eliminate their black rectangular image edge artifacts into the background. Place this assembled wordmark exactly centered horizontally and vertically on a perfectly solid pure black #000000 background. The assembled wordmark width should be 840 pixels, giving 92px left and right margins; scale uniformly so its original aspect ratio is preserved. No extra symbols, no book icon, no film frames beyond the red C itself, no border, no shadow, no glow, no gradients, no outer rounded corners baked into the square (iOS applies its own mask), no mockup, no labels, no watermark. Deliver the final black square icon artwork only.


## Mac App Store icon

The Mac app uses `DayCinema/Resources/DayCinemaMac.icns`, referenced by `Configuration/macOS-Info.plist`. It contains every Mac representation including `ic10` (512pt @2x, 1024px). The asset catalog's generated ICNS under Xcode 27 omitted larger representations in the inspected archive, so the Mac app explicitly uses the complete ICNS instead. The iOS build excludes the Mac ICNS resource.

When updating `AppIcon.png`, resize the source into the ten `AppIcon-mac-<size>@<scale>x.png` files (sizes 16, 32, 128, 256, 512 at 1x and 2x). Copy those into a temporary `.iconset` folder using Apple's `icon_<size>x<size>[<@2x>].png` names, then run `iconutil --convert icns <folder.iconset> --output DayCinema/Resources/DayCinemaMac.icns`. Verify the newly created Mac Archive contains the icon specified by CFBundleIconFile and an `ic10` representation.
