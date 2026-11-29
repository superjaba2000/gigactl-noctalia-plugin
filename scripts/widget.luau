local PLUGIN_ID = "superjaba2000/gigactl-noctalia-plugin"

local ALWAYS_USE_GAUGE_GLYPH = true
local DEFAULT_UPDATE_INTERVAL = 800

function update()
    local updateInterval = tonumber(noctalia.getConfig("update_interval"))
        or DEFAULT_UPDATE_INTERVAL
    noctalia.setUpdateInterval(updateInterval)

    glyphs = {
        ["quiet"] = "car-fan",
        ["balanced"] = "car-fan-1",
        ["performance"] = "car-fan-2",
        ["max"] = "car-fan-3",
        ["manual"] = "car-fan",
    }

    local activeProfile = noctalia.state.get("active-profile") or "unknown"
    local glyph = glyphs[activeProfile] or "gauge"
    
    if ALWAYS_USE_GAUGE_GLYPH then
        glyph = "gauge"
    end

    barWidget.setGlyph(glyph)
end

function onClick()
    noctalia.togglePanel(PLUGIN_ID .. ":panel")
end
