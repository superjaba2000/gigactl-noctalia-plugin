local UPDATE_INTERVAL = 8000

local SERVICE = "io.github.smairio.gigactl"
local PATH = "/io/github/smairio/gigactl"
local INTERFACE = "io.github.smairio.gigactl.Control"

local ignoreWatch = false

-- Gigactl API

function call(method, signature, arguments, callback)
    local command = {
        "busctl",
        "--system",
        "call",
        SERVICE,
        PATH,
        INTERFACE,
        method,
        signature,
    }

    for _, argument in ipairs(arguments) do
        table.insert(command, argument)
    end

    noctalia.runAsync(command, callback)
end

function readProperty(property, callback)
    noctalia.runAsync({
        "busctl",
        "--system",
        "get-property",
        SERVICE,
        PATH,
        INTERFACE,
        property,
    }, callback)
end

-- Cooling

function updateManualFanSpeed() 
    local speed = noctalia.state.get("manual-fan-speed") or 24

    if not speed or speed < 0 or speed > 100 then
        noctalia.notify(noctalia.tr("messages.invalid_speed"))
        return
    end

    call("SetFanDuty", "uu", {
        "0",
        tostring(math.floor(speed)),
    }, function(result)
        if result.exitCode == 0 then
            return
        end

        noctalia.state.set("manual-fan-speed", 24)
        noctalia.state.set("active-profile", "balanced")

        noctalia.notify(noctalia.tr("messages.fan_error"))
        noctalia.log("gigactl: failed to set fan speed to " .. tostring(speed) .. ": " .. tostring(result.stderr))
    end)
end

noctalia.state.watch("active-profile", function(profile)
    if ignoreWatch then
        return
    end

    local profiles = {
        quiet = true,
        balanced = true,
        performance = true,
        max = true,
        manual = true,
    }

    if not profiles[profile] then
        noctalia.notify(noctalia.tr("messages.unknown_profile") .. tostring(profile))
        return
    end

    if profile == "manual" then
        updateManualFanSpeed()
    else
        call("SetProfile", "s", {
            profile,
        }, function(result)
            if result.exitCode ~= 0 then
                noctalia.notify(noctalia.tr("messages.profile_error") .. tostring(result.stderr))
                -- actually it will become "auto" (firmware), not "balanced"
                noctalia.state.set("active-profile", "balanced")
                return
            end
        end)
    end
end)

noctalia.state.watch("manual-fan-speed", function(speed)
    if ignoreWatch then
        return
    end

    updateManualFanSpeed()
end)

-- Keyboard

noctalia.state.watch("keyboard-brightness", function(brightness)
    if ignoreWatch then
        return
    end
    
    brightness = tonumber(brightness)

    if not brightness or brightness < 0 or brightness > 255 then
        noctalia.notify(noctalia.tr("messages.invalid_brightness"))
        return
    end

    call("SetKeyboardBrightness", "u", {
        tostring(math.floor(brightness)),
    }, function(result)
        if result.exitCode ~= 0 then
            noctalia.notify(noctalia.tr("messages.brightness_error") .. tostring(result.stderr))
            noctalia.log("gigactl: failed to set keyboard brightness to " .. tostring(brightness) .. ": " .. tostring(result.stderr))
            return
        end
    end)
end)

function updateKeyboardColor()
    local color

    if noctalia.state.get("sync-keyboard-color") then
        local key = noctalia.state.get("system-color-key") or "primary"
        color = noctalia.getColor(key) or "#FFFFFF"

        if noctalia.state.get("keyboard-color") ~= color then
            ignoreWatch = true
            noctalia.state.set("keyboard-color", color)
            ignoreWatch = false
        end
    else
        color = noctalia.state.get("keyboard-color") or "#FFFFFF"
    end

    local hex = color:match("^#(%x%x%x%x%x%x)$")
    if not hex then
        noctalia.notify(noctalia.tr("messages.invalid_color"))
        return
    end

    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)

    -- debug
    -- noctalia.notify(r.."/"..g.."/"..b)

    -- r, g, b = increaseSaturation(r, g, b, 1.3)

    call("SetKeyboardColor", "uuu", {
        tostring(r),
        tostring(g),
        tostring(b),
    }, function(result)
        if result.exitCode ~= 0 then
            noctalia.notify(noctalia.tr("messages.color_error") .. tostring(result.stderr))
            return
        end
    end)
end

noctalia.state.watch("keyboard-color", function(color)
    if ignoreWatch then
        return
    end

    updateKeyboardColor()
end)

noctalia.state.watch("sync-keyboard-color", function(color)
    if ignoreWatch then
        return
    end

    updateKeyboardColor()
end)

noctalia.state.watch("system-color-key", function(color)
    if ignoreWatch then
        return
    end

    updateKeyboardColor()
end)

-- Get current data

function update()
    noctalia.setUpdateInterval(UPDATE_INTERVAL)

    readProperty("ActiveProfile", function(result)
        if result.exitCode ~= 0 then
            noctalia.notify(noctalia.tr("messages.read_profile_error"))
            return
        end

        local profile = result.stdout:match('"([^"]+)"')

        ignoreWatch = true
        noctalia.state.set("active-profile", profile)
        ignoreWatch = false
    end)

    readProperty("KeyboardState", function(result)
        if result.exitCode ~= 0 then
            noctalia.notify("Failed to read keyboard state")
            return
        end

        local enabled, r, g, b, brightness =
            result.stdout:match("(%w+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)")

        if not brightness then
            noctalia.log("gigactl: failed to parse KeyboardState: " .. tostring(result.stdout))
            return
        end

        brightness = tonumber(brightness)
        r = tonumber(r)
        g = tonumber(g)
        b = tonumber(b)

        ignoreWatch = true

        noctalia.state.set("keyboard-brightness", brightness)
        noctalia.state.set("keyboard-color", string.format("#%02X%02X%02X", r, g, b))

        ignoreWatch = false
    end)
end
