local addonName, ns = ...

-- Reads and writes the same per-character settings the client keeps in
-- chat-cache.txt: chat windows (name, font size, background, lock/dock state,
-- position, message groups, channels) and chat type colors.
--
-- Applying writes everything through the client's SetChatWindow* /
-- Add/RemoveChatWindow* APIs and then reloads the UI, so Blizzard's own chat
-- code rebuilds the tabs and dock from the new settings exactly as it does at login.

local Snapshot = {}
ns.Snapshot = Snapshot

local VERSION = 1

local function MaxWindows()
  return (Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows) or NUM_CHAT_WINDOWS or 10
end

local function ServerChannelSet()
  local set = {}
  for _, name in ipairs({ EnumerateServerChannels() }) do
    set[name:lower()] = true
  end
  return set
end

-- Custom channels this character is in, in join order (General, Trade, etc. are skipped).
local function CaptureJoinedChannels()
  local server = ServerChannelSet()
  local channels = {}
  local list = { GetChannelList() }
  for i = 1, #list, 3 do
    local name = list[i + 1]
    if type(name) == "string" and not server[name:lower()] then
      table.insert(channels, name)
    end
  end
  return channels
end

local function CaptureWindow(index)
  local name, size, r, g, b, a, shown, locked, docked, uninteractable = GetChatWindowInfo(index)
  local window = {
    name = name or "",
    size = size,
    color = { r or 0, g or 0, b or 0, a or 0 },
    shown = shown and true or false,
    locked = locked and true or false,
    docked = (type(docked) == "number" and docked > 0) and docked or nil,
    uninteractable = uninteractable and true or false,
    messages = { GetChatWindowMessages(index) },
    channels = {},
  }
  local channels = { GetChatWindowChannels(index) }
  for i = 1, #channels, 2 do
    table.insert(window.channels, channels[i])
  end
  local point, x, y = GetChatWindowSavedPosition(index)
  if point then
    window.position = { point, x, y }
  end
  local width, height = GetChatWindowSavedDimensions(index)
  if width and height then
    window.dimensions = { width, height }
  end
  return window
end

local function CaptureColors()
  local colors = {}
  for chatType, info in pairs(ChatTypeInfo) do
    if type(chatType) == "string" and type(info) == "table" and info.r then
      colors[chatType] = { info.r, info.g, info.b, info.colorNameByClass and true or false }
    end
  end
  return colors
end

function Snapshot.Capture()
  local windows = {}
  for index = 1, MaxWindows() do
    windows[index] = CaptureWindow(index)
  end
  return {
    version = VERSION,
    source = ns.CharacterKey(),
    build = select(4, GetBuildInfo()),
    time = time(),
    windows = windows,
    colors = CaptureColors(),
    joinedChannels = CaptureJoinedChannels(),
  }
end

-- Validation for imported data: anything malformed is dropped, not applied.

local function IsNumber(value)
  return type(value) == "number" and value == value
end

local function StringList(list)
  local result = {}
  if type(list) == "table" then
    for _, value in ipairs(list) do
      if type(value) == "string" and value ~= "" then
        table.insert(result, value)
      end
    end
  end
  return result
end

local function CleanWindow(window)
  if type(window) ~= "table" then
    return
  end
  local clean = {
    name = type(window.name) == "string" and window.name or "",
    size = IsNumber(window.size) and window.size or nil,
    shown = window.shown == true,
    locked = window.locked == true,
    docked = IsNumber(window.docked) and window.docked > 0 and math.floor(window.docked) or nil,
    uninteractable = window.uninteractable == true,
    messages = StringList(window.messages),
    channels = StringList(window.channels),
  }
  local color = window.color
  if type(color) == "table" and IsNumber(color[1]) and IsNumber(color[2]) and IsNumber(color[3]) and IsNumber(color[4]) then
    clean.color = { color[1], color[2], color[3], color[4] }
  end
  local position = window.position
  if type(position) == "table" and type(position[1]) == "string" and IsNumber(position[2]) and IsNumber(position[3]) then
    clean.position = { position[1], position[2], position[3] }
  end
  local dimensions = window.dimensions
  if type(dimensions) == "table" and IsNumber(dimensions[1]) and IsNumber(dimensions[2]) then
    clean.dimensions = { dimensions[1], dimensions[2] }
  end
  return clean
end

