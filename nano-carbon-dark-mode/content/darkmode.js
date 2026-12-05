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
