#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="${1:-nano-carbon-dark-mode}"

if [ -e "$EXT_DIR" ]; then
  echo "Error: '$EXT_DIR' already exists. Choose a new directory name or remove it first." >&2
  exit 1
fi

mkdir -p "$EXT_DIR/icons" "$EXT_DIR/content" "$EXT_DIR/popup"

# 48x48 icon: grey circle, 2px dark-grey border, left half lime (#39ff14), right half black (#000000)
write_icon_48() {
  local target="$1"
  local svg_file
  svg_file="$(mktemp)"
  trap 'rm -f "$svg_file"' RETURN

  cat <<'SVG' > "$svg_file"
<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
  <defs>
    <clipPath id="circleClip">
      <circle cx="24" cy="24" r="21" />
    </clipPath>
    <clipPath id="leftHalf">
      <rect x="0" y="0" width="24" height="48" />
    </clipPath>
    <clipPath id="rightHalf">
      <rect x="24" y="0" width="24" height="48" />
    </clipPath>
  </defs>
  <g clip-path="url(#circleClip)">
    <rect x="0" y="0" width="48" height="48" fill="#808080" />
    <rect x="0" y="0" width="24" height="48" fill="#39ff14" clip-path="url(#leftHalf)" />
    <rect x="24" y="0" width="24" height="48" fill="#000000" clip-path="url(#rightHalf)" />
  </g>
  <circle cx="24" cy="24" r="21" fill="none" stroke="#333333" stroke-width="2" />
</svg>
SVG

  if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -w 48 -h 48 "$svg_file" -o "$target"
    return 0
  fi

  if command -v inkscape >/dev/null 2>&1; then
    inkscape "$svg_file" --export-type=png --export-filename="$target" -w 48 -h 48 >/dev/null 2>&1
    return 0
  fi

  if command -v magick >/dev/null 2>&1; then
    magick -background none "$svg_file" -resize 48x48 "$target"
    return 0
  fi

  # Pure Python fallback (no external image tools required)
  python3 - "$target" <<'PY'
import sys, zlib, struct

W, H = 48, 48
CX, CY = 23.5, 23.5
R_OUTER = 21.0
R_INNER = 19.0  # ~2px dark-grey border inside outer edge

# Colors (R, G, B, A)
TRANSPARENT = (0, 0, 0, 0)
LIME = (57, 255, 20, 255)
BLACK = (0, 0, 0, 255)
BORDER = (51, 51, 51, 255)
GREY = (128, 128, 128, 255)

def png_chunk(chunk_type, data):
    crc = zlib.crc32(chunk_type + data) & 0xffffffff
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)

raw_rows = bytearray()
for y in range(H):
    raw_rows.append(0)  # filter type 0
    for x in range(W):
        dx = x - CX
        dy = y - CY
        dist = (dx * dx + dy * dy) ** 0.5
        if dist > R_OUTER + 0.5:
            px = TRANSPARENT
        elif dist >= R_INNER:
            px = BORDER
        else:
            px = LIME if x < W // 2 else BLACK
        raw_rows.extend(px)

ihdr = struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0)
idat = zlib.compress(bytes(raw_rows), level=9)
png_bytes = (
    b"\x89PNG\r\n\x1a\n"
    + png_chunk(b"IHDR", ihdr)
    + png_chunk(b"IDAT", idat)
    + png_chunk(b"IEND", b"")
)

with open(sys.argv[1], "wb") as f:
    f.write(png_bytes)
PY
}

write_icon_48 "$EXT_DIR/icons/icon-48.png"

cat <<'EOF' > "$EXT_DIR/manifest.json"
{
  "manifest_version": 2,
  "name": "Nano Carbon Dark Mode",
  "version": "1.0.0",
  "description": "Lightweight dark mode with CSS variable overrides, color tinting, hostname whitelist, and accessible image dimming.",
  "homepage_url": "https://github.com/michael-routitski/nano-carbon-dark-mode",
  "browser_specific_settings": {
    "gecko": {
      "id": "nano-carbon-dark-mode@michael-routitski.github.io"
    }
  },
  "permissions": [
    "storage",
    "tabs",
    "<all_urls>"
  ],
  "icons": {
    "48": "icons/icon-48.png"
  },
  "browser_action": {
    "default_title": "Nano Carbon Dark Mode",
    "default_popup": "popup/popup.html",
    "default_icon": "icons/icon-48.png"
  },
  "content_scripts": [
    {
      "matches": ["<all_urls>"],
      "css": ["content/darkmode.css"],
      "js": ["content/darkmode.js"],
      "run_at": "document_start"
    }
  ]
}
EOF

cat <<'EOF' > "$EXT_DIR/content/darkmode.css"
:root {
  --dm-bg-alpha: 0.08;
  --dm-border-alpha: 0.1;
  --dm-text-rgb: 214, 214, 214;
  --dm-text-alpha: 0.92;
  --dm-img-opacity: 0.75;
  --dm-img-hover-opacity: 1;
}

