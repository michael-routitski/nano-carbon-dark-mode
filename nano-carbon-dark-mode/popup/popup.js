(function () {
  "use strict";

  const extensionApi = globalThis.browser ?? globalThis.chrome;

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
    scanlineStrengthSlider: document.getElementById("scanlineStrengthSlider"),
    scanlineStrengthVal: document.getElementById("scanlineStrengthVal"),
    phosphorGlowSlider: document.getElementById("phosphorGlowSlider"),
    phosphorGlowVal: document.getElementById("phosphorGlowVal"),
    phosphorPersistence: document.getElementById("phosphorPersistence"),
    whitelistBtn: document.getElementById("whitelistBtn"),
    swatches: Array.from(document.querySelectorAll(".palette-row .swatch")),
    vintageSwatches: Array.from(document.querySelectorAll(".vintage-swatch"))
  };

  let state = Object.assign({}, DEFAULTS);
  let activeHost = "";

  function clampNumber(value, min, max, fallback) {
    const num = Number(value);
    if (!Number.isFinite(num)) return fallback;
    return Math.min(max, Math.max(min, num));
  }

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
    els.scanlineStrengthSlider.value = clampNumber(state.scanlineStrength, 0, 1, DEFAULTS.scanlineStrength);
    els.scanlineStrengthVal.textContent = clampNumber(
      state.scanlineStrength,
      0,
      1,
      DEFAULTS.scanlineStrength
    ).toFixed(2);
    els.phosphorGlowSlider.value = clampNumber(state.phosphorGlow, 0, 1, DEFAULTS.phosphorGlow);
    els.phosphorGlowVal.textContent = clampNumber(
      state.phosphorGlow,
      0,
      1,
      DEFAULTS.phosphorGlow
    ).toFixed(2);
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
    const crtSettings = {
      theme: state.colorMode === "vintage" && ["green", "amber", "blue"].includes(state.vintageTheme)
        ? state.vintageTheme
        : "off",
      scanlineStrength: state.colorMode === "vintage"
        ? clampNumber(state.scanlineStrength, 0, 1, DEFAULTS.scanlineStrength)
        : 0,
      phosphorGlow: state.colorMode === "vintage"
        ? clampNumber(state.phosphorGlow, 0, 1, DEFAULTS.phosphorGlow)
        : 0,
      persistence: state.colorMode === "vintage" && Boolean(state.phosphorPersistence)
    };
    extensionApi.storage.local.set(Object.assign({}, state, { crtSettings })).catch(() => {});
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

    els.scanlineStrengthSlider.addEventListener("input", (e) => {
      saveState({ scanlineStrength: parseFloat(e.target.value) });
    });

    els.phosphorGlowSlider.addEventListener("input", (e) => {
      saveState({ phosphorGlow: parseFloat(e.target.value) });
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

    const stored = await extensionApi.storage.local.get(DEFAULTS).catch(() => DEFAULTS);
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
    state.scanlineStrength = clampNumber(
      state.scanlineStrength,
      0,
      1,
      DEFAULTS.scanlineStrength
    );
    state.phosphorGlow = clampNumber(
      state.phosphorGlow,
      0,
      1,
      DEFAULTS.phosphorGlow
    );
    const crtSettings = {
      theme: state.colorMode === "vintage" ? state.vintageTheme : "off",
      scanlineStrength: state.colorMode === "vintage" ? state.scanlineStrength : 0,
      phosphorGlow: state.colorMode === "vintage" ? state.phosphorGlow : 0,
      persistence: state.colorMode === "vintage" && Boolean(state.phosphorPersistence)
    };
    extensionApi.storage.local.set(Object.assign({}, state, { crtSettings })).catch(() => {});

    try {
      const tabs = await extensionApi.tabs.query({ active: true, currentWindow: true });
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
