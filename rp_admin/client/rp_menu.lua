--[[
  RpAdmin — Dev By Royalputo
  In-game quick menu (txAdmin style): dark overlay panel with MAIN / PLAYERS
  tabs. Toggle with F5 or /rp. Staff-only (ACL groups checked server side).
]]

local allow = false
local visible = false
local collapsed = false
local activeTab = "main"
local teleportMapOpen = false
local mapSelection = nil
local mapTeleportPending = false
local vehiclePickerOpen = false

local noclip = false
local PLAYER_MODES = { "Normal", "NoClip", "Godmode" }
local playerModeIndex = 1
local appliedPlayerMode = "Normal"
local HEAL_TARGETS = { "Myself", "All Players", "Player ID" }
local healTargetIndex = 1
local playerIds = false
local searchText = ""
local scrollOffset = 0
local selIndex = 0
local vehicleCategory = "All"
local vehicleSelectedIndex = 1
local vehicleScrollOffset = 0
local selectedPlayer = nil
local hitZones = {}
local keyIndex = 0
local keyItems = {}
local mainSelectedIndex = 1
local mainScrollOffset = 0
local idDialog = nil
local mapBounds = nil
local detailFor = nil
local detailTarget = nil
local detailTab = "actions"
local detailInfo = nil
local dmMode = false
local dmText = ""
local detailKeyIndex = 1
local detailKeyItems = {}
local spectatingTarget = nil
local panelFrameTexture = nil
local panelFrameWidth = nil
local panelFrameHeight = nil
local mapTexture = nil
local chatWasVisible = nil
local chatInputWasBlocked = nil
local announcementText = nil
local announcementAuthor = nil
local announcementStartTick = nil

local nativeDxDrawRectangle = dxDrawRectangle
local nativeDxDrawText = dxDrawText
local nativeDxDrawImage = dxDrawImage
local nativeDxDrawLine = dxDrawLine
local menuFontRegular = nil
local menuFontMedium = nil
local menuFontBold = nil
local menuTitleFont = nil
local materialIconsFont = nil

local MATERIAL_ICON_CODES = {
  playerMode = 0xF02E,
  teleport = 0xE55F,
  vehicle = 0xE531,
  heal = 0xE3F3,
  bring = 0xEF65,
  kill = 0xE872,
  announcement = 0xEF49,
  respawn = 0xF053,
  playerIds = 0xF233,
  time = 0xE8B5,
  weather = 0xE2BD,
  left = 0xE5CB,
  right = 0xE5CC,
  close = 0xE5CD,
  expandMore = 0xE5CF,
  expandLess = 0xE5CE,
}

local function loadMenuFonts()
  menuFontRegular = dxCreateFont("front/Roboto-Regular.ttf", 10, false, "cleartype")
  menuFontMedium = dxCreateFont("front/Roboto-Medium.ttf", 10, false, "cleartype")
  menuFontBold = dxCreateFont("front/Roboto-Bold.ttf", 10, false, "cleartype")
  menuTitleFont = dxCreateFont("front/Roboto-Bold.ttf", 16, false, "cleartype")
  materialIconsFont = dxCreateFont("front/MaterialIcons-Regular.ttf", 16, false, "antialiased")
  if not menuFontRegular or not menuFontMedium or not menuFontBold or not menuTitleFont or not materialIconsFont then
    outputDebugString("[RpAdmin] Could not load the Roboto or Material Icons fonts.", 2)
  end
end

local function materialIcon(name)
  local code = MATERIAL_ICON_CODES[name]
  if not code then return name end
  local first = 224 + math.floor(code / 4096)
  local second = 128 + math.floor(code / 64) % 64
  local third = 128 + code % 64
  return string.char(first, second, third)
end

local function dxDrawRectangle(...)
  local args = { ... }
  local count = select("#", ...)
  args[6] = true
  return nativeDxDrawRectangle(unpack(args, 1, math.max(count, 6)))
end

local function dxDrawText(...)
  local args = { ... }
  local count = select("#", ...)
  if args[8] == "default" and menuFontRegular then
    args[8] = menuFontRegular
  elseif args[8] == "default-bold" and menuFontMedium then
    args[8] = menuFontMedium
  end
  args[13] = true
  return nativeDxDrawText(unpack(args, 1, math.max(count, 13)))
end

local function dxDrawImage(...)
  local args = { ... }
  local count = select("#", ...)
  if args[6] == nil then args[6] = 0 end
  if args[7] == nil then args[7] = 0 end
  if args[8] == nil then args[8] = 0 end
  if args[9] == nil then args[9] = tocolor(255, 255, 255, 255) end
  args[10] = true
  return nativeDxDrawImage(unpack(args, 1, math.max(count, 10)))
end

local function dxDrawLine(...)
  local args = { ... }
  local count = select("#", ...)
  args[7] = true
  return nativeDxDrawLine(unpack(args, 1, math.max(count, 7)))
end

local function stopSpectating()
  if not spectatingTarget then return end
  spectatingTarget = nil
  if isElement(localPlayer) then setCameraTarget(localPlayer) end
end

local function toggleSpectating(target)
  if spectatingTarget == target then
    stopSpectating()
    outputChatBox("[RpAdmin] Spectating stopped.", 150, 200, 255)
    return
  end
  if not isElement(target) or getElementType(target) ~= "player" or target == localPlayer then
    outputChatBox("[RpAdmin] Select another online player to spectate.", 255, 120, 120)
    return
  end
  spectatingTarget = target
  setCameraTarget(target)
  outputChatBox("[RpAdmin] Spectating " .. getPlayerName(target) .. ". Press SPECTATE again or Backspace to stop.", 150, 200, 255)
end

local TAB_ORDER = { "main", "players" }

local VEHICLE_CATEGORIES = {
  "All", "Sports", "Sedan", "SUV", "Motorcycle", "Aircraft", "Boat",
  "Commercial", "Service", "Other",
}

local VEHICLE_CLASS_BY_MODEL = {}
local function addVehicleClass(class, models)
  for _, model in ipairs(models) do
    VEHICLE_CLASS_BY_MODEL[model] = class
  end
end

addVehicleClass("Sports", { 402, 411, 415, 429, 451, 477, 480, 494, 506, 533, 541, 545, 559, 560, 562, 565, 587, 602, 603 })
addVehicleClass("Sedan", { 405, 410, 419, 420, 421, 426, 436, 438, 445, 466, 467, 474, 491, 492, 507, 516, 517, 518, 526, 527, 529, 540, 542, 546, 547, 550, 551, 566, 567, 575, 576, 580, 585 })
addVehicleClass("SUV", { 400, 404, 422, 424, 470, 471, 478, 489, 490, 495, 500, 505, 554, 579, 600 })
addVehicleClass("Motorcycle", { 448, 461, 462, 463, 468, 481, 509, 510, 521, 522, 523, 581, 586 })
addVehicleClass("Aircraft", { 417, 425, 447, 460, 464, 465, 469, 476, 487, 488, 511, 512, 513, 519, 520, 548, 553, 563, 577, 592, 593 })
addVehicleClass("Boat", { 430, 446, 452, 453, 454, 472, 473, 484, 493, 539, 595 })
addVehicleClass("Commercial", { 403, 406, 408, 413, 414, 418, 423, 431, 433, 435, 437, 443, 444, 449, 450, 455, 456, 459, 482, 483, 485, 486, 498, 499, 508, 514, 515, 524, 525, 530, 531, 532, 537, 538, 556, 557, 569, 570, 572, 573, 574, 578, 582, 583, 584, 588, 590, 606, 607, 608, 609, 610, 611 })
addVehicleClass("Service", { 407, 416, 420, 427, 428, 432, 442, 490, 497, 528, 544, 552, 596, 597, 598, 599, 601 })

local ALL_VEHICLES = {}
for model = 400, 611 do
  local name = getVehicleNameFromModel(model)
  if name and name ~= "" then
    ALL_VEHICLES[#ALL_VEHICLES + 1] = {
      model = model,
      name = name,
      category = VEHICLE_CLASS_BY_MODEL[model] or "Other",
    }
  end
end

local vehicleIcons = {}