html:not(.dm-disabled) body {
  background-color: #000000 !important;
  background-image: none !important;
  color: rgba(var(--dm-text-rgb), var(--dm-text-alpha)) !important;
}

html[data-crt-theme="green"] {
  --crt-bg: #020a02;
  --crt-glow: rgba(51, 255, 51, 0.45);
  --crt-tint: rgba(51, 255, 51, 0.04);
  --crt-vignette-tint: rgba(0, 18, 0, 0.45);
  --crt-text-rgb: 51, 255, 51;
  --crt-filter: grayscale(100%) sepia(100%) hue-rotate(75deg) saturate(380%) contrast(115%) brightness(92%);
}

html[data-crt-theme="amber"] {
  --crt-bg: #0c0700;
  --crt-glow: rgba(255, 176, 0, 0.45);
  --crt-tint: rgba(255, 176, 0, 0.04);
  --crt-vignette-tint: rgba(24, 12, 0, 0.48);
  --crt-text-rgb: 255, 176, 0;
  --crt-filter: grayscale(100%) sepia(100%) hue-rotate(5deg) saturate(420%) contrast(118%) brightness(94%);
}

html[data-crt-theme="blue"] {
  --crt-bg: #010812;
  --crt-glow: rgba(0, 170, 255, 0.5);
  --crt-tint: rgba(0, 170, 255, 0.05);
  --crt-vignette-tint: rgba(0, 12, 28, 0.48);
  --crt-text-rgb: 0, 170, 255;
  --crt-filter: grayscale(100%) sepia(100%) hue-rotate(165deg) saturate(360%) contrast(118%) brightness(95%);
}

html[data-crt-theme] {
  background-color: var(--crt-bg) !important;
  filter: var(--crt-filter);
  --dm-text-rgb: var(--crt-text-rgb);
  --dm-border-alpha: 1;
}

html[data-crt-theme] body,
html[data-crt-theme] body * {
  font-family: "Courier New", Courier, "Lucida Console", monospace !important;
  text-shadow: 0 0 3px var(--crt-glow);
}

html[data-crt-theme]::after {
  content: "";
  position: fixed;
  inset: 0;
  width: 100vw;
  height: 100vh;
  z-index: 2147483647;
  pointer-events: none;
  background:
    linear-gradient(rgba(18, 16, 16, 0) 50%, rgba(0, 0, 0, 0.38) 50%),
    radial-gradient(circle at center, var(--crt-tint) 0%, var(--crt-vignette-tint) 100%);
  background-size: 100% 3px, 100% 100%;
  box-shadow: inset 0 0 90px rgba(0, 0, 0, 0.85);
}

/* Apply the solid background alpha only to elements without an image background */
html:not(.dm-disabled) body :not(img):not(video):not(canvas):not(svg):not(svg *):not(button):not([role="button"]):not(input[type="button"]):not(input[type="submit"]):not(input[type="reset"]):not(.dm-bg-image) {
  background-color: rgba(0, 0, 0, var(--dm-bg-alpha)) !important;
  border-color: rgba(255, 255, 255, var(--dm-border-alpha)) !important;
}

html:not(.dm-disabled) .dm-gradient-bg {
  background-image: none !important;
}

/* Plain buttons use a fixed 25% background/border treatment instead of image opacity */
html:not(.dm-disabled) button:not(.dm-bg-image),
html:not(.dm-disabled) [role="button"]:not(.dm-bg-image),
html:not(.dm-disabled) input[type="button"]:not(.dm-bg-image),
html:not(.dm-disabled) input[type="submit"]:not(.dm-bg-image),
html:not(.dm-disabled) input[type="reset"]:not(.dm-bg-image) {
  background-color: rgba(0, 0, 0, 0.25) !important;
  border-color: rgba(255, 255, 255, 0.25) !important;
}

html:not(.dm-disabled) * { color: rgba(var(--dm-text-rgb), var(--dm-text-alpha)) !important; }

/* Dim actual image surfaces; brighten on hover or keyboard focus */
html:not(.dm-disabled) img,
html:not(.dm-disabled) .dm-bg-image {
  opacity: var(--dm-img-opacity) !important;
  transition: opacity 0.15s ease !important;
}

html:not(.dm-disabled) img:hover,
html:not(.dm-disabled) img:focus,
html:not(.dm-disabled) .dm-bg-image:hover,
html:not(.dm-disabled) .dm-bg-image:focus,
html:not(.dm-disabled) .dm-bg-image:focus-within,
html:not(.dm-disabled) a:focus img,
html:not(.dm-disabled) button:focus img {
  opacity: var(--dm-img-hover-opacity) !important;
}

/* Vintage CRT: remove border widths, then preserve and widen input/span borders */
html[data-crt-theme] * { border-width: 0 !important; }

html[data-crt-theme] input,
html[data-crt-theme] textarea,
html[data-crt-theme] select,
html[data-crt-theme] [contenteditable="true"],
html[data-crt-theme] [role="textbox"],
html[data-crt-theme] span {
  border-width: 2px !important;
  border-color: rgb(var(--crt-text-rgb)) !important;
}