-- Returns a validated copy of a snapshot, or nil and an error message.
function Snapshot.Validate(data)
  if type(data) ~= "table" or type(data.windows) ~= "table" then
    return nil, "no chat windows in the data"
  end
  if IsNumber(data.version) and data.version > VERSION then
    return nil, "made by a newer version of " .. addonName .. "; update the addon"
  end
  local clean = {
    version = VERSION,
    source = type(data.source) == "string" and data.source or nil,
    build = IsNumber(data.build) and data.build or nil,
    time = IsNumber(data.time) and data.time or nil,
    windows = {},
    colors = {},
    joinedChannels = StringList(data.joinedChannels),
  }
  for index = 1, MaxWindows() do
    clean.windows[index] = CleanWindow(data.windows[index])
  end
  if not clean.windows[1] then
    return nil, "the data has no settings for the General window"
  end
  if type(data.colors) == "table" then
    for chatType, color in pairs(data.colors) do
      if type(chatType) == "string" and type(color) == "table"
        and IsNumber(color[1]) and IsNumber(color[2]) and IsNumber(color[3]) then
        clean.colors[chatType] = { color[1], color[2], color[3], color[4] == true }
      end
    end
  end
  return clean
end

local function ApplyWindow(index, window, options)
  SetChatWindowName(index, window.name)
  if window.size and window.size > 0 then
    SetChatWindowSize(index, window.size)
  end
  if window.color then
    SetChatWindowColor(index, window.color[1], window.color[2], window.color[3])
    SetChatWindowAlpha(index, window.color[4])
  end
  SetChatWindowLocked(index, window.locked)
  SetChatWindowUninteractable(index, window.uninteractable)
  SetChatWindowShown(index, window.shown)
  SetChatWindowDocked(index, window.docked)

  for _, group in ipairs({ GetChatWindowMessages(index) }) do
    RemoveChatWindowMessages(index, group)
  end
  -- Copied verbatim: chat-cache.txt holds groups ChatTypeGroup doesn't list (e.g. SYSTEM_NOMENU).
  for _, group in ipairs(window.messages) do
    AddChatWindowMessages(index, group)
  end

  local existing = { GetChatWindowChannels(index) }
  for i = 1, #existing, 2 do
    RemoveChatWindowChannel(index, existing[i])
  end
  for _, channel in ipairs(window.channels) do
    AddChatWindowChannel(index, channel)
  end

  if options.positions then
    if window.position then
      SetChatWindowSavedPosition(index, window.position[1], window.position[2], window.position[3])
    end
    if window.dimensions then
      SetChatWindowSavedDimensions(index, window.dimensions[1], window.dimensions[2])
    end
  end
end

local function ColorDiffers(info, color)
  local epsilon = 0.002
  return math.abs(info.r - color[1]) > epsilon or math.abs(info.g - color[2]) > epsilon or math.abs(info.b - color[3]) > epsilon
end

local function ApplyColors(colors)
  for chatType, color in pairs(colors) do
    local info = ChatTypeInfo[chatType]
    if type(info) == "table" and info.r then
      if ColorDiffers(info, color) then
        pcall(ChangeChatColor, chatType, color[1], color[2], color[3])
      end
      if (info.colorNameByClass and true or false) ~= color[4] then
        pcall(SetChatColorNameByClass, chatType, color[4])
      end
    end
  end
end

-- Joins custom channels from the snapshot this character isn't in yet.
-- Returns how many joins were requested.
local function JoinMissingChannels(channels)
  local server = ServerChannelSet()
  local requested = 0
  for _, name in ipairs(channels) do
    if not server[name:lower()] and GetChannelName(name) == 0 then
      JoinPermanentChannel(name)
      requested = requested + 1
    end
  end
  return requested
end

local function ApplyAndReload(snapshot, options)
  for index = 1, MaxWindows() do
    local window = snapshot.windows[index]
    if window then
      ApplyWindow(index, window, options)
    end
  end
  if options.colors then
    ApplyColors(snapshot.colors)
  end
  ReloadUI()
end

function Snapshot.Apply(snapshot, options)
  local clean, err = Snapshot.Validate(snapshot)
  if not clean then
    ns.Print("can't apply: %s", err)
    return
  end
  options = options or {}
  if options.joinChannels and JoinMissingChannels(clean.joinedChannels) > 0 then
    ns.Print("joining channels, reloading in a moment...")
    -- Give the server a moment to confirm the joins before the UI reloads.
    C_Timer.After(2, function()
      ApplyAndReload(clean, options)
    end)
    return
  end
  ApplyAndReload(clean, options)
end
