local addonName, ns = ...

local eventFrame = CreateFrame("Frame")
local handlers = {}

function ns.RegisterEvent(event, handler)
  if not handlers[event] then
    handlers[event] = {}
    eventFrame:RegisterEvent(event)
  end
  table.insert(handlers[event], handler)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
  for _, handler in ipairs(handlers[event]) do
    handler(...)
  end
end)

function ns.Print(fmt, ...)
  print("|cff33ccffChatVandelay|r " .. string.format(fmt, ...))
end

-- "Name-Realm" on retail; "First Surname" on Forever, where UnitName's second
-- return is the surname and there is no realm name.
function ns.CharacterKey()
  local name, surname = (UnitNameUnmodified or UnitName)("player")
  if surname and surname ~= "" then
    name = name .. " " .. surname
  end
  local realm = GetNormalizedRealmName()
  if not realm or realm == "" then
    realm = GetRealmName()
  end
  if realm and realm ~= "" then
    return name .. "-" .. realm
  end
  return name
end

ns.RegisterEvent("ADDON_LOADED", function(loadedName)
  if loadedName ~= addonName then
    return
  end
  -- Account-wide: profiles saved on one character can be loaded on any other in the same install.
  ChatVandelayDB = ChatVandelayDB or {}
  ns.db = ChatVandelayDB
  ns.db.profiles = ns.db.profiles or {}
  ns.db.options = ns.db.options or {}
  local options = ns.db.options
  if options.colors == nil then
    options.colors = true
  end
  if options.positions == nil then
    options.positions = true
  end
  if options.joinChannels == nil then
    options.joinChannels = true
  end
end)

local function SortedProfileNames()
  local names = {}
  for name in pairs(ns.db.profiles) do
    table.insert(names, name)
  end
  table.sort(names, function(a, b)
    return a:lower() < b:lower()
  end)
  return names
end
ns.SortedProfileNames = SortedProfileNames

local function PrintHelp()
  ns.Print("commands:")
  print("  /cv - open the window")
  print("  /cv save [name] - save this character's chat settings (default name: character-realm)")
  print("  /cv load <name> - apply a saved profile (reloads the UI)")
  print("  /cv delete <name> - delete a saved profile")
  print("  /cv list - list saved profiles")
  print("  /cv export [name] - show an export string (current settings if no name)")
  print("  /cv import - paste an export string")
end

SLASH_CHATVANDELAY1 = "/cv"
SLASH_CHATVANDELAY2 = "/chatvandelay"
SlashCmdList.CHATVANDELAY = function(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = cmd:lower()
  if cmd == "" then
    ns.Window.Toggle()
  elseif cmd == "save" then
    local name = rest ~= "" and rest or ns.CharacterKey()
    ns.SaveProfile(name)
  elseif cmd == "load" then
    if not ns.db.profiles[rest] then
      ns.Print("no profile named %q", rest)
      return
    end
    ns.ConfirmApply(ns.db.profiles[rest], rest)
  elseif cmd == "delete" then
    if not ns.db.profiles[rest] then
      ns.Print("no profile named %q", rest)
      return
    end
    ns.db.profiles[rest] = nil
    ns.Print("deleted %q", rest)
    ns.Window.Refresh()
  elseif cmd == "list" then
    local names = SortedProfileNames()
    if #names == 0 then
      ns.Print("no saved profiles")
    end
    for _, name in ipairs(names) do
      print("  " .. name)
    end
  elseif cmd == "export" then
    local snapshot
    if rest ~= "" then
      snapshot = ns.db.profiles[rest]
      if not snapshot then
        ns.Print("no profile named %q", rest)
        return
      end
    else
      snapshot = ns.Snapshot.Capture()
    end
    ns.Window.ShowExport(snapshot)
  elseif cmd == "import" then
    ns.Window.ShowImport()
  else
    PrintHelp()
  end
end

function ns.SaveProfile(name)
  ns.db.profiles[name] = ns.Snapshot.Capture()
  ns.Print("saved chat settings as %q", name)
  ns.Window.Refresh()
end

StaticPopupDialogs.CHATVANDELAY_APPLY = {
  text = "Apply chat settings from |cffffffff%s|r to this character?\n\nThis replaces your chat tabs, filters and channels, and reloads the UI.",
  button1 = ACCEPT,
  button2 = CANCEL,
  OnAccept = function(_, data)
    ns.Snapshot.Apply(data, ns.db.options)
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

function ns.ConfirmApply(snapshot, label)
  StaticPopup_Show("CHATVANDELAY_APPLY", label or snapshot.source or "?", nil, snapshot)
end