/* CSS-only caret: underscore shape, lime color, and normal blinking */
html[data-crt-theme] input,
html[data-crt-theme] textarea,
html[data-crt-theme] [contenteditable="true"],
html[data-crt-theme] [role="textbox"] {
  caret-color: rgb(var(--crt-text-rgb)) !important;
  caret-shape: underscore;
  caret-animation: auto;
}

@keyframes crt-scanbar-roll {
  0% { transform: translateY(-100%); }
  100% { transform: translateY(800%); }
}

@keyframes crt-micro-flicker {
  0%, 100% { opacity: 0.96; }
  25% { opacity: 1; }
  50% { opacity: 0.94; }
  75% { opacity: 0.99; }
}

@media (prefers-reduced-motion: no-preference) {
  html[data-crt-theme][data-crt-flicker="true"]::before {
    content: "";
    position: fixed;
    top: 0;
    left: 0;
    width: 100vw;
    height: 14vh;
    z-index: 2147483646;
    pointer-events: none;
    background: linear-gradient(to bottom, transparent 0%, var(--crt-tint) 50%, transparent 100%);
    will-change: transform, opacity;
    animation:
      crt-scanbar-roll 7s linear infinite,
      crt-micro-flicker 0.14s steps(2, end) infinite;
  }
}

html[data-crt-theme][data-crt-persistence="true"] body,
html[data-crt-theme][data-crt-persistence="true"] body * {
  text-shadow:
    0 0 2px var(--crt-glow),
    0 0 8px var(--crt-glow) !important;
}

html[data-crt-theme][data-crt-persistence="true"] a,
html[data-crt-theme][data-crt-persistence="true"] button,
html[data-crt-theme][data-crt-persistence="true"] input,
html[data-crt-theme][data-crt-persistence="true"] [tabindex] {
  transition:
    color 0.28s cubic-bezier(0.16, 1, 0.3, 1),
    background-color 0.32s cubic-bezier(0.16, 1, 0.3, 1),
    box-shadow 0.35s cubic-bezier(0.16, 1, 0.3, 1),
    opacity 0.25s ease-out !important;
}

html[data-crt-theme][data-crt-persistence="true"] a:hover,
html[data-crt-theme][data-crt-persistence="true"] button:hover,
html[data-crt-theme][data-crt-persistence="true"] input:focus {
  box-shadow: 0 0 10px var(--crt-glow) !important;
}
EOF

