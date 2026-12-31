pragma Singleton
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Effects
import QtCore
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.Pam
import Quickshell.Widgets
import M3Shapes
import "."

Scope {
    id: coreRoot

    readonly property alias theme: sTheme
    readonly property alias motion: sMotion
    readonly property alias styleTokens: sStyleTokens
    readonly property alias globalState: sGlobalState
    readonly property alias lockState: sLockState
    readonly property alias shellConfig: sShellConfig
    readonly property alias userConfig: sUserConfig
    readonly property alias compositorBackend: sCompositorBackend
    readonly property alias notificationService: sNotificationService
    readonly property alias lyricsService: sLyricsService
    readonly property alias cairoLyricsService: sCairoLyricsService
    readonly property alias greetingEngine: sGreetingEngine
    readonly property alias sysBackend: sSysBackend
    readonly property alias hudService: sHudService
    readonly property alias lockTransition: sLockTransition
    readonly property alias wifiController: sWifiController
    readonly property alias systemServices: sSystemServices
    readonly property alias fileShelf: sFileShelf
    readonly property alias monolinePaths: jsMonolinePaths.mod
    readonly property alias glyphMap: jsCairoHinglishMap.mod
    readonly property alias appSearch: jsApplicationSearch.mod
    readonly property alias btFmt: jsBluetoothFormatting.mod

    /* ── Obsidian-Style Lazy Heap Collector & Helpers ── */
    Timer {
        id: coreGcTimer
        interval: 1500
        onTriggered: { if (typeof gc === "function") gc() }
    }
    function scheduleGc() { coreGcTimer.restart() }

    QtObject {
        id: jsMonolinePaths
        readonly property var mod: (function() {
            var paths = {
                "wifi": "M5 12.55a11 11 0 0 1 14.08 0 M1.42 9a16 16 0 0 1 21.16 0 M8.53 16.11a6 6 0 0 1 6.95 0 M12 20h.01",
                "bluetooth": "m7 7 10 10-5 5V2l5 5L7 17",
                "volume": "M11 5L6 9H2v6h4l5 4V5z M19.07 4.93a10 10 0 0 1 0 14.14 M15.54 8.46a5 5 0 0 1 0 7.07",
                "sun": "M12 1v2 M12 21v2 M4.22 4.22l1.42 1.42 M18.36 18.36l1.42 1.42 M1 12h2 M21 12h2 M4.22 19.78l1.42-1.42 M18.36 5.64l1.42-1.42 M12 17a5 5 0 1 0 0-10 5 5 0 0 0 0 10z",
                "sliders": "M4 21v-7 M4 10V3 M12 21v-9 M12 8V3 M20 21v-5 M20 12V3 M1 14h6 M9 8h6 M17 16h6",
                "cpu": "M4 4h16v16H4z M9 9h6v6H9z M9 1v3 M15 1v3 M9 20v3 M15 20v3 M20 9h3 M20 14h3 M1 9h3 M1 14h3",
                "terminal": "m4 17 6-6-6-6 M12 19h8",
                "globe": "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20z M2 12h20 M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z",
                "compass": "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20z M16.24 7.76l-2.12 6.36-6.36 2.12 2.12-6.36 6.36-2.12z",
                "code": "m16 18 6-6-6-6 M8 6l-6 6 6 6",
                "folder": "M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z",
                "layout-grid": "M3 3h7v7H3z M14 3h7v7h-7z M14 14h7v7h-7z M3 14h7v7H3z",
                "moon": "M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z",
                "bell": "M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9 M13.73 21a2 2 0 0 1-3.46 0",
                "calendar": "M19 4H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2z M16 2v4 M8 2v4 M3 10h18",
                "clipboard": "M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2 M9 2h6a1 1 0 0 1 1 1v2a1 1 0 0 1-1 1H9a1 1 0 0 1-1-1V3a1 1 0 0 1 1-1z",
                "timer": "M10 2h4 M12 14l3-3 M12 6a8 8 0 1 0 8 8 8 8 0 0 0-8-8z",
                "command": "M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3z",
                "search": "M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16z M21 21l-4.35-4.35",
                "crop": "M6 2v14a2 2 0 0 0 2 2h14 M18 22V8a2 2 0 0 0-2-2H2",
                "file-text": "M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6 M16 13H8 M16 17H8 M10 9H8",
                "settings": "M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z",
                "sparkles": "m12 3-1.9 5.8a2 2 0 0 1-1.3 1.3L3 12l5.8 1.9a2 2 0 0 1 1.3 1.3L12 21l1.9-5.8a2 2 0 0 1 1.3-1.3L21 12l-5.8-1.9a2 2 0 0 1-1.3-1.3z",
                "activity": "M22 12h-4l-3 9L9 3l-3 9H2",
                "zap": "M13 2 3 14h9l-1 8 10-12h-9l1-8z",
                "clock": "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20z M12 6v6l4 2",
                "inbox": "M22 12h-6l-2 3h-4l-2-3H2 M5.45 5.11L2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z"
            };
            
            var aliases = {
                "network_wifi": "wifi",
                "wifi_off": "wifi",
                "volume_up": "volume",
                "volume_off": "volume",
                "light_mode": "sun",
                "brightness": "sun",
                "apps": "layout-grid",
                "grid": "layout-grid",
                "dashboard": "layout-grid",
                "notifications": "bell",
                "content_copy": "clipboard",
                "content_paste": "clipboard",
                "copy": "clipboard",
                "screenshot": "crop",
                "aperture": "crop",
                "description": "file-text",
                "notes": "file-text",
                "folder_open": "folder",
                "folder": "folder",
                "browser": "globe",
                "firefox": "globe",
                "language": "globe",
                "code": "code",
                "terminal": "terminal",
                "timer": "timer",
                "pomodoro": "timer",
                "settings": "settings",
                "wallpaper": "settings",
                "search": "search",
                "command": "command",
                "sliders": "sliders",
                "cpu": "cpu",
                "moon": "moon",
                "nightlight": "moon",
                "calendar_month": "calendar",
                "calendar": "calendar"
            };
            
            function getPath(name) {
                if (!name) return "";
                var key = String(name).toLowerCase().trim();
                if (aliases[key]) key = aliases[key];
                return paths[key] || "";
            }
            return { paths: paths, aliases: aliases, getPath: getPath };
        })()
    }
    QtObject {
        id: jsCairoHinglishMap
        readonly property var mod: (function() {
            // CairoHinglishMap.js: 16 Custom 3-Layer Kinetic Vector Assemblies & Multilingual Normalizer for Carbon // Cairo
            // Strictly 0% Unicode Emojis. Native 24x24 EvenOdd SVG Paths.
            function _createKineticGlyph(motifName, animType, haloPath, corePath, satPath) {
                var obj = {
                    motif: motifName,
                    animType: animType,
                    haloPath: haloPath,
                    corePath: corePath,
                    satPath: satPath,
                    length: motifName.length,
                    toString: function() { return this.motif; },
                    valueOf: function() { return this.motif; }
                };
                return obj;
            }
            
            var KINETIC_GLYPHS = {
                // 1. ISHQ_HEART — 3D Ribbon Heart + Heartbeat Thump + Orbiting Concave Star
                ISHQ_HEART: _createKineticGlyph(
                    "ISHQ_HEART",
                    "pulse",
                    "M12 22.4 C12 22.4 1.5 15.6 1.5 8.5 C1.5 4.6 4.5 1.8 8.2 1.8 C10.2 1.8 11.4 2.8 12 3.9 C12.6 2.8 13.8 1.8 15.8 1.8 C19.5 1.8 22.5 4.6 22.5 8.5 C22.5 15.6 12 22.4 12 22.4 Z",
                    "M12 20.8 C12 20.8 3.2 14.8 3.2 8.8 C3.2 5.5 5.6 3.2 8.5 3.2 C10.3 3.2 11.4 4.1 12 5.1 C12.6 4.1 13.7 3.2 15.5 3.2 C18.4 3.2 20.8 5.5 20.8 8.8 C20.8 14.8 12 20.8 12 20.8 Z M13.2 7.4 L9.4 12.4 L12.2 12.4 L10.8 16.5 L14.6 11.5 L11.8 11.5 Z",
                    "M19.5 1.0 Q19.5 4.0 22.5 4.0 Q19.5 4.0 19.5 7.0 Q19.5 4.0 16.5 4.0 Q19.5 4.0 19.5 1.0 Z"
                ),
            
                // 2. AAG_FIRE — Dual-Wave Streetwear Flame + Rising Ember Sparks
                AAG_FIRE: _createKineticGlyph(
                    "AAG_FIRE",
                    "sway",
                    "M11.5 0.8 C15.8 4.5 21.2 8.8 21.2 14.8 C21.2 19.8 17.0 23.2 12.0 23.2 C7.0 23.2 2.8 19.8 2.8 14.8 C2.8 10.5 5.5 7.0 7.5 5.2 C6.8 8.2 8.0 10.2 9.5 10.8 C8.2 6.8 9.5 3.2 11.5 0.8 Z",
                    "M12.8 2.0 C15.2 5.2 19.2 8.5 19.2 14.2 C19.2 18.6 15.8 22.0 11.8 22.0 C7.6 22.0 4.8 18.8 4.8 14.5 C4.8 11.4 6.5 8.6 8.0 7.2 C7.5 9.4 8.4 11.0 9.8 11.5 C9.0 7.8 10.6 4.2 12.8 2.0 Z M12.0 13.5 C10.4 15.0 9.5 16.6 10.0 18.4 C10.4 19.6 11.6 20.2 13.0 19.8 C14.4 19.2 15.0 17.5 14.0 15.6 C13.5 14.6 12.8 14.0 12.0 13.5 Z",
                    "M18.5 2.2 L20.0 4.2 L18.5 6.2 L17.0 4.2 Z M6.0 3.5 L7.2 5.0 L6.0 6.5 L4.8 5.0 Z"
                ),
            
                // 3. RAAT_MOON — Razor Crescent + Translucent Eclipse Disc + Orbiting Twinkle Star
                RAAT_MOON: _createKineticGlyph(
                    "RAAT_MOON",
                    "orbit",
                    "M12.0 2.2 A9.8 9.8 0 1 0 12.0 21.8 A9.8 9.8 0 1 0 12.0 2.2 Z",
                    "M15.0 2.2 C9.4 2.8 5.2 7.5 5.2 13.2 C5.2 17.2 7.4 20.8 10.8 22.4 C5.5 21.9 1.6 17.5 1.6 12.2 C1.6 6.4 6.4 1.8 12.2 1.8 C13.2 1.8 14.2 1.9 15.0 2.2 Z",
                    "M18.0 4.2 Q18.0 8.8 22.6 8.8 Q18.0 8.8 18.0 13.4 Q18.0 8.8 13.4 8.8 Q18.0 8.8 18.0 4.2 Z"
                ),
            
                // 4. NAINA_EYE — Curved Almond Lashes + Left/Right Scanning Iris & Glint
                NAINA_EYE: _createKineticGlyph(
                    "NAINA_EYE",
                    "scan",
                    "M0.8 12.0 C4.2 5.0 8.0 2.8 12.0 2.8 C16.0 2.8 19.8 5.0 23.2 12.0 C19.8 19.0 16.0 21.2 12.0 21.2 C8.0 21.2 4.2 19.0 0.8 12.0 Z",
                    "M1.5 12.0 C4.8 6.2 8.3 4.2 12.0 4.2 C15.7 4.2 19.2 6.2 22.5 12.0 C19.2 17.8 15.7 19.8 12.0 19.8 C8.3 19.8 4.8 17.8 1.5 12.0 Z M12.0 6.8 A5.2 5.2 0 1 0 12.0 17.2 A5.2 5.2 0 1 0 12.0 6.8 Z",
                    "M12.0 8.8 A3.2 3.2 0 1 0 12.0 15.2 A3.2 3.2 0 1 0 12.0 8.8 Z M13.5 9.2 A1.2 1.2 0 1 0 13.5 11.6 A1.2 1.2 0 1 0 13.5 9.2 Z"
                ),
            
                // 5. DHUN_VINYL — Spinning Grooved Vinyl Disc + Floating Beam Note
                DHUN_VINYL: _createKineticGlyph(
                    "DHUN_VINYL",
                    "float",
                    "M12.0 1.8 A10.2 10.2 0 1 0 12.0 22.2 A10.2 10.2 0 1 0 12.0 1.8 Z M12.0 5.0 A7.0 7.0 0 1 0 12.0 19.0 A7.0 7.0 0 1 0 12.0 5.0 Z",
                    "M9.2 17.8 A3.1 3.1 0 1 1 6.1 14.7 C6.8 14.7 7.4 14.9 7.8 15.2 L7.8 5.5 L20.0 3.0 L20.0 15.5 A3.1 3.1 0 1 1 16.9 12.4 C17.6 12.4 18.2 12.6 18.6 12.9 L18.6 7.0 L9.2 8.8 Z",
                    "M4.0 4.5 Q4.0 7.2 6.7 7.2 Q4.0 7.2 4.0 9.9 Q4.0 7.2 1.3 7.2 Q4.0 7.2 4.0 4.5 Z"
                ),
            
                // 6. JAAN_SPARKLE — 3-Piece Celestial Astro-Cluster
                JAAN_SPARKLE: _createKineticGlyph(
                    "JAAN_SPARKLE",
                    "orbit",
                    "M10.5 3.5 A7.0 7.0 0 1 0 10.5 17.5 A7.0 7.0 0 1 0 10.5 3.5 Z",
                    "M10.0 1.0 Q10.0 10.0 19.0 10.0 Q10.0 10.0 10.0 19.0 Q10.0 10.0 1.0 10.0 Q10.0 10.0 10.0 1.0 Z M10.0 7.8 A2.2 2.2 0 1 0 10.0 12.2 A2.2 2.2 0 1 0 10.0 7.8 Z",
                    "M18.5 13.0 Q18.5 18.0 23.5 18.0 Q18.5 18.0 18.5 23.0 Q18.5 18.0 13.5 18.0 Q18.5 18.0 18.5 13.0 Z M4.5 17.5 Q4.5 20.2 7.2 20.2 Q4.5 20.2 4.5 22.9 Q4.5 20.2 1.8 20.2 Q4.5 20.2 4.5 17.5 Z"
                ),
            
                // 7. BAARISH_DROP — Sculpted Glossy Raindrop + Expanding Water Ripple Ring
                BAARISH_DROP: _createKineticGlyph(
                    "BAARISH_DROP",
                    "float",
                    "M12.0 17.5 C17.5 17.5 22.0 19.0 22.0 20.8 C22.0 22.6 17.5 24.0 12.0 24.0 C6.5 24.0 2.0 22.6 2.0 20.8 C2.0 19.0 6.5 17.5 12.0 17.5 Z M12.0 19.0 C8.2 19.0 5.2 19.8 5.2 20.8 C5.2 21.8 8.2 22.6 12.0 22.6 C15.8 22.6 18.8 21.8 18.8 20.8 C18.8 19.8 15.8 19.0 12.0 19.0 Z",
                    "M12.0 1.5 C12.0 1.5 18.8 9.2 18.8 14.2 C18.8 18.0 15.8 21.0 12.0 21.0 C8.2 21.0 5.2 18.0 5.2 14.2 C5.2 9.2 12.0 1.5 12.0 1.5 Z",
                    "M9.2 11.2 C8.2 13.0 8.5 15.5 10.2 16.8 C10.8 17.3 11.6 16.8 11.2 16.0 C10.0 14.8 9.8 13.2 10.6 11.8 C11.0 11.0 9.8 10.4 9.2 11.2 Z M19.2 3.5 A1.5 1.5 0 1 0 19.2 6.5 A1.5 1.5 0 1 0 19.2 3.5 Z"
                ),
            
                // 8. GADDI_TURBO — Widebody Aero Coupe + Streaking Slipstream Lines
                GADDI_TURBO: _createKineticGlyph(
                    "GADDI_TURBO",
                    "scan",
                    "M1.0 3.2 L11.0 3.2 L10.2 4.8 L0.2 4.8 Z M13.5 1.8 L22.5 1.8 L21.8 3.4 L12.8 3.4 Z",
                    "M1.5 14.5 L4.8 7.2 C5.5 5.8 6.8 5.0 8.4 5.0 L15.6 5.0 C17.2 5.0 18.5 5.8 19.2 7.2 L22.5 14.5 L23.4 15.8 L22.8 20.2 L19.4 20.2 L19.4 18.2 L4.6 18.2 L4.6 20.2 L1.2 20.2 L0.6 15.8 Z M6.8 7.0 L5.0 11.2 L19.0 11.2 L17.2 7.0 Z",
                    "M3.0 13.4 L8.4 14.8 L7.9 16.4 L2.5 15.0 Z M21.0 13.4 L15.6 14.8 L16.1 16.4 L21.5 15.0 Z"
                ),
            
                // 9. TAJ_CROWN — Curved Royal Crown + Levitating Center Diamond & Pearls
                TAJ_CROWN: _createKineticGlyph(
                    "TAJ_CROWN",
                    "float",
                    "M3.5 20.5 L20.5 20.5 C21.2 20.5 21.8 21.1 21.8 21.8 C21.8 22.5 21.2 23.0 20.5 23.0 L3.5 23.0 C2.8 23.0 2.2 22.5 2.2 21.8 C2.2 21.1 2.8 20.5 3.5 20.5 Z",
                    "M2.5 18.2 L4.2 7.8 Q8.0 13.2 12.0 4.8 Q16.0 13.2 19.8 7.8 L21.5 18.2 C21.5 19.2 20.6 20.0 19.5 20.0 L4.5 20.0 C3.4 20.0 2.5 19.2 2.5 18.2 Z M12.0 11.5 L14.2 14.2 L12.0 16.8 L9.8 14.2 Z",
                    "M4.0 3.8 A1.5 1.5 0 1 0 4.0 6.8 A1.5 1.5 0 1 0 4.0 3.8 Z M12.0 0.8 L13.8 2.8 L12.0 4.8 L10.2 2.8 Z M20.0 3.8 A1.5 1.5 0 1 0 20.0 6.8 A1.5 1.5 0 1 0 20.0 3.8 Z"
                ),
            
                // 10. JAAM_ELIXIR — Tilted Crystal Coupe + Rising Champagne Fizz Bubbles
                JAAM_ELIXIR: _createKineticGlyph(
                    "JAAM_ELIXIR",
                    "float",
                    "M6.0 1.5 A9.0 9.0 0 0 1 21.0 8.5 L12.0 12.0 Z",
                    "M2.2 4.2 L21.8 4.2 L13.2 14.0 L13.2 19.8 L18.0 19.8 L17.4 22.0 L6.6 22.0 L6.0 19.8 L10.8 19.8 L10.8 14.0 Z M5.6 6.4 L9.8 11.2 L18.4 6.4 Z",
                    "M10.5 1.2 A1.3 1.3 0 1 0 10.5 3.8 A1.3 1.3 0 1 0 10.5 1.2 Z M14.5 2.0 A1.0 1.0 0 1 0 14.5 4.0 A1.0 1.0 0 1 0 14.5 2.0 Z M12.5 7.5 A1.1 1.1 0 1 0 12.5 9.7 A1.1 1.1 0 1 0 12.5 7.5 Z"
                ),
            
                // 11. NASHA_PORTAL — Counter-Rotating Sacred Star Rings + Levitating Core
                NASHA_PORTAL: _createKineticGlyph(
                    "NASHA_PORTAL",
                    "spin",
                    "M12 0.8 L15.2 8.8 L23.2 12.0 L15.2 15.2 L12 23.2 L8.8 15.2 L0.8 12.0 L8.8 8.8 Z",
                    "M12 2.5 L21.5 12.0 L12 21.5 L2.5 12.0 Z M12 5.8 L5.8 12.0 L12 18.2 L18.2 12.0 Z",
                    "M12 8.8 L15.2 12.0 L12 15.2 L8.8 12.0 Z"
                ),
            
                // 12. ASLA_RETICLE — Rotating Radar Ring + Recoil-Locking Tactical Crosshair
                ASLA_RETICLE: _createKineticGlyph(
                    "ASLA_RETICLE",
                    "pulse",
                    "M12 2.2 A9.8 9.8 0 1 0 12 21.8 A9.8 9.8 0 1 0 12 2.2 Z M12 4.2 A7.8 7.8 0 1 0 12 19.8 A7.8 7.8 0 1 0 12 4.2 Z",
                    "M11.0 0.8 L13.0 0.8 L13.0 6.2 L11.0 6.2 Z M11.0 17.8 L13.0 17.8 L13.0 23.2 L11.0 23.2 Z M0.8 11.0 L6.2 11.0 L6.2 13.0 L0.8 13.0 Z M17.8 11.0 L23.2 11.0 L23.2 13.0 L17.8 13.0 Z",
                    "M12 9.2 L14.8 12.0 L12 14.8 L9.2 12.0 Z"
                ),
            
                // 13. SHER_CREST — Cyber-Wolf/Lion Crest + Flaring Eyes & Floating Brow Shard
                SHER_CREST: _createKineticGlyph(
                    "SHER_CREST",
                    "pulse",
                    "M1.5 2.0 L12.0 7.5 L22.5 2.0 L20.5 16.5 L12.0 23.5 L3.5 16.5 Z",
                    "M2.8 3.2 L8.5 8.5 L12.0 5.2 L15.5 8.5 L21.2 3.2 L19.5 15.5 L12.0 22.5 L4.5 15.5 Z M9.8 17.2 L12.0 20.0 L14.2 17.2 Z",
                    "M6.2 10.8 L10.5 13.0 L8.0 15.0 Z M17.8 10.8 L13.5 13.0 L16.0 15.0 Z M12.0 0.8 L13.6 3.2 L12.0 4.8 L10.4 3.2 Z"
                ),
            
                // 14. WAQT_CHRONO — Curved Hourglass + Dripping Sand Stream
                WAQT_CHRONO: _createKineticGlyph(
                    "WAQT_CHRONO",
                    "float",
                    "M12 2.0 A10.0 10.0 0 1 0 12 22.0 A10.0 10.0 0 1 0 12 2.0 Z M12 3.5 A8.5 8.5 0 1 0 12 20.5 A8.5 8.5 0 1 0 12 3.5 Z",
                    "M4.2 2.0 L19.8 2.0 L19.8 4.2 L14.0 12.0 L19.8 19.8 L19.8 22.0 L4.2 22.0 L4.2 19.8 L10.0 12.0 L4.2 4.2 Z M7.2 4.4 L16.8 4.4 L12.0 10.6 Z",
                    "M12.0 12.8 L13.2 15.2 L10.8 15.2 Z M7.5 19.5 L16.5 19.5 L12.0 16.0 Z"
                ),
            
                // 15. BASS_WAVE — Harmonic Pumping Pill Spectrum Bars
                BASS_WAVE: _createKineticGlyph(
                    "BASS_WAVE",
                    "pulse",
                    "M1.5 10.5 L22.5 10.5 L22.5 13.5 L1.5 13.5 Z",
                    "M7.5 4.8 C8.3 4.8 9.0 5.5 9.0 6.3 L9.0 17.7 C9.0 18.5 8.3 19.2 7.5 19.2 C6.7 19.2 6.0 18.5 6.0 17.7 L6.0 6.3 C6.0 5.5 6.7 4.8 7.5 4.8 Z M16.5 4.8 C17.3 4.8 18.0 5.5 18.0 6.3 L18.0 17.7 C18.0 18.5 17.3 19.2 16.5 19.2 C15.7 19.2 15.0 18.5 15.0 17.7 L15.0 6.3 C15.0 5.5 15.7 4.8 16.5 4.8 Z",
                    "M3.0 8.5 C3.8 8.5 4.5 9.2 4.5 10.0 L4.5 14.0 C4.5 14.8 3.8 15.5 3.0 15.5 C2.2 15.5 1.5 14.8 1.5 14.0 L1.5 10.0 C1.5 9.2 2.2 8.5 3.0 8.5 Z M12.0 1.5 C12.8 1.5 13.5 2.2 13.5 3.0 L13.5 21.0 C13.5 21.8 12.8 22.5 12.0 22.5 C11.2 22.5 10.5 21.8 10.5 21.0 L10.5 3.0 C10.5 2.2 11.2 1.5 12.0 1.5 Z M21.0 8.5 C21.8 8.5 22.5 9.2 22.5 10.0 L22.5 14.0 C22.5 14.8 21.8 15.5 21.0 15.5 C20.2 15.5 19.5 14.8 19.5 14.0 L19.5 10.0 C19.5 9.2 20.2 8.5 21.0 8.5 Z"
                ),
            
                // 16. NOOR_COMET — Streaking Shooting Star + 3 Tapered Contrails
                NOOR_COMET: _createKineticGlyph(
                    "NOOR_COMET",
                    "orbit",
                    "M12.5 10.5 L2.2 20.8 L1.0 19.5 L11.2 9.2 Z M15.0 14.2 L6.8 22.4 L5.5 21.0 L13.8 12.8 Z M9.2 7.2 L1.0 15.4 L2.2 16.8 L10.5 8.5 Z",
                    "M17.5 1.5 Q17.5 7.5 23.5 7.5 Q17.5 7.5 17.5 13.5 Q17.5 7.5 11.5 7.5 Q17.5 7.5 17.5 1.5 Z",
                    "M17.5 5.2 A2.3 2.3 0 1 0 17.5 9.8 A2.3 2.3 0 1 0 17.5 5.2 Z M5.5 3.5 A1.4 1.4 0 1 0 5.5 6.3 A1.4 1.4 0 1 0 5.5 3.5 Z"
                )
            };
            
            // Comprehensive Backward-Compatible Map (Supporting both UPPERCASE and lowercase keys)
            var GLYPH_OBJECTS = {};
            for (var key in KINETIC_GLYPHS) {
                GLYPH_OBJECTS[key] = KINETIC_GLYPHS[key];
                GLYPH_OBJECTS[key.toLowerCase()] = KINETIC_GLYPHS[key];
            }
            
            // Map legacy / rhythm fallback motifs seamlessly into the 16 kinetic assemblies
            GLYPH_OBJECTS["dhun_play"] = KINETIC_GLYPHS.DHUN_VINYL;
            GLYPH_OBJECTS["dhun_music"] = KINETIC_GLYPHS.DHUN_VINYL;
            GLYPH_OBJECTS["gaddi_car"] = KINETIC_GLYPHS.GADDI_TURBO;
            GLYPH_OBJECTS["jaam_chalice"] = KINETIC_GLYPHS.JAAM_ELIXIR;
            GLYPH_OBJECTS["nasha_vortex"] = KINETIC_GLYPHS.NASHA_PORTAL;
            GLYPH_OBJECTS["bijli_bolt"] = KINETIC_GLYPHS.ASLA_RETICLE;
            GLYPH_OBJECTS["sona_diamond"] = KINETIC_GLYPHS.NOOR_COMET;
            GLYPH_OBJECTS["waqt_time"] = KINETIC_GLYPHS.WAQT_CHRONO;
            GLYPH_OBJECTS["dard_broken"] = KINETIC_GLYPHS.ISHQ_HEART;
            GLYPH_OBJECTS["tanha_solo"] = KINETIC_GLYPHS.RAAT_MOON;
            GLYPH_OBJECTS["khwab_cloud"] = KINETIC_GLYPHS.NOOR_COMET;
            GLYPH_OBJECTS["kismat_dice"] = KINETIC_GLYPHS.ASLA_RETICLE;
            GLYPH_OBJECTS["rhythm_accent"] = KINETIC_GLYPHS.JAAN_SPARKLE;
            
            for (var alias in GLYPH_OBJECTS) {
                KINETIC_GLYPHS[alias] = GLYPH_OBJECTS[alias];
            }
            
            // Flat path map for single-string backwards compatibility
            var GLYPH_PATHS = {};
            for (var pKey in GLYPH_OBJECTS) {
                GLYPH_PATHS[pKey] = GLYPH_OBJECTS[pKey].corePath;
            }
            
            function getGlyphObject(motif) {
                if (!motif) return null;
                var mUpper = String(motif).toUpperCase();
                var mLower = String(motif).toLowerCase();
                if (KINETIC_GLYPHS[motif]) return KINETIC_GLYPHS[motif];
                if (KINETIC_GLYPHS[mUpper]) return KINETIC_GLYPHS[mUpper];
                if (KINETIC_GLYPHS[mLower]) return KINETIC_GLYPHS[mLower];
                if (GLYPH_OBJECTS[motif]) return GLYPH_OBJECTS[motif];
                if (GLYPH_OBJECTS[mUpper]) return GLYPH_OBJECTS[mUpper];
                if (GLYPH_OBJECTS[mLower]) return GLYPH_OBJECTS[mLower];
                return null;
            }
            
            var RAW_BUCKETS = {
                // 1. ISHQ_HEART
                "ISHQ_HEART": [
                    "love", "loving", "lover", "heart", "hearts", "heartbeat",
                    "dil", "dila", "dilda", "pyar", "pyaar", "ishq", "ishqe", "mohabbat",
                    "chahat", "dhadkan", "dilbar", "diljaniya", "premi", "aashiq", "ashiq", "dilbaro",
                    "broken", "break", "hurt", "pain", "bleed", "bleeding", "scar", "scars", "shame", "lie", "lies", "fake",
                    "dard", "zakham", "tuta", "toota", "bewafa", "dhoka", "judai",
                    "lagdi", "lagge", "lagda", "jachdi", "jachda", "pasand", "tere", "tenu", "tainu",
                    "दिल", "प्यार", "इश्क़", "मोहब्बत", "धड़कन", "चाहत", "दर्द", "ज़ख़्म", "जुदाई", "टूटा", "बेवफ़ा",
                    "ਲੱਗਦੀ", "ਜਚਦੀ", "ਪਸੰਦ", "ਤੈਨੂੰ", "ਲੱਗਦਾ", "ਜਚਦਾ"
                ],
            
                // 2. AAG_FIRE
                "AAG_FIRE": [
                    "fire", "burn", "burning", "flame", "flames", "smoke", "heat", "hot", "lit", "ashes", "spark", "sparks",
                    "aag", "ag", "jal", "jalna", "jale", "dhuan", "dhua", "shola", "angaare", "garmi", "bhula",
                    "आग", "धुआँ", "शोला", "गर्मी", "अंगारे"
                ],
            
                // 3. RAAT_MOON
                "RAAT_MOON": [
                    "night", "nights", "tonight", "midnight", "moon", "moonlight", "dark", "darkest", "darkness", "shadow", "shadows",
                    "alone", "lonely", "stranger", "tanha", "akela", "akele", "khud", "ajnabi",
                    "raat", "rat", "raataan", "ratan", "raatein", "chand", "chaand", "chandni", "andhera",
                    "shaam", "sham", "savera",
                    "रात", "चाँद", "चाँदनी", "अंधेरा", "शाम", "तन्हा", "अकेला", "अजनबी"
                ],
            
                // 4. NAINA_EYE
                "NAINA_EYE": [
                    "eye", "eyes", "look", "looking", "see", "stare", "gaze", "mirror", "mirrors", "vision", "deed", "sight",
                    "naina", "nain", "naino", "akh", "akhiyan", "aankh", "aankhein", "ankhen",
                    "nazar", "nazrein", "kajal", "surma", "palak", "palkein", "deeda", "dida", "deedar",
                    "नैना", "आँख", "आँखें", "नज़र", "काजल", "दीदार"
                ],
            
                // 5. DHUN_VINYL
                "DHUN_VINYL": [
                    "music", "song", "songs", "beat", "beats", "sound", "sing", "singing", "voice", "dance", "dancing", "move",
                    "start", "play", "vinyl", "record", "track", "melody", "tune", "audio", "mic", "microphone",
                    "dhun", "geet", "gaana", "gana", "aawaz", "awaz", "sur", "saaz", "raag", "sangeet", "dhol",
                    "ताल", "धुन", "गीत", "आवाज़", "संगीत", "राग"
                ],
            
                // 6. JAAN_SPARKLE
                "JAAN_SPARKLE": [
                    "baby", "babe", "darling", "shawty", "honey", "angel", "beautiful", "stunning", "gorgeous", "pretty", "crush",
                    "jaan", "jan", "jaanu", "janu", "jana", "piya", "mahiya", "heeriye", "hiriye",
                    "sohniye", "sohna", "sajna", "sajan", "sanam", "mehboob", "habibi", "kudi", "kudiye", "billo", "raani", "soniyo",
                    "suit", "patola", "punjaban", "punjabi", "jatti", "jattiye", "mutiyar", "sohni", "nakhra", "nakhre", "taur", "shaukeen",
                    "हसीन", "जान", "पिया", "सजना", "सनम", "हीरिये", "कुड़ी", "सोहणी", "रक़म", "सूट", "पटोला",
                    "ਰਕਮ", "ਸੂਟ", "ਪਟੋਲਾ", "ਪੰਜਾਬਣ", "ਜੱਟੀ", "ਕੁੜੀ", "ਮੁਟਿਆਰ", "ਸੋਹਣੀ", "ਨਖ਼ਰਾ"
                ],
            
                // 7. BAARISH_DROP
                "BAARISH_DROP": [
                    "rain", "raining", "cry", "crying", "tear", "tears", "water", "ocean", "sea", "drown", "pour", "drip", "drops",
                    "baarish", "barish", "barsaat", "barsat", "saawan", "sawan", "boondein", "bheega", "bhiga",
                    "aansu", "ansu", "samandar", "dariya", "paani", "pani",
                    "बारिश", "आँसू", "सावन", "समंदर", "दरिया", "पानी"
                ],
            
                // 8. GADDI_TURBO
                "GADDI_TURBO": [
                    "car", "cars", "drive", "driving", "ride", "riding", "road", "highway", "speed", "fast", "whip", "turbo",
                    "motor", "wheels", "drift", "racer", "track", "lane",
                    "gaddi", "gaddiyan", "rasta", "raaste", "safar", "rah", "raah", "manzil", "musafir",
                    "सफ़र", "रास्ता", "गाड़ी", "मंज़िल", "मुसाफ़िर"
                ],
            
                // 9. TAJ_CROWN
                "TAJ_CROWN": [
                    "king", "queen", "crown", "royal", "throne", "boss", "legend", "lord", "empire", "rule", "ruler",
                    "taj", "badshah", "rani", "shah", "sultan", "gabru", "jatt", "sardar", "nawab", "hukam", "raaj",
                    "sareyan", "saareyan", "sab", "top", "sira", "sirra", "att", "end", "ghaint", "munda",
                    "राज", "ताज", "बादशाह", "रानी", "सरदार", "हुक्म",
                    "ਸਿਰਾ", "ਅੱਤ", "ਘੈਂਟ", "ਮੁੰਡਾ", "ਜੱਟ", "ਸਰਦਾਰ"
                ],
            
                // 10. JAAM_ELIXIR
                "JAAM_ELIXIR": [
                    "drink", "drinking", "sip", "cup", "glass", "wine", "liquor", "bottle", "poison", "taste", "cheers", "toast",
                    "potion", "cocktail", "bar", "beer", "whiskey", "champagne", "vodka", "rum", "tequila", "shots",
                    "sharab", "sharaab", "jaam", "jam", "maikhana", "daaru", "daru", "peg", "zahar", "zeher", "paimana",
                    "शराब", "जाम", "ज़हर", "पैमाना", "दारू"
                ],
            
                // 11. NASHA_PORTAL
                "NASHA_PORTAL": [
                    "nasha", "nashe", "madhoshi", "madhosh", "khumar", "fitoor", "fitur", "junoon", "junun",
                    "pagal", "deewana", "diwana", "dizzy", "trance", "crazy", "lose", "lost", "mind", "vibe", "vibes",
                    "portal", "dimension", "magic", "spell", "trip", "tripping", "illusion", "high",
                    "नशा", "नशे", "मदहोशी", "फ़ितूर", "जुनून", "दीवाना", "पागल"
                ],
            
                // 12. ASLA_RETICLE
                "ASLA_RETICLE": [
                    "gun", "guns", "shooter", "aim", "crosshair", "bullet", "shot", "target", "trigger", "weapon", "reticle",
                    "lock", "locked", "ammo", "pistol", "rifle", "shoot", "chance", "chances", "luck", "lucky", "dice", "roll", "bet", "gamble", "game", "risk",
                    "asla", "bandook", "goli", "nishana", "shikaar", "kismat", "taqdeer", "naseeb", "bazi", "baazi", "khel",
                    "शिकार", "निशाना", "बंदूक", "गोली", "असली", "क़िस्मत", "नसीब", "बाज़ी"
                ],
            
                // 13. SHER_CREST
                "SHER_CREST": [
                    "lion", "tiger", "wolf", "beast", "predator", "warrior", "brave", "fierce", "roar", "courage", "danger", "dangerous", "wild",
                    "sher", "babbar", "cheetah", "shikari", "jigar", "daleer", "soorma", "anakh",
                    "शेर", "बब्बर", "शिकारी", "दिलेर", "सूरमा"
                ],
            
                // 14. WAQT_CHRONO
                "WAQT_CHRONO": [
                    "time", "wait", "waiting", "waitin", "forever", "always", "never", "clock", "hour", "hours", "moment", "moments",
                    "past", "future", "chrono", "hourglass", "delay", "ticking",
                    "waqt", "lamha", "lamhe", "pal", "sadiyan", "intezaar", "intezar", "hamesha", "zamaana", "zamana",
                    "वक़्त", "लम्हा", "पल", "इंतज़ार", "हमेशा", "ज़माना"
                ],
            
                // 15. BASS_WAVE
                "BASS_WAVE": [
                    "bass", "808", "sub", "drop", "tempo", "groove", "kick", "frequency", "wave", "waves", "rhythm",
                    "speaker", "speakers", "loud", "heavy", "boom", "bounce",
                    "dhak", "thumka", "dhol", "tabla", "beatdrop",
                    "karda", "kardi", "karde", "nach", "nachdi", "bhangra", "beat", "club", "party",
                    "थाप", "धड़क", "ढोल", "धमाका",
                    "ਕਰਦਾ", "ਕਰਦੀ", "ਨੱਚ", "ਭੰਗੜਾ"
                ],
            
                // 16. NOOR_COMET
                "NOOR_COMET": [
                    "star", "stars", "shooting", "comet", "diamond", "diamonds", "shine", "shining", "gold", "golden",
                    "glow", "glowing", "beam", "light", "ray", "rays", "bright", "flash", "sparkle", "riches", "wealth", "finesse",
                    "money", "cash", "rich", "miracle", "priceless", "treasure", "sky", "skies", "cloud", "clouds", "heaven", "fly", "flying",
                    "noor", "nur", "chamak", "roshni", "sitara", "taare", "tare", "heera", "hira", "sona", "sone", "daulat", "paisa",
                    "khwab", "khwaab", "sapna", "sapne", "aasman", "asman", "badal", "baadal", "hawa", "hawaein", "parinde",
                    "चमक", "रौशनी", "सितारा", "नूर", "हीरा", "सोना", "दौलत", "ख़्वाब", "सपना", "सपने", "आसमान", "बादल", "हवा"
                ]
            };
            
            // Build inverted fast lookup map
            var KEYWORD_MAP = {};
            
            function initMap() {
                for (var motif in RAW_BUCKETS) {
                    var words = RAW_BUCKETS[motif];
                    var glyphObj = KINETIC_GLYPHS[motif];
                    for (var i = 0; i < words.length; i++) {
                        var raw = words[i].trim().toLowerCase();
                        if (raw.length > 0) {
                            KEYWORD_MAP[raw] = glyphObj;
                        }
                    }
                }
            }
            initMap();
            
            /**
             * 1. Convert to lowercase & strip punctuation
             */
            function normalizeLyricToken(rawWord) {
                if (!rawWord) return "";
                var s = String(rawWord).toLowerCase().trim();
                s = s.replace(/[.,!?;:'"()\[\]\-\/\`~@#$%^&*+=<>_{}]/g, "");
                return s;
            }
            
            /**
             * 2. Hinglish Stretched-Vowel Stemmer
             */
            function stemHinglish(token) {
                if (!token || token.length < 3) return token;
                var s = token;
                s = s.replace(/(.)\1{2,}/g, "$1");
                s = s.replace(/aa+/g, "a");
                s = s.replace(/ee+/g, "i");
                s = s.replace(/oo+/g, "u");
                return s;
            }
            
            /**
             * 3. Strip common plural/oblique Hinglish suffixes
             */
            function stripHinglishSuffix(token) {
                if (!token || token.length <= 3) return token;
                var s = token;
                if (s.endsWith("iyaan") && s.length > 5) return s.slice(0, -5);
                if (s.endsWith("iyan") && s.length > 4) return s.slice(0, -4);
                if (s.endsWith("eyan") && s.length > 4) return s.slice(0, -4);
                if (s.endsWith("aan") && s.length > 3) return s.slice(0, -3);
                if (s.endsWith("ein") && s.length > 3) return s.slice(0, -3);
                if (s.endsWith("on") && s.length > 3) return s.slice(0, -2);
                if (s.endsWith("an") && s.length > 3) return s.slice(0, -2);
                return s;
            }
            
            var STOP_WORDS = {
                "he": true, "she": true, "was": true, "is": true, "do": true,
                "what": true, "you": true, "you've": true, "youve": true, "been": true,
                "too": true, "out": true, "in": true, "on": true, "to": true,
                "the": true, "a": true, "an": true, "and": true, "or": true,
                "but": true, "it": true, "for": true, "of": true, "te": true,
                "ne": true, "ko": true, "se": true, "hai": true,
                "सी": true, "है": true, "ने": true
            };
            
            function isStopWord(word) {
                if (!word) return true;
                var norm = normalizeLyricToken(word);
                if (!norm) return true;
                return !!STOP_WORDS[norm];
            }
            
            /**
             * Lookup glyph by word:
             * Direct -> Stemmed -> Suffix-stripped
             * Returns the multi-layer kinetic object (or null if unmapped / stop word).
             */
            function lookupGlyphSingle(rawWord) {
                if (!rawWord) return null;
                var norm = normalizeLyricToken(rawWord);
                if (!norm || STOP_WORDS[norm]) return null;
            
                if (KEYWORD_MAP[norm]) return KEYWORD_MAP[norm];
            
                var stemmed = stemHinglish(norm);
                if (STOP_WORDS[stemmed]) return null;
                if (KEYWORD_MAP[stemmed]) return KEYWORD_MAP[stemmed];
            
                var suffStripped = stripHinglishSuffix(stemmed);
                if (STOP_WORDS[suffStripped]) return null;
                if (KEYWORD_MAP[suffStripped]) return KEYWORD_MAP[suffStripped];
            
                var directSuff = stripHinglishSuffix(norm);
                if (STOP_WORDS[directSuff]) return null;
                if (KEYWORD_MAP[directSuff]) return KEYWORD_MAP[directSuff];
            
                return null;
            }
            
            function lookupGlyph(rawWord) {
                if (!rawWord) return null;
                var trimmed = String(rawWord).trim();
                if (/\s+/.test(trimmed)) {
                    var parts = trimmed.split(/\s+/);
                    for (var i = 0; i < parts.length; i++) {
                        var g = lookupGlyphSingle(parts[i]);
                        if (g) return g;
                    }
                    return null;
                }
                return lookupGlyphSingle(trimmed);
            }
            return { KINETIC_GLYPHS: KINETIC_GLYPHS, GLYPH_OBJECTS: GLYPH_OBJECTS, GLYPH_PATHS: GLYPH_PATHS, RAW_BUCKETS: RAW_BUCKETS, KEYWORD_MAP: KEYWORD_MAP, STOP_WORDS: STOP_WORDS, getGlyphObject: getGlyphObject, initMap: initMap, normalizeLyricToken: normalizeLyricToken, stemHinglish: stemHinglish, stripHinglishSuffix: stripHinglishSuffix, isStopWord: isStopWord, lookupGlyphSingle: lookupGlyphSingle, lookupGlyph: lookupGlyph };
        })()
    }
    QtObject {
        id: jsApplicationSearch
        readonly property var mod: (function() {
            function normalize(value) {
                let normalized = String(value || "").toLocaleLowerCase();
                if (normalized.normalize)
                    normalized = normalized.normalize("NFKD").replace(/[\u0300-\u036f]/g, "");
                return normalized.replace(/[_./\\:;,+()[\]{}-]+/g, " ")
                    .replace(/\s+/g, " ")
                    .trim();
            }
            
            function queryTokens(query) {
                const normalized = normalize(query);
                return normalized === "" ? [] : normalized.split(" ");
            }
            
            function isBoundary(text, index) {
                return index === 0 || text.charAt(index - 1) === " ";
            }
            
            function textMatchScore(token, text) {
                if (token === "" || text === "")
                    return -1;
            
                if (text === token)
                    return 2000;
                if (text.indexOf(token) === 0)
                    return 1650 - Math.min(120, text.length - token.length);
            
                let position = text.indexOf(token, 1);
                let boundaryPosition = -1;
                while (position >= 0) {
                    if (isBoundary(text, position)) {
                        boundaryPosition = position;
                        break;
                    }
                    position = text.indexOf(token, position + 1);
                }
                if (boundaryPosition >= 0)
                    return 1450 - Math.min(160, boundaryPosition * 3);
            
                const substringPosition = text.indexOf(token);
                if (substringPosition >= 0)
                    return 1180 - Math.min(240, substringPosition * 4);
            
                // Ordered fuzzy match. Consecutive characters and word initials receive
                // bonuses, while long gaps and a late first match are penalized.
                let searchFrom = 0;
                let previousPosition = -1;
                let score = 620;
                for (let index = 0; index < token.length; ++index) {
                    const matchPosition = text.indexOf(token.charAt(index), searchFrom);
                    if (matchPosition < 0)
                        return -1;
            
                    if (index === 0)
                        score -= Math.min(180, matchPosition * 6);
                    if (isBoundary(text, matchPosition))
                        score += 55;
                    if (previousPosition >= 0) {
                        const gap = matchPosition - previousPosition - 1;
                        if (gap === 0)
                            score += 42;
                        else
                            score -= Math.min(120, gap * 8);
                    }
            
                    previousPosition = matchPosition;
                    searchFrom = matchPosition + 1;
                }
            
                score -= Math.min(100, text.length - token.length);
                return Math.max(1, score);
            }
            
            function applicationFields(entry) {
                return [
                    { text: normalize(entry.name), weight: 620 },
                    { text: normalize(entry.genericName), weight: 300 },
                    { text: normalize(entry.keywords ? entry.keywords.join(" ") : ""), weight: 260 },
                    { text: normalize(entry.id), weight: 180 },
                    { text: normalize(entry.startupClass), weight: 160 },
                    { text: normalize(entry.comment), weight: 100 },
                    { text: normalize(entry.categories ? entry.categories.join(" ") : ""), weight: 80 }
                ];
            }
            
            function applicationScore(entry, query) {
                if (!entry)
                    return -1;
            
                const tokens = queryTokens(query);
                if (tokens.length === 0)
                    return 0;
            
                const fields = applicationFields(entry);
                let total = 0;
                for (let tokenIndex = 0; tokenIndex < tokens.length; ++tokenIndex) {
                    let bestTokenScore = -1;
                    for (let fieldIndex = 0; fieldIndex < fields.length; ++fieldIndex) {
                        const matchScore = textMatchScore(tokens[tokenIndex], fields[fieldIndex].text);
                        if (matchScore >= 0)
                            bestTokenScore = Math.max(bestTokenScore, matchScore + fields[fieldIndex].weight);
                    }
                    if (bestTokenScore < 0)
                        return -1;
                    total += bestTokenScore;
                }
            
                // Prefer an uninterrupted whole-query match when token scores tie.
                const wholeQueryScore = textMatchScore(normalize(query), fields[0].text);
                if (wholeQueryScore >= 0)
                    total += Math.round(wholeQueryScore * 0.35);
                return total;
            }
            return { normalize: normalize, queryTokens: queryTokens, isBoundary: isBoundary, textMatchScore: textMatchScore, applicationFields: applicationFields, applicationScore: applicationScore };
        })()
    }
    QtObject {
        id: jsBluetoothFormatting
        readonly property var mod: (function() {
            function cleanText(value) {
                return String(value === undefined || value === null ? "" : value).trim();
            }
            
            function normalizedAddress(value) {
                return cleanText(value).toUpperCase().replace(/[-_]/g, ":");
            }
            
            function isAddressLike(value, address) {
                const text = cleanText(value);
                if (text.length === 0)
                    return false;
            
                if (/^[0-9A-F]{2}([:_-][0-9A-F]{2}){5}$/i.test(text))
                    return true;
            
                const normalizedDeviceAddress = normalizedAddress(address);
                return normalizedDeviceAddress.length > 0
                    && normalizedAddress(text) === normalizedDeviceAddress;
            }
            
            function isUsefulName(value, address) {
                const text = cleanText(value);
                if (text.length === 0 || isAddressLike(text, address))
                    return false;
            
                const normalized = text.toLocaleLowerCase();
                return normalized !== "unknown"
                    && normalized !== "unknown device"
                    && normalized !== "bluetooth device"
                    && normalized !== "n/a";
            }
            
            function friendlyName(alias, advertisedName, address) {
                // BlueZ Alias is the user-facing name and may contain a user rename. The
                // advertised Name is only the fallback, and can be an address placeholder.
                if (isUsefulName(alias, address))
                    return cleanText(alias);
                if (isUsefulName(advertisedName, address))
                    return cleanText(advertisedName);
                return "";
            }
            
            function typeLabel(icon) {
                switch (cleanText(icon).toLocaleLowerCase()) {
                case "audio-headphones":
                    return "Headphones";
                case "audio-headset":
                    return "Headset";
                case "audio-card":
                case "audio-speakers":
                    return "Audio device";
                case "input-keyboard":
                    return "Keyboard";
                case "input-mouse":
                    return "Mouse";
                case "input-gaming":
                    return "Game controller";
                case "phone":
                case "smartphone":
                    return "Phone";
                case "computer":
                    return "Computer";
                case "camera-photo":
                    return "Camera";
                case "printer":
                    return "Printer";
                default:
                    return "Unknown device";
                }
            }
            
            function displayName(alias, advertisedName, address, icon) {
                const name = friendlyName(alias, advertisedName, address);
                return name.length > 0 ? name : typeLabel(icon);
            }
            
            function addressLabel(address) {
                return normalizedAddress(address);
            }
            return { cleanText: cleanText, normalizedAddress: normalizedAddress, isAddressLike: isAddressLike, isUsefulName: isUsefulName, friendlyName: friendlyName, typeLabel: typeLabel, displayName: displayName, addressLabel: addressLabel };
        })()
    }

    // --- Singletons/Theme.qml ---
    /**
     * Carbon Theme Engine — Powered by Caelestia's Material Design 3 (M3) System.
     *
     * Reads dynamic color tokens directly from Caelestia (~/.local/state/caelestia/scheme.json)
     * and falls back to ~/.config/hypr/theme.json.
     * Updates live across all components in real time without restarting Quickshell.
     */
    Scope {
        id: sTheme

        readonly property string home: Quickshell.env("HOME") || "/home/" + (Quickshell.env("USER") || "user")
        readonly property string configDir: Quickshell.env("CARBON_CONFIG_DIR") || (sTheme.home + "/.config/carbon")
        readonly property string caelestiaSchemePath: sTheme.home + "/.local/state/caelestia/scheme.json"
        readonly property string fallbackThemePath: sTheme.configDir + "/theme.json"
        readonly property string barPosPath: sTheme.configDir + "/carbon-bar-position.json"

        property real shellOpacity: 0.85

        /* ── Connectivity Orbit Picker Tokens ── */
        readonly property int wifiOrbitBase: 118
        readonly property int wifiOrbitFactor: 52
        readonly property int guideRingInner: 70
        readonly property int guideRingOuter: 105
        readonly property int btInnerRadius: 66
        readonly property int btOuterRadius: 112
        readonly property int connectivityScanInterval: 8000
        readonly property bool reducedMotion: false
        readonly property bool bluetoothHeadsetDefaultAudio: false

        /* ── Caelestia Material 3 Expressive Animation Tokens ── */
        readonly property var animCurves: ({
            expressiveFastSpatial: [0.42, 1.67, 0.21, 0.9, 1.0, 1.0],
            expressiveDefaultSpatial: [0.38, 1.21, 0.22, 1.0, 1.0, 1.0],
            expressiveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1.0, 1.0],
            expressiveFastEffects: [0.31, 0.94, 0.34, 1.0, 1.0, 1.0],
            expressiveDefaultEffects: [0.34, 0.8, 0.34, 1.0, 1.0, 1.0],
            standardAccel: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0],
            emphasizedDecel: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
        })
        readonly property var animDurations: ({
            openPopup: 380,
            closePopup: 200,
            fastSpatial: 350,
            defaultSpatial: 500,
            slowSpatial: 650,
            fastEffects: 150,
            defaultEffects: 200
        })

        FileView {
            id: barPosFile
            path: sTheme.barPosPath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: {
                reload()
                sTheme.reloadShellOpacity()
            }
            onLoaded: sTheme.reloadShellOpacity()
        }

        function reloadShellOpacity() {
            try {
                var txt = barPosFile.text().trim()
                if (txt.length > 0) {
                    var d = JSON.parse(txt)
                    if (d.shellOpacity !== undefined) {
                        sTheme.shellOpacity = Math.max(0.10, Math.min(1.0, parseFloat(d.shellOpacity) || 0.85))
                    }
                    if (d.scale !== undefined) {
                        var s = Math.max(0.75, Math.min(1.50, parseFloat(d.scale) || 1.0))
                        sTheme.shellScale = s
                        sTheme.fontScale = s
                    }
                }
            } catch (e) {}
            sTheme.reload()
        }

        FileView {
            id: caelestiaFile
            path: sTheme.caelestiaSchemePath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: sTheme.reload()
            onLoaded: sTheme.reload()
        }

        FileView {
            id: fallbackFile
            path: sTheme.fallbackThemePath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: sTheme.reload()
            onLoaded: sTheme.reload()
        }

        FileView {
            id: hyprFallbackFile
            path: sTheme.home + "/.config/hypr/theme.json"
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: sTheme.reload()
            onLoaded: sTheme.reload()
        }

        property var palette: ({})
        property string schemeName: "caelestia"

        /* Helper to normalize color hex codes (with leading '#') */
        function col(val, fallback) {
            if (!val || val === undefined) return fallback
            var s = String(val).trim()
            if (s.length === 0) return fallback
            if (s.startsWith("#")) return s
            return "#" + s
        }

        function lum(c) {
            if (!c) return 0
            try {
                var qc = Qt.color(c)
                return 0.299 * qc.r + 0.587 * qc.g + 0.114 * qc.b
            } catch (e) {
                return 0
            }
        }

        property string _lastLoadedThemeText: ""
        property bool _reloading: false

        Process {
            id: themeReaderProcess
            command: ["cat", sTheme.caelestiaSchemePath]
            running: false
            stdout: StdioCollector {
                id: themeStdio
                waitForEnd: true
            }
            onExited: function(code) {
                sTheme._reloading = false
                if (code === 0 && themeStdio.text && themeStdio.text.trim().length > 0) {
                    sTheme.applyThemeJsonText(themeStdio.text.trim(), true)
                } else if (!fallbackReaderProcess.running) {
                    fallbackReaderProcess.running = true
                }
            }
        }

        Process {
            id: fallbackReaderProcess
            command: ["cat", sTheme.fallbackThemePath]
            running: false
            stdout: StdioCollector {
                id: fallbackStdio
                waitForEnd: true
            }
            onExited: function(code) {
                sTheme._reloading = false
                if (code === 0 && fallbackStdio.text && fallbackStdio.text.trim().length > 0) {
                    sTheme.applyThemeJsonText(fallbackStdio.text.trim(), true)
                }
            }
        }

        function reload(force) {
            if (themeReaderProcess.running || fallbackReaderProcess.running) return
            themeReaderProcess.running = true
        }

        function applyThemeJsonText(txt, force) {
            if (!txt || txt.length === 0) return
            if (!force && txt === sTheme._lastLoadedThemeText) return

            try {
                var parsed = JSON.parse(txt)
                if (parsed && parsed.colours) {
                    /* Loaded from Caelestia scheme.json */
                    var c = parsed.colours
                    sTheme.schemeName = parsed.name || "caelestia"
                    sTheme.palette = c
                    sTheme.isDark = (parsed.mode !== "light")

                    /* Material 3 Surface & Color Tokens */
                    sTheme.m3background = col(c.background, "#0e0e12")
                    sTheme.m3onBackground = col(c.onBackground, "#e6e4f0")
                    sTheme.m3surface = col(c.surface, "#0e0e12")
                    sTheme.m3surfaceDim = col(c.surfaceDim, "#0e0e12")
                    sTheme.m3surfaceBright = col(c.surfaceBright, "#2b2b34")
                    sTheme.m3surfaceContainerLowest = col(c.surfaceContainerLowest, "#000000")
                    sTheme.m3surfaceContainerLow = col(c.surfaceContainerLow, "#131318")
                    sTheme.m3surfaceContainer = col(c.surfaceContainer, "#191920")
                    sTheme.m3surfaceContainerHigh = col(c.surfaceContainerHigh, "#1f1f26")
                    sTheme.m3surfaceContainerHighest = col(c.surfaceContainerHighest, "#24252e")

                    sTheme.m3onSurface = col(c.onSurface, "#e6e4f0")
                    sTheme.m3surfaceVariant = col(c.surfaceVariant, "#24252e")
                    sTheme.m3onSurfaceVariant = col(c.onSurfaceVariant, "#abaab5")
                    sTheme.m3outline = col(c.outline, "#75747f")
                    sTheme.m3outlineVariant = col(c.outlineVariant, "#474750")

                    sTheme.m3primary = col(c.primary, "#c0c4ee")
                    sTheme.m3primaryDim = col(c.primaryDim, "#b2b6e0")
                    sTheme.m3onPrimary = col(c.onPrimary, "#393e61")
                    sTheme.m3primaryContainer = col(c.primaryContainer, "#4b5074")
                    sTheme.m3onPrimaryContainer = col(c.onPrimaryContainer, "#e0e1ff")

                    sTheme.m3secondary = col(c.secondary, "#c4c5dd")
                    sTheme.m3onSecondary = col(c.onSecondary, "#3d3f52")
                    sTheme.m3secondaryContainer = col(c.secondaryContainer, "#383a4d")
                    sTheme.m3onSecondaryContainer = col(c.onSecondaryContainer, "#bdbdd5")

                    sTheme.m3tertiary = col(c.tertiary, "#fbe3ff")
                    sTheme.m3onTertiary = col(c.onTertiary, "#684d73")
                    sTheme.m3tertiaryContainer = col(c.tertiaryContainer, "#f5d1ff")
                    sTheme.m3onTertiaryContainer = col(c.onTertiaryContainer, "#60446a")

                    sTheme.m3error = col(c.error, "#f97386")
                    sTheme.m3onError = col(c.onError, "#490013")
                    sTheme.m3errorContainer = col(c.errorContainer, "#871c34")

                    sTheme.m3success = col(c.success, "#B5CCBA")
                    sTheme.m3onSuccess = col(c.onSuccess, "#213528")
                    sTheme.m3successContainer = col(c.successContainer, "#374B3E")

                    /* Map to Carbon Theme variables with Caelestia's subtle alpha layering */
                    if (sTheme.isDark) {
                        sTheme.bg = Qt.rgba(sTheme.m3surfaceContainer.r, sTheme.m3surfaceContainer.g, sTheme.m3surfaceContainer.b, sTheme.shellOpacity)
                        sTheme.bgAlt = Qt.rgba(sTheme.m3surfaceContainerHigh.r, sTheme.m3surfaceContainerHigh.g, sTheme.m3surfaceContainerHigh.b, 0.75)
                        sTheme.bgHover = Qt.rgba(sTheme.m3surfaceContainerHighest.r, sTheme.m3surfaceContainerHighest.g, sTheme.m3surfaceContainerHighest.b, 0.90)
                        sTheme.bgActive = Qt.rgba(sTheme.m3primaryContainer.r, sTheme.m3primaryContainer.g, sTheme.m3primaryContainer.b, 0.85)

                        sTheme.fg = sTheme.m3onSurface
                        var dimCand = sTheme.m3onSurfaceVariant
                        if (sTheme.isDark && lum(dimCand) < 0.45) {
                            dimCand = Qt.rgba(sTheme.m3onSurface.r, sTheme.m3onSurface.g, sTheme.m3onSurface.b, 0.68)
                        }
                        sTheme.fgDim = dimCand
                        sTheme.fgFaint = Qt.rgba(sTheme.m3outline.r, sTheme.m3outline.g, sTheme.m3outline.b, 0.70)

                        sTheme.accent = sTheme.m3primary
                        var litCand = c.accentLit ? col(c.accentLit, "#eedbc9") : (
                            (lum(sTheme.m3primaryContainer) > 0.5) ? sTheme.m3primaryContainer :
                            (lum(sTheme.m3onPrimaryContainer) > 0.5) ? sTheme.m3onPrimaryContainer :
                            (lum(sTheme.m3primary) > 0.5) ? sTheme.m3primary : Qt.lighter(sTheme.m3primary, 1.25)
                        )
                        sTheme.accentLit = litCand
                        sTheme.accentFg = sTheme.m3onPrimary
                        sTheme.accentContrast = sTheme.m3onPrimary
                        sTheme.outline = Qt.rgba(sTheme.m3outlineVariant.r, sTheme.m3outlineVariant.g, sTheme.m3outlineVariant.b, 0.40)
                    } else {
                        /* Crisp, luminous porcelain light mode */
                        sTheme.bg = Qt.rgba(sTheme.m3surfaceContainerLowest.r, sTheme.m3surfaceContainerLowest.g, sTheme.m3surfaceContainerLowest.b, sTheme.shellOpacity)
                        sTheme.bgAlt = Qt.rgba(sTheme.m3surfaceContainerLow.r, sTheme.m3surfaceContainerLow.g, sTheme.m3surfaceContainerLow.b, 0.90)
                        sTheme.bgHover = Qt.rgba(sTheme.m3surfaceContainer.r, sTheme.m3surfaceContainer.g, sTheme.m3surfaceContainer.b, 0.95)
                        sTheme.bgActive = Qt.rgba(sTheme.m3primaryContainer.r, sTheme.m3primaryContainer.g, sTheme.m3primaryContainer.b, 0.90)

                        sTheme.fg = sTheme.m3onSurface
                        sTheme.fgDim = sTheme.m3onSurfaceVariant
                        sTheme.fgFaint = Qt.rgba(sTheme.m3onSurfaceVariant.r, sTheme.m3onSurfaceVariant.g, sTheme.m3onSurfaceVariant.b, 0.85)

                        sTheme.accent = sTheme.m3primary
                        sTheme.accentLit = sTheme.m3primaryContainer
                        sTheme.accentFg = sTheme.m3onPrimary
                        sTheme.accentContrast = sTheme.m3onPrimary
                        sTheme.outline = Qt.rgba(0, 0, 0, 0.12)
                    }

                    sTheme.ok = sTheme.m3success
                    sTheme.warn = sTheme.m3tertiary
                    sTheme.err = sTheme.m3error

                    sTheme._lastLoadedThemeText = txt
                    console.log("[Theme] Applied Caelestia Scheme:", sTheme.schemeName, "Mode:", parsed.mode || (sTheme.isDark ? "dark" : "light"), "Primary:", sTheme.accent)
                    return
                }

                /* Fallback to ~/.config/carbon/theme.json */
                if (parsed && (parsed.bg || parsed.accent)) {
                    var p = parsed
                    sTheme.palette = p
                    if (p.mode !== undefined) {
                        sTheme.isDark = (p.mode !== "light")
                    } else if (p.isDark !== undefined) {
                        sTheme.isDark = p.isDark
                    }
                    if (p.bg) {
                        var rawBg = Qt.color(p.bg)
                        sTheme.bg = Qt.rgba(rawBg.r, rawBg.g, rawBg.b, sTheme.shellOpacity)
                        sTheme.m3background = p.bg
                        sTheme.m3surface = p.bg
                        sTheme.m3surfaceDim = p.bg
                        sTheme.m3surfaceContainer = p.bg
                        sTheme.m3surfaceContainerLow = p.bg
                    }
                    if (p.bgAlt) {
                        sTheme.bgAlt = p.bgAlt
                        sTheme.m3surfaceBright = p.bgAlt
                        sTheme.m3surfaceVariant = p.bgAlt
                        sTheme.m3surfaceContainerHigh = p.bgAlt
                    }
                    if (p.bgHover) {
                        sTheme.bgHover = p.bgHover
                        sTheme.m3surfaceContainerHighest = p.bgHover
                    }
                    if (p.bgActive) {
                        sTheme.bgActive = p.bgActive
                    }
                    if (p.fg) {
                        sTheme.fg = p.fg
                        sTheme.m3onBackground = p.fg
                        sTheme.m3onSurface = p.fg
                    }
                    if (p.fgDim) {
                        sTheme.fgDim = p.fgDim
                        sTheme.m3onSurfaceVariant = p.fgDim
                    }
                    if (p.fgFaint) {
                        sTheme.fgFaint = p.fgFaint
                    }
                    if (p.accent) {
                        sTheme.accent = p.accent
                        sTheme.m3primary = p.accent
                        sTheme.m3primaryDim = p.accent
                    }
                    if (p.accentLit) {
                        sTheme.accentLit = p.accentLit
                        sTheme.m3primaryContainer = p.accentLit
                        sTheme.m3onPrimaryContainer = p.accentLit
                    }
                    if (p.onAccent || p.accentFg) {
                        sTheme.accentFg = p.accentFg || p.onAccent
                        sTheme.accentContrast = sTheme.accentFg
                        sTheme.m3onPrimary = sTheme.accentFg
                    }
                    if (p.tertiary) {
                        sTheme.m3tertiary = p.tertiary
                        sTheme.m3secondary = p.tertiary
                    }
                    if (p.outline) {
                        sTheme.outline = p.outline
                        sTheme.m3outline = p.outline
                        sTheme.m3outlineVariant = p.outline
                    }
                    if (p.ok) {
                        sTheme.ok = p.ok
                        sTheme.m3success = p.ok
                    }
                    if (p.warn) {
                        sTheme.warn = p.warn
                        sTheme.m3tertiary = p.warn
                    }
                    if (p.err) {
                        sTheme.err = p.err
                        sTheme.m3error = p.err
                    }
                    sTheme._lastLoadedThemeText = txt
                    console.log("[Theme] Applied theme.json. Accent:", sTheme.accent, "isDark:", sTheme.isDark)
                }
            } catch (e) {
                console.log("[Theme] Apply error: " + e)
            }
        }

        Component.onCompleted: {
            var txt = caelestiaFile.text().trim()
            if (txt.length > 0) {
                applyThemeJsonText(txt, true)
            }
            reload(true)
        }

        /* ── Standard Carbon Tokens ───────────────────────────────────────── */
        property color bg:             "#E6191920"
        property color bgAlt:          "#BF1F1F26"
        property color bgHover:        "#E624252E"
        property color bgActive:       "#D94B5074"
        property color fg:             "#E6E4F0"
        property color fgDim:          "#ABAAB5"
        property color fgFaint:        "#75747F"
        property color accent:         "#C0C4EE"
        property color accentLit:      "#E0E1FF"
        property color accentFg:       "#393E61"
        property color accentContrast: "#393E61"
        property color outline:        "#40474750"
        property color ok:             "#B5CCBA"
        property color warn:           "#FBE3FF"
        property color err:            "#F97386"
        property bool isDark:          true
        property bool dnd:             false
        property string distroIcon:             "󰣇"
        property string workspaceActiveGlyph:   "◆"
        property string workspaceInactiveGlyph: "◇"

        /* ── Caelestia Material 3 Palette Tokens ─────────────────────────── */
        readonly property color surface:         sTheme.m3surface
        readonly property color primary:         sTheme.m3primary
        readonly property color secondary:       sTheme.m3secondary
        readonly property color tertiary:        sTheme.m3tertiary
        readonly property color error:           sTheme.m3error
        property color m3background:             "#0E0E12"
        property color m3onBackground:           "#E6E4F0"
        property color m3surface:                "#0E0E12"
        property color m3surfaceDim:             "#0E0E12"
        property color m3surfaceBright:          "#2B2B34"
        property color m3surfaceContainerLowest: "#000000"
        property color m3surfaceContainerLow:    "#131318"
        property color m3surfaceContainer:       "#191920"
        property color m3surfaceContainerHigh:   "#1F1F26"
        property color m3surfaceContainerHighest:"#24252E"
        property color m3onSurface:              "#E6E4F0"
        property color m3surfaceVariant:         "#24252E"
        property color m3onSurfaceVariant:       "#ABAAB5"
        property color m3outline:                "#75747F"
        property color m3outlineVariant:         "#474750"
        property color m3primary:                "#C0C4EE"
        property color m3primaryDim:             "#B2B6E0"
        property color m3onPrimary:              "#393E61"
        property color m3primaryContainer:       "#4B5074"
        property color m3onPrimaryContainer:     "#E0E1FF"
        property color m3secondary:              "#C4C5DD"
        property color m3onSecondary:            "#3D3F52"
        property color m3secondaryContainer:     "#383A4D"
        property color m3onSecondaryContainer:   "#BDBDD5"
        property color m3tertiary:               "#FBE3FF"
        property color m3onTertiary:             "#684D73"
        property color m3tertiaryContainer:      "#F5D1FF"
        property color m3onTertiaryContainer:    "#60446A"
        property color m3error:                  "#F97386"
        property color m3onError:                "#490013"
        property color m3errorContainer:         "#871C34"
        property color m3success:                "#B5CCBA"
        property color m3onSuccess:              "#213528"
        property color m3successContainer:       "#374B3E"

        /* ── Caelestia Design Tokens ──────────────────────────────────────── */
        readonly property QtObject tokens: QtObject {
            readonly property QtObject rounding: QtObject {
                readonly property real extraSmall: 4
                readonly property real small: 8
                readonly property real medium: 12
                readonly property real large: 16
                readonly property real largeIncreased: 20
                readonly property real extraLarge: 28
                readonly property real full: 999
            }
            readonly property QtObject spacing: QtObject {
                readonly property real extraSmall: 4
                readonly property real small: 8
                readonly property real medium: 12
                readonly property real large: 16
                readonly property real largeIncreased: 20
                readonly property real extraLarge: 28
            }
            readonly property QtObject padding: QtObject {
                readonly property real extraSmall: 4
                readonly property real small: 8
                readonly property real medium: 12
                readonly property real large: 16
                readonly property real largeIncreased: 20
                readonly property real extraLarge: 28
            }
            readonly property QtObject anim: QtObject {
                readonly property int fast: 150
                readonly property int normal: 240
                readonly property int slow: 380
            }
        }

        /* Bar geometry */
        readonly property real barWidth: Math.round(56 * shellScale)
        readonly property real radius: Math.round(18 * shellScale)
        readonly property real iconSize: Math.round(22 * shellScale)
        readonly property real moduleMargin: Math.round(5 * shellScale)

        /* Typography */
        readonly property string font: "Plus Jakarta Sans"
        readonly property string fontFamily: "Plus Jakarta Sans"
        readonly property string fontMono: "JetBrainsMono Nerd Font"

        /* ── Global Font & Shell Scale ──────────────────────────────────── */
        property real fontScale: 1.0
        property real shellScale: 1.0
        function fontPx(base) { return Math.round(base * fontScale) }
        function px(base) { return Math.round(base * shellScale) }
        readonly property string fontIcon: "Material Symbols Rounded"

        /* ── Material Design 3 Motion System ───────────────────────────── */
        readonly property int motionDurationShort1: 50
        readonly property int motionDurationShort2: 100
        readonly property int motionDurationShort3: 150
        readonly property int motionDurationShort4: 200

        readonly property int motionDurationMedium1: 250
        readonly property int motionDurationMedium2: 300
        readonly property int motionDurationMedium3: 350
        readonly property int motionDurationMedium4: 400

        readonly property int motionDurationLong1: 450
        readonly property int motionDurationLong2: 500
        readonly property int motionDurationLong3: 550
        readonly property int motionDurationLong4: 600

        readonly property int easingEmphasized: Easing.OutBack
        readonly property int easingEmphasizedDecelerate: Easing.OutCubic
        readonly property int easingEmphasizedAccelerate: Easing.InCubic
        readonly property int easingStandard: Easing.InOutQuad
        readonly property int easingStandardDecelerate: Easing.OutQuad
        readonly property int easingStandardAccelerate: Easing.InQuad

        /* ── Material Design 3 Shape System ────────────────────────────── */
        readonly property real shapeCornerNone: 0
        readonly property real shapeCornerExtraSmall: 4
        readonly property real shapeCornerSmall: 8
        readonly property real shapeCornerMedium: 12
        readonly property real shapeCornerLarge: 16
        readonly property real shapeCornerExtraLarge: 28
        readonly property real shapeCornerFull: 999
    }
    // --- Singletons/Motion.qml ---
    /**
     * Carbon motion tokens: durations and easing curves shared by the bar modules.
     * Dynamically reacts to ~/.config/hypr/carbon-motion.json (reduceMotion, durations, bounce).
     */
    Scope {
        id: sMotion

        property bool reduceMotion: false
        property int movementDuration: 400
        property int fadeDuration: 200
        property int hoverResponse: 150
        property int bounce: 40

        readonly property int fast: sMotion.reduceMotion ? 0 : Math.max(20, Math.round(sMotion.fadeDuration * 0.6))
        readonly property int normal: sMotion.reduceMotion ? 0 : Math.max(40, sMotion.fadeDuration)
        readonly property int slow: sMotion.reduceMotion ? 0 : Math.max(60, sMotion.movementDuration)

        readonly property var easeStandard: Easing.OutCubic
        readonly property var easeOut: Easing.OutQuart

        FileView {
            id: motionFile
            path: (Quickshell.env("HOME") || "") + "/.config/hypr/carbon-motion.json"
            watchChanges: true
            blockLoading: true
            printErrors: false
            onLoaded: sMotion.reload()
            onFileChanged: sMotion.reload()
        }

        function reload() {
            try {
                var txt = motionFile.text().trim()
                if (txt.length > 0) {
                    var d = JSON.parse(txt)
                    if (d.reduceMotion !== undefined) sMotion.reduceMotion = !!d.reduceMotion
                    if (d.movementDuration !== undefined) sMotion.movementDuration = parseInt(d.movementDuration) || 400
                    if (d.fadeDuration !== undefined) sMotion.fadeDuration = parseInt(d.fadeDuration) || 200
                    if (d.hoverResponse !== undefined) sMotion.hoverResponse = parseInt(d.hoverResponse) || 150
                    if (d.bounce !== undefined) sMotion.bounce = parseInt(d.bounce) || 40
                }
            } catch (e) {}
        }
    }
    // --- Singletons/StyleTokens.qml ---
    Scope {
        id: sStyleTokens

        readonly property color transparent: "transparent"
        readonly property color white: "#ffffff"
        readonly property color black: "#000000"
        readonly property color clearBlack: Qt.rgba(0, 0, 0, 0.4)

        // Status / Alert colors
        readonly property color error: (typeof sTheme !== "undefined" && sTheme.m3error) ? sTheme.m3error : "#f87171"
        readonly property color danger: (typeof sTheme !== "undefined" && sTheme.m3error) ? sTheme.m3error : "#f87171"
        readonly property color warning: "#f59e0b"
        readonly property color success: (typeof sTheme !== "undefined" && sTheme.m3success) ? sTheme.m3success : "#4ade80"

        // Theme Accents
        readonly property color accent: sTheme.accent
        readonly property color accentPressed: Qt.darker(sTheme.accent, 1.2)
        readonly property color accentSoft: Qt.rgba(sTheme.accent.r, sTheme.accent.g, sTheme.accent.b, 0.85)
        readonly property color surfaceBorder: sTheme.isDark ? "#26ffffff" : "#22000000"
        readonly property color surfaceHighlight: sTheme.isDark ? "#0cffffff" : "#18ffffff"
        readonly property color cardFillActive: sTheme.isDark ? "#26272b" : "#dde1ea"

        // Text hierarchy with solid contrast across dark/light themes
        readonly property color textPrimary: sTheme.fg
        readonly property color textPrimaryBright: sTheme.fg
        readonly property color textSecondary: (typeof sTheme !== "undefined" && sTheme.fgDim) ? sTheme.fgDim : Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.85)
        readonly property color textMuted: (typeof sTheme !== "undefined" && sTheme.fgDim) ? sTheme.fgDim : Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.75)
        readonly property color textDim: (typeof sTheme !== "undefined" && sTheme.fgDim) ? sTheme.fgDim : Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.72)
        readonly property color textSubtle: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.65)
        readonly property color textDisabled: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.45)
        readonly property color textTertiary: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.65)
        readonly property color textSoft: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.85)

        // Switch and Interactive controls
        readonly property color switchOff: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.30)
        readonly property color disabledControl: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.35)
        readonly property color secondaryButton: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.12)
        readonly property color secondaryButtonHover: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.22)
        readonly property color module: Qt.rgba(sTheme.bg.r, sTheme.bg.g, sTheme.bg.b, 0.9)
        readonly property color moduleHover: Qt.rgba(sTheme.accent.r, sTheme.accent.g, sTheme.accent.b, 0.15)
        readonly property color prompt: Qt.rgba(sTheme.bg.r, sTheme.bg.g, sTheme.bg.b, 0.95)
        readonly property color input: Qt.rgba(sTheme.bgAlt.r, sTheme.bgAlt.g, sTheme.bgAlt.b, 0.8)
        readonly property color inputBorder: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.20)

        readonly property int radiusPanel: 28
        readonly property int radiusModule: 20
        readonly property int durationFast: 180
        readonly property int durationStandard: 240
        readonly property int durationNormal: 300
        readonly property int durationSlow: 500

        readonly property color workspaceActiveBorder: sTheme.accent
        readonly property color workspaceCellBorder: Qt.rgba(sTheme.outline.r, sTheme.outline.g, sTheme.outline.b, 0.3)
        readonly property color workspaceOverlay: Qt.rgba(0, 0, 0, 0.5)
        readonly property color workspaceCell: Qt.rgba(sTheme.bg.r, sTheme.bg.g, sTheme.bg.b, 0.6)
        readonly property color overviewCard: Qt.rgba(sTheme.bg.r, sTheme.bg.g, sTheme.bg.b, 0.8)
        readonly property color overviewBorder: sTheme.outline
        readonly property color overviewInnerBorder: Qt.rgba(sTheme.outline.r, sTheme.outline.g, sTheme.outline.b, 0.15)

        readonly property color panel: Qt.rgba(sTheme.bg.r, sTheme.bg.g, sTheme.bg.b, 0.95)
        readonly property color track: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.15)
        readonly property color cardFillHover: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.08)
        readonly property color buttonFill: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.06)
        readonly property color buttonFillHover: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.12)
        readonly property color buttonFillPressed: Qt.rgba(sTheme.fg.r, sTheme.fg.g, sTheme.fg.b, 0.18)
    }
    // --- Singletons/GlobalState.qml ---
    Scope {
        id: sGlobalState
        property bool isFocusActive: false

        // Notification State
        property var notificationsList: []
        property bool doNotDisturb: false

        // Spatial Canvas / Command Center State
        property bool isCommandCenterOpen: false
    }
    // --- Singletons/LockState.qml ---
    /**
     * LockState.qml
     *
     * Singleton managing screen lock state and Carbon // Verci Mode toggle.
     * Reads verciModeEnabled from ~/.config/hypr/carbon-lockscreen.json and ~/.config/carbon/carbon-lockscreen.json
     */
    Scope {
        id: sLockState

        property bool isLocked: false
        property bool cairoModeEnabled: false
        property alias verciModeEnabled: sLockState.cairoModeEnabled
        property bool cairoRomanizeLyrics: false

        readonly property string home: Quickshell.env("HOME") || ""
        readonly property string configPath: sLockState.home + "/.config/hypr/carbon-lockscreen.json"
        readonly property string carbonConfigPath: (Quickshell.env("CARBON_CONFIG_DIR") || (sLockState.home + "/.config/carbon")) + "/carbon-lockscreen.json"

        FileView {
            id: cfgFile
            path: sLockState.configPath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: {
                cfgFile.reload()
                sLockState.reloadConfig()
            }
            onLoaded: sLockState.reloadConfig()
        }

        FileView {
            id: cfgCarbonFile
            path: sLockState.carbonConfigPath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: {
                cfgCarbonFile.reload()
                sLockState.reloadConfig()
            }
            onLoaded: sLockState.reloadConfig()
        }




        function parseConfig(txt) {
            if (!txt || txt.length === 0) return null
            try {
                return JSON.parse(txt)
            } catch (e) {}
            return null
        }

        function reloadConfig() {
            try {
                var cfgCarbon = parseConfig(cfgCarbonFile.text().trim())
                var cfgHypr = parseConfig(cfgFile.text().trim())
                var cfg = cfgCarbon || cfgHypr
                if (cfg) {
                    var cairoVal = undefined
                    if (cfg.cairoModeEnabled !== undefined) {
                        cairoVal = Boolean(cfg.cairoModeEnabled)
                    } else if (cfg.verciModeEnabled !== undefined) {
                        cairoVal = Boolean(cfg.verciModeEnabled)
                    }
                    if (cairoVal !== undefined && sLockState.cairoModeEnabled !== cairoVal) {
                        sLockState.cairoModeEnabled = cairoVal
                        console.log("[LockState] cairoModeEnabled updated to:", sLockState.cairoModeEnabled)
                    }

                    if (cfg.cairoRomanizeLyrics !== undefined) {
                        var romVal = Boolean(cfg.cairoRomanizeLyrics)
                        if (sLockState.cairoRomanizeLyrics !== romVal) {
                            sLockState.cairoRomanizeLyrics = romVal
                            console.log("[LockState] cairoRomanizeLyrics updated to:", sLockState.cairoRomanizeLyrics)
                        }
                    }
                }
            } catch (e) {
                console.log("[LockState] Error reading config:", e)
            }
        }

        signal requestUnlock()

        Timer {
            id: fallbackUnlockTimer
            interval: 650
            repeat: false
            onTriggered: {
                if (sLockState.isLocked) {
                    sLockState.finishUnlock()
                }
            }
        }

        function lock() {
            sLockState.isLocked = true
            console.log("[LockState] Cairo lock activated (RAM lazy-load start)")
        }

        function unlock() {
            if (!sLockState.isLocked) return
            sLockState.requestUnlock()
            fallbackUnlockTimer.restart()
        }

        function finishUnlock() {
            fallbackUnlockTimer.stop()
            sLockState.isLocked = false
            console.log("[LockState] Cairo unlocked -> Loader destroyed (0 MB RAM)")
        }

        Component.onCompleted: {
            cfgFile.reload()
            cfgCarbonFile.reload()
            sLockState.reloadConfig()
        }
    }
    // --- Singletons/ShellConfig.qml ---
    /**
     * ShellConfig.qml
     * Global configuration proxy for Carbon Shell.
     */
    Scope {
        id: sShellConfig
        readonly property bool cairoModeEnabled: sLockState.cairoModeEnabled
        readonly property bool verciModeEnabled: sLockState.verciModeEnabled
    }

    // --- Pure QML FileShelf Model (Tide Island 1.0.54 compatible) ---
    Scope {
        id: sFileShelf

        readonly property int count: shelfListModel.count
        property ListModel itemsModel: ListModel { id: shelfListModel }
        readonly property string shelfPath: (Quickshell.env("HOME") || "") + "/.config/tide-island/fileshelf.json"
        property bool _hydrated: false

        FileView {
            id: shelfFileView
            path: sFileShelf.shelfPath
            preload: true
            atomicWrites: true
            printErrors: false
            onLoaded: {
                if (!sFileShelf._hydrated)
                    sFileShelf._loadFromDisk();
            }
        }

        function _loadFromDisk() {
            sFileShelf._hydrated = true;
            try {
                const raw = (shelfFileView.text() || "").trim();
                if (!raw) return;
                const arr = JSON.parse(raw);
                if (!Array.isArray(arr)) return;
                shelfListModel.clear();
                for (let i = 0; i < arr.length; i++) {
                    const it = arr[i];
                    if (it && it.filePath)
                        shelfListModel.append(sFileShelf._buildEntry(String(it.uri || ("file://" + it.filePath)), String(it.filePath), Boolean(it.directory)));
                }
            } catch (e) {}
        }

        function _saveToDisk() {
            const out = [];
            for (let i = 0; i < shelfListModel.count; i++) {
                const e = shelfListModel.get(i);
                out.push({ uri: e.uri, filePath: e.filePath, directory: e.directory });
            }
            try {
                shelfFileView.setText(JSON.stringify(out, null, 2));
            } catch (e) {}
        }

        function _shortName(name) {
            if (!name || name.length <= 22) return name || "";
            return name.slice(0, 13) + "…" + name.slice(name.length - 8);
        }

        function _guessIcon(filePath, isDir) {
            if (isDir) return { icon: "inode-directory", fb: "folder", src: "" };
            const lower = filePath.toLowerCase();
            if (/\.(png|jpe?g|webp|gif|svg|bmp)$/.test(lower))
                return { icon: "image-x-generic", fb: "image-x-generic", src: "file://" + encodeURI(filePath) };
            if (/\.pdf$/.test(lower))
                return { icon: "application-pdf", fb: "application-pdf", src: "" };
            if (/\.(zip|tar|gz|xz|zst|7z|rar)$/.test(lower))
                return { icon: "package-x-generic", fb: "package-x-generic", src: "" };
            if (/\.(mp3|flac|wav|ogg|m4a|opus)$/.test(lower))
                return { icon: "audio-x-generic", fb: "audio-x-generic", src: "" };
            if (/\.(mp4|mkv|webm|mov|avi)$/.test(lower))
                return { icon: "video-x-generic", fb: "video-x-generic", src: "" };
            if (/\.(py|js|ts|qml|cpp|c|h|hpp|rs|sh|lua|json|yaml|yml)$/.test(lower))
                return { icon: "text-x-script", fb: "text-x-script", src: "" };
            return { icon: "text-x-generic", fb: "text-x-generic", src: "" };
        }

        function _buildEntry(uriStr, pathStr, isDir) {
            let cleanPath = String(pathStr || "");
            if (cleanPath.endsWith("/") && cleanPath.length > 1) {
                cleanPath = cleanPath.slice(0, -1);
                isDir = true;
            }
            const slash = cleanPath.lastIndexOf("/");
            const name = slash >= 0 ? cleanPath.slice(slash + 1) : cleanPath;
            const dotIdx = name.lastIndexOf(".");
            if (!isDir && dotIdx <= 0) isDir = false;
            const info = sFileShelf._guessIcon(cleanPath, Boolean(isDir));
            return {
                uri: uriStr || ("file://" + cleanPath),
                filePath: cleanPath,
                fileName: name,
                displayName: sFileShelf._shortName(name),
                iconName: info.icon,
                fallbackIconName: info.fb,
                iconSource: info.src,
                directory: Boolean(isDir),
                exists: true
            };
        }

        function _addSingle(rawItem) {
            if (!rawItem) return false;
            let s = String(rawItem).trim();
            if (!s || s === "copy" || s === "cut" || s.startsWith("#")) return false;
            let uriStr = s;
            let pathStr = s;
            if (s.startsWith("file://")) {
                try { pathStr = decodeURIComponent(s.slice(7)); } catch (e) { pathStr = s.slice(7); }
            } else if (s.startsWith("/")) {
                uriStr = "file://" + encodeURI(s);
            } else {
                return false;
            }
            for (let i = 0; i < shelfListModel.count; i++) {
                if (shelfListModel.get(i).filePath === pathStr)
                    return false;
            }
            shelfListModel.append(sFileShelf._buildEntry(uriStr, pathStr, false));
            return true;
        }

        function addUrls(urls) {
            if (!urls) return 0;
            let added = 0;
            const len = urls.length !== undefined ? urls.length : 0;
            for (let i = 0; i < len; i++) {
                if (_addSingle(urls[i])) added++;
            }
            if (added > 0) {
                sFileShelf._saveToDisk();
            }
            return added;
        }

        function addUriList(uriList) {
            if (!uriList) return 0;
            const lines = String(uriList).split(/\r?\n/);
            let added = 0;
            for (let i = 0; i < lines.length; i++) {
                if (_addSingle(lines[i])) added++;
            }
            if (added > 0) {
                sFileShelf._saveToDisk();
            }
            return added;
        }

        function get(index) {
            if (index < 0 || index >= shelfListModel.count) return null;
            return shelfListModel.get(index);
        }

        function move(sourceIndex, targetIndex) {
            if (sourceIndex < 0 || sourceIndex >= shelfListModel.count
                    || targetIndex < 0 || targetIndex >= shelfListModel.count
                    || sourceIndex === targetIndex)
                return false;
            shelfListModel.move(sourceIndex, targetIndex, 1);
            sFileShelf._saveToDisk();
            return true;
        }

        function removeAt(index) {
            if (index < 0 || index >= shelfListModel.count) return false;
            shelfListModel.remove(index, 1);
            sFileShelf._saveToDisk();
            return true;
        }

        function clear() {
            if (shelfListModel.count === 0) return;
            shelfListModel.clear();
            sFileShelf._saveToDisk();
        }

        function refresh() {
            if (!sFileShelf._hydrated)
                sFileShelf._loadFromDisk();
        }
    }
    // --- Singletons/UserConfig.qml ---
    Scope {
        id: sUserConfig

        property real islandHeight: 28
        property real islandWidth: 120
        property real islandTopMargin: 8
        property real islandPositionX: 50
        property real islandBackgroundOpacity: 96
        readonly property string userConfigPath: (Quickshell.env("HOME") || "") + "/.config/tide-island/userconfig.json"
        property string dynamicIslandPrimaryButton: "left"
        property string dynamicIslandPrimaryAction: "toggleControlCenter"
        property string dynamicIslandSecondaryButton: "right"
        property string dynamicIslandSecondaryAction: "toggleExpandedPlayer"
        property string hoverExpandAction: "expand"
        property bool islandAutoHideEnabled: false
        property int islandAutoHideDelayMs: 2000
        property string clockFormat: "24h"
        property string timeFontFamily: (sTheme && (sTheme.fontFamily || sTheme.font)) ? (sTheme.fontFamily || sTheme.font) : "Plus Jakarta Sans"
        property int bodyFontSize: sTheme ? sTheme.fontPx(11) : 11
        property int titleFontSize: sTheme ? sTheme.fontPx(12) : 12
        property int iconFontSize: sTheme ? sTheme.fontPx(14) : 14
        property string heroFontFamily: (sTheme && (sTheme.fontFamily || sTheme.font)) ? (sTheme.fontFamily || sTheme.font) : "Plus Jakarta Sans"
        property string textFontFamily: (sTheme && (sTheme.fontFamily || sTheme.font)) ? (sTheme.fontFamily || sTheme.font) : "Plus Jakarta Sans"
        property string iconFontFamily: (sTheme && sTheme.fontIcon) ? sTheme.fontIcon : "Material Symbols Rounded"
        property bool disableAutoExpandOnTrackChange: true
        property bool wallpaperCustomCommandEnabled: false
        property real islandExclusiveZone: 0
        property var dynamicIslandLeftSwipeItems: ["clock", "lyrics", "custom"]
        property string wallpaperPath: ""
        property string wallpaperLibraryPath: (Quickshell.env("HOME") || "") + "/Pictures/Wallpapers"
        property bool notchMode: false
        property bool showWorkspaceCapsule: true
        property bool islandBlurEnabled: true
        property bool islandNotificationsEnabled: true
        property bool islandShowWorkspaceOnAutoHide: false
        property int dynamicIslandMiddleButton: 0
        property string dynamicIslandMiddleAction: ""
        property string dynamicIslandRestingState: "normal"
        property bool weatherEnabled: true
        property string weatherLocation: "Rohtak, Haryana"
        property string weatherUnits: "metric"
        property int weatherRefreshInterval: 1800000
        property var lockScreen: ({})

        function reload() {
            configFile.reload();
            sUserConfig.reloadConfig();
        }

        FileView {
            id: configFile
            path: sUserConfig.userConfigPath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onFileChanged: {
                configFile.reload();
                sUserConfig.reloadConfig();
            }
            onLoaded: sUserConfig.reloadConfig()
        }

        function reloadConfig() {
            try {
                var txt = configFile.text().trim();
                if (txt.length > 0) {
                    var d = JSON.parse(txt);
                    if (d.islandPositionX !== undefined) sUserConfig.islandPositionX = Number(d.islandPositionX);
                    if (d.islandHeight !== undefined) sUserConfig.islandHeight = Number(d.islandHeight);
                    if (d.islandWidth !== undefined) sUserConfig.islandWidth = Number(d.islandWidth);
                    if (d.islandTopMargin !== undefined) sUserConfig.islandTopMargin = Number(d.islandTopMargin);
                    if (d.islandBackgroundOpacity !== undefined) sUserConfig.islandBackgroundOpacity = Number(d.islandBackgroundOpacity);
                    if (d.dynamicIslandPrimaryButton !== undefined) sUserConfig.dynamicIslandPrimaryButton = String(d.dynamicIslandPrimaryButton);
                    if (d.dynamicIslandPrimaryAction !== undefined) sUserConfig.dynamicIslandPrimaryAction = String(d.dynamicIslandPrimaryAction);
                    if (d.dynamicIslandSecondaryButton !== undefined) sUserConfig.dynamicIslandSecondaryButton = String(d.dynamicIslandSecondaryButton);
                    if (d.dynamicIslandSecondaryAction !== undefined) sUserConfig.dynamicIslandSecondaryAction = String(d.dynamicIslandSecondaryAction);
                    if (d.dynamicIslandMiddleButton !== undefined) sUserConfig.dynamicIslandMiddleButton = Number(d.dynamicIslandMiddleButton);
                    if (d.dynamicIslandMiddleAction !== undefined) sUserConfig.dynamicIslandMiddleAction = String(d.dynamicIslandMiddleAction);
                    if (d.dynamicIslandRestingState !== undefined) sUserConfig.dynamicIslandRestingState = String(d.dynamicIslandRestingState);
                    if (d.hoverExpandAction !== undefined) sUserConfig.hoverExpandAction = String(d.hoverExpandAction);
                    if (d.islandAutoHideEnabled !== undefined) sUserConfig.islandAutoHideEnabled = Boolean(d.islandAutoHideEnabled);
                    if (d.islandAutoHideDelayMs !== undefined) sUserConfig.islandAutoHideDelayMs = Number(d.islandAutoHideDelayMs);
                    if (d.clockFormat !== undefined) sUserConfig.clockFormat = String(d.clockFormat);
                    if (d.timeFontFamily !== undefined) sUserConfig.timeFontFamily = String(d.timeFontFamily);
                    if (d.heroFontFamily !== undefined) sUserConfig.heroFontFamily = String(d.heroFontFamily);
                    if (d.textFontFamily !== undefined) sUserConfig.textFontFamily = String(d.textFontFamily);
                    if (d.iconFontFamily !== undefined) sUserConfig.iconFontFamily = String(d.iconFontFamily);
                    if (d.bodyFontSize !== undefined) sUserConfig.bodyFontSize = Number(d.bodyFontSize);
                    if (d.titleFontSize !== undefined) sUserConfig.titleFontSize = Number(d.titleFontSize);
                    if (d.iconFontSize !== undefined) sUserConfig.iconFontSize = Number(d.iconFontSize);
                    if (d.disableAutoExpandOnTrackChange !== undefined) sUserConfig.disableAutoExpandOnTrackChange = Boolean(d.disableAutoExpandOnTrackChange);
                    if (d.wallpaperCustomCommandEnabled !== undefined) sUserConfig.wallpaperCustomCommandEnabled = Boolean(d.wallpaperCustomCommandEnabled);
                    if (d.islandExclusiveZone !== undefined) sUserConfig.islandExclusiveZone = Number(d.islandExclusiveZone);
                    if (d.dynamicIslandLeftSwipeItems !== undefined) sUserConfig.dynamicIslandLeftSwipeItems = d.dynamicIslandLeftSwipeItems;
                    if (d.wallpaperPath !== undefined) sUserConfig.wallpaperPath = String(d.wallpaperPath);
                    if (d.wallpaperLibraryPath !== undefined) sUserConfig.wallpaperLibraryPath = String(d.wallpaperLibraryPath);
                    if (d.notchMode !== undefined) sUserConfig.notchMode = Boolean(d.notchMode);
                    if (d.showWorkspaceCapsule !== undefined) sUserConfig.showWorkspaceCapsule = Boolean(d.showWorkspaceCapsule);
                    if (d.showWorkspaceOsd !== undefined) sUserConfig.showWorkspaceCapsule = Boolean(d.showWorkspaceOsd);
                    if (d.islandBlurEnabled !== undefined) sUserConfig.islandBlurEnabled = Boolean(d.islandBlurEnabled);
                    else if (d.shellBlurEnabled !== undefined) sUserConfig.islandBlurEnabled = Boolean(d.shellBlurEnabled);
                    if (d.islandNotificationsEnabled !== undefined) sUserConfig.islandNotificationsEnabled = Boolean(d.islandNotificationsEnabled);
                    if (d.islandShowWorkspaceOnAutoHide !== undefined) sUserConfig.islandShowWorkspaceOnAutoHide = Boolean(d.islandShowWorkspaceOnAutoHide);
                    if (d.weatherEnabled !== undefined) sUserConfig.weatherEnabled = Boolean(d.weatherEnabled);
                    if (d.weatherLocation !== undefined) sUserConfig.weatherLocation = String(d.weatherLocation);
                    if (d.weatherUnits !== undefined) sUserConfig.weatherUnits = String(d.weatherUnits);
                    if (d.weatherRefreshInterval !== undefined) sUserConfig.weatherRefreshInterval = Number(d.weatherRefreshInterval);
                    if (d.lockScreen !== undefined) sUserConfig.lockScreen = d.lockScreen;
                }
            } catch (e) {}
        }

        function mouseButton(btn) {
            if (btn === 1 || btn === "1" || btn === "left") return Qt.LeftButton;
            if (btn === 2 || btn === "2" || btn === "right") return Qt.RightButton;
            if (btn === 4 || btn === "4" || btn === "middle") return Qt.MiddleButton;
            return Qt.LeftButton;
        }

        function mouseButtonsMask(buttons) {
            var mask = 0;
            if (!buttons || !Array.isArray(buttons)) return Qt.LeftButton | Qt.RightButton;
            for (var i = 0; i < buttons.length; i++) {
                var b = buttons[i];
                if (b === 1 || b === "1" || b === "left") mask |= Qt.LeftButton;
                else if (b === 2 || b === "2" || b === "right") mask |= Qt.RightButton;
                else if (b === 4 || b === "4" || b === "middle") mask |= Qt.MiddleButton;
            }
            return mask > 0 ? (mask | Qt.LeftButton) : (Qt.LeftButton | Qt.RightButton);
        }
    }
    // --- Singletons/CompositorBackend.qml ---
    Scope {
        id: sCompositorBackend

        readonly property string compositor: "hyprland"
        readonly property int revision: 1

        function isOutputFocused(name) {
            return true
        }

        function activeWorkspaceIndexForOutput(name) {
            return 1
        }
    }
    // --- Singletons/NotificationService.qml ---
    /**
     * NotificationService Singleton
     * 
     * Central Notification Data Layer:
     *  - Maintains notifications list in memory with unread status, timestamps, and tab classification (All, Chat, System).
     *  - Tracks unread count for badges and DND state.
     *  - Categorizes notifications based on desktop entry, appName, hints, and summary.
     *  - Exposes actions to invoke freedesktop action keys (via Action.invoke() or D-Bus ActionInvoked) and dismiss (CloseNotification).
     *  - Signals incoming notifications for toast presentation (suppressed when DND is active).
     */
    Scope {
        id: sNotificationService

        // Reference to Quickshell NotificationServer (bound from shell.qml)
        property var server: null

        // Do Not Disturb state (synced with Theme.dnd)
        property bool dnd: sTheme.dnd
        property bool _loadingConfig: false
        property real _lastWriteTime: 0

        function persistDnd(state) {
            sNotificationService._lastWriteTime = Date.now()
            Quickshell.execDetached(["python3", "-c",
                "import json, os\n" +
                "for p in [os.path.expanduser('~/.config/carbon/carbon-notifications.json'), os.path.expanduser('~/.config/hypr/carbon-notifications.json')]:\n" +
                "    try:\n" +
                "        d = json.load(open(p)) if os.path.exists(p) else {}\n" +
                "        d['dnd'] = " + (state ? "True" : "False") + "\n" +
                "        os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
                "        with open(p, 'w') as f: json.dump(d, f, indent=2)\n" +
                "    except Exception:\n" +
                "        pass\n"
            ])
        }

        onDndChanged: {
            if (sTheme.dnd !== sNotificationService.dnd) {
                sTheme.dnd = sNotificationService.dnd
            }
            if (sGlobalState.doNotDisturb !== sNotificationService.dnd) {
                sGlobalState.doNotDisturb = sNotificationService.dnd
            }
            if (!sNotificationService._loadingConfig) {
                sNotificationService.persistDnd(sNotificationService.dnd)
                Quickshell.execDetached(["sh", "-c",
                    (sNotificationService.dnd ? "touch /tmp/carbon-dnd.on; command -v swaync-client >/dev/null 2>&1 && swaync-client -dn || true" : "rm -f /tmp/carbon-dnd.on; command -v swaync-client >/dev/null 2>&1 && swaync-client -df || true")
                ])
            }
        }

        Connections {
            target: sGlobalState
            function onDoNotDisturbChanged() {
                if (sNotificationService.dnd !== sGlobalState.doNotDisturb) {
                    sNotificationService.dnd = sGlobalState.doNotDisturb
                }
            }
        }

        Connections {
            target: sTheme
            function onDndChanged() {
                if (sNotificationService.dnd !== sTheme.dnd) {
                    sNotificationService.dnd = sTheme.dnd
                }
            }
        }

        function toggleDnd() {
            sNotificationService.dnd = !sNotificationService.dnd
        }

        property bool notificationsEnabled: true
        property int toastTimeoutMs: 5000

        FileView {
            id: notifConfigFile
            path: (Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")) + "/carbon-notifications.json"
            watchChanges: true
            blockLoading: true
            printErrors: false
            onLoaded: sNotificationService.reloadNotifConfig()
            onFileChanged: {
                reload()
                sNotificationService.reloadNotifConfig()
            }
        }

        FileView {
            id: hyprNotifConfigFile
            path: ((Quickshell.env("HOME") || "") + "/.config/hypr/carbon-notifications.json")
            watchChanges: true
            blockLoading: true
            printErrors: false
            onLoaded: sNotificationService.reloadNotifConfig()
            onFileChanged: {
                reload()
                sNotificationService.reloadNotifConfig()
            }
        }

        function reloadNotifConfig() {
            if (Date.now() - sNotificationService._lastWriteTime < 1500)
                return
            try {
                notifConfigFile.reload()
                var txt = notifConfigFile.text()
                if (!txt || txt.trim().length === 0) {
                    hyprNotifConfigFile.reload()
                    txt = hyprNotifConfigFile.text()
                }
                if (!txt || txt.trim().length === 0) return
                var d = JSON.parse(txt)
                if (d.enabled !== undefined) sNotificationService.notificationsEnabled = Boolean(d.enabled)
                if (d.dnd !== undefined && Boolean(d.dnd) !== sNotificationService.dnd) {
                    sNotificationService._loadingConfig = true
                    sNotificationService.dnd = Boolean(d.dnd)
                    sTheme.dnd = sNotificationService.dnd
                    sGlobalState.doNotDisturb = sNotificationService.dnd
                    sNotificationService._loadingConfig = false
                }
                if (d.timeout !== undefined) sNotificationService.toastTimeoutMs = Math.max(1000, (parseInt(d.timeout) || 5) * 1000)
            } catch (e) {}
        }

        // List of notification objects stored in memory:
        // [{
        //    id: string/number,
        //    rawNotification: var,
        //    appName: string,
        //    summary: string,
        //    body: string,
        //    appIcon: string,
        //    timeStr: string,
        //    timestamp: number,
        //    urgency: int (0: Low, 1: Normal, 2: Critical),
        //    category: string ("chat" | "system"),
        //    unread: bool,
        //    actions: array of { key: string, text: string, rawAction: var, invoke: function() },
        //    expireTimeout: int
        // }]
        property var list: []
        onListChanged: {
            sGlobalState.notificationsList = sNotificationService.list
        }
        property int unreadCount: 0

        // Signal emitted when a new notification arrives (carries item data for toast)
        signal notificationArrived(var item)

        // Signal emitted when a specific notification is dismissed or cleared
        signal notificationRemoved(var item)

        // Signal emitted when notifications are cleared
        signal allCleared()

        function classifyCategory(notif) {
            if (!notif) return "system"
            var appName = String(notif.appName || "").trim().toLowerCase()
            var desktopEntry = String(notif.desktopEntry || "").trim().toLowerCase()
            var summary = String(notif.summary || notif.title || "").trim().toLowerCase()
            var body = String(notif.body || "").trim().toLowerCase()
            var hints = notif.hints || {}
            var hintCat = String(hints["category"] || hints.category || "").trim().toLowerCase()

            // 1. Freedesktop specification category hint check
            if (hintCat.startsWith("im") || hintCat.startsWith("email") || hintCat.startsWith("call")) {
                return "chat"
            }
            if (hintCat.startsWith("device") || hintCat.startsWith("network") || hintCat.startsWith("sys") || hintCat.startsWith("transfer")) {
                return "system"
            }

            // 2. Comprehensive Chat, Messaging, Social & Mail Application identifiers
            var chatAppRegex = /discord|vesktop|webcord|armcord|ripcord|telegram|ayugram|kotatogram|nekogram|whatsapp|zapzap|whatsdesk|signal|slack|element|fluffychat|cinny|nheko|neochat|matrix|fractal|weechat|hexchat|irssi|gajim|dino|pidgin|session|briar|simplex|revolt|rocketchat|zulip|mattermost|thunderbird|betterbird|geary|mailspring|evolution|kmail|instagram|messenger|caprine|facebook|twitter|\bx\b|tweet|reddit|mastodon|bluesky|threads|linkedin|tiktok|snapchat|skype|teams|msteams|zoom|viber|line|wechat|qq|beeper|texts|ferdium|franz|rambox|kdeconnect|gsconnect|google-messages|messages|sms/i

            if (chatAppRegex.test(appName) || chatAppRegex.test(desktopEntry)) {
                return "chat"
            }

            // 3. Web Browser & Web App notifications (e.g. Instagram / WhatsApp Web / Telegram Web opened in Firefox/Chrome/Brave/Zen)
            var browserRegex = /firefox|zen|chrome|chromium|brave|edge|vivaldi|opera|webkit|epiphany|browser/i
            var isBrowser = browserRegex.test(appName) || browserRegex.test(desktopEntry)

            var chatKeywordRegex = /instagram|whatsapp|telegram|discord|messenger|slack|gmail|outlook|protonmail|reddit|twitter|\bx\b|mastodon|bluesky|threads|linkedin|signal|element|matrix|teams|skype|zoom|wechat|line|viber|tiktok|snapchat|inbox/i
            var conversationalRegex = /(?:new\s+)?(?:chat|message|dm|direct\s+message|mention|reply|reaction)|(?:sent\s+you|replied\s+to|mentioned\s+you|reacted\s+to|commented\s+on|incoming\s+call|missed\s+call|voice\s+message|audio\s+call|video\s+call)/i

            if (isBrowser || appName === "" || appName === "system") {
                if (chatKeywordRegex.test(summary) || chatKeywordRegex.test(body)) {
                    return "chat"
                }
                if (conversationalRegex.test(summary) || conversationalRegex.test(body)) {
                    return "chat"
                }
            } else {
                // Even for non-browser apps, check if summary or conversational keywords explicitly indicate chat/social
                if (chatKeywordRegex.test(summary) || conversationalRegex.test(summary)) {
                    return "chat"
                }
            }

            // 4. Default: all other notifications belong to system
            return "system"
        }

        function reclassifyAll() {
            var updated = []
            for (var i = 0; i < sNotificationService.list.length; i++) {
                var it = sNotificationService.list[i]
                var newCat = sNotificationService.classifyCategory(it.rawNotification || it)
                updated.push(Object.assign({}, it, { category: newCat }))
            }
            sNotificationService.list = updated
        }

        function formatRelativeTime(ts) {
            var diffMs = Date.now() - ts
            var diffSec = Math.floor(diffMs / 1000)
            var diffMin = Math.floor(diffSec / 60)
            var diffHour = Math.floor(diffMin / 60)
            var diffDay = Math.floor(diffHour / 24)

            if (diffSec < 45) return "now"
            if (diffMin < 60) return diffMin + "m"
            if (diffHour < 24) return diffHour + "h"
            return diffDay + "d"
        }

        Timer {
            id: relativeTimeTimer
            interval: 30000
            running: sNotificationService.list.length > 0
            repeat: true
            onTriggered: {
                var updated = []
                for (var i = 0; i < sNotificationService.list.length; i++) {
                    var it = sNotificationService.list[i]
                    var newTimeStr = sNotificationService.formatRelativeTime(it.timestamp)
                    if (newTimeStr !== it.timeStr) {
                        updated.push(Object.assign({}, it, { timeStr: newTimeStr }))
                    } else {
                        updated.push(it)
                    }
                }
                sNotificationService.list = updated
            }
        }

        function cleanBody(raw) {
            if (!raw) return ""
            return String(raw).replace(/<[^>]*>/g, "").trim()
        }

        function addNotification(notif) {
            if (!notif) return
            console.log("[NotificationService] addNotification appName:", notif.appName, "summary:", notif.summary, "body:", notif.body, "desktopEntry:", notif.desktopEntry)

            // Extract actions safely
            var parsedActions = []
            if (notif.actions) {
                var actCount = notif.actions.length !== undefined ? notif.actions.length : (notif.actions.count || 0)
                for (var a = 0; a < actCount; a++) {
                    var act = notif.actions[a]
                    if (act) {
                        parsedActions.push({
                            key: act.identifier || act.key || ("action_" + a),
                            text: act.text || act.name || "Action",
                            rawAction: act,
                            invoke: function() {
                                if (this.rawAction && typeof this.rawAction.invoke === "function") {
                                    try { this.rawAction.invoke() } catch(e) {}
                                }
                            }
                        })
                    }
                }
            }

            var now = Date.now()
            var app = (notif.appName && notif.appName.length > 0)
                ? notif.appName
                : ((notif.desktopEntry && notif.desktopEntry.length > 0) ? notif.desktopEntry : "System")
            var sum = (notif.summary && notif.summary.length > 0)
                ? notif.summary
                : ((notif.title && notif.title.length > 0) ? notif.title : "Notification")
            var bod = sNotificationService.cleanBody(notif.body)
            var iconStr = notif.appIcon || notif.image || ""

            var item = {
                id: notif.id !== undefined ? notif.id : ("notif_" + now + "_" + Math.floor(Math.random() * 10000)),
                rawNotification: notif,
                appName: app,
                summary: sum,
                body: bod,
                appIcon: iconStr,
                timeStr: sNotificationService.formatRelativeTime(now),
                timestamp: now,
                urgency: notif.urgency !== undefined ? notif.urgency : 1,
                category: sNotificationService.classifyCategory(notif),
                unread: true,
                actions: parsedActions,
                expireTimeout: notif.expireTimeout !== undefined ? notif.expireTimeout : -1
            }

            // Insert at beginning of list (newest first)
            var nextList = [item].concat(sNotificationService.list)
            sNotificationService.list = nextList
            sNotificationService.recalculateUnread()

            // Capture suppressed notifications into digest log when DND is active (focus digest)
            if (sNotificationService.dnd || sGlobalState.doNotDisturb) {
                var entryJson = JSON.stringify({
                    ts: now,
                    app: app,
                    summary: sum,
                    body: bod,
                    category: item.category
                })
                Quickshell.execDetached([
                    "python3", "-c",
                    "import os,sys; d=os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon')); os.makedirs(d, exist_ok=True); f=open(os.path.join(d, 'carbon-notif-digest.jsonl'), 'a'); f.write(sys.argv[1] + chr(10)); f.close()",
                    entryJson
                ])
            }

            // Emit signal for toast and live panels
            sNotificationService.notificationArrived(item)
        }

        function recalculateUnread() {
            var count = 0
            for (var i = 0; i < sNotificationService.list.length; i++) {
                if (sNotificationService.list[i].unread) count++
            }
            sNotificationService.unreadCount = count
        }

        function markRead(id) {
            var changed = false
            var next = []
            for (var i = 0; i < sNotificationService.list.length; i++) {
                var it = sNotificationService.list[i]
                if (it.id === id && it.unread) {
                    var copy = Object.assign({}, it, { unread: false })
                    next.push(copy)
                    changed = true
                } else {
                    next.push(it)
                }
            }
            if (changed) {
                sNotificationService.list = next
                sNotificationService.recalculateUnread()
            }
        }

        function markAllRead() {
            var next = []
            for (var i = 0; i < sNotificationService.list.length; i++) {
                next.push(Object.assign({}, sNotificationService.list[i], { unread: false }))
            }
            sNotificationService.list = next
            sNotificationService.recalculateUnread()
        }

        function dismiss(id) {
            var removedItem = null
            var next = []
            for (var i = 0; i < sNotificationService.list.length; i++) {
                var it = sNotificationService.list[i]
                if (it.id === id) {
                    removedItem = it
                    if (it.rawNotification && typeof it.rawNotification.dismiss === "function") {
                        try {
                            it.rawNotification.dismiss()
                        } catch(e) {
                            console.warn("[NotificationService] Error dismissing rawNotification:", e)
                        }
                    }
                } else {
                    next.push(it)
                }
            }
            sNotificationService.list = next
            sNotificationService.recalculateUnread()
            if (removedItem) {
                sNotificationService.notificationRemoved(removedItem)
            }
        }

        function invokeAction(item, actionObj) {
            if (!item || !actionObj) return

            if (actionObj.rawAction && typeof actionObj.rawAction.invoke === "function") {
                try {
                    actionObj.rawAction.invoke()
                } catch(e) {
                    console.warn("[NotificationService] Error invoking rawAction:", e)
                }
            } else if (typeof actionObj.invoke === "function") {
                try {
                    actionObj.invoke()
                } catch(e) {
                    console.warn("[NotificationService] Error invoking actionObj:", e)
                }
            }

            sNotificationService.markRead(item.id)
        }

        function clearCategory(cat) {
            var normalizedCat = String(cat || "all").toLowerCase()
            var toDismiss = []
            var remaining = []
            for (var i = 0; i < sNotificationService.list.length; i++) {
                var it = sNotificationService.list[i]
                if (normalizedCat === "all" || it.category === normalizedCat) {
                    toDismiss.push(it)
                } else {
                    remaining.push(it)
                }
            }

            for (var j = 0; j < toDismiss.length; j++) {
                var item = toDismiss[j]
                if (item.rawNotification && typeof item.rawNotification.dismiss === "function") {
                    try {
                        item.rawNotification.dismiss()
                    } catch(e) {}
                }
            }

            if (normalizedCat === "all" && sNotificationService.server && sNotificationService.server.trackedNotifications && sNotificationService.server.trackedNotifications.values) {
                try {
                    var serverList = [...root.server.trackedNotifications.values]
                    for (var s = 0; s < serverList.length; s++) {
                        if (serverList[s] && typeof serverList[s].dismiss === "function") {
                            serverList[s].dismiss()
                        }
                    }
                } catch(e) {}
            }

            sNotificationService.list = remaining
            sNotificationService.recalculateUnread()
            sNotificationService.allCleared()
        }

        function clearAll() {
            sNotificationService.clearCategory("all")
        }

        Component.onCompleted: {
            sNotificationService.reloadNotifConfig()
            sNotificationService.reclassifyAll()
        }
    }
    // --- Singletons/LyricsService.qml ---
    /**
     * LyricsService: Global singleton managing real-time synced lyrics (LRCLIB)
     * and MPRIS track progress. Automatically fetches and syncs line by line.
     */
    Scope {
        id: sLyricsService

        readonly property var players: Mpris.players.values !== undefined ? Mpris.players.values : Mpris.players
        property string preferredPlayerBus: ""
        property real lastSkipTime: 0

        property var activePlayer: null

        function isBrowserPlayer(p) {
            if (!p) return false
            var name = (p.dbusName || p.identity || "").toLowerCase()
            return name.includes("firefox") || name.includes("chromium") || name.includes("chrome") || name.includes("zen")
        }

        function resolveActivePlayer() {
            var list = sLyricsService.players
            if (!list || list.length === 0) return null

            // 1. If currently active player is playing and is NOT a browser, keep it
            if (sLyricsService.activePlayer && sLyricsService.activePlayer.playbackState === MprisPlaybackState.Playing && !isBrowserPlayer(sLyricsService.activePlayer)) {
                return sLyricsService.activePlayer
            }

            // 2. Any dedicated non-browser media player that is currently Playing
            for (var i = 0; i < list.length; i++) {
                if (list[i] && list[i].playbackState === MprisPlaybackState.Playing && !isBrowserPlayer(list[i])) {
                    return list[i]
                }
            }

            // 3. Fallback to currently active player if it's Playing (even if browser)
            if (sLyricsService.activePlayer && sLyricsService.activePlayer.playbackState === MprisPlaybackState.Playing) {
                return sLyricsService.activePlayer
            }

            // 4. Any player that is Playing (e.g. Browser)
            for (var j = 0; j < list.length; j++) {
                if (list[j] && list[j].playbackState === MprisPlaybackState.Playing) {
                    return list[j]
                }
            }

            // 5. Preferred player bus
            if (sLyricsService.preferredPlayerBus && sLyricsService.preferredPlayerBus.length > 0) {
                for (var k = 0; k < list.length; k++) {
                    if (list[k] && (list[k].dbusName || "") === sLyricsService.preferredPlayerBus) {
                        return list[k]
                    }
                }
            }

            // 6. Dedicated non-browser player that is Paused with trackTitle
            for (var m = 0; m < list.length; m++) {
                var pNonBrowser = list[m]
                if (pNonBrowser && pNonBrowser.playbackState === MprisPlaybackState.Paused && (pNonBrowser.trackTitle || "").length > 0 && !isBrowserPlayer(pNonBrowser)) {
                    return pNonBrowser
                }
            }

            // 7. Any player that is Paused with trackTitle
            for (var n = 0; n < list.length; n++) {
                if (list[n] && list[n].playbackState === MprisPlaybackState.Paused && (list[n].trackTitle || "").length > 0) {
                    return list[n]
                }
            }

            return list[0] || null
        }

        onActivePlayerChanged: {
            if (activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing) {
                sLyricsService.preferredPlayerBus = activePlayer.dbusName || ""
            }
        }

        readonly property string trackTitle: activePlayer ? (activePlayer.trackTitle || "") : ""
        readonly property string trackArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
        readonly property string trackAlbum: activePlayer && activePlayer.metadata ? (activePlayer.metadata["xesam:album"] || "") : ""
        readonly property string trackId: activePlayer && activePlayer.metadata && activePlayer.metadata["mpris:trackid"] ? String(activePlayer.metadata["mpris:trackid"]) : ""
        readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""
        readonly property bool isPlaying: activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing
        readonly property bool hasTrack: trackTitle.trim().length > 0

        readonly property real currentPosition: (activePlayer && activePlayer.position) ? (activePlayer.position > 100000 ? (activePlayer.position / 1000000) : activePlayer.position) : 0
        readonly property real totalLength: {
            if (!activePlayer || !activePlayer.length) return 0
            return activePlayer.length > 100000 ? (activePlayer.length / 1000000) : activePlayer.length
        }

        property var lines: []
        property bool hasLyrics: lines.length > 0
        readonly property bool hasRichWords: {
            if (!lines || lines.length === 0) return false
            for (var i = 0; i < lines.length; i++) {
                if (lines[i].words && lines[i].words.length > 0) return true
            }
            return false
        }
        property int currentIndex: -1
        property string currentLine: ""
        property string nextLine: ""
        property string prevLine: ""

        property string lastFetchedKey: ""
        property bool enabled: true

        onEnabledChanged: {
            if (!enabled) {
                lyricsProc.running = false
                lines = []
                currentLine = ""
                nextLine = ""
                prevLine = ""
                lastFetchedKey = ""
            }
        }

        function syncActivePlayerNow() {
            if (!sLyricsService.enabled) return
            var p = sLyricsService.resolveActivePlayer()
            if (sLyricsService.activePlayer !== p) sLyricsService.activePlayer = p
            var title = p ? (p.trackTitle || "") : sLyricsService.trackTitle
            var artist = p ? (p.trackArtist || "") : sLyricsService.trackArtist
            var key = title + "::" + artist
            if (title.trim().length > 0 && key !== sLyricsService.lastFetchedKey && !lyricsProc.running) {
                sLyricsService.fetchLyrics()
            }
        }
        Connections { target: Mpris.players; function onValuesChanged() { sLyricsService.syncActivePlayerNow() } }
        Connections { target: sLyricsService.activePlayer; function onPlaybackStateChanged() { sLyricsService.syncActivePlayerNow() } }
        Timer {
            id: playerPollTimer
            interval: 2500
            repeat: true
            running: sLyricsService.enabled && sLyricsService.hasTrack
            triggeredOnStart: false
            onTriggered: sLyricsService.syncActivePlayerNow()
        }

        onTrackTitleChanged: {
            if (sLyricsService.enabled) {
                sLyricsService.lastFetchedKey = ""
                if (lyricsProc.running) lyricsProc.running = false
                sLyricsService.lines = []
                sLyricsService.currentLine = ""
                sLyricsService.nextLine = ""
                sLyricsService.prevLine = ""
                fetchLyrics()
            }
        }
        onTrackArtistChanged: {
            if (sLyricsService.enabled) {
                sLyricsService.lastFetchedKey = ""
                if (lyricsProc.running) lyricsProc.running = false
                sLyricsService.lines = []
                sLyricsService.currentLine = ""
                sLyricsService.nextLine = ""
                sLyricsService.prevLine = ""
                fetchLyrics()
            }
        }
        onTotalLengthChanged: {
            if (sLyricsService.enabled && sLyricsService.totalLength > 5 && (!sLyricsService.lines || sLyricsService.lines.length === 0) && !lyricsProc.running) {
                sLyricsService.lastFetchedKey = ""
                sLyricsService.fetchLyrics()
            }
        }
        onCurrentPositionChanged: updateSync()
        onIsPlayingChanged: updateSync()

        function reloadLyrics() {
            sLyricsService.lastFetchedKey = ""
            sLyricsService.lines = []
            if (lyricsProc.running) lyricsProc.running = false
            sLyricsService.fetchLyrics()
        }

        function fetchLyrics() {
            var p = sLyricsService.activePlayer
            var title = p ? (p.trackTitle || "") : sLyricsService.trackTitle
            var artist = p ? (p.trackArtist || "") : sLyricsService.trackArtist
            if (!title || title.trim().length === 0) {
                sLyricsService.lines = []
                sLyricsService.currentLine = ""
                sLyricsService.nextLine = ""
                sLyricsService.prevLine = ""
                return
            }

            var key = title + "::" + artist
            if (sLyricsService.lastFetchedKey === key && (sLyricsService.lines.length > 0 || lyricsProc.running)) return
            if (lyricsProc.running) return

            sLyricsService.lastFetchedKey = key
            lyricsProc.requestedKey = key

            lines = []
            currentIndex = -1
            currentLine = ""
            nextLine = ""
            prevLine = ""

            var home = Quickshell.env("HOME") || ""
            var carbonScript = home + "/.config/carbon/scripts/carbon-lyrics.py"
            var localScript = Qt.resolvedUrl("scripts/carbon-lyrics.py").toString().replace(/^file:\/\//, "")
            var scriptPath = Quickshell.env("CARBON_LYRICS_PATH") || carbonScript

            var cmd = [
                "python3",
                scriptPath,
                "--title", title,
                "--artist", artist,
                "--duration", String(Math.round(sLyricsService.totalLength)),
                "--mode", "shell",
                "--no-romanize"
            ]
            if (sLyricsService.trackId && sLyricsService.trackId.length > 0) {
                cmd.push("--trackid", sLyricsService.trackId)
            }
            lyricsProc.command = cmd
            lyricsProc.running = true
        }

        Process {
            id: lyricsProc
            property string requestedKey: ""

            stdout: StdioCollector {
                id: lyricsStdio
                waitForEnd: true
            }
            stderr: SplitParser {
                onRead: (line) => {
                    console.log("[LyricsService stderr]", line)
                }
            }

            onExited: function(code) {
                if (requestedKey !== sLyricsService.lastFetchedKey) {
                    return
                }
                var out = (lyricsStdio.text || "").trim()
                if (code === 0 && out.length > 0) {
                    try {
                        const res = JSON.parse(out)
                        if (res && res.found && Array.isArray(res.lines) && res.lines.length > 0) {
                            sLyricsService.lines = res.lines
                            sLyricsService.updateSync()
                            console.log("[LyricsService] Loaded " + sLyricsService.lines.length + " synced lyric lines for:", sLyricsService.trackTitle)
                        } else {
                            sLyricsService.lines = []
                        }
                    } catch (e) {
                        console.log("[LyricsService] Error parsing lyrics JSON:", e)
                        sLyricsService.lines = []
                    }
                } else {
                    sLyricsService.lines = []
                }
            }
        }

        /* Poller for position tracking and real-time lyric line resolution */
        Timer {
            interval: 100
            repeat: true
            running: sLyricsService.enabled && sLyricsService.isPlaying && sLyricsService.hasLyrics && sSysBackend.activeLyricsClientCount > 0
            onTriggered: {
                if (sLyricsService.activePlayer && sLyricsService.activePlayer.positionSupported) {
                    sLyricsService.activePlayer.positionChanged()
                }
                sLyricsService.updateSync()
            }
        }

        function updateSync() {
            if (!lines || lines.length === 0) {
                currentIndex = -1
                currentLine = ""
                nextLine = ""
                prevLine = ""
                return
            }

            // Add 250ms lookahead to compensate for MPRIS polling frequency and audio buffer latency
            const pos = sLyricsService.currentPosition + 0.25

            // Check if we are still in the song intro before singing starts
            if (pos < lines[0].time) {
                currentIndex = -1
                currentLine = ""
                nextLine = lines[0].text
                prevLine = ""
                return
            }

            let idx = -1
            for (let i = 0; i < lines.length; i++) {
                if (lines[i].time <= pos) {
                    idx = i
                } else {
                    break
                }
            }

            currentIndex = idx
            if (idx >= 0 && idx < lines.length) {
                const lineTime = lines[idx].time
                const nextTime = (idx + 1 < lines.length) ? lines[idx + 1].time : (lineTime + 10.0)
                const elapsed = pos - lineTime

                // If there is an extended instrumental gap (>8s) and the line was sung >6.5s ago, expire line
                if ((nextTime - lineTime > 8.0) && (elapsed > 6.5)) {
                    currentLine = ""
                } else {
                    currentLine = lines[idx].text
                }
                nextLine = (idx + 1 < lines.length) ? lines[idx + 1].text : ""
                prevLine = (idx - 1 >= 0) ? lines[idx - 1].text : ""
            } else {
                currentIndex = -1
                currentLine = ""
                nextLine = lines.length > 0 ? lines[0].text : ""
                prevLine = ""
            }
        }

        function formatTime(sec) {
            if (!sec || isNaN(sec) || sec < 0) return "0:00"
            const s = Math.floor(sec)
            const m = Math.floor(s / 60)
            const rem = s % 60
            return `${m}:${rem < 10 ? "0" : ""}${rem}`
        }

        function skipNext() {
            const now = Date.now()
            if (now - sLyricsService.lastSkipTime < 240) return
            sLyricsService.lastSkipTime = now
            Quickshell.execDetached(["playerctl", "next"])
        }

        function skipPrevious() {
            const now = Date.now()
            if (now - sLyricsService.lastSkipTime < 240) return
            sLyricsService.lastSkipTime = now
            Quickshell.execDetached(["playerctl", "previous"])
        }

        function togglePlaying() {
            Quickshell.execDetached(["playerctl", "play-pause"])
        }

        function seekTo(sec) {
            if (sLyricsService.activePlayer) {
                try {
                    var posUs = Math.round(sec * 1000000)
                    sLyricsService.activePlayer.position = (sLyricsService.activePlayer.position > 100000) ? posUs : sec
                } catch (e) {}
            }
            Quickshell.execDetached(["playerctl", "position", String(Math.floor(sec))])
            if (sLyricsService.activePlayer && sLyricsService.activePlayer.positionSupported) {
                sLyricsService.activePlayer.positionChanged()
            }
        }

        function seekFraction(frac) {
            if (sLyricsService.totalLength > 0) {
                sLyricsService.seekTo(Math.max(0, Math.min(1.0, frac)) * sLyricsService.totalLength)
            }
        }

        Component.onCompleted: {
            sLyricsService.syncActivePlayerNow()
            console.log("[LyricsService] Global service initialized")
        }
    }
    // --- Singletons/CairoLyricsService.qml ---
    /**
     * CairoLyricsService:
     * Dedicated Singleton managing lyrics fetching and kinetic timeline data specifically for Cairo.
     * Fully decoupled from Shell lyrics.
     *
     * Supports:
     *   - Dedicated rich word-level / syllable-level lyric loading (--mode cairo)
     *   - Instant live Romanisation switching via LockState.cairoRomanizeLyrics
     *   - Zero interference with Minimal Island / Nucleus Hub / Notch mode shell lyrics
     */
    Scope {
        id: sCairoLyricsService

        readonly property var activePlayer: sLyricsService.activePlayer
        readonly property string trackTitle: activePlayer ? (activePlayer.trackTitle || "") : ""
        readonly property string trackArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
        readonly property string trackAlbum: activePlayer && activePlayer.metadata ? (activePlayer.metadata["xesam:album"] || "") : ""
        readonly property string trackId: {
            if (!activePlayer || !activePlayer.metadata || !activePlayer.metadata["mpris:trackid"]) return ""
            var raw = String(activePlayer.metadata["mpris:trackid"])
            var match = raw.match(/\/track\/([a-zA-Z0-9_-]+)/)
            if (match && match[1]) return match[1]
            var matchClean = raw.replace(/QDBusObjectPath|QVariant/g, "").match(/([a-zA-Z0-9_-]{11})/)
            if (matchClean && matchClean[1]) return matchClean[1]
            return raw.replace(/QDBusObjectPath|QVariant|\(|\)|"/g, "").trim()
        }
        readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""
        readonly property bool isPlaying: activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing
        readonly property bool hasTrack: trackTitle.trim().length > 0

        readonly property real currentPosition: sLyricsService.currentPosition
        readonly property real totalLength: sLyricsService.totalLength

        property var lines: []
        property bool hasLyrics: lines.length > 0
        readonly property bool hasRichWords: {
            if (!lines || lines.length === 0) return false
            for (var i = 0; i < lines.length; i++) {
                if (lines[i].words && lines[i].words.length > 0) return true
            }
            return false
        }

        property string lastFetchedKey: ""

        // Watch for live toggle of Romanisation from Config Editor or IPC
        Connections {
            target: sLockState
            function onCairoRomanizeLyricsChanged() {
                console.log("[CairoLyricsService] LockState.cairoRomanizeLyrics changed to:", sLockState.cairoRomanizeLyrics)
                sCairoLyricsService.reloadLyrics()
            }
        }

        Timer {
            id: fetchDebounceTimer
            interval: 120
            repeat: false
            onTriggered: sCairoLyricsService.fetchLyrics()
        }

        onTrackTitleChanged: {
            sCairoLyricsService.lines = []
            fetchDebounceTimer.restart()
        }
        onTrackArtistChanged: {
            sCairoLyricsService.lines = []
            fetchDebounceTimer.restart()
        }
        onTotalLengthChanged: {
            if (sCairoLyricsService.totalLength > 10 && !sCairoLyricsService.hasLyrics && !sCairoLyricsService_lyricsProc.running) {
                fetchDebounceTimer.restart()
            }
        }

        function reloadLyrics() {
            sCairoLyricsService.lastFetchedKey = ""
            sCairoLyricsService.lines = []
            fetchDebounceTimer.restart()
        }

        Connections {
            target: sLockState
            function onIsLockedChanged() {
                if (sLockState.isLocked) sCairoLyricsService.fetchLyrics()
            }
        }

        function fetchLyrics() {
            if (!sLockState.isLocked && sLockTransition.phase === "idle") return
            var title = sCairoLyricsService.trackTitle
            var artist = sCairoLyricsService.trackArtist
            if (!title || title.trim().length === 0) {
                sCairoLyricsService.lines = []
                return
            }

            var romanize = Boolean(sLockState.cairoRomanizeLyrics)
            var key = title + "::" + artist + "::" + (romanize ? "rom" : "raw")
            if (sCairoLyricsService.lastFetchedKey === key && (sCairoLyricsService.lines.length > 0 || sCairoLyricsService_lyricsProc.running)) return
            if (sCairoLyricsService_lyricsProc.running) {
                sCairoLyricsService.lastFetchedKey = key
                return
            }

            sCairoLyricsService.lastFetchedKey = key
            sCairoLyricsService_lyricsProc.requestedKey = key

            var home = Quickshell.env("HOME") || ""
            var carbonScript = home + "/.config/carbon/scripts/carbon-lyrics.py"
            var scriptPath = Quickshell.env("CARBON_LYRICS_PATH") || carbonScript

            var cmd = [
                "python3",
                scriptPath,
                "--title", title,
                "--artist", artist,
                "--duration", String(Math.round(sCairoLyricsService.totalLength)),
                "--mode", "cairo",
                romanize ? "--romanize" : "--no-romanize"
            ]
            if (sCairoLyricsService.trackId && sCairoLyricsService.trackId.length > 0) {
                cmd.push("--trackid", sCairoLyricsService.trackId)
            }
            sCairoLyricsService_lyricsProc.command = cmd
            console.log("[CairoLyricsService] Running:", sCairoLyricsService_lyricsProc.command.join(" "))
            sCairoLyricsService_lyricsProc.running = true
        }

        Process {
            id: sCairoLyricsService_lyricsProc
            property string requestedKey: ""

            stdout: StdioCollector {
                id: cairoStdio
                waitForEnd: true
            }
            stderr: SplitParser {
                onRead: (line) => {
                    console.log("[CairoLyricsService stderr]", line)
                }
            }

            onExited: function(code) {
                var currentKey = sCairoLyricsService.trackTitle + "::" + sCairoLyricsService.trackArtist + "::" + (sLockState.cairoRomanizeLyrics ? "rom" : "raw")
                if (requestedKey !== currentKey) {
                    console.log("[CairoLyricsService] Completed stale fetch for:", requestedKey, "-> now fetching current:", currentKey)
                    sCairoLyricsService.lastFetchedKey = ""
                    fetchDebounceTimer.restart()
                    return
                }
                var out = (cairoStdio.text || "").trim()
                if (code === 0 && out.length > 0) {
                    try {
                        const res = JSON.parse(out)
                        if (res && res.found && Array.isArray(res.lines) && res.lines.length > 0) {
                            sCairoLyricsService.lines = res.lines
                            console.log("[CairoLyricsService] Loaded " + sCairoLyricsService.lines.length + " kinetic lyric lines for Cairo:", sCairoLyricsService.trackTitle, "(romanize=" + sLockState.cairoRomanizeLyrics + ")")
                        } else {
                            sCairoLyricsService.lines = []
                        }
                    } catch (e) {
                        console.log("[CairoLyricsService] Error parsing lyrics JSON:", e)
                        sCairoLyricsService.lines = []
                    }
                } else {
                    sCairoLyricsService.lines = []
                }
            }
        }

        Component.onCompleted: {
            console.log("[CairoLyricsService] Initialized (cairoRomanizeLyrics=" + sLockState.cairoRomanizeLyrics + ")")
            fetchLyrics()
        }
    }
    // --- Singletons/GreetingEngine.qml ---
    /**
     * GreetingEngine.qml
     *
     * Lightweight, zero-overhead native QML service for ambient vibes & greetings.
     * Features:
     *   - Dynamic resolution of {user} and {day}
     *   - 140+ curated time-aware lines (3 to 6 words max, cozy, night-owl, arch-friendly)
     *   - Procedural slot-mixer for dynamic procedural variety
     *   - Non-repeating 25-entry history ring buffer
     *   - Auto-shuffle every 15 minutes + click-to-shuffle
     */
    Scope {
        id: sGreetingEngine

        readonly property string userName: Quickshell.env("USER") || "user"
        readonly property var weekdays: [
            "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
        ]
        readonly property string dayName: sGreetingEngine.weekdays[(new Date()).getDay()]

        property string currentLine: ""
        property var recentHistory: []

        // --- Curated static lines pool (145 lines) ---
        readonly property var morningPool: [
            "a latte won't hurt, {user}.",
            "coffee first, {user}.",
            "slow morning, sharp mind.",
            "warm cup, clean slate.",
            "fresh start, {user}.",
            "morning glow, {user}.",
            "caffeine loading, {user}...",
            "sun's up, lock in.",
            "brew something good, {user}.",
            "quiet morning, zero rush.",
            "first commit of the day?",
            "stretch out, start slow.",
            "crisp air & clean configs.",
            "espresso and focus, {user}.",
            "new day, clean terminal.",
            "steam rising, thoughts clear.",
            "sunrise code hits clean.",
            "gentle start, big momentum.",
            "ready when you are, {user}.",
            "golden hour of morning.",
            "fresh mind, clean workspace.",
            "breathe in, start fresh.",
            "mugs up, terminals open.",
            "morning peace in {day}.",
            "today's canvas is clean.",
            "first light, good mood.",
            "smooth morning vibes, {user}.",
            "fuel up and conquer.",
            "soft sunshine, warm brew.",
            "rise and design, {user}."
        ]

        readonly property var afternoonPool: [
            "locked in, {user}.",
            "iced coffee o'clock, {user}.",
            "steady pace, {user}.",
            "ride the momentum.",
            "stay hydrated, {user}.",
            "afternoon flow, {user}.",
            "deep work hours.",
            "one tab at a time, {user}.",
            "cruising through {day}.",
            "quick stretch, {user}?",
            "keep the rhythm going.",
            "post-lunch focus mode.",
            "water check, {user}.",
            "smooth execution, {user}.",
            "in the zone now.",
            "making progress look easy.",
            "steady hands, clean logic.",
            "tempo is just right.",
            "focused and untangled, {user}.",
            "afternoon sun, cool focus.",
            "building block by block.",
            "code flowing smoothly today.",
            "breeze outside, focus inside.",
            "halfway through, looking sharp.",
            "dialed in on {day}.",
            "keep pushing the needle.",
            "clean commits all afternoon.",
            "steady pulse, clear vision.",
            "flow state activated, {user}.",
            "pure momentum right now."
        ]

        readonly property var eveningPool: [
            "golden hour, {user}.",
            "cozy mode on, {user}.",
            "tea and good tracks.",
            "evening flow, {user}.",
            "dim lights, good vibes.",
            "smooth sailing, {user}.",
            "sunset in the terminal.",
            "wind down or lock in?",
            "lo-fi evening, {user}.",
            "warm lights, quiet room.",
            "switch to dark mode vibes.",
            "take a breather, {user}.",
            "evening serenity in session.",
            "ambient tunes and code.",
            "sky turning purple outside.",
            "good progress today, {user}.",
            "wrapping up with grace.",
            "soft lamps, warm ambiance.",
            "dusk settled, thoughts aligned.",
            "evening chill hits nice.",
            "the day's best rhythm.",
            "gentle wind down mode.",
            "reflections and clean diffs.",
            "sunset gradient on point.",
            "unwind your mind, {user}.",
            "peaceful evening ahead, {user}.",
            "candlelight or screen glow?",
            "relax into the evening.",
            "smooth transitions tonight, {user}.",
            "cozy room, warm vibes."
        ]

        readonly property var lateNightPool: [
            "peak hours, {user}.",
            "quiet world, warm screen.",
            "2am hits different, {user}.",
            "lo-fi and late code.",
            "night shift, {user}.",
            "best work happens late.",
            "just you and the glow.",
            "hoodie and headphones weather.",
            "rest when you're ready, {user}.",
            "world's asleep, {user}.",
            "late night, quiet mind.",
            "3am flow state.",
            "midnight oil burning clean.",
            "zero pings, pure peace.",
            "night owl territory, {user}.",
            "dark room, bright ideas.",
            "after-hours magic, {user}.",
            "stars awake, screen glowing.",
            "silent city, deep thoughts.",
            "untouchable midnight rhythm, {user}.",
            "shadows dance, code compiles.",
            "pure nocturnal momentum, {user}.",
            "whispering keys in darkness.",
            "the clock stopped caring.",
            "midnight minimalism at work.",
            "dreaming in syntax tonight.",
            "no alarms, just flow.",
            "gentle quiet, deep focus.",
            "soft instrumental night, {user}.",
            "night breeze and warmth.",
            "sleeping world, working magic.",
            "neon shadows, tranquil thoughts.",
            "another late masterpiece, {user}?",
            "hush now, you're flowing.",
            "midnight clarity hits different."
        ]

        readonly property var easterEggPool: [
            "help I forgot to install kitty",
            "configs looking clean, {user}.",
            "zero warnings, zero stress.",
            "arch btw, {user}.",
            "rice looking sharp today.",
            "60fps state of mind.",
            "dotfiles in harmony.",
            "hyprland smooth today, {user}.",
            "compiling memories, {user}.",
            "neovim buffers in sync.",
            "clean git diff, clean mind.",
            "ricing never truly ends.",
            "wayland buttery smooth today.",
            "alacritty or kitty today?",
            "all tests passing, {user}.",
            "zero lag, infinite aesthetic.",
            "unix philosophy in practice.",
            "custom shaders looking crisp.",
            "pacman -Syu completed clean.",
            "minimalism is the peak."
        ]

        // --- Procedural Slot-Mixer: Prefixes by time category ---
        readonly property var morningPrefixes: [
            "quiet morning,", "warm coffee,", "fresh start,", "morning light,", "early dawn,"
        ]
        readonly property var afternoonPrefixes: [
            "steady pace,", "afternoon breeze,", "smooth {day},", "deep focus,", "midday glow,"
        ]
        readonly property var eveningPrefixes: [
            "golden dusk,", "dim lights,", "evening calm,", "lo-fi tunes,", "sunset glow,"
        ]
        readonly property var lateNightPrefixes: [
            "quiet night,", "midnight hours,", "silent world,", "late glow,", "3am silence,"
        ]

        // --- Procedural Slot-Mixer: Universal cozy closers ---
        readonly property var slotClosers: [
            "sharp mind, {user}.",
            "zero noise.",
            "good vibes only.",
            "keep flowing, {user}.",
            "peace of mind.",
            "pure momentum.",
            "stay cozy, {user}.",
            "clean thoughts.",
            "just lock in.",
            "unmatched rhythm.",
            "stay inspired, {user}."
        ]

        function getTimeCategory() {
            var h = (new Date()).getHours();
            if (h >= 5 && h < 12) return "morning";
            if (h >= 12 && h < 17) return "afternoon";
            if (h >= 17 && h < 22) return "evening";
            return "latenight";
        }

        function resolvePlaceholders(str) {
            if (!str) return "";
            var u = sGreetingEngine.userName;
            var d = sGreetingEngine.dayName;
            return str.replace(/\{user\}/g, u).replace(/\{day\}/g, d);
        }

        function generateCandidate() {
            var cat = getTimeCategory();
            var roll = Math.random();

            // 1. Procedural slot-mixer (~20% chance)
            if (roll < 0.20) {
                var prefixes = sGreetingEngine.eveningPrefixes;
                if (cat === "morning") prefixes = sGreetingEngine.morningPrefixes;
                else if (cat === "afternoon") prefixes = sGreetingEngine.afternoonPrefixes;
                else if (cat === "latenight") prefixes = sGreetingEngine.lateNightPrefixes;

                var p = prefixes[Math.floor(Math.random() * prefixes.length)];
                var c = sGreetingEngine.slotClosers[Math.floor(Math.random() * sGreetingEngine.slotClosers.length)];
                return resolvePlaceholders(p + " " + c);
            }

            // 2. Easter egg / Arch / Rice pool (~15% chance)
            if (roll < 0.35) {
                var egg = sGreetingEngine.easterEggPool[Math.floor(Math.random() * sGreetingEngine.easterEggPool.length)];
                return resolvePlaceholders(egg);
            }

            // 3. Time-matched curated pool (~65% chance)
            var pool = sGreetingEngine.eveningPool;
            if (cat === "morning") pool = sGreetingEngine.morningPool;
            else if (cat === "afternoon") pool = sGreetingEngine.afternoonPool;
            else if (cat === "latenight") pool = sGreetingEngine.lateNightPool;

            var line = pool[Math.floor(Math.random() * pool.length)];
            return resolvePlaceholders(line);
        }

        function shuffle() {
            var candidate = "";
            for (var i = 0; i < 12; ++i) {
                candidate = generateCandidate();
                if (candidate !== sGreetingEngine.currentLine && sGreetingEngine.recentHistory.indexOf(candidate) === -1) {
                    break;
                }
            }
            if (!candidate) {
                candidate = generateCandidate();
            }

            var hist = sGreetingEngine.recentHistory.slice();
            hist.push(candidate);
            if (hist.length > 25) {
                hist.shift();
            }
            sGreetingEngine.recentHistory = hist;
            sGreetingEngine.currentLine = candidate;
            return candidate;
        }

        // Auto-rotate every 15 minutes (900,000 ms)
        Timer {
            interval: 900000
            running: true
            repeat: true
            onTriggered: sGreetingEngine.shuffle()
        }

        Component.onCompleted: {
            sGreetingEngine.shuffle();
        }
    }
    // --- Singletons/SysBackend.qml ---
    Scope {
        id: sSysBackend

        property int batteryCapacity: 100
        property string batteryStatus: "Full"

        readonly property string lyricsCurrentLyric: sLyricsService ? (sLyricsService.currentLine || "") : ""
        readonly property bool lyricsIsSynced: sLyricsService ? sLyricsService.hasLyrics : false
        readonly property string lyricsBackendStatus: (sLyricsService && sLyricsService.hasLyrics) ? "synced" : "idle"

        signal volumeChanged(real volPercentage, bool isMuted)
        signal batteryChanged(int capacity, string status)
        signal brightnessChanged(real brightnessPercentage)
        signal bluetoothChanged(bool connected, string deviceName)

        property var lyricsClientsMap: ({})
        property int activeLyricsClientCount: 0
        function setLyricsClientActive(clientId, active) {
            if (typeof clientId === "boolean") { active = clientId; clientId = "default"; }
            var key = String(clientId || "default")
            var m = Object.assign({}, lyricsClientsMap)
            if (active) m[key] = true
            else delete m[key]
            lyricsClientsMap = m
            activeLyricsClientCount = Object.keys(m).length
        }

        /* ── PipeWire Audio Volume Monitoring ── */
        readonly property var sink: Pipewire.defaultAudioSink
        property real currentVolume: (sink && sink.audio && sink.audio.volume !== undefined) ? sink.audio.volume : (lastVolume >= 0 ? lastVolume : 0.24)
        property bool isMuted: (sink && sink.audio && sink.audio.muted !== undefined) ? sink.audio.muted : lastMuted
        property real lastVolume: -1
        property bool lastMuted: false

        function refreshVolume() {
            if (sSysBackend.sink && sSysBackend.sink.audio) {
                sSysBackend.currentVolume = sSysBackend.sink.audio.volume
                sSysBackend.isMuted = sSysBackend.sink.audio.muted
            }
        }

        PwObjectTracker { objects: [sSysBackend.sink] }
        Connections {
            target: sSysBackend.sink ? sSysBackend.sink.audio : null
            function onVolumeChanged() {
                if (!sSysBackend.sink || !sSysBackend.sink.audio) return
                const vol = sSysBackend.sink.audio.volume
                const isMuted = sSysBackend.sink.audio.muted
                const pct = Math.round(vol * 100)
                sSysBackend.currentVolume = vol
                sSysBackend.isMuted = isMuted
                if (sSysBackend.lastVolume >= 0 && (Math.abs(vol - sSysBackend.lastVolume) >= 0.005 || isMuted !== sSysBackend.lastMuted)) {
                    sSysBackend.volumeChanged(pct, isMuted)
                }
                sSysBackend.lastVolume = vol
                sSysBackend.lastMuted = isMuted
            }
            function onMutedChanged() {
                if (!sSysBackend.sink || !sSysBackend.sink.audio) return
                const vol = sSysBackend.sink.audio.volume
                const isMuted = sSysBackend.sink.audio.muted
                sSysBackend.currentVolume = vol
                sSysBackend.isMuted = isMuted
                sSysBackend.volumeChanged(Math.round(vol * 100), isMuted)
                sSysBackend.lastMuted = isMuted
            }
        }

        property int lastBrightnessPct: -1
        property string backlightDevice: ""
        property int rawBrightness: 0
        property int rawMaxBrightness: 100
        FolderListModel {
            id: sbBacklightScanner
            folder: sSysBackend.backlightDevice === "" ? "file:///sys/class/backlight" : ""
            showDirs: true; showFiles: false; showDotAndDotDot: false
            onCountChanged: {
                if (count > 0 && sSysBackend.backlightDevice === "") {
                    let chosen = get(0, "fileName")
                    for (let i = 0; i < count; i++) {
                        const name = get(i, "fileName")
                        if (name.indexOf("intel") !== -1 || name.indexOf("amdgpu") !== -1 || name.indexOf("apple") !== -1) {
                            chosen = name; break
                        }
                    }
                    sSysBackend.backlightDevice = chosen
                }
            }
        }
        FileView {
            id: sbMaxBrightFile
            path: sSysBackend.backlightDevice !== "" ? ("/sys/class/backlight/" + sSysBackend.backlightDevice + "/max_brightness") : ""
            printErrors: false
            onLoaded: { const v = parseInt(text().trim(), 10); if (!isNaN(v) && v > 0) { sSysBackend.rawMaxBrightness = v; sSysBackend._updateBrightnessPct() } }
        }
        FileView {
            id: sbBrightFile
            path: sSysBackend.backlightDevice !== "" ? ("/sys/class/backlight/" + sSysBackend.backlightDevice + "/brightness") : ""
            watchChanges: true; printErrors: false
            onFileChanged: reload()
            onLoaded: { const v = parseInt(text().trim(), 10); if (!isNaN(v)) { sSysBackend.rawBrightness = v; sSysBackend._updateBrightnessPct() } }
        }
        function _updateBrightnessPct() {
            if (sSysBackend.rawMaxBrightness <= 0) return
            const pct = Math.max(0, Math.min(100, Math.round((sSysBackend.rawBrightness / sSysBackend.rawMaxBrightness) * 100)))
            if (sSysBackend.lastBrightnessPct >= 0 && Math.abs(pct - sSysBackend.lastBrightnessPct) >= 1) {
                sSysBackend.brightnessChanged(pct / 100.0)
            }
            sSysBackend.lastBrightnessPct = pct
        }
    }
    // --- Singletons/HudService.qml ---
    /**
     * HudService: Centralized state manager for the Dynamic Island Morphing HUD.
     * Detects volume, brightness, track change, and battery status events,
     * maintaining a unified state machine with auto-dismiss timers.
     */
    Scope {
        id: sHudService

        property bool active: false
        property string mode: "volume" // "volume" | "brightness" | "track" | "battery"
        property real value: 0.0        // 0.0 to 1.0
        property string text: ""        // e.g. "65%", "MUTED"
        property string title: ""       // e.g. "Do I Wanna Know?"
        property string subText: ""     // e.g. "Arctic Monkeys"
        property bool muted: false
        property string icon: ""
        property string artUrl: ""

        // Auto-dismiss timer
        Timer {
            id: hideTimer
            interval: 2200
            onTriggered: sHudService.active = false
        }

        function trigger(newMode, newVal, newText, newTitle, newSubText, isMuted, newIcon, newArt, timeoutMs) {
            sHudService.mode = newMode
            sHudService.value = Math.max(0, Math.min(1.0, newVal || 0.0))
            sHudService.text = newText || ""
            sHudService.title = newTitle || ""
            sHudService.subText = newSubText || ""
            sHudService.muted = isMuted || false
            sHudService.icon = newIcon || ""
            sHudService.artUrl = newArt || ""
            sHudService.active = true

            hideTimer.interval = timeoutMs || 2200
            hideTimer.restart()
        }

        function dismiss() {
            hideTimer.stop()
            sHudService.active = false
        }

        /* ── 1. Audio Sink (Pipewire) Monitoring ─────────────────────────── */
        readonly property var sink: Pipewire.defaultAudioSink
        property real lastVolume: -1
        property bool lastMuted: false

        function getVolumeIcon(vol, isMuted) {
            if (isMuted || vol <= 0.01) return "volume_off"
            if (vol < 0.35) return "volume_mute"
            if (vol < 0.70) return "volume_down"
            return "volume_up"
        }

        Connections {
            target: sHudService.enabled && sHudService.sink ? sHudService.sink.audio : null
            function onVolumeChanged() {
                if (!sHudService.sink || !sHudService.sink.audio) return
                const v = sHudService.sink.audio.volume
                const m = sHudService.sink.audio.muted
                if (sHudService.lastVolume >= 0 && Math.abs(v - sHudService.lastVolume) > 0.005) {
                    sHudService.trigger(
                        "volume",
                        v,
                        m ? "MUTED" : Math.round(v * 100) + "%",
                        "Volume",
                        "",
                        m,
                        sHudService.getVolumeIcon(v, m),
                        "",
                        2200
                    )
                }
                sHudService.lastVolume = v
            }
            function onMutedChanged() {
                if (!sHudService.sink || !sHudService.sink.audio) return
                const v = sHudService.sink.audio.volume
                const m = sHudService.sink.audio.muted
                if (sHudService.lastVolume >= 0 && m !== sHudService.lastMuted) {
                    sHudService.trigger(
                        "volume",
                        v,
                        m ? "MUTED" : Math.round(v * 100) + "%",
                        "Volume",
                        "",
                        m,
                        sHudService.getVolumeIcon(v, m),
                        "",
                        2200
                    )
                }
                sHudService.lastMuted = m
            }
        }

        /* ── 2. Brightness Monitoring ─────────────────────────────────────── */
        property bool enabled: false
        property int lastBrightnessPct: -1

        Connections {
            target: sSysBackend
            function onBrightnessChanged(frac) {
                if (!sHudService.enabled) return
                const pct = Math.round(frac * 100)
                if (sHudService.lastBrightnessPct >= 0 && Math.abs(pct - sHudService.lastBrightnessPct) >= 1) {
                    sHudService.trigger("brightness", frac, pct + "%", "Brightness", "", false, "light_mode", "", 2200)
                }
                sHudService.lastBrightnessPct = pct
            }
        }


        /* ── 3. MPRIS Track Change Monitoring ─────────────────────────────── */
        readonly property var players: Mpris.players.values !== undefined ? Mpris.players.values : Mpris.players
        property var activePlayer: null
        property string lastTrackTitle: ""

        function resolveActivePlayer() {
            if (!sHudService.players || sHudService.players.length === 0) return null
            for (let i = 0; i < sHudService.players.length; i++) {
                if (sHudService.players[i].playbackState === MprisPlaybackState.Playing)
                    return sHudService.players[i]
            }
            for (let i = 0; i < sHudService.players.length; i++) {
                if (sHudService.players[i].playbackState === MprisPlaybackState.Paused
                    && (sHudService.players[i].trackTitle || "").length > 0)
                    return sHudService.players[i]
            }
            return sHudService.players[0]
        }

        Timer {
            interval: 1000
            repeat: true
            running: sHudService.enabled
            triggeredOnStart: true
            onTriggered: {
                sHudService.activePlayer = sHudService.resolveActivePlayer()
                if (sHudService.activePlayer) {
                    const title = (sHudService.activePlayer.trackTitle || "").trim()
                    const artist = (sHudService.activePlayer.trackArtist || "").trim()
                    const art = (sHudService.activePlayer.trackArtUrl || "").trim()
                    const isPlaying = sHudService.activePlayer.playbackState === MprisPlaybackState.Playing

                    if (title.length > 0 && title !== sHudService.lastTrackTitle && isPlaying && sHudService.lastTrackTitle !== "") {
                        sHudService.trigger(
                            "track",
                            1.0,
                            "Now Playing",
                            title,
                            artist,
                            false,
                            "music_note",
                            art,
                            3400
                        )
                    }
                    sHudService.lastTrackTitle = title
                }
            }
        }

        /* ── 4. UPower Battery / Charging Monitoring ─────────────────────── */
        readonly property var displayDevice: UPower.displayDevice
        property bool lastCharging: false
        property bool initialBatterySeen: false

        Connections {
            target: sHudService.enabled && sHudService.displayDevice ? sHudService.displayDevice : null
            function onStateChanged() {
                if (!sHudService.displayDevice) return
                const st = sHudService.displayDevice.state
                const ch = (st === UPowerDeviceState.Charging)
                const pct = Math.round((sHudService.displayDevice.percentage || 0) * 100)
                if (sHudService.initialBatterySeen && ch !== sHudService.lastCharging) {
                    sHudService.trigger(
                        "battery",
                        (sHudService.displayDevice.percentage || 0),
                        pct + "%",
                        ch ? "Charger Connected" : "On Battery Power",
                        ch ? "Charging in progress" : (pct + "% remaining"),
                        false,
                        ch ? "battery_charging_full" : "battery_full",
                        "",
                        2800
                    )
                }
                sHudService.lastCharging = ch
                sHudService.initialBatterySeen = true
            }
        }
    }
    // --- Singletons/LockTransition.qml ---
    /**
     * LockTransition.qml
     *
     * Singleton that drives the unified single-timeline lock/unlock transition.
     * Stage is the WlSessionLockSurface itself (lock-first architecture).
     */
    Scope {
        id: sLockTransition

        // "idle" | "locking" | "locked" | "unlocking"
        property string phase: "idle"
        property real t: 0.0 // lock timeline in ms (0 -> 1250)
        property real u: 0.0 // unlock timeline in ms (0 -> 1650)

        // Configuration
        property bool lockSync: true
        property real durationScale: 1.0
        property bool reducedMotion: false
        property bool debugTimeline: false

        readonly property string home: Quickshell.env("HOME") || ""
        readonly property string cacheDir: sLockTransition.home + "/.cache/carbon"
        readonly property string configPath: sLockTransition.home + "/.config/hypr/carbon-lockscreen.json"

        readonly property real lockTotalDuration: 1300.0
        readonly property real unlockHandoffTime: 1250.0
        readonly property real unlockTotalDuration: 1800.0
        readonly property string screenshotPath: ""

        // Legacy signals for lockSync: false compatibility
        signal handoffToSessionLock()
        signal unlockComplete()
        signal unlockAnimationFinished()

        // First-frame safety flag
        property bool lockSurfaceReady: false
        property bool unlockFinishedSignaled: false

        // Timing diagnostics for QSG_RENDER_TIMING / debug HUD
        property real lastFrameTimeMs: 16.6
        property real minFrameTimeMs: 999.0
        property real maxFrameTimeMs: 0.0
        property real avgFrameTimeMs: 16.6
        property int frameCount: 0
        property real totalFrameTimeMs: 0.0

        function resetTimingStats() {
            sLockTransition.minFrameTimeMs = 999.0
            sLockTransition.maxFrameTimeMs = 0.0
            sLockTransition.totalFrameTimeMs = 0.0
            sLockTransition.frameCount = 0
            sLockTransition.avgFrameTimeMs = 16.6
            sLockTransition.lastFrameTimeMs = 16.6
        }

        FileView {
            id: sLockTransition_cfgFile
            path: sLockTransition.configPath
            watchChanges: true
            onFileChanged: sLockTransition.reloadConfig()
            onLoaded: sLockTransition.reloadConfig()
        }

        function reloadConfig() {
            try {
                const txt = sLockTransition_cfgFile.text().trim()
                if (txt.length > 0) {
                    const parsed = JSON.parse(txt)
                    if (parsed.transition) {
                        if (parsed.transition.lockSync !== undefined)
                            sLockTransition.lockSync = Boolean(parsed.transition.lockSync)
                        if (parsed.transition.durationScale !== undefined)
                            sLockTransition.durationScale = Math.max(0.1, Number(parsed.transition.durationScale) || 1.0)
                        if (parsed.transition.reducedMotion !== undefined)
                            sLockTransition.reducedMotion = Boolean(parsed.transition.reducedMotion)
                        if (parsed.transition.debug !== undefined)
                            sLockTransition.debugTimeline = Boolean(parsed.transition.debug)
                    }
                }
            } catch (e) {
                console.log("[LockTransition] Error loading config:", e)
            }
        }

        Component.onCompleted: {
            sLockTransition.reloadConfig()
            sLockTransition.ensureBlurredWallpaper()
        }

        // Ensure blurred wallpaper exists on disk once
        function ensureBlurredWallpaper() {
            var scaled = sLockTransition.cacheDir + "/wallpaper_scaled.jpg"
            var blurred = sLockTransition.cacheDir + "/wallpaper_blurred.jpg"
            wpBlurCheckProc.command = ["sh", "-c", "if [ ! -s \"" + blurred + "\" ] || [ \"" + blurred + "\" -ot \"" + scaled + "\" ]; then magick \"" + scaled + "\" -resize 25% -blur 0x16 -resize 1366x768! -fill '#050508' -colorize 55% -quality 85 \"" + blurred + "\" 2>/dev/null || true; fi"]
            wpBlurCheckProc.running = true
        }

        Process {
            id: wpBlurCheckProc
            command: []
        }

        // Single FrameAnimation driving the continuous timeline
        FrameAnimation {
            id: timeDriver
            running: (sLockTransition.phase === "locking" && sLockTransition.lockSurfaceReady) || sLockTransition.phase === "unlocking" || sLockTransition.phase === "post_unlock"
            onTriggered: {
                var fMs = frameTime * 1000.0
                sLockTransition.lastFrameTimeMs = fMs
                sLockTransition.frameCount++
                sLockTransition.totalFrameTimeMs += fMs
                sLockTransition.avgFrameTimeMs = sLockTransition.totalFrameTimeMs / sLockTransition.frameCount
                if (fMs < sLockTransition.minFrameTimeMs) sLockTransition.minFrameTimeMs = fMs
                if (fMs > sLockTransition.maxFrameTimeMs) sLockTransition.maxFrameTimeMs = fMs

                var dt = fMs / Math.max(0.1, sLockTransition.durationScale)

                if (sLockTransition.phase === "locking") {
                    sLockTransition.t += dt
                    if (sLockTransition.t >= sLockTransition.lockTotalDuration) {
                        sLockTransition.t = sLockTransition.lockTotalDuration
                        sLockTransition.phase = "locked"
                        console.log("[LockTransition] Lock timeline complete. Stats: min=" + sLockTransition.minFrameTimeMs.toFixed(1) + "ms avg=" + sLockTransition.avgFrameTimeMs.toFixed(1) + "ms max=" + sLockTransition.maxFrameTimeMs.toFixed(1) + "ms")
                    }
                } else if (sLockTransition.phase === "unlocking") {
                    sLockTransition.u += dt
                    if (sLockTransition.u >= sLockTransition.unlockHandoffTime && !sLockTransition.unlockFinishedSignaled) {
                        sLockTransition.unlockFinishedSignaled = true
                        sLockTransition.phase = "post_unlock"
                        console.log("[LockTransition] Unlock handoff reached at " + sLockTransition.u.toFixed(0) + "ms -> releasing session lock to post_unlock overlay")
                        sLockTransition.unlockAnimationFinished()
                    }
                } else if (sLockTransition.phase === "post_unlock") {
                    sLockTransition.u += dt
                    if (sLockTransition.u >= sLockTransition.unlockTotalDuration) {
                        sLockTransition.u = sLockTransition.unlockTotalDuration
                        console.log("[LockTransition] Post-unlock desktop reveal complete. Stats: min=" + sLockTransition.minFrameTimeMs.toFixed(1) + "ms avg=" + sLockTransition.avgFrameTimeMs.toFixed(1) + "ms max=" + sLockTransition.maxFrameTimeMs.toFixed(1) + "ms")
                        sLockTransition.finishUnlock()
                    }
                }
            }
        }

        // Called by LockSurface on its first frameSwapped (First-Frame Safety)
        function notifyLockSurfaceReady() {
            if (!sLockTransition.lockSurfaceReady) {
                sLockTransition.lockSurfaceReady = true
                console.log("[LockTransition] LockSurface first frame presented -> starting t timeline")
            }
        }

        function startLock(isSystem) {
            if (sLockTransition.phase === "locking" || sLockTransition.phase === "locked") return

            if (!sLockTransition.lockSync) {
                sLockTransition.phase = "locked"
                sLockTransition.t = sLockTransition.lockTotalDuration
                sLockTransition.handoffToSessionLock()
                return
            }

            sLockTransition.resetTimingStats()
            sLockTransition.lockSurfaceReady = false
            sLockTransition.t = 0.0
            sLockTransition.u = 0.0
            sLockTransition.phase = "locking"
        }

        Timer {
            id: unlockWatchdogTimer
            interval: 2500
            repeat: false
            onTriggered: {
                if (sLockTransition.phase === "unlocking" || sLockTransition.phase === "post_unlock") {
                    console.log("[LockTransition] Watchdog timeout (2.5s) triggered -> releasing lock safely")
                    sLockTransition.finishUnlock()
                }
            }
        }

        function startUnlock() {
            if (sLockTransition.phase === "unlocking" || sLockTransition.phase === "post_unlock" || sLockTransition.phase === "idle") return

            if (!sLockTransition.lockSync) {
                sLockTransition.phase = "idle"
                sLockTransition.t = 0.0
                sLockTransition.u = 0.0
                sLockTransition.unlockComplete()
                return
            }

            sLockTransition.resetTimingStats()
            sLockTransition.u = 0.0
            sLockTransition.unlockFinishedSignaled = false
            sLockTransition.phase = "unlocking"
            unlockWatchdogTimer.restart()
        }

        function finishUnlock() {
            unlockWatchdogTimer.stop()
            sLockTransition.phase = "idle"
            sLockTransition.t = 0.0
            sLockTransition.u = 0.0
            sLockTransition.lockSurfaceReady = false
            sLockTransition.unlockFinishedSignaled = false
            sLockTransition.unlockComplete()
        }

        function cancelLock() {
            sLockTransition.phase = "idle"
            sLockTransition.t = 0.0
            sLockTransition.u = 0.0
            sLockTransition.lockSurfaceReady = false
        }

        function testLock() {
            startLock(false)
        }

        function testUnlock() {
            startUnlock()
        }
    }
    // --- Singletons/WifiController.qml ---
    Scope {
        id: sWifiController

        readonly property bool supported: true
        readonly property bool readOnly: false
        property bool available: true
        property bool enabled: true
        property bool busy: false
        property bool scanning: false

        property string currentSsid: ""
        property int currentSignal: 0
        property string currentSecurity: ""
        property string infoMessage: ""
        property string errorMessage: ""
        readonly property string unsupportedReason: ""

        readonly property string statusText: {
            if (!sWifiController.available) return "Unavailable";
            if (!sWifiController.enabled) return "Off";
            if (sWifiController.busy) return "Working...";
            if (sWifiController.currentSsid.length > 0) return sWifiController.currentSsid;
            if (sWifiController.scanning) return "Scanning...";
            return "Disconnected";
        }

        property var networks: []
        property var savedConnections: []

        function clearMessages() {
            sWifiController.infoMessage = "";
            sWifiController.errorMessage = "";
        }

        function refreshState() {
            if (!stateProc.running)
                stateProc.running = true;
        }

        function refreshNetworks(rescan) {
            if (rescan && !rescanProc.running) {
                sWifiController.scanning = true;
                rescanProc.running = true;
            } else if (!networksProc.running) {
                sWifiController.scanning = true;
                networksProc.running = true;
            }
        }

        function setEnabled(nextEnabled) {
            sWifiController.busy = true;
            clearMessages();
            var cmd = nextEnabled ? "nmcli radio wifi on" : "nmcli radio wifi off";
            var p = simpleProcComponent.createObject(sWifiController, {
                "cmd": cmd,
                "onFinishedCallback": function(success) {
                    sWifiController.busy = false;
                    sWifiController.enabled = nextEnabled;
                    sWifiController.refreshState();
                    if (nextEnabled) sWifiController.refreshNetworks(true);
                }
            });
            if (p) p.start();
        }

        function disconnectCurrent() {
            if (sWifiController.currentSsid.length === 0) return;
            sWifiController.busy = true;
            clearMessages();
            var cmd = "nmcli dev disconnect wlan0 2>/dev/null || nmcli con down id \"" + sWifiController.currentSsid + "\" 2>/dev/null";
            var p = simpleProcComponent.createObject(sWifiController, {
                "cmd": cmd,
                "onFinishedCallback": function(success) {
                    sWifiController.busy = false;
                    sWifiController.currentSsid = "";
                    sWifiController.refreshState();
                }
            });
            if (p) p.start();
        }

        function connectToNetwork(ssid, password) {
            if (!ssid || ssid.length === 0) return;
            sWifiController.busy = true;
            clearMessages();
            var cmd = "";
            if (password && password.length > 0) {
                cmd = "nmcli dev wifi connect \"" + ssid + "\" password \"" + password.replace(/"/g, '\\"') + "\"";
            } else {
                cmd = "nmcli dev wifi connect \"" + ssid + "\" 2>/dev/null || nmcli con up id \"" + ssid + "\"";
            }

            var p = simpleProcComponent.createObject(sWifiController, {
                "cmd": cmd,
                "onFinishedCallback": function(success, stdoutText, stderrText) {
                    sWifiController.busy = false;
                    if (success) {
                        sWifiController.infoMessage = "Connected to " + ssid;
                        sWifiController.currentSsid = ssid;
                        sWifiController.refreshState();
                        sWifiController.refreshNetworks(false);
                    } else {
                        sWifiController.errorMessage = stderrText && stderrText.length > 0 ? stderrText.trim() : "Failed to connect to " + ssid;
                        sWifiController.refreshState();
                    }
                }
            });
            if (p) p.start();
        }

        Process {
            id: stateProc
            command: ["bash", "-c", "echo '===RADIO==='; nmcli radio wifi 2>/dev/null; echo '===DEV==='; nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | grep '^wifi:'"]
            stdout: StdioCollector {
                onTextChanged: {
                    if (text && text.length > 0) {
                        sWifiController.parseState(text);
                    }
                }
            }
        }

        Process {
            id: rescanProc
            command: ["nmcli", "dev", "wifi", "rescan"]
            onExited: {
                networksProc.running = false;
                networksProc.running = true;
            }
        }

        Process {
            id: networksProc
            command: ["bash", "-c", "echo '===SAVED==='; nmcli -t -f NAME,TYPE con show 2>/dev/null | grep -E ':802-11-wireless|:wifi'; echo '===WIFI==='; nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY,BSSID dev wifi list 2>/dev/null"]
            stdout: StdioCollector {
                onTextChanged: {
                    if (text && text.length > 0) {
                        sWifiController.parseNetworks(text);
                    }
                }
            }
            onExited: {
                sWifiController.scanning = false;
            }
        }

        function parseState(raw) {
            var lines = raw.split("\n");
            var section = "";
            var radioOn = true;
            var activeConn = "";
            var hasWifiDev = false;

            for (var i = 0; i < lines.length; i++) {
                var line = lines[i].trim();
                if (line === "===RADIO===") {
                    section = "radio";
                    continue;
                } else if (line === "===DEV===") {
                    section = "dev";
                    continue;
                }

                if (section === "radio" && line.length > 0) {
                    radioOn = (line === "enabled");
                } else if (section === "dev" && line.length > 0) {
                    hasWifiDev = true;
                    var parts = line.split(":");
                    if (parts.length >= 3 && parts[1] === "connected") {
                        activeConn = parts.slice(2).join(":");
                    }
                }
            }

            sWifiController.available = hasWifiDev;
            sWifiController.enabled = radioOn;
            if (activeConn.length > 0) {
                sWifiController.currentSsid = activeConn;
            } else if (!sWifiController.busy) {
                sWifiController.currentSsid = "";
            }
        }

        function parseNetworks(raw) {
            var lines = raw.split("\n");
            var section = "";
            var savedMap = {};
            var netList = [];
            var seenSsids = {};

            for (var i = 0; i < lines.length; i++) {
                var line = lines[i].trim();
                if (line === "===SAVED===") {
                    section = "saved";
                    continue;
                } else if (line === "===WIFI===") {
                    section = "wifi";
                    continue;
                }

                if (section === "saved" && line.length > 0) {
                    var colonIdx = line.indexOf(":");
                    if (colonIdx > 0) {
                        var sName = line.substring(0, colonIdx).trim();
                        savedMap[sName] = true;
                    }
                } else if (section === "wifi" && line.length > 0) {
                    var cleanLine = line.replace(/\\:/g, "__COLON__");
                    var parts = cleanLine.split(":");
                    if (parts.length >= 5) {
                        var inUse = parts[0].trim() === "*";
                        var ssid = parts[1].replace(/__COLON__/g, ":").trim();
                        var sig = parseInt(parts[2]) || 0;
                        var sec = parts[3].trim();
                        var bssid = parts[4].replace(/__COLON__/g, ":").trim();

                        if (ssid.length === 0 || ssid === "--")
                            continue;

                        var isSaved = !!savedMap[ssid];
                        var isSecured = (sec.length > 0 && sec !== "--");

                        if (inUse) {
                            sWifiController.currentSsid = ssid;
                            sWifiController.currentSignal = sig;
                            sWifiController.currentSecurity = sec;
                        }

                        if (seenSsids[ssid]) {
                            var existing = seenSsids[ssid];
                            if (inUse) existing.connected = true;
                            if (sig > existing.signal) existing.signal = sig;
                            continue;
                        }

                        var item = {
                            "ssid": ssid,
                            "bssid": bssid,
                            "signal": sig,
                            "secure": isSecured,
                            "security": sec,
                            "type": isSecured ? (sec.toLowerCase().indexOf("wpa") !== -1 ? "wpa-psk" : "secured") : "open",
                            "savedConnection": isSaved,
                            "connected": inUse
                        };
                        seenSsids[ssid] = item;
                        netList.push(item);
                    }
                }
            }

            netList.sort(function(a, b) {
                if (a.connected !== b.connected) return a.connected ? -1 : 1;
                if (a.savedConnection !== b.savedConnection) return a.savedConnection ? -1 : 1;
                return b.signal - a.signal;
            });

            sWifiController.networks = netList;
            sWifiController.savedConnections = Object.keys(savedMap);
        }

        Component {
            id: simpleProcComponent
            Process {
                id: p
                property string cmd: ""
                property var onFinishedCallback: null
                property string outText: ""
                property string errText: ""

                command: ["bash", "-c", cmd]
                stdout: StdioCollector {
                    onTextChanged: { if (text) p.outText += text; }
                }
                stderr: StdioCollector {
                    onTextChanged: { if (text) p.errText += text; }
                }
                onExited: (code, status) => {
                    if (p.onFinishedCallback) {
                        p.onFinishedCallback(code === 0, p.outText, p.errText);
                    }
                    p.destroy();
                }
                function start() { p.running = true; }
            }
        }

        Connections {
            target: Networking
            function onWifiEnabledChanged() {
                sWifiController.enabled = Networking.wifiEnabled
                sWifiController.refreshState()
            }
        }
        Component.onCompleted: {
            sWifiController.enabled = Networking.wifiEnabled
            sWifiController.refreshState()
        }
    }
    // --- Singletons/SystemServices.qml ---
    Scope {
        id: sSystemServices

        property var cavaLevels: [0, 0, 0, 0, 0]
        property int cavaActiveClients: 0
        readonly property string cavaConfPath: (Quickshell.env("HOME") || "") + "/.config/hypr/cava-island.conf"

        signal brightnessSnapshotReady(real value, string errorString)
        signal brightnessSetFinished(real value, bool success, string errorString)
        signal volumeSnapshotReady(real value, bool muted, string errorString)
        signal volumeSetFinished(real value, bool success, string errorString)
        signal systemStatsReady(real cpuUsage, real ramUsage, string errorString)
        signal tlpStateReady(bool available, string profile, string output, string errorString)
        signal tlpSetFinished(bool success, int exitCode, string output, string errorString)
        signal hyprlandSnapshotReady(string requestId, string subject, string payloadJson, string errorString)
        signal wallpaperThumbnailFinished(string sourcePath, string finishedCachePath, bool cacheAvailable, bool updated, string errorString)

        property bool cavaShouldRun: false

        Timer {
            id: cavaStopGraceTimer
            interval: 2500
            repeat: false
            onTriggered: {
                if (sSystemServices.cavaActiveClients <= 0) {
                    sSystemServices.cavaShouldRun = false;
                }
            }
        }

        onCavaActiveClientsChanged: {
            if (sSystemServices.cavaActiveClients > 0) {
                cavaStopGraceTimer.stop();
                sSystemServices.cavaShouldRun = true;
            } else {
                cavaStopGraceTimer.restart();
            }
        }

        function setCavaClientActive(clientIdOrActive, active) {
            if (typeof clientIdOrActive === "boolean") {
                if (clientIdOrActive) sSystemServices.cavaActiveClients = Math.max(1, sSystemServices.cavaActiveClients + 1);
                else sSystemServices.cavaActiveClients = Math.max(0, sSystemServices.cavaActiveClients - 1);
            } else {
                if (active) sSystemServices.cavaActiveClients = Math.max(1, sSystemServices.cavaActiveClients + 1);
                else sSystemServices.cavaActiveClients = Math.max(0, sSystemServices.cavaActiveClients - 1);
            }
        }

        Process {
            id: cavaProc
            command: ["cava", "-p", sSystemServices.cavaConfPath]
            running: sSystemServices.cavaShouldRun
            stdout: SplitParser {
                splitMarker: "\n"
                onRead: line => {
                    var trimmed = line.trim();
                    if (trimmed.length === 0) return;
                    var parts = trimmed.split(";");
                    if (parts.length >= 4) {
                        var arr = [];
                        for (var i = 0; i < Math.min(5, parts.length); i++) {
                            var val = parseFloat(parts[i]) || 0;
                            arr.push(Math.max(0.0, Math.min(1.0, val / 100.0)));
                        }
                        while (arr.length < 5) arr.push(0.0);
                        sSystemServices.cavaLevels = arr;
                    }
                }
            }
        }

        // --- Brightness ---
        function requestBrightness() {
            brightnessProc.running = false;
            brightnessProc.running = true;
        }

        Process {
            id: brightnessProc
            command: ["bash", "-c", "brightnessctl -m 2>/dev/null | head -n1 | cut -d',' -f4 | tr -d '%' || echo '100'"]
            stdout: StdioCollector {
                onTextChanged: {
                    if (text && text.trim().length > 0) {
                        var val = parseFloat(text.trim()) / 100.0;
                        sSystemServices.brightnessSnapshotReady(isNaN(val) ? 1.0 : val, "");
                    }
                }
            }
        }

        function setBrightness(value) {
            var pct = Math.round(Math.max(0, Math.min(1, value)) * 100);
            var p = setBrightnessComponent.createObject(sSystemServices, { "targetVal": value, "pct": pct });
            if (p) p.start();
        }

        Component {
            id: setBrightnessComponent
            Process {
                id: sSystemServices_proc
                property real targetVal: 1.0
                property int pct: 100
                command: ["brightnessctl", "set", pct + "%"]
                onExited: (code, status) => {
                    sSystemServices.brightnessSetFinished(targetVal, code === 0, code === 0 ? "" : "Failed to set brightness");
                    sSystemServices_proc.destroy();
                }
                function start() { sSystemServices_proc.running = true; }
            }
        }

        // --- Volume ---
        function requestVolume() {
            if (typeof sSysBackend !== "undefined" && sSysBackend && sSysBackend.currentVolume >= 0) {
                sSystemServices.volumeSnapshotReady(sSysBackend.currentVolume, sSysBackend.isMuted, "");
            }
            volumeProc.running = false;
            volumeProc.running = true;
        }

        Process {
            id: volumeProc
            command: ["bash", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.50'"]
            stdout: StdioCollector {
                onTextChanged: {
                    if (text && text.trim().length > 0) {
                        var t = text.trim();
                        var isMuted = t.indexOf("[MUTED]") !== -1;
                        var match = t.match(/([0-9]+(\.[0-9]+)?)/);
                        var val = match ? parseFloat(match[1]) : 0.5;
                        if (val > 1.0) val = val / 100.0;
                        sSystemServices.volumeSnapshotReady(val, isMuted, "");
                    }
                }
            }
        }

        function setVolume(value) {
            var clamped = Math.max(0, Math.min(1.5, value));
            if (typeof sSysBackend !== "undefined" && sSysBackend && sSysBackend.sink && sSysBackend.sink.audio) {
                try {
                    sSysBackend.sink.audio.muted = false;
                    sSysBackend.sink.audio.volume = clamped;
                } catch (e) {}
            }
            var p = setVolumeComponent.createObject(sSystemServices, { "targetVal": clamped });
            if (p) p.start();
        }

        Component {
            id: setVolumeComponent
            Process {
                id: sSystemServices_proc
                property real targetVal: 0.5
                command: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", targetVal.toFixed(2)]
                onExited: (code, status) => {
                    sSystemServices.volumeSetFinished(targetVal, code === 0, code === 0 ? "" : "Failed to set volume");
                    sSystemServices_proc.destroy();
                }
                function start() { sSystemServices_proc.running = true; }
            }
        }

        // --- System Stats (CPU / RAM) ---
        function requestSystemStats() {
            statsProc.running = false;
            statsProc.running = true;
        }

        Process {
            id: statsProc
            command: ["bash", "-c", "python3 -c \"import psutil; print(f'{psutil.cpu_percent()/100.0:.2f} {psutil.virtual_memory().percent/100.0:.2f}')\" 2>/dev/null || awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{printf \\\"0.05 %.2f\\\\n\\\", (t-a)/t}' /proc/meminfo"]
            stdout: StdioCollector {
                onTextChanged: {
                    if (text && text.trim().length > 0) {
                        var parts = text.trim().split(/\s+/);
                        if (parts.length >= 2) {
                            var cpu = parseFloat(parts[0]);
                            var ram = parseFloat(parts[1]);
                            sSystemServices.systemStatsReady(isNaN(cpu) ? 0.0 : cpu, isNaN(ram) ? 0.0 : ram, "");
                        }
                    }
                }
            }
        }

        // --- Power Profiles / TLP ---
        function requestTlpState() {
            tlpStateProc.running = false;
            tlpStateProc.running = true;
        }

        Process {
            id: tlpStateProc
            command: ["bash", "-c", "powerprofilesctl get 2>/dev/null || echo 'balanced'"]
            stdout: StdioCollector {
                onTextChanged: {
                    if (text && text.trim().length > 0) {
                        var profile = text.trim();
                        sSystemServices.tlpStateReady(true, profile, profile, "");
                    }
                }
            }
        }

        function cancelTlpApply() {
            // no-op or cancel active setter
        }

        function setTlpMode(mode, sudoPassword, ask) {
            var p = setTlpComponent.createObject(sSystemServices, { "mode": mode });
            if (p) p.start();
        }

        Component {
            id: setTlpComponent
            Process {
                id: sSystemServices_proc
                property string mode: "balanced"
                command: ["powerprofilesctl", "set", mode]
                onExited: (code, status) => {
                    sSystemServices.tlpSetFinished(code === 0, code, mode, code === 0 ? "" : "Failed to set power profile");
                    sSystemServices_proc.destroy();
                }
                function start() { sSystemServices_proc.running = true; }
            }
        }

        // --- Hyprland Snapshots ---
        function requestHyprlandSnapshot(requestId, subject) {
            var p = hyprSnapshotComponent.createObject(sSystemServices, {
                "requestId": requestId,
                "subject": subject
            });
            if (p) p.start();
        }

        Component {
            id: hyprSnapshotComponent
            Process {
                id: sSystemServices_proc
                property string requestId: ""
                property string subject: ""
                property string outputData: ""
                command: ["hyprctl", "-j", subject]
                stdout: SplitParser {
                    onRead: (chunk) => { sSystemServices_proc.outputData += chunk + "\n"; }
                }
                onExited: (code, status) => {
                    sSystemServices.hyprlandSnapshotReady(requestId, subject, code === 0 ? outputData : "[]", code === 0 ? "" : "hyprctl exited with " + code);
                    sSystemServices_proc.destroy();
                }
                function start() {
                    sSystemServices_proc.running = true;
                }
            }
        }

        // --- Wallpaper Thumbnails ---
        function generateWallpaperThumbnail(sourcePath, cachePath, cacheDir, targetWidth, targetHeight, quality) {
            var p = thumbnailComponent.createObject(sSystemServices, {
                "sourcePath": sourcePath,
                "cachePath": cachePath,
                "cacheDir": cacheDir,
                "targetWidth": targetWidth,
                "targetHeight": targetHeight,
                "quality": quality
            });
            if (p) p.start();
        }

        Component {
            id: thumbnailComponent
            Process {
                id: thumbProc
                property string sourcePath: ""
                property string cachePath: ""
                property string cacheDir: ""
                property int targetWidth: 640
                property int targetHeight: 360
                property int quality: 80

                command: [
                    "bash", "-c",
                    "mkdir -p \"$1\"\n" +
                    "magick \"$2\" -auto-orient -resize \"${3}x${4}^\" -gravity center -extent \"${3}x${4}\" -quality \"$5\" \"$6\" 2>/dev/null || cp -f \"$2\" \"$6\" 2>/dev/null\n",
                    "thumb-worker",
                    cacheDir,
                    sourcePath,
                    String(targetWidth),
                    String(targetHeight),
                    String(quality),
                    cachePath
                ]

                onExited: (code, status) => {
                    sSystemServices.wallpaperThumbnailFinished(sourcePath, cachePath, code === 0, code === 0, code === 0 ? "" : "Failed thumbnail generation");
                    thumbProc.destroy();
                }

                function start() {
                    thumbProc.running = true;
                }
            }
        }
    }
}
