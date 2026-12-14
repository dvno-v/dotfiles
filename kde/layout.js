// Run with org.kde.PlasmaShell.evaluateScript from install.sh.
(function () {
    const desktop = desktopForScreen(0);
    if (!desktop) throw new Error("Cannot find the desktop on screen 0.");

    // knownWidgetTypes can miss freshly installed packages until Plasma restarts.
    function add(container, type, geometry) {
        const widget = geometry
            ? container.addWidget(type, geometry.x, geometry.y, geometry.width, geometry.height)
            : container.addWidget(type);
        if (!widget || widget.type !== type) throw new Error("Could not add widget: " + type);
        return widget;
    }

    function configure(widget, group, settings) {
        widget.currentConfigGroup = [group];
        Object.keys(settings).forEach(key => widget.writeConfig(key, settings[key]));
    }

    const oldPanels = panels();
    const created = [];

    function makePanel(location, height) {
        const panel = new Panel("org.kde.panel");
        created.push(panel);
        panel.screen = 0;
        panel.location = location;
        panel.height = height;
        panel.opacity = "translucent";
        return panel;
    }

    function addCard(type, y, height) {
        // Preserve the user's placement on subsequent installs.
        if (desktop.widgets().some(widget => widget.type === type)) return;
        created.push(add(desktop, type, { x: 32, y, width: 320, height }));
    }

    let bar, dock, launcher;
    try {
        bar = makePanel("top", 34);
        bar.lengthMode = "fill";
        bar.floating = false;
        bar.hiding = "none";

        launcher = add(bar, "org.kde.plasma.kickoff");
        configure(launcher, "General", {
            icon: "applications-all-symbolic",
            systemFavorites: "suspend,hibernate,reboot,shutdown",
            favoritesPortedToKAstats: true
        });
        add(bar, "local.gruvbox.workspaces");
        add(bar, "local.gruvbox.windowtitle");
        add(bar, "org.kde.plasma.panelspacer");
        const clock = add(bar, "org.kde.plasma.digitalclock");
        configure(clock, "Appearance", {
            autoFontAndSize: false,
            fontFamily: "JetBrainsMono Nerd Font",
            fontStyleName: "ExtraBold",
            fontWeight: 800,
            fontSize: 7,
            boldText: true,
            showDate: true,
            dateFormat: "custom",
            customDateFormat: "d MMM",
            dateDisplayFormat: 1,
            showSeconds: 1
        });
        add(bar, "org.kde.plasma.panelspacer");
        add(bar, "local.gruvbox.nowplaying");
        add(bar, "local.tokyonight.cat");
        const addIfKnown = type => {
            if (knownWidgetTypes.indexOf(type) >= 0) add(bar, type);
        };
        ["org.kde.plasma.keyboardlayout", "org.kde.plasma.networkmanagement"].forEach(addIfKnown);
        // Replaces the stock brightness applet; Night Light and keyboard light are in its popup.
        add(bar, "local.gruvbox.brightness");
        addIfKnown("org.kde.plasma.volume");
        if (typeof gruvboxDgpu !== "undefined" && gruvboxDgpu) add(bar, "local.gruvbox.dgpu");
        ["org.kde.plasma.battery", "org.kde.plasma.notifications"].forEach(addIfKnown);

        dock = makePanel("left", 44);
        dock.alignment = "center";
        dock.lengthMode = "fit";
        dock.floating = true;
        dock.floatingApplets = true;
        dock.hiding = "dodgewindows";
        const tasks = add(dock, "org.kde.plasma.icontasks");
        configure(tasks, "General", {
            launchers: ["preferred://browser", "preferred://filemanager", "applications:kitty.desktop"],
            fill: false,
            iconSpacing: 1,
            maxStripes: 1
        });
        add(dock, "local.gruvbox.dockstyle");
        [bar, dock].forEach(panel => panel.reloadConfig());

        addCard("local.gruvbox.desktopclock", 32, 240);
        addCard("local.gruvbox.sysmon", 288, 208);
    } catch (error) {
        // Remove only this attempt's new objects if a required widget is missing.
        created.reverse().forEach(item => item.remove());
        throw error;
    }

    oldPanels.forEach(panel => panel.remove());
    launcher.globalShortcut = "Alt+F1";
    print("Gruvbox Flat layout applied: top bar " + bar.id + ", dock " + dock.id);
})();