cat <<'EOF' > "$EXT_DIR/content/darkmode.js"
(function () {
  "use strict";

  const DEFAULTS = {
    bgTransparency: 0.08,
    imageTransparency: 0.75,
    borderTransparency: 0.1,
    fontOpacity: 0.92,
    colorReduction: 0.1,
    selectedColor: "r",
    colorMode: "modern",
    vintageTheme: "green",
    rollingScanLines: false,
    phosphorPersistence: false,
    whitelist: []
  };

  function clamp(val, min, max, fallback) {
    const num = Number(val);
    if (Number.isNaN(num)) return fallback;
    return Math.min(max, Math.max(min, num));
  }

  function computeTextRgb(preset, reduction) {
    const r = clamp(reduction, 0, 1, DEFAULTS.colorReduction);
    if (preset === "lime") {
      return [57, 255, 20];
    }
    if (preset === "white" || !preset) {
      return [220, 220, 220];
    }

    const drop = Math.round(255 * r);
    let red = 255;
    let green = 255;
    let blue = 255;

    switch (preset) {
      case "r":
        red = 255 - drop;
        break;
      case "g":
        green = 255 - drop;
        break;
      case "b":
        blue = 255 - drop;
        break;
      case "c":
        green = 255 - drop;
        blue = 255 - drop;
        break;
      case "m":
        red = 255 - drop;
        blue = 255 - drop;
        break;
      case "y":
        red = 255 - drop;
        green = 255 - drop;
        break;
      default:
        return [220, 220, 220];
    }

    return [
      Math.max(0, red),
      Math.max(0, green),
      Math.max(0, blue)
    ];
  }

  const cachedImageElements = new Set();
  const cachedGradientElements = new Set();
  const cachedPlainButtonElements = new Set();
  let initialBackgroundCacheComplete = false;
  let backgroundCacheObserver = null;

  function isImageBackground(backgroundImage) {
    return /\b(?:url|image-set)\s*\(/i.test(backgroundImage);
  }

  function cacheBackgroundElement(element) {
    if (!element || element.nodeType !== 1) return;
    if (element === document.documentElement) return;

    let hasBackgroundImage = false;
    let hasGradientBackground = false;

    try {
      const backgroundImage = window.getComputedStyle(element).backgroundImage;
      if (backgroundImage && backgroundImage !== "none") {
        hasBackgroundImage = isImageBackground(backgroundImage);
        hasGradientBackground = !hasBackgroundImage;
      }
    } catch (_) {
      hasBackgroundImage = false;
      hasGradientBackground = false;
    }

    if (hasBackgroundImage) {
      cachedImageElements.add(element);
      cachedGradientElements.delete(element);
      cachedPlainButtonElements.delete(element);
      element.classList.add("dm-bg-image");
      element.classList.remove("dm-gradient-bg");
    } else {
      cachedImageElements.delete(element);
      element.classList.remove("dm-bg-image");

      if (hasGradientBackground) {
        cachedGradientElements.add(element);
        element.classList.add("dm-gradient-bg");
      } else {
        cachedGradientElements.delete(element);
        element.classList.remove("dm-gradient-bg");
      }
    }

    const isButton = element.matches(
      'button, [role="button"], input[type="button"], input[type="submit"], input[type="reset"]'
    );
    if (isButton && !hasBackgroundImage) {
      cachedPlainButtonElements.add(element);
    } else if (isButton) {
      cachedPlainButtonElements.delete(element);
    }
  }

  function cacheSubtree(root) {
    if (!root || root.nodeType !== 1) return;
    cacheBackgroundElement(root);
    root.querySelectorAll("*").forEach(cacheBackgroundElement);
  }

  function cachePageBackgroundsOnce() {
    if (initialBackgroundCacheComplete) return;
    if (!document.body) return;
    initialBackgroundCacheComplete = true;
    cacheSubtree(document.body);
  }

  function startBackgroundCacheObserver() {
    if (backgroundCacheObserver) return;
    backgroundCacheObserver = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        if (mutation.type === "childList") {
          mutation.addedNodes.forEach((node) => {
            if (node.nodeType === 1) {
              cacheSubtree(node);
              if (node === document.body) initialBackgroundCacheComplete = true;
            }
          });
        } else if (mutation.type === "attributes" &&
                   mutation.target !== document.documentElement) {
          cacheBackgroundElement(mutation.target);
        }
      });
    });
    backgroundCacheObserver.observe(document.documentElement, {
      subtree: true,
      childList: true,
      attributes: true,
      attributeFilter: ["style"]
    });
  }

  function applySettings(raw) {
    const cfg = Object.assign({}, DEFAULTS, raw || {});
    const host = window.location.hostname || "";
    const list = Array.isArray(cfg.whitelist) ? cfg.whitelist : [];
    const isWhitelisted = host !== "" && list.includes(host);

    const root = document.documentElement;
    if (!root) return;

    if (isWhitelisted) {
      root.classList.add("dm-disabled");
      root.removeAttribute("data-crt-theme");
      root.removeAttribute("data-crt-flicker");
      root.removeAttribute("data-crt-persistence");
      return;
    }

    root.classList.remove("dm-disabled");

    const bgAlpha = clamp(cfg.bgTransparency, 0, 1, DEFAULTS.bgTransparency);
    const imageAlpha = clamp(cfg.imageTransparency, 0, 1, DEFAULTS.imageTransparency);
    const borderAlpha = clamp(cfg.borderTransparency, 0, 1, DEFAULTS.borderTransparency);
    const textAlpha = clamp(cfg.fontOpacity, 0, 1, DEFAULTS.fontOpacity);
    const isVintage = cfg.colorMode === "vintage";
    let r;
    let g;
    let b;
    if (isVintage) {
      const vintageRgb = {
        green: [51, 255, 51],
        amber: [255, 176, 0],
        blue: [0, 170, 255]
      };
      [r, g, b] = vintageRgb[cfg.vintageTheme] || vintageRgb.green;
    } else {
      const modernPreset = ["r", "g", "b", "c", "m", "y"].includes(cfg.selectedColor)
        ? cfg.selectedColor
        : "r";
      [r, g, b] = computeTextRgb(modernPreset, cfg.colorReduction);
    }

    root.style.setProperty("--dm-bg-alpha", String(bgAlpha));
    root.style.setProperty("--dm-img-opacity", String(imageAlpha));
    root.style.setProperty(
      "--dm-img-hover-opacity",
      String(Math.min(1, imageAlpha + 0.25))
    );
    root.style.setProperty("--dm-border-alpha", String(isVintage ? 1 : borderAlpha));
    root.style.setProperty("--dm-text-rgb", `${r}, ${g}, ${b}`);
    root.style.setProperty("--dm-text-alpha", String(textAlpha));
    if (isVintage) {
      root.setAttribute("data-crt-theme", cfg.vintageTheme || "green");
      if (cfg.rollingScanLines) {
        root.setAttribute("data-crt-flicker", "true");
      } else {
        root.removeAttribute("data-crt-flicker");
      }
      if (cfg.phosphorPersistence) {
        root.setAttribute("data-crt-persistence", "true");
      } else {
        root.removeAttribute("data-crt-persistence");
      }
    } else {
      root.removeAttribute("data-crt-theme");
      root.removeAttribute("data-crt-flicker");
      root.removeAttribute("data-crt-persistence");
    }
    cachePageBackgroundsOnce();
    startBackgroundCacheObserver();
  }

  browser.storage.local.get(DEFAULTS).then(applySettings).catch(() => applySettings(DEFAULTS));

  browser.storage.onChanged.addListener((_changes, area) => {
    if (area !== "local") return;
    browser.storage.local.get(DEFAULTS).then(applySettings).catch(() => {});
  });
})();
EOF

