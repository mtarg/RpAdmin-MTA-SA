--[[
  RpAdmin — Dev By Royalputo
  In-game quick menu (txAdmin style): server-side handlers.
  Actions are gated on MTA ACL staff groups; the admin functions themselves
  (kickPlayer, banPlayer, ...) are still gated by the RpAdmin ACL rights.
]]

local STAFF_GROUPS = { "Admin", "SuperModerator", "Moderator", "RpAdmin" }
local nextAdminPlayerId = 1

local function isMenuStaff(player)
  if not isElement(player) or getElementType(player) ~= "player" then return false end
  local account = getPlayerAccount(player)
  if not account or isGuestAccount(account) then return false end
  local user = "user." .. getAccountName(account)
  for _, group in ipairs(STAFF_GROUPS) do
    local groupElement = aclGetGroup(group)
    if groupElement and isObjectInACLGroup(user, groupElement) then
      return true
    end
  end
  return false
end

local function reportMenuAction(player, success, message)
  if isElement(player) then
    triggerClientEvent(player, "rpMenu:actionResult", player, success, message)
  end
end

local function resolvePlayer(target)
  if isElement(target) and getElementType(target) == "player" then
    return target
  end
  return getPlayerFromName(tostring(target or ""))
end

local function assignAdminPlayerId(player)
  local function isUsed(id)
    for _, other in ipairs(getElementsByType("player")) do
      if other ~= player and tonumber(getElementData(other, "rpAdmin:playerId")) == id then
        return true
      end
    end
    return false
  end
  local current = tonumber(getElementData(player, "rpAdmin:playerId"))
  if current and current >= 0 and current == math.floor(current) and not isUsed(current) then
    nextAdminPlayerId = math.max(nextAdminPlayerId, current + 1)
    return
  end
  local elementId = tonumber(getElementID(player))
  if elementId and elementId >= 0 and elementId == math.floor(elementId) and not isUsed(elementId) then
    setElementData(player, "rpAdmin:playerId", elementId, true)
    nextAdminPlayerId = math.max(nextAdminPlayerId, elementId + 1)
    return
  end
  while isUsed(nextAdminPlayerId) do
    nextAdminPlayerId = nextAdminPlayerId + 1
  end
  setElementData(player, "rpAdmin:playerId", nextAdminPlayerId, true)
  nextAdminPlayerId = nextAdminPlayerId + 1
end

local function resolvePlayerId(id)
  local numericId = tonumber(id)
  if not numericId or numericId < 0 or numericId ~= math.floor(numericId) then return nil end
  local match
  for _, player in ipairs(getElementsByType("player")) do
    if tonumber(getElementData(player, "rpAdmin:playerId")) == numericId then
      if match then return nil end
      match = player
    end
  end
  return match
end

addEventHandler("onResourceStart", resourceRoot, function()
  for _, player in ipairs(getElementsByType("player")) do
    assignAdminPlayerId(player)
    setElementData(player, "rpAdmin:godmode", false, true)
    setElementData(player, "rpAdmin:noclip", false, true)
    setElementCollisionsEnabled(player, true)
  end
end)

addEventHandler("onPlayerJoin", root, function()
  assignAdminPlayerId(source)
end)

addEventHandler("onPlayerDamage", root, function()
  if getElementData(source, "rpAdmin:godmode") then
    cancelEvent()
  end
end)

addEventHandler("onResourceStop", resourceRoot, function()
  for _, player in ipairs(getElementsByType("player")) do
    setElementData(player, "rpAdmin:godmode", false, true)
    setElementData(player, "rpAdmin:noclip", false, true)
    setElementCollisionsEnabled(player, true)
  end
end)

-- staff check for the in-game menu
local function sendStatus(player)
  if not isElement(player) then return end
  local online = false
  if type(rpAdminGetStatus) == "function" then
    online = rpAdminGetStatus()
  end
  triggerClientEvent(player, "rpMenu:status", player,
    isMenuStaff(player),
    tostring(RP_ADMIN and RP_ADMIN.url or ""),
    online and true or false)
  if isMenuStaff(player) then
    local mode = "Normal"
    if getElementData(player, "rpAdmin:noclip") then
      mode = "NoClip"
    elseif getElementData(player, "rpAdmin:godmode") then
      mode = "Godmode"
    end
    triggerClientEvent(player, "rpMenu:playerModeState", player, mode)
  end
end

addEvent("rpMenu:requestStatus", true)
addEventHandler("rpMenu:requestStatus", root, function()
  if client then sendStatus(client) end
end)

