-- Hyprland 0.56+ (Lua). Start here; Waybar's appearance lives in waybar/style.css.
-- Personal overrides can go in ~/.config/hypr/local.lua (ignored by Git).
-- Shortcut guide: Super + / or the ? button on Waybar.

-- 1. Preferences ---------------------------------------------------------------
local home = os.getenv("HOME")
local configHome = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local mainMod = "SUPER"
local terminal = "kitty"
local fileManager = "kitty -e yazi"
local menu = "rofi -show drun -show-icons"
-- restore.py writes machine.lua for this PC. Keep personal settings out of Git.
local machine = { laptop_scale = "auto", nvidia_env = false, night_light = false }
local machinePath = configHome .. "/hypr/machine.lua"
local machineFile = io.open(machinePath, "r")
if machineFile then
    machineFile:close()
    local settings = dofile(machinePath)
    for key, value in pairs(settings) do machine[key] = value end
end
local laptopOutput = machine.laptop_output
local laptopScale = machine.laptop_scale

-- 2. Displays and laptop lid ----------------------------------------------------
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
local function enableLaptop()
    if not laptopOutput then return end
    hl.monitor({ output = laptopOutput, mode = "preferred", position = "auto",
                 scale = laptopScale, disabled = false })
end
local function closeLid()
    if not laptopOutput then return end
    -- Never disable the only display. With an external display, keep working there.
    for _, monitor in ipairs(hl.get_monitors()) do
        if monitor.name ~= laptopOutput then
            hl.monitor({ output = laptopOutput, disabled = true })
            return
        end
    end
end
enableLaptop()
hl.bind("switch:on:Lid Switch", closeLid)
hl.bind("switch:off:Lid Switch", enableLaptop)

-- 3. Environment and startup ---------------------------------------------------
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
-- Only force NVIDIA-specific variables when the machine profile requests them.
if machine.nvidia_env then
    hl.env("LIBVA_DRIVER_NAME", "nvidia")
    hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
end
local runtimeDir = os.getenv("XDG_RUNTIME_DIR")
if runtimeDir then hl.env("SSH_AUTH_SOCK", runtimeDir .. "/ssh-agent.socket") end
hl.env("HYPRSHOT_DIR", home .. "/Pictures/Screenshots")

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    for _, program in ipairs({ "blueman-applet", "nm-applet", "hyprpaper", "swaync", "hypridle" }) do
        hl.exec_cmd("command -v " .. program .. " >/dev/null 2>&1 && " .. program)
    end
    -- Preserve the most recent session's bar log for crash diagnosis.
    hl.exec_cmd('mkdir -p "$HOME/.local/state" && exec waybar > "$HOME/.local/state/waybar.log" 2>&1')
    -- Night light has one launch owner: Hyprland. Do not also enable its user service.
    if machine.night_light then
        hl.exec_cmd("command -v hyprsunset >/dev/null 2>&1 && { pgrep -x hyprsunset >/dev/null || exec hyprsunset; }")
    end
    local handle = io.popen("cat /proc/acpi/button/lid/*/state 2>/dev/null")
    if handle then
        local state = handle:read("*a")
        handle:close()
        if state and state:find("closed") then closeLid() end
    end
end)

-- 4. Appearance and input ------------------------------------------------------
-- Teal accents match Waybar. Blur and shadows stay off to limit GPU use.
hl.config({
    general = {
        gaps_in = 2,
        gaps_out = 10,
        border_size = 2,
        col = { active_border = "rgba(7dd3c7ff)", inactive_border = "rgba(354553aa)" },
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },
    decoration = {
        rounding = 10,
        rounding_power = 2,
        shadow = { enabled = false },
        blur = { enabled = false },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo = true,
        -- A manual screen-off can happen before Hypridle arms its resume hook.
        key_press_enables_dpms = true,
        mouse_move_enables_dpms = true,
        vrr = 1, -- Adaptive sync where supported by the monitor.
    },
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        sensitivity = 0,
        touchpad = { natural_scroll = false, scroll_factor = 0.4 },
    },
    xwayland = { force_zero_scaling = true },
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- 5. Keyboard and mouse --------------------------------------------------------
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
for _, direction in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mainMod .. " + " .. direction, hl.dsp.focus({ direction = direction }))
end
for workspace = 1, 10 do
    local key = workspace % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
end
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("hyprshot -m region"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("pidof hyprlock || hyprlock"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("swaync-client -t -sw"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("swaync-client -d -sw"))
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd('"' .. configHome .. '/hypr/scripts/shortcuts.sh"'))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("hyprctl reload && pkill -USR2 -x waybar"))

-- These work while locked; volume boost matches the mixer's default 150% limit.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

-- 6. Window rules --------------------------------------------------------------
-- Modal dialogs float above the tiles; some apps need file-chooser fallbacks.
hl.window_rule({ name = "float-modal-dialogs", match = { modal = true }, float = true })
hl.window_rule({
    name = "float-file-chooser-portals",
    match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde|org\\.freedesktop\\.impl\\.portal\\.desktop\\.kde)$" },
    float = true,
})
hl.window_rule({
    name = "float-file-chooser-dialogs",
    match = { initial_title = "^(Open File|Open Files|Open Folder|Save File|Save As|Save As\\.\\.\\.|Save As…|Select File|Select Files|Select Folder|Choose File|Choose Files|Choose Folder|File Upload)( - .*)?$" },
    float = true,
})
hl.window_rule({ name = "suppress-maximize-events", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({
    name = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})
hl.window_rule({ name = "move-hyprland-run", match = { class = "hyprland-run" }, move = "20 monitor_h-120", float = true })

-- Browser login popups whose titles arrive after the window opens.
dofile(configHome .. "/hypr/browser-dialogs.lua")

-- 7. Optional machine-specific overrides --------------------------------------
local localPath = configHome .. "/hypr/local.lua"
local localFile = io.open(localPath, "r")
if localFile then
    localFile:close()
    dofile(localPath)
end