cat <<'EOF' > "$EXT_DIR/popup/popup.html"
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>Nano Carbon Dark Mode</title>
  <link rel="stylesheet" href="popup.css" />
</head>
<body>
  <main class="popup">
    <header class="header">
      <span class="title">Nano Carbon Dark Mode</span>
      <span id="hostLabel" class="host">...</span>
    </header>

    <section class="control">
      <div class="control-head">
        <label for="bgSlider">BG transparency</label>
        <span id="bgVal" class="val">0.08</span>
      </div>
      <input id="bgSlider" type="range" min="0" max="1" step="0.01" />
    </section>

    <section class="control">
      <div class="control-head">
        <label for="imageSlider">Image transparency</label>
        <span id="imageVal" class="val">0.75</span>
      </div>
      <input id="imageSlider" type="range" min="0" max="1" step="0.01" />
    </section>

    <section class="control">
      <div class="control-head">
        <label for="borderSlider">Border transparency</label>
        <span id="borderVal" class="val">0.10</span>
      </div>
      <input id="borderSlider" type="range" min="0" max="1" step="0.01" />
    </section>

    <section class="control">
      <div class="control-head">
        <label for="fontOpacitySlider">Font opaqueness</label>
        <span id="fontOpacityVal" class="val">0.92</span>
      </div>
      <input id="fontOpacitySlider" type="range" min="0" max="1" step="0.01" />
    </section>

    <section class="color-group">
      <div class="control-head">
        <span>Font color</span>
        <span id="colorNameVal" class="val">White</span>
      </div>

      <div class="color-tabs" role="tablist" aria-label="Color mode">
        <button type="button" class="color-tab active" id="modernTab" data-mode="modern" role="tab" aria-selected="true" aria-controls="modernPanel">Modern</button>
        <button type="button" class="color-tab" id="vintageTab" data-mode="vintage" role="tab" aria-selected="false" aria-controls="vintagePanel">Vintage CRT</button>
      </div>

      <div class="color-panel" id="modernPanel" role="tabpanel" aria-labelledby="modernTab">
        <div class="palette-row" role="radiogroup" aria-label="Modern font color presets">
          <button type="button" class="swatch" data-color="r" title="Reduce Red channel" aria-label="Reduce Red"></button>
          <button type="button" class="swatch" data-color="g" title="Reduce Green channel" aria-label="Reduce Green"></button>
          <button type="button" class="swatch" data-color="b" title="Reduce Blue channel" aria-label="Reduce Blue"></button>
          <button type="button" class="swatch" data-color="c" title="Reduce Cyan channels (G+B)" aria-label="Reduce Cyan"></button>
          <button type="button" class="swatch" data-color="m" title="Reduce Magenta channels (R+B)" aria-label="Reduce Magenta"></button>
          <button type="button" class="swatch" data-color="y" title="Reduce Yellow channels (R+G)" aria-label="Reduce Yellow"></button>
        </div>

        <div class="reduction-box">
          <div class="control-head">
            <label for="reductionSlider">Color reduction</label>
            <span id="reductionVal" class="val">0.10</span>
          </div>
          <input id="reductionSlider" type="range" min="0" max="1" step="0.01" />
        </div>
      </div>

      <div class="color-panel" id="vintagePanel" role="tabpanel" aria-labelledby="vintageTab" hidden>
        <div class="vintage-colors" role="radiogroup" aria-label="Vintage CRT phosphor">
          <button type="button" class="vintage-swatch green" data-vintage-theme="green" aria-label="P1 Green">P1 Green</button>
          <button type="button" class="vintage-swatch amber" data-vintage-theme="amber" aria-label="P3 Amber">P3 Amber</button>
          <button type="button" class="vintage-swatch blue" data-vintage-theme="blue" aria-label="IBM Blue">IBM Blue</button>
        </div>

        <div class="effect-list">
          <label class="effect-row" for="rollingScanLines">
            <input id="rollingScanLines" type="checkbox" />
            <span>
              <strong>Rolling Scan Lines</strong>
              <small>SUBTLE REFRESH FLICKER &amp; ROLLING SYNC BAR</small>
            </span>
          </label>
          <label class="effect-row" for="phosphorPersistence">
            <input id="phosphorPersistence" type="checkbox" />
            <span>
              <strong>Phosphor Persistence</strong>
              <small>PHOSPHOR PERSISTENCE (AFTERIMAGE / BLOOM)</small>
            </span>
          </label>
        </div>
      </div>
    </section>

    <footer class="footer">
      <button id="whitelistBtn" type="button" class="whitelist-btn" aria-pressed="false">
        Whitelist site: OFF
      </button>
    </footer>
  </main>

  <script src="popup.js"></script>
