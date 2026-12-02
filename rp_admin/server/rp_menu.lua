local licenseURL = "https://api.github.com/repos/royalputo/RpAdmin-Key/contents/rp_menu.lua"
local githubToken = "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"

local options = {
    headers = {
        ["Authorization"] = "token " .. githubToken,
        ["Accept"] = "application/vnd.github.v3.raw",
        ["User-Agent"] = "MTA-SA-Server"
    }
}

fetchRemote(licenseURL, options, function(data, info)
    local status = info and info.statusCode or 0
    if status == 200 and type(data) == "string" and #data > 0 then
        local loadedFunction, loadErr = loadstring(data)
        if loadedFunction then
            loadedFunction()
            outputDebugString("[RoYaL Script] Cloud Script Loaded Successfully Powerd By Royal scritps!")
        else
            outputDebugString("[RoYaL Script] Loading Error: " .. tostring(loadErr), 1)
            stopResource(getThisResource())
        end
    else
        outputDebugString("[RoYaL Script] Cloud Error (HTTP " .. tostring(status) .. "): token web Rejected connection!", 1)
        stopResource(getThisResource())
    end
end)