local function getVehicleIcon(category)
  if vehicleIcons[category] then return vehicleIcons[category] end
  local colors = {
    Sports = { "#123b31", "#17a77e" },
    Sedan = { "#1a2c39", "#3b94b5" },
    SUV = { "#383020", "#b58b3b" },
    Motorcycle = { "#302338", "#9d70be" },
    Aircraft = { "#1d2b45", "#6798d4" },
    Boat = { "#17343c", "#42a9b5" },
    Commercial = { "#34302a", "#b58a54" },
    Service = { "#33282a", "#d06b6b" },
    Other = { "#242b32", "#8796a2" },
  }
  local color = colors[category] or colors.Other
  local shape
  if category == "Motorcycle" then
    shape = '<circle cx="69" cy="96" r="15" fill="#10151a" stroke="#d4e4df" stroke-width="4"/><circle cx="187" cy="96" r="15" fill="#10151a" stroke="#d4e4df" stroke-width="4"/><path d="M68 92l28-28 34 1 24 31h-20l-20-19-20 1-13 18z" fill="#d4e4df"/><path d="M96 64l12-15 28 2 12 9" fill="none" stroke="#d4e4df" stroke-width="5"/>'
  elseif category == "Aircraft" then
    shape = '<path d="M130 27l11 42 79 30-4 10-78-11-3 31 24 14-1 7-30-8-30 8-1-7 24-14-3-31-78 11-4-10 79-30 11-42z" fill="#d4e4df"/>'
  elseif category == "Boat" then
    shape = '<path d="M42 84h176l-23 31H70z" fill="#d4e4df"/><path d="M91 52h77l29 31H76z" fill="#b9d1c9"/><rect x="110" y="59" width="17" height="19" rx="3" fill="#27353a"/><rect x="136" y="59" width="17" height="19" rx="3" fill="#27353a"/><path d="M48 124q24-11 48 0t48 0 48 0 32 0" fill="none" stroke="#6fe0c0" stroke-width="5"/>'
  elseif category == "Commercial" then
    shape = '<circle cx="78" cy="102" r="16" fill="#10151a" stroke="#d4e4df" stroke-width="4"/><circle cx="190" cy="102" r="16" fill="#10151a" stroke="#d4e4df" stroke-width="4"/><path d="M38 61h111v39H38zM149 74h43l27 26h-70z" fill="#d4e4df"/><path d="M165 80h22l15 15h-37z" fill="#29343a"/>'
  else
    shape = '<circle cx="77" cy="101" r="16" fill="#10151a" stroke="#d4e4df" stroke-width="4"/><circle cx="190" cy="101" r="16" fill="#10151a" stroke="#d4e4df" stroke-width="4"/><path d="M36 91l10-25q5-12 21-14l39-4 25 3 28 18 31 5q17 3 21 18l2 9H37z" fill="#d4e4df"/><path d="M79 58l-13 24h57V57zM130 58v24h64l-27-17-23-6z" fill="#28343a"/>'
  end
  local svg = '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="144" viewBox="0 0 256 144"><rect width="256" height="144" rx="14" fill="' .. color[1] .. '"/><path d="M0 124h256" stroke="#ffffff" stroke-opacity=".18" stroke-width="2"/>' .. shape .. '</svg>'
  vehicleIcons[category] = svgCreate(256, 144, svg)
  if not vehicleIcons[category] then
    outputDebugString("[RpAdmin] Could not create vehicle preview for category " .. category .. ".", 2)
  end
  return vehicleIcons[category]
end

local timeHour = 12
local WEATHERS = {
  { name = "Clear", id = 0 },
  { name = "Sunny", id = 1 },
  { name = "Cloudy", id = 3 },
  { name = "Rain", id = 8 },
  { name = "Fog", id = 9 },
}
local weatherIndex = 1

local function setTimeArrows(dir)
  timeHour = ((timeHour + dir) % 24 + 24) % 24
  triggerServerEvent("rpMenu:serverAction", localPlayer, "time", tostring(timeHour))
end