</body>
</html>
EOF

cat <<'EOF' > "$EXT_DIR/popup/popup.css"
* {
  box-sizing: border-box;
}

/* Subtle, barely visible procedural carbon-fiber weave on near-black base */
body {
  margin: 0;
  padding: 12px;
  width: 292px;
  color: #e6e6e6;
  font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
  font-size: 12px;
  background-color: #090a0b;
  background-image:
    radial-gradient(rgba(255, 255, 255, 0.024) 1px, transparent 0),
    radial-gradient(rgba(255, 255, 255, 0.018) 1px, #090a0b 0),
    linear-gradient(135deg, rgba(255, 255, 255, 0.012) 25%, transparent 25%),
    linear-gradient(225deg, rgba(255, 255, 255, 0.012) 25%, transparent 25%),
    linear-gradient(45deg, rgba(255, 255, 255, 0.012) 25%, transparent 25%),
    linear-gradient(315deg, rgba(255, 255, 255, 0.012) 25%, #090a0b 25%);
  background-position: 0 0, 4px 4px, 4px 0, 4px 0, 0 0, 0 0;
  background-size: 8px 8px;
}

.popup {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.header {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  border-bottom: 1px solid rgba(255, 255, 255, 0.08);
  padding-bottom: 6px;
}

.title {
  font-weight: 600;
  font-size: 13px;
}

.host {
  color: #9aa0a6;
  font-size: 11px;
  max-width: 120px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.control {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.control-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.val {
  font-variant-numeric: tabular-nums;
  color: #b8c0c8;
  font-size: 11px;
}

input[type="range"] {
  width: 100%;
  margin: 0;
  cursor: pointer;
  accent-color: #39ff14;
}

.color-group {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 8px;
  background: rgba(14, 15, 17, 0.78);
  border: 1px solid rgba(255, 255, 255, 0.09);
  border-radius: 6px;
}

.palette-row {
  display: flex;
  align-items: center;
  gap: 5px;
}

.swatch-gap {
  width: 10px;
  flex: 0 0 10px;
}

.swatch {
  width: 22px;
  height: 22px;
  padding: 0;
  border-radius: 4px;
  border: 1px solid #555;
  background: #ffffff;
  cursor: pointer;
}

.swatch.lime {
  background: #39ff14;
}

.swatch:focus-visible {
  outline: 2px solid #39ff14;
  outline-offset: 2px;
}

.swatch.active {
  border: 2px solid #39ff14;
  box-shadow: 0 0 0 1px #000 inset;
  transform: translateY(-1px);
}

.reduction-box {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding-top: 4px;
  border-top: 1px solid rgba(255, 255, 255, 0.08);
}

.color-tabs {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 4px;
}

.color-tab {
  padding: 6px 8px;
  border: 1px solid rgba(255, 255, 255, 0.12);
  border-radius: 4px;
  background: rgba(20, 22, 25, 0.9);
  color: #b8c0c8;
  cursor: pointer;
}

.color-tab.active {
  border-color: #39ff14;
  color: #39ff14;
  background: rgba(57, 255, 20, 0.08);
}

.color-panel {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.color-panel[hidden] {
  display: none;
}

.vintage-colors {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 5px;
}

.vintage-swatch {
  min-height: 32px;
  padding: 5px 3px;
  border: 1px solid #555;
  border-radius: 4px;
  background: #111;
  color: #e6e6e6;
  font-size: 10px;
  cursor: pointer;
}

.vintage-swatch.green.active {
  border-color: #33ff33;
  color: #33ff33;
  box-shadow: 0 0 0 1px #33ff33 inset;
}

.vintage-swatch.amber.active {
  border-color: #ffb000;
  color: #ffb000;
  box-shadow: 0 0 0 1px #ffb000 inset;
}

.vintage-swatch.blue.active {
  border-color: #00aaff;
  color: #00aaff;
  box-shadow: 0 0 0 1px #00aaff inset;
}

.effect-list {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.effect-row {
  display: flex;
  align-items: flex-start;
  gap: 7px;
  padding-top: 4px;
  cursor: pointer;
}

.effect-row input {
  width: 14px;
  height: 14px;
  margin: 2px 0 0;
  accent-color: #39ff14;
  cursor: pointer;
}

.effect-row span {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.effect-row strong {
  font-size: 12px;
  font-weight: 600;
}

.effect-row small {
  color: #9aa0a6;
  font-size: 9px;
  line-height: 1.25;
}

.checkbox-row {
  display: flex;
  align-items: center;
  gap: 7px;
  padding-top: 4px;
  cursor: pointer;
}

.checkbox-row input {
  width: 14px;
  height: 14px;
  margin: 0;
  accent-color: #39ff14;
  cursor: pointer;
}

.swatch:disabled,
input[type="range"]:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}

.footer {
  padding-top: 2px;
}

.whitelist-btn {
  width: 100%;
  padding: 7px 10px;
  border-radius: 5px;
  border: 1px solid rgba(255, 255, 255, 0.14);
  background: rgba(22, 24, 27, 0.85);
  color: #e6e6e6;
  font-size: 12px;
  font-weight: 500;
  cursor: pointer;
}

.whitelist-btn:hover {
  background: rgba(34, 37, 42, 0.92);
}

.whitelist-btn.whitelisted {
  background: rgba(58, 28, 28, 0.88);
  border-color: rgba(190, 82, 82, 0.65);
  color: #ffb4b4;
}
EOF

cat <<'EOF' > "$EXT_DIR/popup/popup.js"
(function () {
  "use strict";

  const DEFAULTS = {
    bgTransparency: 0.08,
    imageTransparency: 0.75,
    borderTransparency: 0.1,
    fontOpacity: 0.92,
    colorReduction: 0.1,
    selectedColor: "r",
    colorMode: "modern",
    vintageTheme: "green",
    rollingScanLines: false,
    phosphorPersistence: false,
    whitelist: []
  };

  const COLOR_LABELS = {
    r: "Red reduced",
    g: "Green reduced",
    b: "Blue reduced",
    c: "Cyan reduced",
    m: "Magenta reduced",
    y: "Yellow reduced"
  };

  const els = {
    hostLabel: document.getElementById("hostLabel"),
    bgSlider: document.getElementById("bgSlider"),
    bgVal: document.getElementById("bgVal"),
    imageSlider: document.getElementById("imageSlider"),
    imageVal: document.getElementById("imageVal"),
    borderSlider: document.getElementById("borderSlider"),
    borderVal: document.getElementById("borderVal"),
    fontOpacitySlider: document.getElementById("fontOpacitySlider"),
    fontOpacityVal: document.getElementById("fontOpacityVal"),
    reductionSlider: document.getElementById("reductionSlider"),
    reductionVal: document.getElementById("reductionVal"),
    colorNameVal: document.getElementById("colorNameVal"),
    modernTab: document.getElementById("modernTab"),
    vintageTab: document.getElementById("vintageTab"),
    modernPanel: document.getElementById("modernPanel"),
    vintagePanel: document.getElementById("vintagePanel"),
    rollingScanLines: document.getElementById("rollingScanLines"),
    phosphorPersistence: document.getElementById("phosphorPersistence"),
    whitelistBtn: document.getElementById("whitelistBtn"),
    swatches: Array.from(document.querySelectorAll(".palette-row .swatch")),
    vintageSwatches: Array.from(document.querySelectorAll(".vintage-swatch"))
  };

  let state = Object.assign({}, DEFAULTS);
  let activeHost = "";

  function updateSwatchPreview(swatch, reduction) {
    const code = swatch.dataset.color;
    if (code === "white" || code === "lime") return;

    const rFactor = Math.min(1, Math.max(0, Number(reduction) || 0));
    const drop = Math.round(255 * rFactor);
    let r = 255;
    let g = 255;
    let b = 255;

    if (code === "r") r = Math.max(0, 255 - drop);
    if (code === "g") g = Math.max(0, 255 - drop);
    if (code === "b") b = Math.max(0, 255 - drop);
    if (code === "c") {
      g = Math.max(0, 255 - drop);
      b = Math.max(0, 255 - drop);
    }
    if (code === "m") {
      r = Math.max(0, 255 - drop);
      b = Math.max(0, 255 - drop);
    }
    if (code === "y") {
      r = Math.max(0, 255 - drop);
      g = Math.max(0, 255 - drop);
    }

    swatch.style.backgroundColor = `rgb(${r}, ${g}, ${b})`;
  }

  function renderUI() {
    const isVintage = state.colorMode === "vintage";

    els.bgSlider.value = state.bgTransparency;
    els.bgVal.textContent = Number(state.bgTransparency).toFixed(2);

    els.imageSlider.value = state.imageTransparency;
    els.imageVal.textContent = Number(state.imageTransparency).toFixed(2);

    els.borderSlider.value = state.borderTransparency;
    els.borderVal.textContent = Number(state.borderTransparency).toFixed(2);

    els.fontOpacitySlider.value = state.fontOpacity;
    els.fontOpacityVal.textContent = Number(state.fontOpacity).toFixed(2);

    els.reductionSlider.value = state.colorReduction;
    els.reductionVal.textContent = Number(state.colorReduction).toFixed(2);
    els.modernTab.classList.toggle("active", !isVintage);
    els.modernTab.setAttribute("aria-selected", String(!isVintage));
    els.vintageTab.classList.toggle("active", isVintage);
    els.vintageTab.setAttribute("aria-selected", String(isVintage));
    els.modernPanel.hidden = isVintage;
    els.vintagePanel.hidden = !isVintage;
    els.rollingScanLines.checked = Boolean(state.rollingScanLines);
    els.phosphorPersistence.checked = Boolean(state.phosphorPersistence);

    if (isVintage) {
      const vintageNames = { green: "P1 Green", amber: "P3 Amber", blue: "IBM Blue" };
      els.colorNameVal.textContent = vintageNames[state.vintageTheme] || vintageNames.green;
    } else {
      els.colorNameVal.textContent = COLOR_LABELS[state.selectedColor] || COLOR_LABELS.r;
    }

    els.swatches.forEach((btn) => {
      const isSelected = btn.dataset.color === state.selectedColor;
      btn.classList.toggle("active", isSelected);
      btn.setAttribute("aria-checked", String(isSelected));
      updateSwatchPreview(btn, Number(state.colorReduction));
    });

    els.vintageSwatches.forEach((btn) => {
      const isSelected = btn.dataset.vintageTheme === state.vintageTheme;
      btn.classList.toggle("active", isSelected);
      btn.setAttribute("aria-checked", String(isSelected));
    });

    if (!activeHost) {
      els.hostLabel.textContent = "n/a";
      els.whitelistBtn.disabled = true;
      els.whitelistBtn.textContent = "Whitelist site: N/A";
      els.whitelistBtn.classList.remove("whitelisted");
      els.whitelistBtn.setAttribute("aria-pressed", "false");
    } else {
      els.hostLabel.textContent = activeHost;
      els.whitelistBtn.disabled = false;
      const list = Array.isArray(state.whitelist) ? state.whitelist : [];
      const isListed = list.includes(activeHost);
      els.whitelistBtn.classList.toggle("whitelisted", isListed);
      els.whitelistBtn.setAttribute("aria-pressed", String(isListed));
      els.whitelistBtn.textContent = isListed
        ? `Whitelisted: ${activeHost} (Click to re-enable)`
        : `Whitelist site: ${activeHost}`;
    }
  }

  function saveState(partial) {
    state = Object.assign({}, state, partial);
    renderUI();
    browser.storage.local.set(state).catch(() => {});
  }

  function bindEvents() {
    els.bgSlider.addEventListener("input", (e) => {
      saveState({ bgTransparency: parseFloat(e.target.value) });
    });

    els.imageSlider.addEventListener("input", (e) => {
      saveState({ imageTransparency: parseFloat(e.target.value) });
    });

    els.borderSlider.addEventListener("input", (e) => {
      saveState({ borderTransparency: parseFloat(e.target.value) });
    });

    els.fontOpacitySlider.addEventListener("input", (e) => {
      saveState({ fontOpacity: parseFloat(e.target.value) });
    });

    els.reductionSlider.addEventListener("input", (e) => {
      saveState({ colorReduction: parseFloat(e.target.value) });
    });

    els.modernTab.addEventListener("click", () => {
      saveState({ colorMode: "modern" });
    });

    els.vintageTab.addEventListener("click", () => {
      saveState({ colorMode: "vintage" });
    });

    els.rollingScanLines.addEventListener("change", (e) => {
      saveState({ rollingScanLines: e.target.checked });
    });

    els.phosphorPersistence.addEventListener("change", (e) => {
      saveState({ phosphorPersistence: e.target.checked });
    });

    els.swatches.forEach((btn) => {
      btn.addEventListener("click", () => {
        saveState({ selectedColor: btn.dataset.color });
      });
    });

    els.vintageSwatches.forEach((btn) => {
      btn.addEventListener("click", () => {
        saveState({ vintageTheme: btn.dataset.vintageTheme });
      });
    });

    els.whitelistBtn.addEventListener("click", () => {
      if (!activeHost) return;
      const currentList = Array.isArray(state.whitelist) ? state.whitelist.slice() : [];
      const idx = currentList.indexOf(activeHost);
      if (idx >= 0) {
        currentList.splice(idx, 1);
      } else {
        currentList.push(activeHost);
      }
      saveState({ whitelist: currentList });
    });
  }

  async function init() {
    bindEvents();

    const stored = await browser.storage.local.get(DEFAULTS).catch(() => DEFAULTS);
    state = Object.assign({}, DEFAULTS, stored);
    if (!["r", "g", "b", "c", "m", "y"].includes(state.selectedColor)) {
      state.selectedColor = "r";
    }
    if (!["modern", "vintage"].includes(state.colorMode)) {
      state.colorMode = "modern";
    }
    if (!["green", "amber", "blue"].includes(state.vintageTheme)) {
      state.vintageTheme = "green";
    }
    browser.storage.local.set(state).catch(() => {});

    try {
      const tabs = await browser.tabs.query({ active: true, currentWindow: true });
      const tab = tabs && tabs[0];
      if (tab && tab.url) {
        const parsed = new URL(tab.url);
        if (parsed.protocol === "http:" || parsed.protocol === "https:") {
          activeHost = parsed.hostname;
        }
      }
    } catch (_) {
      activeHost = "";
    }

    renderUI();
  }

  init();
})();
EOF

chmod +x "$EXT_DIR/content/darkmode.js" "$EXT_DIR/popup/popup.js"
echo "Scaffolded '$EXT_DIR' with button dimming, background-image removal, and split lime/black circle icon."
