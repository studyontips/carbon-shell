-- ==============================================================================
-- CARBON SHELL — LOOK AND FEEL CONFIGURATION (LUA)
-- Location: ~/.config/hypr/carbon/looknfeel.lua
-- ==============================================================================

local c = {
    outline            = "rgba(899296ff)",
    outline_variant    = "rgba(40484bff)",
    on_secondary_container = "rgba(cee6f0ff)",
    secondary          = "rgba(b3cad3ff)",
    source_color       = "rgba(0e3c48ff)",
}

hl.config({
    general = {
        gaps_in         = 5,
        gaps_out        = 5,
        border_size     = 1,
        col = {
            active_border   = c.outline,
            inactive_border = c.outline_variant,
        },
        resize_on_border = false,
        allow_tearing    = true,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 12,
        rounding_power   = 2,
        active_opacity   = 0.90,
        inactive_opacity = 0.85,
        dim_inactive     = false,
        dim_special      = 0.3,

        shadow = {
            enabled      = true,
            range        = 20,
            render_power = 2,
            color        = "rgba(1a1a1aee)",
        },

        blur = {
            enabled           = true,
            size              = 4,
            passes            = 2,
            ignore_opacity    = true,
            new_optimizations = true,
            popups            = false,
            xray              = false,
            noise             = 0.0,
            brightness        = 1.25,
            contrast          = 0.95,
            vibrancy          = 0.25,
            vibrancy_darkness = 0.0,
        },
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },
})

-- Persistent animation speeds shared uniformly across all Carbon modes (minimal, notch, vanish)
hl.animation({ leaf = "workspaces",    enabled = true, speed = 4, bezier = "wind" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 4, bezier = "wind" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4, bezier = "wind" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4, bezier = "slow",   style = "popin" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 5, bezier = "been",   style = "popin 70%" })
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 4, bezier = "wind",   style = "slide" })
hl.animation({ leaf = "fade",          enabled = true, speed = 4, bezier = "overshot" })
hl.animation({ leaf = "border",        enabled = true, speed = 1, bezier = "linear" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4, bezier = "bounce", style = "popin" })