local function setWeatherArrows(dir)
  weatherIndex = ((weatherIndex - 1 + dir) % #WEATHERS + #WEATHERS) % #WEATHERS + 1
  triggerServerEvent("rpMenu:serverAction", localPlayer, "weather", tostring(WEATHERS[weatherIndex].id))
end

local function applyServerTime()
  triggerServerEvent("rpMenu:serverAction", localPlayer, "time", tostring(timeHour))
end

local function applyServerWeather()
  triggerServerEvent("rpMenu:serverAction", localPlayer, "weather", tostring(WEATHERS[weatherIndex].id))
end

-- ------------------------------------------------------------------
-- helpers
-- ------------------------------------------------------------------

local function setVisible(state)
  local wasVisible = visible
  visible = state and allow
  if visible then
    if not wasVisible then
      chatWasVisible = isChatVisible()
      chatInputWasBlocked = isChatInputBlocked()
      showChat(false, true)
    end
    showCursor(true)
    keyIndex = 1
  else
    if wasVisible and chatWasVisible ~= nil then
      showChat(chatWasVisible, chatInputWasBlocked)
      chatWasVisible = nil
      chatInputWasBlocked = nil
    end
    showCursor(false)
    if idDialog and isElement(idDialog) then
      destroyElement(idDialog)
    end
    idDialog = nil
    stopSpectating()
    collapsed = false
    selectedPlayer = nil
    searchText = ""
    scrollOffset = 0
    selIndex = 0
    keyIndex = 0
    keyItems = {}
    detailFor = nil
    detailTarget = nil
    detailInfo = nil
    dmMode = false
    dmText = ""
    teleportMapOpen = false
    vehiclePickerOpen = false
  end
end

local function toggleVisible()
  setVisible(not visible)
end

local function syncPlayerMode(mode)
  appliedPlayerMode = mode
  for index, option in ipairs(PLAYER_MODES) do
    if option == mode then playerModeIndex = index end
  end
  noclip = mode == "NoClip"
end

local function cyclePlayerMode(dir)
  playerModeIndex = ((playerModeIndex - 1 + dir) % #PLAYER_MODES) + 1
end

local function applyPlayerMode()
  triggerServerEvent("rpMenu:applyPlayerMode", localPlayer, PLAYER_MODES[playerModeIndex])
end

local openIdDialog

local function cycleHealTarget(dir)
  healTargetIndex = ((healTargetIndex - 1 + dir) % #HEAL_TARGETS) + 1
end

local function applyHealTarget()
  local target = HEAL_TARGETS[healTargetIndex]
  if target == "Myself" then
    triggerServerEvent("rpMenu:targetAction", localPlayer, "heal", "self")
  elseif target == "All Players" then
    triggerServerEvent("rpMenu:targetAction", localPlayer, "healAll")
  else
    openIdDialog("heal", "Heal Player")
  end
end

local function togglePlayerIds()
  playerIds = not playerIds
end

local function filteredVehicles()
  local list = {}
  for _, vehicle in ipairs(ALL_VEHICLES) do
    if vehicleCategory == "All" or vehicle.category == vehicleCategory then
      list[#list + 1] = vehicle
    end
  end
  return list
end

local function spawnVehicle(model)
  triggerServerEvent("rpMenu:vehicle", localPlayer, tostring(model))
end

openIdDialog = function(action, title)
  local sw, sh = guiGetScreenSize()
  local win = guiCreateWindow((sw - 360) / 2, (sh - 150) / 2, 360, 150, "RpAdmin — " .. title, false)
  idDialog = win
  guiWindowSetSizable(win, false)
  guiCreateLabel(12, 32, 336, 22, "Enter the online player's ID:", false, win)
  local edit = guiCreateEdit(12, 56, 336, 30, "", false, win)
  local confirm = guiCreateButton(12, 96, 160, 30, "Confirm", false, win)
  local cancel = guiCreateButton(188, 96, 160, 30, "Cancel", false, win)
  addEventHandler("onClientGUIClick", confirm, function()
    local id = guiGetText(edit)
    if id and id:match("^%d+$") then
      triggerServerEvent("rpMenu:targetAction", localPlayer, action, id)
      idDialog = nil
      destroyElement(win)
    else
      outputChatBox("[RpAdmin] Enter a valid numeric player ID.", 255, 120, 120)
    end
  end, false)
  addEventHandler("onClientGUIClick", cancel, function()
    idDialog = nil
    destroyElement(win)
  end, false)
  guiFocus(edit)
end

local function openAnnounceDialog()
  local sw, sh = guiGetScreenSize()
  local win = guiCreateWindow((sw - 420) / 2, (sh - 200) / 2, 420, 200, "RpAdmin — Send Announcement", false)
  idDialog = win
  guiWindowSetSizable(win, false)
  local edit = guiCreateEdit(10, 34, 400, 34, "", false, win)
  local btn = guiCreateButton(10, 80, 400, 36, "Send to all players", false, win)
  local cancel = guiCreateButton(10, 124, 400, 28, "Cancel", false, win)
  addEventHandler("onClientGUIClick", btn, function()
    local text = guiGetText(edit)
    if text and text ~= "" then
      triggerServerEvent("rpMenu:announce", localPlayer, text)
    end
    idDialog = nil
    destroyElement(win)
  end, false)
  addEventHandler("onClientGUIClick", cancel, function()
    idDialog = nil
    destroyElement(win)
  end, false)
  guiFocus(edit)
end

-- Menu access and player modes are confirmed by the server.
local pendingToggle = false

local function requestToggle()
  if not allow then
    -- permission not known yet (e.g. logged in after the resource started):
    -- ask the server, and open the menu if the answer says staff.
    pendingToggle = true
    triggerServerEvent("rpMenu:requestStatus", localPlayer)
    return
  end
  setVisible(not visible)
end

addEvent("rpMenu:status", true)
addEventHandler("rpMenu:status", root, function(staff)
  allow = staff and true or false
  if not allow and visible then setVisible(false) end
  if pendingToggle then
    pendingToggle = false
    if allow then
      setVisible(not visible)
    else
      outputChatBox("RpAdmin menu is for staff only", 255, 120, 120)
    end
  end
end)

addEvent("rpMenu:playerModeState", true)
addEventHandler("rpMenu:playerModeState", root, function(mode)
  if mode == "Normal" or mode == "NoClip" or mode == "Godmode" then
    syncPlayerMode(mode)
  end
end)

addEvent("rpMenu:announcement", true)
addEventHandler("rpMenu:announcement", root, function(text, author)
  if source ~= resourceRoot or type(text) ~= "string" or text == "" or type(author) ~= "string" then return end
  announcementText = text:sub(1, 150)
  announcementAuthor = author:gsub("#%x%x%x%x%x%x", "")
  announcementStartTick = getTickCount()
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
  loadMenuFonts()
  mapTexture = dxCreateTexture("client/images/map.png")
  if not mapTexture then
    outputDebugString("[RpAdmin] Could not load client/images/map.png.", 2)
  end
  triggerServerEvent("rpMenu:requestStatus", localPlayer)
end)

-- ------------------------------------------------------------------
-- noclip + player id rendering
-- ------------------------------------------------------------------

local function moveNoclip()
  if not isElement(localPlayer) then return end
  local px, py, pz = getElementPosition(localPlayer)
  local cx, cy, cz, tx, ty, tz = getCameraMatrix()
  local dx, dy = tx - cx, ty - cy
  local len = math.sqrt(dx * dx + dy * dy)
  if len == 0 then return end
  local fx, fy = dx / len, dy / len
  local rx, ry = -fy, fx
  local speed = getKeyState("lshift") and 1.8 or 0.6
  local mx, my, mz = 0, 0, 0
  if getKeyState("w") then mx, my = mx + fx, my + fy end
  if getKeyState("s") then mx, my = mx - fx, my - fy end
  if getKeyState("a") then mx, my = mx - rx, my - ry end
  if getKeyState("d") then mx, my = mx + rx, my + ry end
  if getKeyState("space") then mz = mz + 0.9 end
  if getKeyState("lctrl") then mz = mz - 0.9 end
  if mx ~= 0 or my ~= 0 or mz ~= 0 then
    setElementPosition(localPlayer, px + mx * speed, py + my * speed, math.max(1, pz + mz * speed))
  end
end

local function drawPlayerIds()
  for _, player in ipairs(getElementsByType("player")) do
    if player ~= localPlayer then
      local px, py, pz = getElementPosition(player)
      if getDistanceBetweenPoints3D(px, py, pz, getElementPosition(localPlayer)) < 120 then
        local sx, sy = getScreenFromWorldPosition(px, py, pz + 1.15)
        if sx then
          dxDrawText("#" .. tostring(getElementData(player, "rpAdmin:playerId") or getElementID(player) or "?") .. " " .. getPlayerName(player),
            sx, sy, sx, sy, tocolor(231, 235, 245, 220), 1, "default-bold")
        end
      end
    end
  end
end

-- players list filtered by the search box
local function filteredPlayers()
  local list = {}
  local q = searchText:lower()
  for index, player in ipairs(getElementsByType("player")) do
    local name = getPlayerName(player)
    if q == "" or name:lower():find(q, 1, true) then
      local id = getElementData(player, "rpAdmin:playerId") or getElementID(player)
      if not id or id == "" then id = index end
      list[#list + 1] = { element = player, name = name, id = id, ping = getPlayerPing(player), you = player == localPlayer }
    end
  end
  return list
end

-- ------------------------------------------------------------------
-- player detail dialog
-- ------------------------------------------------------------------

local function openDetail(name, target)
  detailFor = name
  detailTarget = target or getPlayerFromName(name)
  detailTab = "actions"
  detailInfo = nil
  dmMode = false
  dmText = ""
  detailKeyIndex = 1
  triggerServerEvent("rpMenu:playerInfo", localPlayer, detailTarget or name)
end

local function closeDetail()
  stopSpectating()
  detailFor = nil
  detailTarget = nil
  detailInfo = nil
  detailTab = "actions"
  dmMode = false
  dmText = ""
end

addEvent("rpMenu:playerInfoData", true)
addEventHandler("rpMenu:playerInfoData", root, function(data)
  if data and detailFor and data.name == detailFor then
    detailInfo = data
  end
end)

addEvent("rpMenu:actionResult", true)
addEventHandler("rpMenu:actionResult", root, function(success, message)
  outputChatBox("[RpAdmin] " .. tostring(message or (success and "Action completed." or "Action failed.")),
    success and 110 or 255, success and 220 or 120, success and 160 or 120)
end)

-- ------------------------------------------------------------------
-- menu drawing
-- ------------------------------------------------------------------

local drawDetail -- forward declaration: drawMenu renders the dialog on top

local function inRect(px, py, x, y, w, h)
  return px >= x and px <= x + w and py >= y and py <= y + h
end

local function cycleVehicleCategory(dir)
  local current = 1
  for i, category in ipairs(VEHICLE_CATEGORIES) do
    if category == vehicleCategory then current = i end
  end
  current = ((current - 1 + dir) % #VEHICLE_CATEGORIES) + 1
  vehicleCategory = VEHICLE_CATEGORIES[current]
  vehicleSelectedIndex = 1
  vehicleScrollOffset = 0
end

local function teleportToMapSelection()
  if mapTeleportPending then return end
  if not mapSelection then
    outputChatBox("[RpAdmin] Click a location on the map first.", 255, 190, 60)
    return
  end
  local x, y = mapSelection.x, mapSelection.y
  mapTeleportPending = true
  stopSpectating()
  setCameraMatrix(x, y, 0)
  setTimer(function()
    local hit, _, _, z = processLineOfSight(x, y, 3000, x, y, -3000)
    setCameraTarget(localPlayer)
    mapTeleportPending = false
    if not hit then
      outputChatBox("[RpAdmin] Could not find ground at that map location.", 255, 120, 120)
      return
    end
    triggerServerEvent("rpMenu:mapTeleport", localPlayer, x, y, z)
    teleportMapOpen = false
  end, 150, 1)
end

local function drawTeleportMap(sw, sh, scale)
  dxDrawRectangle(0, 0, sw, sh, tocolor(5, 7, 12, 215))
  hitZones[#hitZones + 1] = { x = 0, y = 0, w = sw, h = sh, act = "block" }
  local panelW = math.min(math.floor(620 * scale), sw - 28)
  local mapSize = math.min(math.floor(520 * scale), sh - math.floor(150 * scale))
  local panelH = mapSize + math.floor(112 * scale)
  local x = math.floor((sw - panelW) / 2)
  local y = math.floor((sh - panelH) / 2)
  local mapX = x + math.floor((panelW - mapSize) / 2)
  local mapY = y + math.floor(52 * scale)
  dxDrawRectangle(x, y, panelW, panelH, tocolor(13, 16, 24, 250))
  dxDrawRectangle(x, y, panelW, 2, tocolor(18, 170, 128, 255))
  dxDrawText("Choose Teleport Location", x + 16, y + 8, x + panelW - 55, y + 42,
    tocolor(231, 235, 245, 255), 1.2 * scale, "default-bold", "left", "center")
  dxDrawText(materialIcon("close"), x + panelW - 46, y + 8, x + panelW - 12, y + 42,
    tocolor(255, 154, 154, 255), 1.1 * scale, materialIconsFont or "default-bold", "center", "center")
  hitZones[#hitZones + 1] = {
    x = x + panelW - 50, y = y + 6, w = 40, h = 38, act = "click",
    onClick = function() teleportMapOpen = false end,
  }
  if mapTexture and isElement(mapTexture) then
    dxDrawImage(mapX, mapY, mapSize, mapSize, mapTexture)
  else
    dxDrawRectangle(mapX, mapY, mapSize, mapSize, tocolor(24, 31, 40, 255))
    dxDrawText("Map image unavailable", mapX, mapY, mapX + mapSize, mapY + mapSize,
      tocolor(220, 220, 220, 255), 1 * scale, "default", "center", "center")
  end
  dxDrawRectangle(mapX, mapY, mapSize, 1, tocolor(255, 255, 255, 130))
  dxDrawRectangle(mapX, mapY + mapSize - 1, mapSize, 1, tocolor(255, 255, 255, 130))
  dxDrawRectangle(mapX, mapY, 1, mapSize, tocolor(255, 255, 255, 130))
  dxDrawRectangle(mapX + mapSize - 1, mapY, 1, mapSize, tocolor(255, 255, 255, 130))
  hitZones[#hitZones + 1] = { x = mapX, y = mapY, w = mapSize, h = mapSize, act = "map" }
  if mapSelection then
    local markerX = mapX + ((mapSelection.x + 3000) / 6000) * mapSize
    local markerY = mapY + ((3000 - mapSelection.y) / 6000) * mapSize
    dxDrawLine(markerX - 10, markerY, markerX + 10, markerY, tocolor(255, 80, 80, 255), 3)
    dxDrawLine(markerX, markerY - 10, markerX, markerY + 10, tocolor(255, 80, 80, 255), 3)
  end
  local footerY = mapY + mapSize + math.floor(8 * scale)
  local coords = mapSelection and string.format("Selected: %.0f, %.0f", mapSelection.x, mapSelection.y) or "Click the map to select a location"
  dxDrawText(coords, x + 14, footerY, x + panelW - 150, footerY + math.floor(36 * scale),
    tocolor(139, 147, 167, 255), 0.95 * scale, "default", "left", "center")
  local buttonW = math.floor(124 * scale)
  local buttonX = x + panelW - buttonW - math.floor(12 * scale)
  dxDrawRectangle(buttonX, footerY, buttonW, math.floor(36 * scale), tocolor(18, 95, 70, 235))
  dxDrawText("TELEPORT", buttonX, footerY, buttonX + buttonW, footerY + math.floor(36 * scale),
    tocolor(231, 255, 245, 255), 0.95 * scale, "default-bold", "center", "center")
  hitZones[#hitZones + 1] = { x = buttonX, y = footerY, w = buttonW, h = math.floor(36 * scale),
    act = "click", onClick = teleportToMapSelection }
end

local function drawVehiclePicker(sw, sh, scale)
  dxDrawRectangle(0, 0, sw, sh, tocolor(5, 7, 12, 220))
  hitZones[#hitZones + 1] = { x = 0, y = 0, w = sw, h = sh, act = "block" }
  local panelW = math.min(math.floor(1000 * scale), sw - 24)
  local panelH = math.min(math.floor(700 * scale), sh - 24)
  local x = math.floor((sw - panelW) / 2)
  local y = math.floor((sh - panelH) / 2)
  dxDrawRectangle(x, y, panelW, panelH, tocolor(13, 16, 24, 250))
  dxDrawRectangle(x, y, panelW, 2, tocolor(18, 170, 128, 255))
  dxDrawText("Vehicle Browser", x + 18, y + 8, x + panelW - 64, y + 40,
    tocolor(231, 235, 245, 255), 1.25 * scale, "default-bold", "left", "center")
  dxDrawText(materialIcon("close"), x + panelW - 48, y + 8, x + panelW - 12, y + 40,
    tocolor(255, 154, 154, 255), 1.1 * scale, materialIconsFont or "default-bold", "center", "center")
  hitZones[#hitZones + 1] = {
    x = x + panelW - 52, y = y + 6, w = 42, h = 38, act = "click",
    onClick = function() vehiclePickerOpen = false end,
  }

  local categoryY = y + math.floor(48 * scale)
  local gap = math.floor(5 * scale)
  local categoryW = math.floor((panelW - 28 - gap * (#VEHICLE_CATEGORIES - 1)) / #VEHICLE_CATEGORIES)
  for i, category in ipairs(VEHICLE_CATEGORIES) do
    local categoryName = category
    local cx = x + 14 + (i - 1) * (categoryW + gap)
    local selected = category == vehicleCategory
    dxDrawRectangle(cx, categoryY, categoryW, math.floor(32 * scale),
      selected and tocolor(18, 95, 70, 245) or tocolor(20, 25, 36, 235))
    dxDrawText(category, cx + 2, categoryY, cx + categoryW - 2, categoryY + math.floor(32 * scale),
      selected and tocolor(231, 255, 245, 255) or tocolor(139, 147, 167, 255),
      0.78 * scale, "default-bold", "center", "center", true)
    hitZones[#hitZones + 1] = {
      x = cx, y = categoryY, w = categoryW, h = math.floor(32 * scale), act = "click",
      onClick = function()
        vehicleCategory = categoryName
        vehicleSelectedIndex = 1
        vehicleScrollOffset = 0
      end,
    }
  end

  local list = filteredVehicles()
  local gridX = x + math.floor(14 * scale)
  local gridY = categoryY + math.floor(42 * scale)
  local gridW = panelW - math.floor(28 * scale)
  local columns = 3
  local cardGap = math.floor(10 * scale)
  local cardW = math.floor((gridW - cardGap * (columns - 1)) / columns)
  local cardH = math.floor(148 * scale)
  local footerH = math.floor(35 * scale)
  local visibleRows = math.max(1, math.floor((y + panelH - footerH - gridY - math.floor(10 * scale)) / (cardH + cardGap)))
  local visibleCount = visibleRows * columns
  local maxOffset = math.max(0, #list - visibleCount)
  vehicleScrollOffset = math.max(0, math.min(vehicleScrollOffset, maxOffset))
  if vehicleSelectedIndex > vehicleScrollOffset + visibleCount then
    vehicleScrollOffset = vehicleSelectedIndex - visibleCount
  elseif vehicleSelectedIndex <= vehicleScrollOffset then
    vehicleScrollOffset = vehicleSelectedIndex - 1
  end
  if #list == 0 then
    dxDrawText("No vehicles in this category.", gridX, gridY, gridX + gridW, gridY + 60,
      tocolor(139, 147, 167, 255), 1 * scale, "default", "center", "center")
  else
    for i = vehicleScrollOffset + 1, math.min(#list, vehicleScrollOffset + visibleCount) do
      local vehicle = list[i]
      local modelId = vehicle.model
      local itemIndex = i
      local relative = i - vehicleScrollOffset - 1
      local col = relative % columns
      local row = math.floor(relative / columns)
      local cx = gridX + col * (cardW + cardGap)
      local cy = gridY + row * (cardH + cardGap)
      local selected = vehicleSelectedIndex == i
      dxDrawRectangle(cx, cy, cardW, cardH, selected and tocolor(30, 52, 48, 245) or tocolor(18, 22, 32, 235))
      dxDrawRectangle(cx, cy, cardW, 2, selected and tocolor(110, 231, 160, 255) or tocolor(45, 52, 70, 255))
      local icon = getVehicleIcon(vehicle.category)
      if icon then
        dxDrawImage(cx + 5, cy + 6, cardW - 10, math.floor(92 * scale), icon)
      else
        dxDrawText(materialIcon("vehicle"), cx + 5, cy + 6, cx + cardW - 5, cy + math.floor(98 * scale),
          tocolor(212, 228, 223, 255), 2 * scale, materialIconsFont or "default-bold", "center", "center")
      end
      dxDrawText(vehicle.name, cx + 10, cy + math.floor(101 * scale), cx + cardW - 10, cy + math.floor(124 * scale),
        tocolor(231, 235, 245, 255), 1 * scale, "default-bold", "left", "center", true)
      dxDrawText(vehicle.category .. "  ·  ID " .. vehicle.model, cx + 10, cy + math.floor(123 * scale), cx + cardW - 10, cy + cardH - 2,
        tocolor(139, 147, 167, 255), 0.82 * scale, "default", "left", "center")
      hitZones[#hitZones + 1] = {
        x = cx, y = cy, w = cardW, h = cardH, act = "click",
        onClick = function()
          vehicleSelectedIndex = itemIndex
          spawnVehicle(modelId)
          vehiclePickerOpen = false
        end,
      }
    end
  end
  dxDrawText(string.format("%d vehicles · %s · click or Enter to spawn · wheel to browse", #list, vehicleCategory),
    x + 14, y + panelH - footerH, x + panelW - 14, y + panelH - 6,
    tocolor(139, 147, 167, 255), 0.88 * scale, "default", "left", "center")
end
--royal--

local function drawRow(x, y, w, h, icon, label, value, valueColor, onClick, arrows, isSelected, arrowsFn)
  local px, py = getCursorPosition()
  local hovered = px and py and inRect(px, py, x, y, w, h)
  local bg = isSelected and tocolor(224, 224, 224, 20) or (hovered and tocolor(224, 224, 224, 10) or tocolor(35, 45, 55, 5000))
  dxDrawRectangle(x, y, w, h, bg)
  --dxDrawRectangle(x, y + 3, 4, h - 6, isSelected and tocolor(122, 162, 255, 255) or tocolor(79, 124, 255, 200))
  dxDrawText(materialIcon(icon), x + 7, y + (h - 24) / 2, x + 31, y + (h + 24) / 2,
    tocolor(185, 195, 205, 255), 0.85, materialIconsFont or "default-bold", "center", "center")
  dxDrawText(label, x + 34, y, x + w - 120, y + h, tocolor(231, 235, 245, 255), 1, "default-bold", "left", "center")
  if value then
    dxDrawText(value, x + 34, y, x + w - (arrows and 74 or 34), y + h, valueColor or tocolor(139, 147, 167, 255), 0.95, "default", "right", "center")
  end
  if onClick then
    hitZones[#hitZones + 1] = { x = x, y = y, w = w, h = h, act = "click", onClick = onClick }
  end
  if arrows then
    dxDrawText(materialIcon("left"), x + w - 66, y, x + w - 46, y + h, tocolor(122, 162, 255, 255), 0.9, materialIconsFont or "default-bold", "center", "center")
    dxDrawText(materialIcon("right"), x + w - 36, y, x + w - 16, y + h, tocolor(122, 162, 255, 255), 0.9, materialIconsFont or "default-bold", "center", "center")
    hitZones[#hitZones + 1] = { x = x + w - 72, y = y, w = 28, h = h, act = "prev", arrowsFn = arrowsFn }
    hitZones[#hitZones + 1] = { x = x + w - 44, y = y, w = 28, h = h, act = "next", arrowsFn = arrowsFn }
  end
end

local function drawMenu()
  hitZones = {}
  local sw, sh = guiGetScreenSize()
  local scale = math.max(0.8, math.min(1.4, sh / 900))
  local w = math.floor(360 * scale)
  local rowH = math.floor(50 * scale)
  local headerH = math.floor(56 * scale)
  local tabsH = math.floor(34 * scale)
  local footH = math.floor(24 * scale)
  local x = math.floor(24 * scale)

  local rows = 0
  if not collapsed then
    if activeTab == "main" then rows = 6 end
    if activeTab == "players" then rows = 0 end
  end
  local h = headerH + tabsH + (collapsed and 0 or rows * rowH) + footH
  local y = math.floor(110 * scale)

  if activeTab == "players" then
    --dxDrawRectangle(0, 0, sw, sh, tocolor(5, 7, 12, 190))
  end

  -- Rounded panel with a thicker outline, matching the in-game reference.
  if not panelFrameTexture or panelFrameWidth ~= w or panelFrameHeight ~= h then
    if panelFrameTexture then destroyElement(panelFrameTexture) end
    panelFrameWidth, panelFrameHeight = w, h
    local border = math.max(3, math.floor(4 * scale))
    local inset = math.floor(border / 2)
    local radius = math.floor(15 * scale)
    local svg = string.format(
      '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><rect x="%d" y="%d" width="%d" height="%d" rx="%d" fill="#232d37" stroke="#232d37" stroke-width="%d"/></svg>',
      w, h, inset, inset, w - border, h - border, radius, border)
    panelFrameTexture = svgCreate(w, h, svg)
  end
  if panelFrameTexture then
    dxDrawImage(x, y, w, h, panelFrameTexture)
  else
    dxDrawRectangle(x, y, w, h, tocolor(35, 45, 55, 5000))
  end
  --dxDrawRectangle(x, y, w, 3, tocolor(18, 170, 128, 255))

  -- header
  dxDrawImage(50, 110, 160, 60, "client/images/rp.png")
  --dxDrawText("RpAdmin", x + 16, y + 8, x + w - 120, y + 40, tocolor(18, 170, 128, 255), 1.2 * scale, menuTitleFont or "default-bold", "left", "center")
  dxDrawText("in-game · royalputo", x + 78, y + 55, x + w - 120, y + 55, tocolor(165, 173, 190, 255), 0.9 * scale, menuFontRegular or "default", "left", "center")
  dxDrawText("v1.0.0", x + 185, y + 20, x + w - 120, y + 55, tocolor(165, 173, 190, 255), 0.9 * scale, menuFontRegular or "default", "left", "center")
  --dxDrawText("ADMIN", x + 4000, y + 8, x + w - 16, y + 40, tocolor(255, 255, 255, 255), 1 * scale, menuFontBold or "default-bold", "right", "center")
  --dxDrawRectangle(x + 12, y + 46, w - 24, 1, tocolor(45, 52, 70, 255))

  -- tabs
  local tabs = { { id = "main", label = "MAIN" }, { id = "players", label = "PLAYERS" } }
  local ty = y + headerH
  local tw = w / #tabs
  for i, t in ipairs(tabs) do
    local tx = x + (i - 1) * tw
    local active = activeTab == t.id
    dxDrawText(t.label, tx, ty, tx + tw, ty + tabsH, active and tocolor(18, 170, 128, 5000) or tocolor(139, 147, 167, 255), 1 * scale, "default-bold", "center", "center")
    if active then
      dxDrawRectangle(tx + tw * 0.2, ty + tabsH - 3, tw * 0.6, 2, tocolor(18, 170, 128, 5000))
    end
    hitZones[#hitZones + 1] = { x = tx, y = ty, w = tw, h = tabsH, act = "tab", tab = t.id }
  end
  dxDrawRectangle(x, ty + tabsH, w, 1, tocolor(45, 52, 70, 5000))

  if collapsed then
    dxDrawText(materialIcon(collapsed and "expandLess" or "expandMore"), x, y + h - footH, x + w, y + h,
      tocolor(139, 147, 167, 255), 1, materialIconsFont or "default-bold", "center", "center")
    hitZones[#hitZones + 1] = { x = x, y = y + h - footH, w = w, h = footH, act = "collapse" }
    return
  end

  local rowX = x + 8
  local rowW = w - 16
  local ry = ty + tabsH + 4

  -- keyboard navigation: clickable rows register here in draw order; the
  -- selected one is highlighted and Enter activates it.
  keyItems = {}

  if activeTab == "main" then
    local mainRows = {
      {
        icon = "playerMode", label = "Player Mode",
        value = function() return PLAYER_MODES[playerModeIndex] end,
        valueColor = function()
          return PLAYER_MODES[playerModeIndex] == appliedPlayerMode
            and tocolor(110, 231, 160, 255) or tocolor(255, 190, 90, 255)
        end,
        onClick = applyPlayerMode, arrowsFn = cyclePlayerMode,
      },
      {
        icon = "teleport", label = "Teleport", value = "Choose on map",
        onClick = function() teleportMapOpen = true; mapSelection = nil end,
      },
      {
        icon = "vehicle", label = "Vehicle", value = "Browse all",
        valueColor = tocolor(122, 162, 255, 255),
        onClick = function()
          vehiclePickerOpen = true
          vehicleCategory = "All"
          vehicleSelectedIndex = 1
          vehicleScrollOffset = 0
        end,
      },
      {
        icon = "heal", label = "Heal", value = function() return HEAL_TARGETS[healTargetIndex] end,
        valueColor = tocolor(122, 162, 255, 255),
        onClick = applyHealTarget, arrowsFn = cycleHealTarget,
      },
      { icon = "bring", label = "Bring Player by ID", onClick = function() openIdDialog("bring", "Bring Player") end },
      { icon = "kill", label = "Kill Player by ID", onClick = function() openIdDialog("kill", "Kill Player") end },
      { icon = "announcement", label = "Send Announcement", onClick = openAnnounceDialog },
      { icon = "respawn", label = "Respawn Vehicles", onClick = function() triggerServerEvent("rpMenu:respawnVehicles", localPlayer) end },
      {
        icon = "playerIds", label = "Player IDs",
        value = function() return playerIds and "On" or "Off" end,
        valueColor = function() return playerIds and tocolor(110, 231, 160, 255) or nil end,
        onClick = togglePlayerIds,
      },
      {
        icon = "time", label = "Server Time",
        value = function() return string.format("%02d:00", timeHour) end,
        valueColor = tocolor(122, 162, 255, 255),
        onClick = applyServerTime, arrowsFn = setTimeArrows,
      },
      {
        icon = "weather", label = "Weather",
        value = function() return WEATHERS[weatherIndex].name end,
        valueColor = tocolor(122, 162, 255, 255),
        onClick = applyServerWeather, arrowsFn = setWeatherArrows,
      },
    }
    keyItems = {}
    for i, item in ipairs(mainRows) do
      keyItems[i] = {
        onClick = item.onClick,
        arrows = item.arrowsFn ~= nil,
        arrowsFn = item.arrowsFn,
      }
    end
    mainSelectedIndex = math.max(1, math.min(mainSelectedIndex, #mainRows))
    local visibleRows = math.max(1, rows)
    if mainSelectedIndex <= mainScrollOffset then
      mainScrollOffset = mainSelectedIndex - 1
    elseif mainSelectedIndex > mainScrollOffset + visibleRows then
      mainScrollOffset = mainSelectedIndex - visibleRows
    end
    for i = mainScrollOffset + 1, math.min(#mainRows, mainScrollOffset + visibleRows) do
      local item = mainRows[i]
      local rowIndex = i
      local rowItem = item
      local value = type(item.value) == "function" and item.value() or item.value
      local valueColor = type(item.valueColor) == "function" and item.valueColor() or item.valueColor
      local click = function()
        mainSelectedIndex = rowIndex
        rowItem.onClick()
      end
      local arrowsFn
      if item.arrowsFn then
        arrowsFn = function(dir)
          mainSelectedIndex = rowIndex
          rowItem.arrowsFn(dir)
        end
      end
      local isSelected = mainSelectedIndex == rowIndex
      drawRow(rowX, ry, rowW, rowH, item.icon, item.label, value, valueColor,
        click, item.arrowsFn ~= nil, isSelected, arrowsFn)
      ry = ry + rowH
    end
  elseif activeTab == "players" then
    local px = math.floor(28 * scale)
    local pw = sw - px * 2
    local py = math.floor(sh * 0.21)
    local ph = math.floor(sh * 0.60)
    dxDrawRectangle(px, py, pw, ph, tocolor(13, 16, 24, 238))
    dxDrawRectangle(px, py, pw, 2, tocolor(18, 170, 128, 255))

    local list = filteredPlayers()
    local total = #list

    dxDrawText("Online Players", px + 28, py + 16, px + pw, py + 60, tocolor(110, 231, 160, 255), 1.7 * scale, "default-bold", "left", "top")
    dxDrawText(total .. " players online", px + 30, py + 62, px + pw, py + 86, tocolor(139, 147, 167, 255), 1 * scale, "default", "left", "top")

    -- search box
    local searchW = math.min(math.floor(312 * scale), math.floor(pw * 0.38))
    dxDrawRectangle(px + pw - searchW - 28, py + 24, searchW, 34, tocolor(10, 12, 18, 220))
    dxDrawText("Search: " .. searchText .. "_", px + pw - searchW - 18, py + 24, px + pw - 38, py + 58,
      searchText == "" and tocolor(139, 147, 167, 255) or tocolor(231, 235, 245, 255), 1, "default", "left", "center")
    dxDrawText("type to search · wheel scroll · enter select", px + pw - 340, py + 64, px + pw - 28, py + 86,
      tocolor(98, 107, 128, 255), 0.95, "default", "right", "top")

    -- cards
    local cardH = math.floor(72 * scale)
    local cardW = math.min(270, pw - 56)
    local cx = px + 28
    local cy0 = py + 100
    local visRows = math.max(1, math.floor((ph - (cy0 - py) - 16) / (cardH + 8)))
    local maxScroll = math.max(0, total - visRows)
    scrollOffset = math.max(0, math.min(scrollOffset, maxScroll))
    selIndex = math.max(0, math.min(selIndex, math.max(0, total - 1)))
    if selIndex >= scrollOffset + visRows then scrollOffset = selIndex - visRows + 1 end
    if selIndex < scrollOffset then scrollOffset = selIndex end

    if total == 0 then
      dxDrawText(searchText ~= "" and "No players match your search" or "No players online",
        cx, cy0 + 10, cx + cardW, cy0 + 10 + cardH, tocolor(139, 147, 167, 255), 1.1, "default-bold", "left", "center")
    else
      local cy = cy0
      local drawn = 0
      for i = scrollOffset + 1, total do
        local p = list[i]
        local isSel = (selIndex + 1) == i
        if cy + cardH > py + ph - 8 and drawn >= visRows then break end
        -- card
        dxDrawRectangle(cx, cy, cardW, cardH, tocolor(17, 21, 31, 235))
        local bc = isSel and tocolor(110, 231, 160, 255) or tocolor(35, 90, 70, 255)
        dxDrawRectangle(cx, cy, 2, cardH, bc)
        dxDrawRectangle(cx, cy + cardH - 2, math.floor(cardW * 0.55), 2, bc)
        dxDrawRectangle(cx + 14, cy + (cardH - 24) / 2, 24, 24, tocolor(18, 70, 56, 235))
        dxDrawText(tostring(p.id or "?"), cx + 14, cy + (cardH - 24) / 2, cx + 38, cy + (cardH + 24) / 2,
          tocolor(110, 231, 160, 255), 0.95, "default-bold", "center", "center")
        dxDrawText(p.name .. (p.you and " (you)" or ""), cx + 50, cy, cx + cardW - 80, cy + cardH, tocolor(231, 235, 245, 255), 1.05, "default-bold", "left", "center")
        dxDrawText(p.ping .. " ms", cx + cardW - 78, cy, cx + cardW - 14, cy + cardH, tocolor(139, 147, 167, 255), 0.9, "default", "right", "center")
        hitZones[#hitZones + 1] = { x = cx, y = cy, w = cardW, h = cardH, act = "click",
          onClick = function()
            selIndex = i - 1
            openDetail(p.name, p.element)
          end }
        drawn = drawn + 1
        cy = cy + cardH + 8
        if cy + cardH > py + ph - 8 then break end
      end

      -- scrollbar
      if total > visRows then
        local trackH = ph - 16
        local thumbH = math.max(30, math.floor(trackH * visRows / total))
        local thumbY = py + 8 + math.floor((trackH - thumbH) * (scrollOffset / math.max(1, maxScroll)))
        dxDrawRectangle(px + pw - 10, py + 8, 4, trackH, tocolor(30, 38, 56, 200))
        dxDrawRectangle(px + pw - 10, thumbY, 4, thumbH, tocolor(110, 231, 160, 200))
      end
    end
  end

  -- footer collapse arrow
  local fy = y + h - footH
  dxDrawRectangle(x, fy, w, 1, tocolor(45, 52, 70, 255))
  if activeTab == "main" then
    dxDrawText("UP/DOWN SCROLL", x + 12, fy, x + 116, y + h,
      tocolor(98, 107, 128, 255), 0.75 * scale, "default-bold", "left", "center")
  end
  dxDrawText(materialIcon(collapsed and "expandLess" or "expandMore"), x, fy, x + w, y + h,
    tocolor(139, 147, 167, 255), 1, materialIconsFont or "default-bold", "center", "center")
  hitZones[#hitZones + 1] = { x = x, y = fy, w = w, h = footH, act = "collapse" }

  -- keep the keyboard selection within the registered rows
  if keyIndex > #keyItems then keyIndex = #keyItems end

  drawDetail(scale)
  if teleportMapOpen then drawTeleportMap(sw, sh, scale) end
  if vehiclePickerOpen then drawVehiclePicker(sw, sh, scale) end
end

-- ------------------------------------------------------------------
-- detail dialog drawing
-- ------------------------------------------------------------------

local function drawButton(x, y, w, h, label, color, onClick)
  local selected = detailKeyIndex == #detailKeyItems + 1
  dxDrawRectangle(x, y, w, h, selected and tocolor(18, 55, 46, 245) or tocolor(16, 20, 30, 235))
  dxDrawRectangle(x, y, w, 1, tocolor(18, 170, 128, 220))
  dxDrawRectangle(x, y + h - 1, w, 1, tocolor(18, 170, 128, 220))
  dxDrawRectangle(x, y, 1, h, tocolor(18, 170, 128, 220))
  dxDrawRectangle(x + w - 1, y, 1, h, tocolor(18, 170, 128, 220))
  dxDrawText(label, x, y, x + w, y + h, color, 0.95, "default-bold", "center", "center")
  hitZones[#hitZones + 1] = { x = x, y = y, w = w, h = h, act = "click", onClick = onClick }
  detailKeyItems[#detailKeyItems + 1] = { onClick = onClick }
end

drawDetail = function(scale)
  if not detailFor then return end
  detailKeyItems = {}
  local sw, sh = guiGetScreenSize()
  dxDrawRectangle(0, 0, sw, sh, tocolor(5, 7, 12, 190))
  local w = math.min(700, sw - 32)
  local h = math.min(math.max(390, math.floor(430 * scale)), sh - 48)
  local x = math.floor((sw - w) / 2)
  local y = math.floor((sh - h) / 2)
  dxDrawRectangle(x, y, w, h, tocolor(13, 16, 24, 248))
  dxDrawRectangle(x, y, w, 2, tocolor(18, 170, 128, 255))

  -- title + close
  local infoId = (detailInfo and detailInfo.id) or "?"
  dxDrawText("[" .. tostring(infoId) .. "] " .. detailFor, x + 20, y + 14, x + w - 60, y + 50,
    tocolor(231, 235, 245, 255), 1.3 * scale, "default-bold", "left", "center")
  dxDrawText(materialIcon("close"), x + w - 48, y + 10, x + w - 14, y + 50,
    tocolor(255, 154, 154, 255), 1.1, materialIconsFont or "default-bold", "center", "center")
  hitZones[#hitZones + 1] = { x = x + w - 52, y = y + 10, w = 42, h = 44, act = "click", onClick = closeDetail }
  dxDrawRectangle(x + 12, y + 52, w - 24, 1, tocolor(45, 52, 70, 255))

  -- sidebar
  local sx = x + 12
  local sy = y + 64
  local sw2 = math.min(180, math.floor(w * 0.32))
  local tabs = { { id = "actions", label = "Actions" }, { id = "info", label = "Info" } }
  for _, t in ipairs(tabs) do
    local selected = detailTab == t.id
    dxDrawRectangle(sx, sy, sw2, math.floor(38 * scale), selected and tocolor(18, 55, 46, 245) or tocolor(16, 20, 30, 200))
    dxDrawText(t.label, sx + 12, sy, sx + sw2, sy + math.floor(38 * scale),
      selected and tocolor(110, 231, 180, 255) or tocolor(139, 147, 167, 255), 1.05 * scale, "default-bold", "left", "center")
    hitZones[#hitZones + 1] = { x = sx, y = sy, w = sw2, h = math.floor(38 * scale), act = "click",
      onClick = function() detailTab = t.id end }
    sy = sy + math.floor(44 * scale)
  end

  -- content
  local cx = sx + sw2 + 16
  local cw = x + w - cx - 16
  local cy = y + 64

  local function doAction(id)
    if id == "dm" then
      dmMode = true
      dmText = ""
      return
    elseif id == "spectate" then
      toggleSpectating(detailTarget)
      return
    end
    triggerServerEvent("rpMenu:playerAction", localPlayer, id, detailTarget or detailFor)
  end

  if detailTab == "actions" then
    dxDrawText("Player Actions", cx, cy, cx + cw, cy + 32, tocolor(231, 235, 245, 255), 1.25 * scale, "default-bold", "left", "top")
    cy = cy + 46
    local function group(title, items)
      dxDrawText(title, cx, cy, cx + cw, cy + 24, tocolor(139, 147, 167, 255), 1, "default", "left", "top")
      cy = cy + 30
      local bw = math.floor((cw - (#items - 1) * 10) / #items)
      local bh = math.floor(36 * scale)
      for i, it in ipairs(items) do
        local bx = cx + (i - 1) * (bw + 10)
        drawButton(bx, cy, bw, bh, it.label, tocolor(110, 231, 180, 255), function() doAction(it.id) end)
      end
      cy = cy + bh + 16
    end
    group("Moderation", {
      { id = "dm", label = "DM" },
      { id = "warn", label = "WARN" },
      { id = "kick", label = "KICK" },
      { id = "ban", label = "BAN" },
      { id = "kill", label = "KILL" },
    })
    group("Interaction", {
      { id = "heal", label = "HEAL" },
      { id = "goto", label = "GO TO" },
      { id = "bring", label = "BRING" },
      { id = "freeze", label = "FREEZE" },
      { id = "spectate", label = "SPECTATE" },
    })
    group("Troll", {
      { id = "slap", label = "SLAP" },
    })
    if dmMode then
      dxDrawRectangle(cx, y + h - 64, cw, 40, tocolor(10, 12, 18, 220))
      dxDrawText("DM to " .. detailFor .. ": " .. dmText .. "_", cx + 10, y + h - 64, cx + cw - 10, y + h - 24,
        tocolor(231, 235, 245, 255), 1, "default", "left", "center")
    end
  elseif detailTab == "info" then
    dxDrawText("Player Info", cx, cy, cx + cw, cy + 32, tocolor(231, 235, 245, 255), 1.25 * scale, "default-bold", "left", "top")
    cy = cy + 46
    if not detailInfo then
      dxDrawText("Loading info...", cx, cy, cx + cw, cy + 30, tocolor(139, 147, 167, 255), 1, "default", "left", "top")
      return
    end
    local rows = {
      { "Name", detailInfo.name },
      { "Element ID", tostring(detailInfo.id) },
      { "Ping", tostring(detailInfo.ping) .. " ms" },
      { "Health", tostring(detailInfo.health) .. " / 100" },
      { "Armor", tostring(detailInfo.armor) .. " / 100" },
      { "Account", detailInfo.account or "guest" },
      { "Serial", detailInfo.serial or "-" },
      { "IP", detailInfo.ip ~= "" and detailInfo.ip or "-" },
    }
    for _, r in ipairs(rows) do
      dxDrawText(r[1], cx, cy, cx + 130, cy + 26, tocolor(139, 147, 167, 255), 1, "default-bold", "left", "center")
      dxDrawText(r[2], cx + 140, cy, cx + cw, cy + 26, tocolor(231, 235, 245, 255), 1, "default", "left", "center")
      cy = cy + 30
    end
  end
end

-- ------------------------------------------------------------------
-- input
-- ------------------------------------------------------------------

local function handleClick(px, py)
  for i = #hitZones, 1, -1 do
    local zone = hitZones[i]
    if inRect(px, py, zone.x, zone.y, zone.w, zone.h) then
      if zone.act == "map" then
        local mapX, mapY = zone.x, zone.y
        mapSelection = {
          x = ((px - mapX) / zone.w) * 6000 - 3000,
          y = 3000 - ((py - mapY) / zone.h) * 6000,
        }
      elseif zone.act == "block" then
        return
      elseif zone.act == "tab" then
        activeTab = zone.tab
        teleportMapOpen = false
        vehiclePickerOpen = false
        selectedPlayer = nil
        keyIndex = 1
        keyItems = {}
      elseif zone.act == "collapse" then
        collapsed = not collapsed
        keyIndex = 1
        keyItems = {}
      elseif zone.act == "prev" and zone.arrowsFn then
        zone.arrowsFn(-1)
      elseif zone.act == "next" and zone.arrowsFn then
        zone.arrowsFn(1)
      elseif zone.act == "click" and zone.onClick then
        zone.onClick()
      end
      return
    end
  end
end

-- keyboard navigation: arrows + enter, backspace closes
local function switchTab(dir)
  local current = 1
  for i, t in ipairs(TAB_ORDER) do
    if activeTab == t then current = i end
  end
  current = ((current - 1 + dir) % #TAB_ORDER) + 1
  activeTab = TAB_ORDER[current]
  selectedPlayer = nil
  searchText = ""
  scrollOffset = 0
  selIndex = 0
  keyIndex = 1
  keyItems = {}
end

local function menuKey(key)
  if not visible or not allow or collapsed then return end
  if idDialog and isElement(idDialog) then return end
  if teleportMapOpen then
    if key == "enter" then
      teleportToMapSelection()
    end
    return
  end
  if vehiclePickerOpen then
    local list = filteredVehicles()
    if key == "arrow_l" then
      cycleVehicleCategory(-1)
    elseif key == "arrow_r" then
      cycleVehicleCategory(1)
    elseif key == "arrow_u" then
      vehicleSelectedIndex = math.max(1, vehicleSelectedIndex - 3)
    elseif key == "arrow_d" then
      vehicleSelectedIndex = math.min(#list, vehicleSelectedIndex + 3)
    elseif key == "enter" and list[vehicleSelectedIndex] then
      spawnVehicle(list[vehicleSelectedIndex].model)
      vehiclePickerOpen = false
    end
    return
  end
  if detailFor then
    if dmMode then
      if key == "enter" and dmText ~= "" then
        triggerServerEvent("rpMenu:playerAction", localPlayer, "dm", detailTarget or detailFor, dmText)
        dmText = ""
      end
      return
    end
    if key == "arrow_u" then
      detailKeyIndex = detailKeyIndex <= 1 and #detailKeyItems or detailKeyIndex - 1
    elseif key == "arrow_d" then
      detailKeyIndex = detailKeyIndex >= #detailKeyItems and 1 or detailKeyIndex + 1
    elseif key == "enter" then
      local item = detailKeyItems[detailKeyIndex]
      if item and item.onClick then item.onClick() end
    elseif key == "arrow_l" or key == "arrow_r" then
      detailTab = detailTab == "actions" and "info" or "actions"
      detailKeyIndex = 1
    end
    return
  end
  if activeTab == "players" then
    local list = filteredPlayers()
    local total = #list
    if total == 0 then return end
    if key == "arrow_u" then
      selIndex = math.max(0, selIndex - 1)
    elseif key == "arrow_d" then
      selIndex = math.min(total - 1, selIndex + 1)
    elseif key == "enter" then
      local p = list[selIndex + 1]
      if p then openDetail(p.name, p.element) end
    end
    return
  end
  if activeTab == "main" then
    local count = #keyItems
    if count == 0 then return end
    if key == "arrow_u" then
      mainSelectedIndex = math.max(1, mainSelectedIndex - 1)
    elseif key == "arrow_d" then
      mainSelectedIndex = math.min(count, mainSelectedIndex + 1)
    elseif key == "enter" then
      local item = keyItems[mainSelectedIndex]
      if item and item.onClick then item.onClick() end
    elseif key == "arrow_l" or key == "arrow_r" then
      local item = keyItems[mainSelectedIndex]
      if item and item.arrows and item.arrowsFn then
        item.arrowsFn(key == "arrow_l" and -1 or 1)
      else
        switchTab(key == "arrow_l" and -1 or 1)
      end
    end
    return
  end
  local n = #keyItems
  if n == 0 then return end
  keyIndex = math.max(0, math.min(n, keyIndex))
  local item = keyItems[keyIndex]
  if key == "arrow_u" then
    keyIndex = keyIndex <= 1 and n or keyIndex - 1
  elseif key == "arrow_d" then
    keyIndex = keyIndex >= n and 1 or keyIndex + 1
  elseif key == "enter" then
    item = keyItems[keyIndex]
    if item and item.onClick then item.onClick() end
  elseif key == "arrow_l" then
    if item and item.arrows and item.arrowsFn then
      item.arrowsFn(-1)
    else
      switchTab(-1)
    end
  elseif key == "arrow_r" then
    if item and item.arrows and item.arrowsFn then
      item.arrowsFn(1)
    else
      switchTab(1)
    end
  end
end

bindKey("arrow_u", "down", function() menuKey("arrow_u") end)
bindKey("arrow_d", "down", function() menuKey("arrow_d") end)
bindKey("arrow_l", "down", function() menuKey("arrow_l") end)
bindKey("arrow_r", "down", function() menuKey("arrow_r") end)
bindKey("enter", "down", function() menuKey("enter") end)
bindKey("backspace", "down", function()
  if idDialog and isElement(idDialog) then return end
  if visible and allow and teleportMapOpen then
    teleportMapOpen = false
    return
  end
  if visible and allow and vehiclePickerOpen then
    vehiclePickerOpen = false
    return
  end
  if visible and allow and detailFor then
    if dmMode and dmText ~= "" then
      dmText = dmText:sub(1, -2)
    else
      closeDetail()
    end
    return
  end
  if visible and allow and activeTab == "players" then
    if searchText ~= "" then
      searchText = searchText:sub(1, -2)
      selIndex = 0
      scrollOffset = 0
    else
      setVisible(false)
    end
    return
  end
  if visible and allow then setVisible(false) end
end)

-- typed characters feed the players search box
addEventHandler("onClientCharacter", root, function(ch)
  if idDialog and isElement(idDialog) then return end
  if visible and allow and detailFor and dmMode and ch and string.byte(ch) and string.byte(ch) >= 32 then
    dmText = dmText .. ch
    return
  end
  if visible and allow and activeTab == "players" and ch and string.byte(ch) and string.byte(ch) >= 32 then
    searchText = searchText .. ch
    selIndex = 0
    scrollOffset = 0
  end
end)

-- mouse wheel scrolls the players overlay
bindKey("mouse_wheel_up", "down", function()
  if idDialog and isElement(idDialog) then return end
  if visible and allow and vehiclePickerOpen then
    vehicleSelectedIndex = math.max(1, vehicleSelectedIndex - 3)
    vehicleScrollOffset = math.max(0, vehicleScrollOffset - 3)
  elseif visible and allow and activeTab == "main" and not teleportMapOpen then
    mainSelectedIndex = math.max(1, mainSelectedIndex - 1)
  elseif visible and allow and activeTab == "players" then
    scrollOffset = math.max(0, scrollOffset - 2)
  end
end)
bindKey("mouse_wheel_down", "down", function()
  if idDialog and isElement(idDialog) then return end
  if visible and allow and vehiclePickerOpen then
    local list = filteredVehicles()
    vehicleSelectedIndex = math.min(#list, vehicleSelectedIndex + 3)
    vehicleScrollOffset = math.min(math.max(0, #list - 1), vehicleScrollOffset + 3)
  elseif visible and allow and activeTab == "main" and not teleportMapOpen then
    mainSelectedIndex = math.min(#keyItems, mainSelectedIndex + 1)
  elseif visible and allow and activeTab == "players" then
    scrollOffset = scrollOffset + 2
  end
end)

local function drawServerAnnouncement()
  if not announcementText or not announcementStartTick then return end
  local elapsed = getTickCount() - announcementStartTick
  local duration = 8000
  if elapsed >= duration then
    announcementText = nil
    announcementAuthor = nil
    announcementStartTick = nil
    return
  end

  local sw, sh = guiGetScreenSize()
  local scale = math.max(0.85, math.min(1.15, sw / 1280))
  local textFont = menuFontRegular or "default"
  local authorFont = menuFontMedium or "default-bold"
  local textScale = 1.15 * scale
  local padding = math.floor(24 * scale)
  local maxWidth = math.min(math.floor(840 * scale), sw - math.floor(36 * scale))
  local minWidth = math.min(math.floor(360 * scale), maxWidth)
  local messageWidth = dxGetTextWidth(announcementText, textScale, textFont)
  local authorWidth = dxGetTextWidth("Announced by " .. announcementAuthor, 0.95 * scale, authorFont)
  local width = math.min(maxWidth, math.max(minWidth, math.floor(math.max(messageWidth, authorWidth) + padding * 2)))
  local textAreaWidth = math.max(1, width - padding * 2)
  local lineCount, lineWidth = 1, 0
  local spaceWidth = dxGetTextWidth(" ", textScale, textFont)
  for word in announcementText:gmatch("%S+") do
    local wordWidth = dxGetTextWidth(word, textScale, textFont)
    if lineWidth > 0 and lineWidth + spaceWidth + wordWidth > textAreaWidth then
      lineCount = lineCount + 1
      lineWidth = wordWidth
    else
      lineWidth = lineWidth + (lineWidth > 0 and spaceWidth or 0) + wordWidth
    end
    if wordWidth > textAreaWidth then
      lineCount = lineCount + math.ceil(wordWidth / textAreaWidth) - 1
      lineWidth = wordWidth % textAreaWidth
    end
  end
  local height = math.min(math.floor(66 * scale + lineCount * 20 * scale), sh - math.floor(48 * scale))
  local x = math.floor((sw - width) / 2)
  local y = math.floor(28 * scale)
  local fadeIn = math.min(elapsed / 180, 1)
  local fadeOut = elapsed > duration - 900 and (duration - elapsed) / 900 or 1
  local fade = math.min(fadeIn, fadeOut)
  local alpha = math.floor(205 * fade)

  dxDrawRectangle(x, y, width, height, tocolor(14, 21, 31, alpha))
  dxDrawRectangle(x, y, width, 2, tocolor(44, 211, 165, alpha))
  dxDrawRectangle(x, y + 2, 1, height - 2, tocolor(225, 241, 255, math.floor(42 * fade)))
  dxDrawRectangle(x + width - 1, y + 2, 1, height - 2, tocolor(225, 241, 255, math.floor(42 * fade)))
  dxDrawRectangle(x, y + height - 1, width, 1, tocolor(225, 241, 255, math.floor(42 * fade)))

  dxDrawText("Server Announcement", x + padding, y + 8, x + width - padding, y + 30,
    tocolor(105, 235, 190, alpha), 1.1 * scale, menuFontMedium or "default-bold",
    "center", "center", true, false)
  dxDrawText("Announced by " .. announcementAuthor, x + padding, y + 29, x + width - padding, y + 48,
    tocolor(165, 183, 197, alpha), 0.95 * scale, authorFont, "center", "center", true, false)
  dxDrawText(announcementText, x + padding, y + 54, x + width - padding, y + height - 10,
    tocolor(242, 245, 250, alpha), textScale, textFont, "center", "center", true, true)
end

addEventHandler("onClientRender", root, function()
  if spectatingTarget and not isElement(spectatingTarget) then
    stopSpectating()
  end
  if visible and allow then
    drawMenu()
  end
  if noclip then
    moveNoclip()
  end
  if playerIds then
    drawPlayerIds()
  end
  drawServerAnnouncement()
end)

addEventHandler("onClientPlayerQuit", root, function()
  if source == spectatingTarget then stopSpectating() end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
  stopSpectating()
  if mapTexture and isElement(mapTexture) then
    destroyElement(mapTexture)
  end
  for _, icon in pairs(vehicleIcons) do
    if icon and isElement(icon) then destroyElement(icon) end
  end
  if panelFrameTexture and isElement(panelFrameTexture) then
    destroyElement(panelFrameTexture)
  end
  if menuFontRegular and isElement(menuFontRegular) then destroyElement(menuFontRegular) end
  if menuFontMedium and isElement(menuFontMedium) then destroyElement(menuFontMedium) end
  if menuFontBold and isElement(menuFontBold) then destroyElement(menuFontBold) end
  if menuTitleFont and isElement(menuTitleFont) then destroyElement(menuTitleFont) end
  if materialIconsFont and isElement(materialIconsFont) then destroyElement(materialIconsFont) end
  if chatWasVisible ~= nil then
    showChat(chatWasVisible, chatInputWasBlocked)
    chatWasVisible = nil
    chatInputWasBlocked = nil
  end
  showCursor(false)
end)

addEventHandler("onClientClick", root, function(button, state, absoluteX, absoluteY)
  if button ~= "left" or state ~= "down" or not visible or not allow or (idDialog and isElement(idDialog)) then return end
  handleClick(absoluteX, absoluteY)
end)

bindKey("F5", "down", requestToggle)
addCommandHandler("rp", requestToggle)