-- Players log in AFTER the resource started: re-check the moment they do,
-- otherwise the menu stays locked out until the next resource restart.
addEventHandler("onPlayerLogin", root, function()
  local player = source
  setTimer(function()
    if isElement(player) then sendStatus(player) end
  end, 1500, 1)
end)

addEventHandler("onPlayerLogout", root, function()
  local player = source
  setElementData(player, "rpAdmin:godmode", false, true)
  setElementData(player, "rpAdmin:noclip", false, true)
  setElementCollisionsEnabled(player, true)
  triggerClientEvent(player, "rpMenu:playerModeState", player, "Normal")
  sendStatus(player)
end)

-- broadcast announcement
addEvent("rpMenu:announce", true)
addEventHandler("rpMenu:announce", root, function(text)
  local player = client
  if not isMenuStaff(player) then return end
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return end
  text = text:sub(1, 150)
  RPAdminBroadcastAnnouncement(text, getPlayerName(player))
end)

-- heal + armor
addEvent("rpMenu:heal", true)
addEventHandler("rpMenu:heal", root, function()
  local player = client
  if not isMenuStaff(player) then return end
  setElementHealth(player, 100)
  setPedArmor(player, 100)
end)

addEvent("rpMenu:applyPlayerMode", true)
addEventHandler("rpMenu:applyPlayerMode", root, function(mode)
  local player = client
  if not isMenuStaff(player) then
    reportMenuAction(player, false, "Staff permission required.")
    return
  end
  if mode ~= "Normal" and mode ~= "NoClip" and mode ~= "Godmode" then
    reportMenuAction(player, false, "Invalid player mode.")
    return
  end
  local currentMode = "Normal"
  if getElementData(player, "rpAdmin:noclip") then
    currentMode = "NoClip"
  elseif getElementData(player, "rpAdmin:godmode") then
    currentMode = "Godmode"
  end
  if mode == currentMode and mode ~= "Normal" then
    mode = "Normal"
  end
  local enableNoclip = mode == "NoClip"
  local currentNoclip = getElementData(player, "rpAdmin:noclip") and true or false
  local success = true
  if currentNoclip ~= enableNoclip then
    success = setElementCollisionsEnabled(player, not enableNoclip)
  end
  if not success then
    reportMenuAction(player, false, "Player mode could not be applied.")
    return
  end
  setElementData(player, "rpAdmin:noclip", enableNoclip, true)
  setElementData(player, "rpAdmin:godmode", mode == "Godmode", true)
  triggerClientEvent(player, "rpMenu:playerModeState", player, mode)
  reportMenuAction(player, true, mode == "Normal" and "Player mode reset to Normal." or "Player mode set to " .. mode .. ".")
end)

addEvent("rpMenu:targetAction", true)
addEventHandler("rpMenu:targetAction", root, function(action, targetId)
  local player = client
  if not isMenuStaff(player) then
    reportMenuAction(player, false, "Staff permission required.")
    return
  end
  if action == "healAll" then
    local success = true
    for _, target in ipairs(getElementsByType("player")) do
      local healthSet = setElementHealth(target, 100)
      local armorSet = setPedArmor(target, 100)
      if not healthSet or not armorSet then success = false end
    end
    reportMenuAction(player, success, success and "All players healed." or "Some players could not be healed.")
    return
  end
  if action ~= "heal" and action ~= "bring" and action ~= "kill" then
    reportMenuAction(player, false, "Unknown player action.")
    return
  end
  local target
  if action == "heal" and targetId == "self" then
    target = player
  else
    target = resolvePlayerId(targetId)
  end
  if not target then
    reportMenuAction(player, false, "No online player has that ID.")
    return
  end
  if action == "heal" then
    local healthSet = setElementHealth(target, 100)
    local armorSet = setPedArmor(target, 100)
    reportMenuAction(player, healthSet and armorSet,
      healthSet and armorSet and ("Healed " .. getPlayerName(target) .. ".") or "Heal failed.")
  elseif action == "bring" then
    if target == player then
      reportMenuAction(player, false, "You cannot bring yourself.")
      return
    end
    local x, y, z = getElementPosition(player)
    setElementInterior(target, getElementInterior(player))
    setElementDimension(target, getElementDimension(player))
    local moved = setElementPosition(target, x + 1, y, z)
    reportMenuAction(player, moved, moved and ("Brought " .. getPlayerName(target) .. " to you.") or "Could not bring player.")
  elseif action == "kill" then
    if target == player then
      reportMenuAction(player, false, "You cannot kill yourself from this menu.")
      return
    end
    local killed = killPed(target, player)
    reportMenuAction(player, killed, killed and ("Killed " .. getPlayerName(target) .. ".") or "Kill failed.")
  end
end)

