type Mode = "light" | "dark";
type Lang = 0 | 1 | 2 | 3;
type WallpaperId = "dunes" | "ridge" | "coast" | "forest";

const asset = (path: string): string => `${import.meta.env.BASE_URL}${path}`;
const LANGS = ["en", "fr", "es", "de"] as const;

const WALLPAPERS: Record<WallpaperId, { src: string; name: string }> = {
  dunes: { src: "wallpapers/light.webp", name: "dunes.webp" },
  ridge: { src: "wallpapers/dark.webp", name: "ridge.webp" },
  coast: { src: "wallpapers/coast.webp", name: "coast.webp" },
  forest: { src: "wallpapers/forest.webp", name: "forest.webp" },
};

// Strings come from WallSwitch/Localizable.xcstrings, in en/fr/es/de order.
// "Cancel" is the standard NSOpenPanel button title.
const TEXT = {
  subtitle: [
    "Follows your system appearance",
    "Suit l’apparence de votre système",
    "Sigue la apariencia de tu sistema",
    "Folgt dem Erscheinungsbild deines Systems",
  ],
  window: ["Window", "Fenêtre", "Ventana", "Fenster"],
  openAtLogin: [
    "Open at login",
    "Ouvrir à la connexion",
    "Abrir al iniciar sesión",
    "Bei der Anmeldung öffnen",
  ],
  dock: [
    "Show icon in Dock",
    "Afficher l’icône dans le Dock",
    "Mostrar el icono en el Dock",
    "Symbol im Dock anzeigen",
  ],
  menuBar: [
    "Show icon in menu bar",
    "Afficher l’icône dans la barre des menus",
    "Mostrar el icono en la barra de menús",
    "Symbol in der Menüleiste anzeigen",
  ],
  language: ["Language", "Langue", "Idioma", "Sprache"],
  system: [
    "System Default",
    "Langue du système",
    "Predeterminado del sistema",
    "Systemsprache",
  ],
  quit: [
    "Quit WallSwitch",
    "Quitter WallSwitch",
    "Salir de WallSwitch",
    "WallSwitch beenden",
  ],
  chooseImage: [
    "Choose Image…",
    "Choisir une image…",
    "Elegir imagen…",
    "Bild auswählen…",
  ],
  active: ["Active", "Actif", "Activo", "Aktiv"],
  noImage: [
    "No image selected",
    "Aucune image sélectionnée",
    "Ninguna imagen seleccionada",
    "Kein Bild ausgewählt",
  ],
  lightMode: ["Light Mode", "Mode clair", "Modo claro", "Heller Modus"],
  darkMode: ["Dark Mode", "Mode sombre", "Modo oscuro", "Dunkler Modus"],
  switchLight: [
    "Switch to Light Mode",
    "Passer en mode clair",
    "Cambiar a modo claro",
    "Zum hellen Modus wechseln",
  ],
  switchDark: [
    "Switch to Dark Mode",
    "Passer en mode sombre",
    "Cambiar a modo oscuro",
    "Zum dunklen Modus wechseln",
  ],
  openApp: [
    "Open WallSwitch",
    "Ouvrir WallSwitch",
    "Abrir WallSwitch",
    "WallSwitch öffnen",
  ],
  chooseFor: [
    "Choose an image for %@.",
    "Choisissez une image pour %@.",
    "Elige una imagen para %@.",
    "Wähle ein Bild für %@ aus.",
  ],
  choose: ["Choose", "Choisir", "Elegir", "Auswählen"],
  cancel: ["Cancel", "Annuler", "Cancelar", "Abbrechen"],
  chooseAria: [
    "Choose image for %@",
    "Choisir une image pour %@",
    "Elegir una imagen para %@",
    "Bild für %@ auswählen",
  ],
  removeAria: [
    "Remove image for %@",
    "Supprimer l’image pour %@",
    "Eliminar la imagen para %@",
    "Bild für %@ entfernen",
  ],
  close: ["Close", "Fermer", "Cerrar", "Schließen"],
};

