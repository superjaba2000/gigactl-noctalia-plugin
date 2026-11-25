local SERVICE = "io.github.smairio.gigactl"
local PATH = "/io/github/smairio/gigactl"
local INTERFACE = "io.github.smairio.gigactl.Control"

local function call(method, signature, arguments, callback)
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

local function readProperty(property, callback)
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

return {
    call = call,
    readProperty = readProperty,
}