-- spawn a vehicle under the player
addEvent("rpMenu:vehicle", true)
addEventHandler("rpMenu:vehicle", root, function(modelName)
  local player = client
  if not isMenuStaff(player) then
    reportMenuAction(player, false, "Staff permission required.")
    return
  end
  local model = tonumber(modelName)
  if not model or model ~= math.floor(model) or model < 400 or model > 611 or not getVehicleNameFromModel(model) then
    reportMenuAction(player, false, "Invalid vehicle model.")
    return
  end
  local x, y, z = getElementPosition(player)
  local _, _, rot = getElementRotation(player)
  local vehicle = createVehicle(model, x + 3 * math.cos(math.rad(rot)), y + 3 * math.sin(math.rad(rot)), z + 1, 0, 0, rot)
  if not vehicle then
    reportMenuAction(player, false, "Vehicle could not be created.")
    return
  end
  setElementInterior(vehicle, getElementInterior(player))
  setElementDimension(vehicle, getElementDimension(player))
  if not warpPedIntoVehicle(player, vehicle) then
    destroyElement(vehicle)
    reportMenuAction(player, false, "Vehicle spawned but you could not enter it.")
    return
  end
  reportMenuAction(player, true, getVehicleNameFromModel(model) .. " spawned.")
end)

addEvent("rpMenu:mapTeleport", true)
addEventHandler("rpMenu:mapTeleport", root, function(x, y, z)
  local player = client
  if not isMenuStaff(player) then
    reportMenuAction(player, false, "Staff permission required.")
    return
  end
  x, y, z = tonumber(x), tonumber(y), tonumber(z)
  if not x or not y or not z or x ~= x or y ~= y or z ~= z
    or x < -3000 or x > 3000 or y < -3000 or y > 3000 or z < -100 or z > 1000 then
    reportMenuAction(player, false, "Invalid map coordinates.")
    return
  end
  local target = getPedOccupiedVehicle(player) or player
  setElementInterior(target, 0)
  setElementDimension(target, 0)
  local moved = setElementPosition(target, x, y, z + 2)
  reportMenuAction(player, moved, moved and "Teleported to map location." or "Teleport failed.")
end)

-- respawn every vehicle on the map
addEvent("rpMenu:respawnVehicles", true)
addEventHandler("rpMenu:respawnVehicles", root, function()
  local player = client
  if not isMenuStaff(player) then return end
  for _, vehicle in ipairs(getElementsByType("vehicle")) do
    respawnVehicle(vehicle)
  end
  outputChatBox("[Server] All vehicles respawned", root, 140, 200, 255)
  outputServerLog("[RpAdmin] Vehicles respawned by " .. getPlayerName(player))
end)