export function initDesktopDemo(): void {
  const root = document.querySelector<HTMLElement>("[data-demo]");
  if (!root) return;

  const q = <T extends Element>(selector: string, parent: ParentNode = root): T =>
    parent.querySelector<T>(selector) as T;
  const qa = <T extends Element>(
    selector: string,
    parent: ParentNode = root,
  ): T[] => Array.from(parent.querySelectorAll<T>(selector));

  const status = document.querySelector<HTMLElement>("[data-demo-status]");
  const appWindow = q<HTMLElement>(".app-window");
  const menubarButton = q<HTMLButtonElement>("[data-menubar-toggle]");
  const statusMenu = q<HTMLElement>("[data-status-menu]");
  const menuLabel = q<HTMLElement>("[data-menu-switch-label]");
  const dockButton = q<HTMLButtonElement>("[data-dock-wallswitch]");
  const relaunchButton = q<HTMLButtonElement>("[data-reopen]");
  const closeButton = q<HTMLButtonElement>("[data-close-window]");
  const languageSelect = q<HTMLSelectElement>("[data-language]");
  const chooser = q<HTMLElement>("[data-chooser]");
  const chooserForm = q<HTMLFormElement>("[data-chooser-form]", chooser);
  const chooserTitle = q<HTMLElement>("[data-chooser-title]", chooser);
  const chooserRadios = qa<HTMLInputElement>(
    'input[name="demo-wallpaper"]',
    chooser,
  );
  const previewButtons = qa<HTMLButtonElement>("[data-set-mode]");
  const settingButtons = qa<HTMLButtonElement>("[data-setting]");
  const chooseButtons = qa<HTMLButtonElement>("[data-choose]");
  const removeButtons = qa<HTMLButtonElement>("[data-remove]");

  const slots: Record<Mode, WallpaperId | null> = {
    light: "dunes",
    dark: "ridge",
  };
  const prefs = { login: true, dock: false, menubar: true };
  const prefText = { login: "openAtLogin", dock: "dock", menubar: "menuBar" };
  let mode: Mode = root.dataset.mode === "dark" ? "dark" : "light";
  let lang: Lang = 0;
  let darkRequested = false;
  let chooserMode: Mode = "light";
  let chooserTrigger: HTMLButtonElement | null = null;
  let chooserLoaded = false;

  const t = (key: string): string => {
    const entry = (TEXT as Record<string, readonly string[]>)[key];
    return entry ? entry[lang] : key;
  };
  const modeTitle = (value: Mode): string =>
    t(value === "light" ? "lightMode" : "darkMode");
  const modeLabel = (value: Mode): string => (value === "light" ? "Light" : "Dark");
  const announce = (message: string): void => {
    if (status) status.textContent = message;
  };

  // ----- Wallpapers -----

  const paint = (image: HTMLImageElement, src: string): void => {
    if (image.getAttribute("src") !== src) {
      image.classList.remove("is-loaded");
      image.onload = () => image.classList.add("is-loaded");
      image.src = src;
    }
    if (image.complete && image.naturalWidth) image.classList.add("is-loaded");
  };

  const updateCardLabels = (value: Mode): void => {
    const title = modeTitle(value);
    const id = slots[value];
    const card = q<HTMLElement>(`[data-card="${value}"]`);
    const chooseButton = q<HTMLButtonElement>(`[data-choose="${value}"]`);
    const removeButton = q<HTMLButtonElement>(`[data-remove="${value}"]`);
    const filename = q<HTMLElement>(`[data-filename="${value}"]`);

    chooseButton.setAttribute("aria-label", t("chooseAria").replace("%@", title));
    removeButton.setAttribute("aria-label", t("removeAria").replace("%@", title));
    filename.textContent = id ? WALLPAPERS[id].name : t("noImage");
    filename.classList.toggle("is-empty", !id);
    card.dataset.empty = String(!id);
    removeButton.hidden = !id;
  };

  const updateSlot = (value: Mode): void => {
    const id = slots[value];
    const layer = q<HTMLElement>(`[data-desktop-layer="${value}"]`);
    layer.dataset.empty = String(!id);

    if (id) {
      const src = asset(WALLPAPERS[id].src);
      paint(q<HTMLImageElement>(`[data-desktop-wallpaper="${value}"]`), src);
      paint(q<HTMLImageElement>(`[data-card-wallpaper="${value}"]`), src);
    }
    updateCardLabels(value);
  };

  const setSlot = (value: Mode, id: WallpaperId | null): void => {
    slots[value] = id;
    if (value === "dark") darkRequested = true;
    updateSlot(value);
  };

  const ensureDarkLoaded = (): void => {
    if (darkRequested) return;
    darkRequested = true;
    if (slots.dark) updateSlot("dark");
  };

  const applyMode = (next: Mode, shouldAnnounce = true): void => {
    mode = next;
    root.dataset.mode = mode;
    for (const button of previewButtons) {
      button.setAttribute("aria-pressed", String(button.dataset.setMode === mode));
    }
    menuLabel.textContent = t(mode === "light" ? "switchDark" : "switchLight");
    if (mode === "dark") ensureDarkLoaded();
    if (shouldAnnounce) announce(`${modeLabel(mode)} Mode active`);
  };

  for (const button of previewButtons) {
    button.addEventListener("click", () => {
      applyMode(button.dataset.setMode === "dark" ? "dark" : "light");
    });
  }

  // ----- Presence: menu bar, Dock, window, quit -----

  const syncPresent = (): void => {
    const quit = root.dataset.quit === "true";
    menubarButton.hidden = quit || !prefs.menubar;
    dockButton.hidden = quit || !prefs.dock;
    if (menubarButton.hidden) closeMenu(false);
  };

  const syncSwitch = (key: keyof typeof prefs): void => {
    const button = settingButtons.find((item) => item.dataset.setting === key);
    if (!button) return;
    button.classList.toggle("is-on", prefs[key]);
    button.setAttribute("aria-checked", String(prefs[key]));
  };

  for (const button of settingButtons) {
    button.addEventListener("click", () => {
      const key = button.dataset.setting as keyof typeof prefs;
      prefs[key] = !prefs[key];
      syncSwitch(key);
      if (key === "menubar" && !prefs.menubar) closeMenu(false);
      syncPresent();
      announce(`${t(prefText[key])}: ${prefs[key] ? "on" : "off"}`);
    });
  }

  // ----- Menu bar status menu -----

  const menuItems = (): HTMLButtonElement[] =>
    qa<HTMLButtonElement>('[role="menuitem"]', statusMenu);

  const closeMenu = (refocus: boolean): void => {
    if (statusMenu.hidden) return;
    statusMenu.hidden = true;
    menubarButton.setAttribute("aria-expanded", "false");
    if (refocus && !menubarButton.hidden) menubarButton.focus();
  };

  const openMenu = (): void => {
    if (menubarButton.hidden) return;
    root.dataset.hinted = "";
    statusMenu.hidden = false;
    menubarButton.setAttribute("aria-expanded", "true");
    menuItems()[0]?.focus();
  };

  menubarButton.addEventListener("click", () => {
    if (statusMenu.hidden) openMenu();
    else closeMenu(true);
  });

  menubarButton.addEventListener("keydown", (event) => {
    if (event.key === "ArrowDown") {
      event.preventDefault();
      openMenu();
    }
  });

  document.addEventListener("pointerdown", (event) => {
    if (statusMenu.hidden) return;
    const target = event.target as Node;
    if (!statusMenu.contains(target) && !menubarButton.contains(target)) {
      closeMenu(false);
    }
  });

  statusMenu.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      event.preventDefault();
      closeMenu(true);
      return;
    }
    if (event.key === "Tab") {
      closeMenu(false);
      return;
    }
    const items = menuItems();
    const current = items.indexOf(document.activeElement as HTMLButtonElement);
    let next = -1;
    if (event.key === "ArrowDown") next = (current + 1) % items.length;
    else if (event.key === "ArrowUp") next = (current - 1 + items.length) % items.length;
    else if (event.key === "Home") next = 0;
    else if (event.key === "End") next = items.length - 1;
    if (next >= 0) {
      event.preventDefault();
      items[next]?.focus();
    }
  });

  q<HTMLButtonElement>("[data-toggle-appearance]", statusMenu).addEventListener(
    "click",
    () => {
      applyMode(mode === "light" ? "dark" : "light");
      closeMenu(true);
    },
  );

  // ----- Window lifecycle -----

  const openApp = (): void => {
    const wasQuit = root.dataset.quit === "true";
    const wasHidden = root.dataset.windowHidden === "true";
    root.dataset.quit = "false";
    root.dataset.windowHidden = "false";
    syncPresent();
    announce(
      wasQuit
        ? "WallSwitch relaunched"
        : wasHidden
          ? "WallSwitch window reopened"
          : "WallSwitch is open",
    );
    appWindow.focus({ preventScroll: true });
  };

  const hideWindow = (): void => {
    closeMenu(false);
    root.dataset.windowHidden = "true";
    announce("Window closed. Reopen with Open WallSwitch.");
    relaunchButton.focus({ preventScroll: true });
  };

  const quitApp = (): void => {
    closeMenu(false);
    root.dataset.quit = "true";
    root.dataset.windowHidden = "true";
    syncPresent();
    announce("WallSwitch quit. Reopen with Open WallSwitch.");
    relaunchButton.focus({ preventScroll: true });
  };

  closeButton.addEventListener("click", hideWindow);
  q<HTMLButtonElement>("[data-quit-button]").addEventListener("click", quitApp);
  q<HTMLButtonElement>("[data-quit-menu]", statusMenu).addEventListener("click", quitApp);
  relaunchButton.addEventListener("click", openApp);
  dockButton.addEventListener("click", openApp);
  q<HTMLButtonElement>("[data-open-app]", statusMenu).addEventListener("click", () => {
    closeMenu(false);
    openApp();
  });

  // ----- Image chooser (simulated NSOpenPanel) -----

  const chooserFocusable = (): HTMLElement[] => {
    const checked = chooserRadios.find((radio) => radio.checked);
    return [
      ...(checked ? [checked] : []),
      ...qa<HTMLButtonElement>(".chooser__actions button", chooser),
    ];
  };

  const setInert = (state: boolean): void => {
    for (const element of [
      q<HTMLElement>(".menubar"),
      q<HTMLElement>(".desktop"),
      q<HTMLElement>("[data-relaunch]"),
    ]) {
      element.inert = state;
    }
  };

  const openChooser = (value: Mode, trigger: HTMLButtonElement): void => {
    chooserMode = value;
    chooserTrigger = trigger;
    if (!chooserLoaded) {
      chooserLoaded = true;
      for (const image of qa<HTMLImageElement>("img[data-chooser-src]", chooser)) {
        image.src = asset(image.dataset.chooserSrc ?? "");
      }
    }
    chooserTitle.textContent = t("chooseFor").replace("%@", modeTitle(value));
    for (const radio of chooserRadios) {
      radio.checked = radio.value === slots[value];
    }
    const selected = chooserRadios.find((radio) => radio.checked) ?? chooserRadios[0];
    if (selected) selected.checked = true;
    closeMenu(false);
    chooser.hidden = false;
    setInert(true);
    selected?.focus({ preventScroll: true });
  };

  const closeChooser = (refocus: boolean): void => {
    if (chooser.hidden) return;
    chooser.hidden = true;
    setInert(false);
    if (refocus) chooserTrigger?.focus({ preventScroll: true });
  };

  chooser.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      event.preventDefault();
      closeChooser(true);
      return;
    }
    if (event.key !== "Tab") return;
    const focusable = chooserFocusable();
    const first = focusable[0];
    const last = focusable[focusable.length - 1];
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault();
      last?.focus();
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault();
      first?.focus();
    }
  });

  chooserForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const selected = chooserRadios.find((radio) => radio.checked);
    const id = selected?.value as WallpaperId | undefined;
    if (!id || !WALLPAPERS[id]) return;
    const target = chooserMode;
    setSlot(target, id);
    closeChooser(true);
    announce(`${modeLabel(target)} Mode uses ${WALLPAPERS[id].name}`);
  });

  for (const element of qa<HTMLElement>("[data-chooser-cancel]", chooser)) {
    element.addEventListener("click", () => closeChooser(true));
  }

  for (const button of chooseButtons) {
    button.addEventListener("click", () => {
      openChooser(button.dataset.choose === "dark" ? "dark" : "light", button);
    });
  }

  for (const button of removeButtons) {
    button.addEventListener("click", () => {
      const target: Mode = button.dataset.remove === "dark" ? "dark" : "light";
      if (!slots[target]) return;
      setSlot(target, null);
      closeMenu(false);
      announce(`${modeLabel(target)} Mode image removed`);
      q<HTMLButtonElement>(`[data-choose="${target}"]`).focus({ preventScroll: true });
    });
  }

  // ----- Language -----

  const resolveLanguage = (value: string): Lang => {
    const tag =
      value === "system"
        ? (navigator.language || "en").slice(0, 2).toLowerCase()
        : value;
    const index = LANGS.indexOf(tag as (typeof LANGS)[number]);
    return (index < 0 ? 0 : index) as Lang;
  };

  const applyLanguage = (): void => {
    for (const element of qa<HTMLElement>("[data-i18n]")) {
      element.textContent = t(element.dataset.i18n ?? "");
    }
    for (const element of qa<HTMLElement>("[data-i18n-aria]")) {
      element.setAttribute("aria-label", t(element.dataset.i18nAria ?? ""));
    }
    if (languageSelect.options[0]) languageSelect.options[0].textContent = t("system");
    updateCardLabels("light");
    updateCardLabels("dark");
    menuLabel.textContent = t(mode === "light" ? "switchDark" : "switchLight");
    if (!chooser.hidden) {
      chooserTitle.textContent = t("chooseFor").replace("%@", modeTitle(chooserMode));
    }
    for (const element of [
      appWindow,
      statusMenu,
      chooser,
      q<HTMLElement>("[data-relaunch]"),
    ]) {
      element.setAttribute("lang", LANGS[lang]);
    }
  };

  languageSelect.addEventListener("change", () => {
    lang = resolveLanguage(languageSelect.value);
    applyLanguage();
    const option = languageSelect.selectedOptions[0]?.textContent ?? languageSelect.value;
    announce(`Language changed to ${option}`);
  });

  // ----- Clock -----

  const clock = q<HTMLElement>("[data-clock]");
  const now = new Date();
  const weekday = now.toLocaleDateString(undefined, { weekday: "short" });
  const month = now.toLocaleDateString(undefined, { month: "short" });
  const time = now.toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" });
  clock.textContent = `${weekday} ${now.getDate()} ${month} ${time}`;

  // ----- Lazy dark wallpaper and initial state -----

  if ("IntersectionObserver" in window) {
    const observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting)) {
          ensureDarkLoaded();
          observer.disconnect();
        }
      },
      { rootMargin: "300px" },
    );
    observer.observe(root);
  } else {
    ensureDarkLoaded();
  }

  syncPresent();
  applyLanguage();
  applyMode(mode, false);
}
