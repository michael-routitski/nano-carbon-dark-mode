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
    scanlineStrength: 0.5,
    phosphorGlow: 0.5,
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

  const CRT_CACHE_KEY = "__ext_crt_cache__";
  const CRT_SCANBAR_CLASS = "crt-rolling-scanbar";

  function ensureCrtScanbar(root) {
    let scanbar = root.querySelector(`:scope > .${CRT_SCANBAR_CLASS}`);
    if (!scanbar) {
      scanbar = document.createElement("div");
      scanbar.className = CRT_SCANBAR_CLASS;
      scanbar.setAttribute("aria-hidden", "true");
      root.appendChild(scanbar);
    }
    return scanbar;
  }

  function removeCrtScanbar(root) {
    root.querySelectorAll(`:scope > .${CRT_SCANBAR_CLASS}`).forEach((scanbar) => {
      scanbar.remove();
    });
  }

  function applyCrtState(settings) {
    const root = document.documentElement;
    if (!root) return;

    const theme = settings && ["green", "amber", "blue"].includes(settings.theme)
      ? settings.theme
      : "off";

    if (theme === "off") {
      root.removeAttribute("data-crt-theme");
      root.removeAttribute("data-crt-flicker");
      root.removeAttribute("data-crt-glow");
      root.removeAttribute("data-crt-persistence");
      root.style.removeProperty("--crt-scanline-strength");
      root.style.removeProperty("--crt-glow-strength");
      removeCrtScanbar(root);
      return;
    }

    const scanStrength = clamp(settings.scanlineStrength, 0, 1, 0);
    const glowStrength = clamp(settings.phosphorGlow, 0, 1, 0);

    root.setAttribute("data-crt-theme", theme);
    root.style.setProperty("--crt-scanline-strength", String(scanStrength));
    root.style.setProperty("--crt-glow-strength", String(glowStrength));

    if (scanStrength > 0) {
      root.setAttribute("data-crt-flicker", "true");
      ensureCrtScanbar(root);
    } else {
      root.removeAttribute("data-crt-flicker");
      removeCrtScanbar(root);
    }

    if (glowStrength > 0) {
      root.setAttribute("data-crt-glow", "true");
    } else {
      root.removeAttribute("data-crt-glow");
    }

    if (settings.persistence) {
      root.setAttribute("data-crt-persistence", "true");
    } else {
      root.removeAttribute("data-crt-persistence");
    }
  }

  function readCrtCache() {
    try {
      const raw = window.localStorage.getItem(CRT_CACHE_KEY);
      if (!raw) return false;
      const cached = JSON.parse(raw);
      if (!cached || !["green", "amber", "blue"].includes(cached.theme)) return false;
      applyCrtState(cached);
      return true;
    } catch (_) {
      return false;
    }
  }

  function persistCrtCache(cfg) {
    const theme = cfg.colorMode === "vintage" && ["green", "amber", "blue"].includes(cfg.vintageTheme)
      ? cfg.vintageTheme
      : "off";
    const settings = {
      theme,
      scanlineStrength: theme !== "off" ? clamp(cfg.scanlineStrength, 0, 1, 0) : 0,
      phosphorGlow: theme !== "off" ? clamp(cfg.phosphorGlow, 0, 1, 0) : 0,
      persistence: theme !== "off" && Boolean(cfg.phosphorPersistence)
    };
    try {
      window.localStorage.setItem(CRT_CACHE_KEY, JSON.stringify(settings));
    } catch (_) {}
  }


  const surfaceRoots = new Set();
  let surfaceWalker;
  let surfaceFrame;
  let trackingSurfaces = false;
  let startupMask;
  let maskTimeout;

  function revealPage(immediately = false) {
    clearTimeout(maskTimeout);
    const mask = startupMask;
    if (!mask) return;
    if (immediately) {
      startupMask = null;
      mask.remove();
      return;
    }
    if (mask.classList.contains("dm-reveal")) return;
    mask.classList.add("dm-reveal");
    setTimeout(() => {
      startupMask = null;
      mask.remove();
    }, 300);
  }

  function splitImageLayers(value) {
    const layers = [];
    let depth = 0;
    let quote = "";
    let start = 0;
    for (let index = 0; index < value.length; index++) {
      const char = value[index];
      if (char === "\\") {
        index++;
      } else if (quote) {
        if (char === quote) quote = "";
      } else if (char === '"' || char === "'") {
        quote = char;
      } else if (char === "(") {
        depth++;
      } else if (char === ")") {
        depth--;
      } else if (char === "," && depth === 0) {
        layers.push(value.slice(start, index).trim());
        start = index + 1;
      }
    }
    layers.push(value.slice(start).trim());
    return layers;
  }

  function isOpaque(color) {
    if (color === "transparent") return false;
    const alpha = color.match(/(?:\/|^rgba\([^,]*,[^,]*,[^,]*,)\s*([\d.]+)(%?)\s*\)$/i);
    return !alpha || Number(alpha[1]) === (alpha[2] ? 100 : 1);
  }

  const surfaceColors = new Map();

  function mapSurfaceColor(color) {
    if (surfaceColors.has(color)) return surfaceColors.get(color);

    const match = /^rgba?\(\s*([\d.]+),\s*([\d.]+),\s*([\d.]+)(?:,\s*1(?:\.0+)?)?\s*\)$/i.exec(color);
    let mapped = null;
    if (match) {
      const channels = match.slice(1, 4).map(Number);
      if (Math.max(...channels) > 68) {
        const brightness = 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2];
        // Expand differences near white, where light themes often separate surfaces.
        const tone = 16 + 30 * Math.sqrt(1 - Math.min(255, brightness) / 255);
        const chroma = Math.max(...channels) - Math.min(...channels);
        const tint = chroma ? Math.min(0.22, 32 / chroma) : 0;
        const rgb = channels.map(channel =>
          Math.round(Math.max(8, Math.min(68, tone + (channel - brightness) * tint)))
        );
        mapped = "rgb(" + rgb.join(", ") + ")";
      }
    }

    if (surfaceColors.size < 512) surfaceColors.set(color, mapped);
    return mapped;
  }

  function scanSurfaces() {
    surfaceFrame = undefined;
    const root = document.documentElement;
    if (root.classList.contains("dm-disabled")) return;

    const candidates = new Set();
    const visitedElements = new Set();
    const deadline = performance.now() + 3;
    let visited = 0;
    while (visited < 64 && performance.now() < deadline) {
      if (!surfaceWalker) {
        const next = surfaceRoots.values().next().value;
        if (!next) break;
        surfaceRoots.delete(next);
        if (!next.isConnected) continue;
        surfaceWalker = document.createTreeWalker(next, NodeFilter.SHOW_ELEMENT);
        visitedElements.add(next);
        if (next.matches("div, input, button, select, textarea")) candidates.add(next);
      }
      const node = surfaceWalker.nextNode();
      if (!node) {
        surfaceWalker = undefined;
        continue;
      }
      visitedElements.add(node);
      if (node.matches("div, input, button, select, textarea")) candidates.add(node);
      visited++;
    }

    // Expose the original background for this batch, including previously themed nodes.
    for (const div of candidates) {
      if (div.classList.contains("dm-refined-surface") ||
          div.classList.contains("dm-refined-gradient")) {
        div.classList.remove("dm-refined-surface", "dm-refined-gradient");
        div.style.removeProperty("--dm-refined-image");
        div.style.removeProperty("--dm-refined-color");
      }
    }
    const surfaces = [];
    for (const div of candidates) {
      if (!div.isConnected) continue;
      // Small labels can have opaque stylesheet backgrounds too.
      if (!div.getClientRects().length) continue;
      const style = getComputedStyle(div);
      if (div.localName !== "div") {
        const channels = /^rgb\(\s*([\d.]+),\s*([\d.]+),\s*([\d.]+)\s*\)$/.exec(style.backgroundColor);
        if (style.backgroundImage === "none" && channels &&
            channels.slice(1).every(channel => Number(channel) >= 224)) {
          surfaces.push({ div, color: mapSurfaceColor(style.backgroundColor), images: "" });
        }
        continue;
      }
      const layers = splitImageLayers(style.backgroundImage);
      const retained = layers.map((layer) =>
        /^(?:repeating-)?(?:linear|radial|conic)-gradient\(/i.test(layer) ? "none" : layer
      );
      const removeGradients = retained.some((layer, index) => layer !== layers[index]);
      const color = retained.every((layer) => layer === "none") &&
        isOpaque(style.backgroundColor) ? mapSurfaceColor(style.backgroundColor) : null;
      if (color || removeGradients) {
        surfaces.push({ div, color, images: removeGradients ? retained.join(", ") : "" });
      }
    }
    for (const { div, color, images } of surfaces) {
      if (color) {
        div.style.setProperty("--dm-refined-color", color);
        div.classList.add("dm-refined-surface");
      }
      if (images) {
        div.style.setProperty("--dm-refined-image", images);
        div.classList.add("dm-refined-gradient");
      }
    }

    // Read the site's blend mode after surface classes are in place.
    const blendCandidates = [];
    for (const element of visitedElements) {
      element.removeAttribute("data-dm-normal-blend");
      if (element.isConnected && element.closest(".dm-refined-surface")) {
        blendCandidates.push(element);
      }
    }
    const multiplyElements = blendCandidates.filter(element =>
      getComputedStyle(element).mixBlendMode === "multiply"
    );
    for (const element of multiplyElements) {
      element.setAttribute("data-dm-normal-blend", "");
    }

    // Attribute records generated synchronously by our own class and style writes.
    surfaceObserver.takeRecords();
    if (surfaceWalker || surfaceRoots.size) scheduleSurfaceScan();
    else revealPage();
  }

  function scheduleSurfaceScan() {
    if (surfaceFrame === undefined) surfaceFrame = requestAnimationFrame(scanSurfaces);
  }

  const surfaceObserver = new MutationObserver((records) => {
    for (const record of records) {
      if (record.type === "attributes" && record.target !== document.documentElement) {
        surfaceRoots.add(record.target);
      }
      for (const node of record.addedNodes) {
        if (node.nodeType === Node.ELEMENT_NODE && node !== startupMask) surfaceRoots.add(node);
      }
    }
    if (surfaceRoots.size) scheduleSurfaceScan();
  });

  function updateSurfaceTracking(disabled) {
    if (trackingSurfaces === !disabled) {
      if (disabled) revealPage(true);
      return;
    }
    trackingSurfaces = !disabled;
    if (disabled) {
      surfaceObserver.disconnect();
      if (surfaceFrame !== undefined) cancelAnimationFrame(surfaceFrame);
      surfaceFrame = undefined;
      surfaceWalker = undefined;
      surfaceRoots.clear();
      revealPage(true);
      return;
    }
    surfaceObserver.observe(document.documentElement, {
      subtree: true,
      childList: true,
      attributes: true,
      attributeFilter: ["class", "style", "hidden", "open", "aria-expanded"]
    });
    surfaceRoots.add(document.documentElement);
    scheduleSurfaceScan();
  }

  function applySettings(raw) {
    const cfg = Object.assign({}, DEFAULTS, raw || {});
    const host = window.location.hostname || "";
    const list = Array.isArray(cfg.whitelist) ? cfg.whitelist : [];
    const isWhitelisted = host !== "" && list.includes(host);

    const root = document.documentElement;
    if (!root) return;

    updateSurfaceTracking(isWhitelisted);

    if (isWhitelisted) {
      root.classList.add("dm-disabled");
      root.removeAttribute("data-crt-theme");
      root.removeAttribute("data-crt-flicker");
      root.removeAttribute("data-crt-glow");
      root.removeAttribute("data-crt-persistence");
      root.style.removeProperty("--crt-scanline-strength");
      root.style.removeProperty("--crt-glow-strength");
      root.style.backgroundColor = "";
      removeCrtScanbar(root);
      persistCrtCache(Object.assign({}, cfg, { colorMode: "modern" }));
      return;
    }

    root.classList.remove("dm-disabled");
    root.style.backgroundColor = "";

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
      applyCrtState({
        theme: cfg.vintageTheme || "green",
        scanlineStrength: cfg.scanlineStrength,
        phosphorGlow: cfg.phosphorGlow,
        persistence: cfg.phosphorPersistence
      });
    } else {
      root.removeAttribute("data-crt-theme");
      root.removeAttribute("data-crt-flicker");
      root.removeAttribute("data-crt-glow");
      root.removeAttribute("data-crt-persistence");
      root.style.removeProperty("--crt-scanline-strength");
      root.style.removeProperty("--crt-glow-strength");
      removeCrtScanbar(root);
    }
    persistCrtCache(cfg);
  }

  if (!document.hidden) {
    startupMask = document.createElement("span");
    startupMask.className = "dm-startup-mask";
    startupMask.setAttribute("aria-hidden", "true");
    document.documentElement.appendChild(startupMask);
    maskTimeout = setTimeout(revealPage, 600);
    // Background tabs can throttle both animation frames and cleanup timers.
    document.addEventListener("visibilitychange", () => revealPage(true), { once: true });
  }

  const hadCrtCache = readCrtCache();
  if (!hadCrtCache) {
    document.documentElement.style.backgroundColor = "#020202";
  }

  browser.storage.local.get(DEFAULTS).then((settings) => {
    document.documentElement.style.backgroundColor = "";
    applySettings(settings);
  }).catch(() => {
    document.documentElement.style.backgroundColor = "";
    applySettings(DEFAULTS);
  });

  browser.storage.onChanged.addListener((_changes, area) => {
    if (area !== "local") return;
    browser.storage.local.get(DEFAULTS).then((settings) => {
      const root = document.documentElement;
      const wasOff = !root.hasAttribute("data-crt-theme");
      applySettings(settings);
      const isNowOn = root.hasAttribute("data-crt-theme");
      if (wasOff && isNowOn) {
        root.setAttribute("data-crt-boot", "true");
        window.setTimeout(() => root.removeAttribute("data-crt-boot"), 400);
      }
    }).catch(() => {});
  });
})();