-- player moderation: kick / ban / mute / freeze / heal / bring / slap / goto
-- / dm / warn (ACL-gated inside MTA)
addEvent("rpMenu:playerAction", true)
addEventHandler("rpMenu:playerAction", root, function(action, targetName, extra)
  local player = client
  if not isMenuStaff(player) then
    reportMenuAction(player, false, "Staff permission required.")
    return
  end
  local target = resolvePlayer(targetName)
  if not target then
    reportMenuAction(player, false, "Player is no longer online.")
    return
  end
  local harmful = (action == "kick" or action == "ban" or action == "slap" or action == "kill")
  if target == player and harmful then
    reportMenuAction(player, false, "You cannot use this action on yourself.")
    return
  end

  if action == "kick" then
    if not kickPlayer(target, player, "Kicked from RpAdmin menu") then
      reportMenuAction(player, false, "Kick failed. Check function.kickPlayer in the server ACL.")
      return
    end
    outputServerLog("[RpAdmin] " .. getPlayerName(player) .. " kicked " .. getPlayerName(target))
    reportMenuAction(player, true, "Kicked " .. getPlayerName(target) .. ".")
  elseif action == "ban" then
    if not banPlayer(target, true, false, true, player, "Banned from RpAdmin menu", 0) then
      reportMenuAction(player, false, "Ban failed. Check function.banPlayer in the server ACL.")
      return
    end
    outputServerLog("[RpAdmin] " .. getPlayerName(player) .. " banned " .. getPlayerName(target))
    reportMenuAction(player, true, "Banned " .. getPlayerName(target) .. ".")
  elseif action == "mute" then
    local muted = not isPlayerMuted(target)
    if setPlayerMuted(target, muted) then
      reportMenuAction(player, true, muted and "Player muted." or "Player unmuted.")
    else
      reportMenuAction(player, false, "Mute action failed. Check function.setPlayerMuted in the server ACL.")
    end
  elseif action == "unmute" then
    if setPlayerMuted(target, false) then
      reportMenuAction(player, true, "Player unmuted.")
    else
      reportMenuAction(player, false, "Unmute failed. Check function.setPlayerMuted in the server ACL.")
    end
  elseif action == "freeze" then
    local frozen = not isElementFrozen(target)
    if setElementFrozen(target, frozen) then
      reportMenuAction(player, true, frozen and "Player frozen." or "Player unfrozen.")
    else
      reportMenuAction(player, false, "Freeze action failed.")
    end
  elseif action == "unfreeze" then
    reportMenuAction(player, setElementFrozen(target, false), "Player unfrozen.")
  elseif action == "heal" then
    local healthSet = setElementHealth(target, 100)
    local armorSet = setPedArmor(target, 100)
    reportMenuAction(player, healthSet and armorSet, healthSet and armorSet and "Player healed." or "Heal failed.")
  elseif action == "kill" then
    if target == player then
      reportMenuAction(player, false, "You cannot kill yourself from this menu.")
      return
    end
    local killed = killPed(target, player)
    reportMenuAction(player, killed, killed and ("Killed " .. getPlayerName(target) .. ".") or "Kill failed.")
  elseif action == "bring" then
    local x, y, z = getElementPosition(player)
    setElementInterior(target, getElementInterior(player))
    setElementDimension(target, getElementDimension(player))
    local moved = setElementPosition(target, x + 1, y, z)
    reportMenuAction(player, moved, moved and "Player brought to you." or "Could not bring player.")
  elseif action == "slap" then
    local hp = getElementHealth(target)
    local healthSet = setElementHealth(target, math.max(1, hp - 25))
    local vx, vy, vz = getElementVelocity(target)
    local velocitySet = setElementVelocity(target, vx, vy, vz + 0.4)
    reportMenuAction(player, healthSet and velocitySet, healthSet and velocitySet and "Player slapped." or "Slap failed.")
  elseif action == "goto" then
    local x, y, z = getElementPosition(target)
    setElementInterior(player, getElementInterior(target))
    setElementDimension(player, getElementDimension(target))
    local moved = setElementPosition(player, x + 1, y, z)
    reportMenuAction(player, moved, moved and "Teleported to player." or "Could not teleport to player.")
  elseif action == "dm" then
    local text = tostring(extra or ""):gsub("^%s+", "")
    if text ~= "" then
      outputChatBox("[DM from " .. getPlayerName(player) .. "] " .. text:sub(1, 150), target, 140, 200, 255)
      reportMenuAction(player, true, "Direct message sent.")
    else
      reportMenuAction(player, false, "Message is empty.")
    end
  elseif action == "warn" then
    local text = tostring(extra or "")
    if text == "" then text = "You have been warned by staff" end
    outputChatBox("[WARN] " .. text:sub(1, 150), target, 255, 190, 60)
    reportMenuAction(player, true, "Warning sent.")
  else
    reportMenuAction(player, false, "Unknown player action.")
  end
end)

-- player detail info for the in-game dialog
addEvent("rpMenu:playerInfo", true)
addEventHandler("rpMenu:playerInfo", root, function(targetName)
  local player = client
  if not isMenuStaff(player) then return end
  local target = resolvePlayer(targetName)
  if not target then return end
  local account = getPlayerAccount(target)
  triggerClientEvent(player, "rpMenu:playerInfoData", player, {
    name = getPlayerName(target),
    id = getElementData(target, "rpAdmin:playerId") or getElementID(target) or "?",
    ping = getPlayerPing(target),
    health = math.floor(getElementHealth(target) or 0),
    armor = math.floor(getPedArmor(target) or 0),
    serial = getPlayerSerial(target),
    ip = getPlayerIP(target) or "",
    account = (account and not isGuestAccount(account)) and getAccountName(account) or "guest",
  })
end)

-- server systems from the quick menu: time + weather
addEvent("rpMenu:serverAction", true)
addEventHandler("rpMenu:serverAction", root, function(action, value)
  local player = client
  if not isMenuStaff(player) then return end
  if action == "time" then
    setTime(tonumber(value) or 12, 0)
  elseif action == "weather" then
    setWeather(tonumber(value) or 0)
  end
end)
