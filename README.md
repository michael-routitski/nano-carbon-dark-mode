# nano-carbon-dark-mode

Lightweight dark mode extension for Firefox 140+ and Chrome 120+.

## Load from source

- **Firefox**. Open `about:debugging#/runtime/this-firefox`, select **Load Temporary Add-on**, and choose `nano-carbon-dark-mode/manifest.json`.
- **Chrome**. Open `chrome://extensions`, turn on **Developer mode**, select **Load unpacked**, and choose the `nano-carbon-dark-mode/` folder.

The extension applies dark mode automatically where site access is granted. Reload pages that were already open when you loaded or updated the extension.

## Mostly CSS-driven

Only minimal amount of JS to avoid heavy DOM parsing

## Modern Mode

Modern is just a simple dark mode with some tuning:
- Text brightness
- Border transparency
- Color filtering (RGBCMYK)

## Vintage CRT mode

Because it's awesome and will give you a nice releif from the black rectangle jungle.

Straight from the 80s:
- Phosphorous glow effect
- Dotty pixelated text
- Monochrome in 3 modes: P1 Green, Amber and IBM Blue
- Srolling CRT scan lines

## Screenshots

### Normal Dark mode

#### With blue light reduction:

![Modern mode on Amazon with blue light reduction](README-media/modern-dark-mode-amazon-blue-filter.jpg)

#### With subdued borders:

![Modern mode on Github with blue light reduction](README-media/modern-dark-mode-github-reduced-borders.jpg)

### Vintage CRT mode

### In Monochrome P1 Green:

![Vintage CRT mode on Amazon in green](README-media/vintage-dark-mode-amazon-green.jpg)

### In Monochrome Amber with phosphorous glow:

![Vintage CRT mode on GitHub in amber](README-media/vintage-dark-mode-github-amber.jpg)

