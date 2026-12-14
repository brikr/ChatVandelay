local addonName, ns = ...

local Window = {}
ns.Window = Window

local ROW_HEIGHT = 22
local PADDING = 12
local WIDTH = 420

local frame, scrollBox, statusText, loadButton, deleteButton, exportButton
local selectedName

local function PopupEditBox(popup)
  return (popup.GetEditBox and popup:GetEditBox()) or popup.EditBox or popup.editBox
end

StaticPopupDialogs.CHATVANDELAY_SAVE = {
  text = "Save chat settings as:",
  button1 = SAVE,
  button2 = CANCEL,
  hasEditBox = true,
  maxLetters = 64,
  OnShow = function(self, data)
    local box = PopupEditBox(self)
    box:SetText(data and data.defaultName or ns.CharacterKey())
    box:HighlightText()
  end,
  OnAccept = function(self, data)
    local name = strtrim(PopupEditBox(self):GetText())
    if name == "" then
      return
    end
    if data and data.snapshot then
      ns.db.profiles[name] = data.snapshot
      ns.Print("saved imported settings as %q", name)
    else
      ns.SaveProfile(name)
    end
    selectedName = name
    Window.Refresh()
  end,
  EditBoxOnEnterPressed = function(self)
    local popup = self:GetParent()
    if popup.button1 and popup.button1:IsEnabled() then
      popup.button1:Click()
    end
  end,
  EditBoxOnEscapePressed = function(self)
    self:GetParent():Hide()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

StaticPopupDialogs.CHATVANDELAY_DELETE = {
  text = "Delete chat profile |cffffffff%s|r?",
  button1 = DELETE,
  button2 = CANCEL,
  OnAccept = function(_, name)
    ns.db.profiles[name] = nil
    if selectedName == name then
      selectedName = nil
    end
    Window.Refresh()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

local function Describe(snapshot)
  local parts = {}
  if snapshot.source then
    table.insert(parts, snapshot.source)
  end
  if snapshot.time then
    table.insert(parts, date("%Y-%m-%d %H:%M", snapshot.time))
  end
  return table.concat(parts, ", ")
end

local function CreateButton(parent, text, width, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width, 22)
  button:SetText(text)
  button:SetScript("OnClick", onClick)
  return button
end

local function CreateCheckbox(parent, key, label, tooltip)
  local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  check:SetSize(24, 24)
  local text = check.Text or check.text
  if not text then
    text = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", check, "RIGHT", 2, 0)
  end
  text:SetFontObject("GameFontHighlightSmall")
  text:SetText(label)
  check:SetScript("OnShow", function(self)
    self:SetChecked(ns.db.options[key])
  end)
  check:SetScript("OnClick", function(self)
    ns.db.options[key] = self:GetChecked() and true or false
  end)
  check:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(label, 1, 1, 1)
    GameTooltip:AddLine(tooltip, nil, nil, nil, true)
    GameTooltip:Show()
  end)
  check:SetScript("OnLeave", GameTooltip_Hide)
  return check
end

local function UpdateButtons()
  local hasSelection = selectedName and ns.db.profiles[selectedName] ~= nil
  loadButton:SetEnabled(hasSelection)
  deleteButton:SetEnabled(hasSelection)
  exportButton:SetText(hasSelection and "Export selected" or "Export current")
end

local function InitRow(button, name)
  if not button.Name then
    button:SetHeight(ROW_HEIGHT)
    button:RegisterForClicks("LeftButtonUp")
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    button.Selected = button:CreateTexture(nil, "BACKGROUND")
    button.Selected:SetAllPoints()
    button.Selected:SetColorTexture(0.2, 0.6, 1, 0.25)

    button.Name = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.Name:SetPoint("LEFT", 6, 0)
    button.Name:SetJustifyH("LEFT")
    button.Name:SetWordWrap(false)
    button.Info = button:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    button.Info:SetPoint("RIGHT", -6, 0)
    button.Info:SetJustifyH("RIGHT")
    button.Name:SetPoint("RIGHT", button.Info, "LEFT", -8, 0)

    button:SetScript("OnClick", function(self)
      selectedName = self.profileName
      Window.Refresh()
    end)
    button:SetScript("OnDoubleClick", function(self)
      ns.ConfirmApply(ns.db.profiles[self.profileName], self.profileName)
    end)
  end

  button.profileName = name
  button.Name:SetText(name)
  button.Info:SetText(Describe(ns.db.profiles[name]))
  button.Selected:SetShown(name == selectedName)
end

-- Export / import text dialog ------------------------------------------------

local textDialog

local function CreateTextDialog()
  textDialog = CreateFrame("Frame", "ChatVandelayTextFrame", UIParent, "BasicFrameTemplateWithInset")
  textDialog:SetSize(480, 340)
  textDialog:SetPoint("CENTER")
  textDialog:SetFrameStrata("DIALOG")
  textDialog:SetToplevel(true)
  textDialog:SetClampedToScreen(true)
  textDialog:SetMovable(true)
  textDialog:EnableMouse(true)
  textDialog:RegisterForDrag("LeftButton")
  textDialog:SetScript("OnDragStart", textDialog.StartMoving)
  textDialog:SetScript("OnDragStop", textDialog.StopMovingOrSizing)
  textDialog:Hide()
  table.insert(UISpecialFrames, textDialog:GetName())

  textDialog.Title = textDialog.TitleText or textDialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if not textDialog.TitleText then
    textDialog.Title:SetPoint("TOP", 0, -5)
  end

  textDialog.Hint = textDialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  textDialog.Hint:SetPoint("TOPLEFT", PADDING, -32)
  textDialog.Hint:SetPoint("TOPRIGHT", -PADDING, -32)
  textDialog.Hint:SetJustifyH("LEFT")

  local scroll = CreateFrame("ScrollFrame", nil, textDialog, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", PADDING, -52)
  scroll:SetPoint("BOTTOMRIGHT", -(PADDING + 24), 42)

  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetMaxLetters(0)
  edit:SetFontObject("ChatFontSmall")
  edit:SetSize(480 - PADDING * 2 - 24, 240)
  edit:SetScript("OnEscapePressed", function()
    textDialog:Hide()
  end)
  scroll:SetScrollChild(edit)
  scroll:EnableMouse(true)
  scroll:SetScript("OnMouseDown", function()
    edit:SetFocus()
  end)
  textDialog.EditBox = edit

  textDialog.Primary = CreateButton(textDialog, "", 120)
  textDialog.Primary:SetPoint("BOTTOMRIGHT", -PADDING, 12)
  textDialog.Secondary = CreateButton(textDialog, "", 120)
  textDialog.Secondary:SetPoint("RIGHT", textDialog.Primary, "LEFT", -6, 0)
end

local function ShowTextDialog(title, hint, text)
  if not textDialog then
    CreateTextDialog()
  end
  textDialog.Title:SetText(title)
  textDialog.Hint:SetText(hint)
  textDialog.EditBox:SetText(text or "")
  textDialog:Show()
  textDialog.EditBox:SetFocus()
  textDialog.EditBox:HighlightText()
end

function Window.ShowExport(snapshot)
  local text = ns.Serialize.Encode(snapshot)
  ShowTextDialog("Export chat settings",
    "Press Ctrl+C to copy, then use /cv import on the other character or install.", text)
  textDialog.EditBox:SetScript("OnTextChanged", function(self, userInput)
    -- Keep the export read-only.
    if userInput then
      self:SetText(text)
      self:HighlightText()
    end
  end)
  textDialog.Primary:SetText(CLOSE)
  textDialog.Primary:SetScript("OnClick", function()
    textDialog:Hide()
  end)
  textDialog.Secondary:Hide()
end

local function DecodeImport()
  local data, err = ns.Serialize.Decode(textDialog.EditBox:GetText())
  if data then
    data, err = ns.Snapshot.Validate(data)
  end
  if not data then
    ns.Print("can't import: %s", err)
  end
  return data
end

function Window.ShowImport()
  ShowTextDialog("Import chat settings", "Paste an export string with Ctrl+V.", "")
  textDialog.EditBox:SetScript("OnTextChanged", nil)
  textDialog.Primary:SetText("Apply now")
  textDialog.Primary:SetScript("OnClick", function()
    local snapshot = DecodeImport()
    if snapshot then
      textDialog:Hide()
      ns.ConfirmApply(snapshot)
    end
  end)
  textDialog.Secondary:SetText("Save as profile")
  textDialog.Secondary:SetScript("OnClick", function()
    local snapshot = DecodeImport()
    if snapshot then
      textDialog:Hide()
      StaticPopup_Show("CHATVANDELAY_SAVE", nil, nil, { snapshot = snapshot, defaultName = snapshot.source })
    end
  end)
  textDialog.Secondary:Show()
end

-- Main window ----------------------------------------------------------------

local function CreateWindow()
  frame = CreateFrame("Frame", "ChatVandelayFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(WIDTH, 400)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  table.insert(UISpecialFrames, frame:GetName())

  local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  if not frame.TitleText then
    title:SetPoint("TOP", 0, -5)
  end
  title:SetText(C_AddOns.GetAddOnMetadata(addonName, "Title"))

  local saveButton = CreateButton(frame, "Save current", 120, function()
    StaticPopup_Show("CHATVANDELAY_SAVE")
  end)
  saveButton:SetPoint("TOPLEFT", PADDING, -30)

  exportButton = CreateButton(frame, "Export current", 120, function()
    local snapshot = selectedName and ns.db.profiles[selectedName] or ns.Snapshot.Capture()
    Window.ShowExport(snapshot)
  end)
  exportButton:SetPoint("LEFT", saveButton, "RIGHT", 6, 0)

  local importButton = CreateButton(frame, "Import", 120, Window.ShowImport)
  importButton:SetPoint("LEFT", exportButton, "RIGHT", 6, 0)

  loadButton = CreateButton(frame, "Load", 100, function()
    ns.ConfirmApply(ns.db.profiles[selectedName], selectedName)
  end)
  loadButton:SetPoint("BOTTOMRIGHT", -PADDING, 12)

  deleteButton = CreateButton(frame, DELETE, 100, function()
    StaticPopup_Show("CHATVANDELAY_DELETE", selectedName, nil, selectedName)
  end)
  deleteButton:SetPoint("RIGHT", loadButton, "LEFT", -6, 0)

  local joinCheck = CreateCheckbox(frame, "joinChannels", "Join custom channels",
    "When loading, join custom chat channels the profile's character was in (General, Trade, etc. are joined automatically by zone). Password-protected channels can't be joined this way.")
  joinCheck:SetPoint("BOTTOMLEFT", PADDING - 2, 40)
  local positionsCheck = CreateCheckbox(frame, "positions", "Window positions and sizes",
    "When loading, also copy where undocked chat windows sit and how big they are. The main chat window's position is set by Edit Mode, not here.")
  positionsCheck:SetPoint("BOTTOMLEFT", joinCheck, "TOPLEFT", 0, 0)
  local colorsCheck = CreateCheckbox(frame, "colors", "Chat colors",
    "When loading, also copy the color of each chat type and channel, and which ones color names by class.")
  colorsCheck:SetPoint("BOTTOMLEFT", positionsCheck, "TOPLEFT", 0, 0)

  local optionsLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  optionsLabel:SetPoint("BOTTOMLEFT", colorsCheck, "TOPLEFT", 2, 2)
  optionsLabel:SetText("Tabs, filters, channels and font sizes are always loaded. Also load:")

  scrollBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
  scrollBox:SetPoint("TOPLEFT", saveButton, "BOTTOMLEFT", 0, -8)
  scrollBox:SetPoint("RIGHT", frame, "RIGHT", -(PADDING + 20), 0)
  scrollBox:SetPoint("BOTTOM", optionsLabel, "TOP", 0, 8)

  local scrollBar = CreateFrame("EventFrame", nil, frame, "WowTrimScrollBar")
  scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
  scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)

  local view = CreateScrollBoxListLinearView(0, 0, 0, 0)
  view:SetElementExtent(ROW_HEIGHT)
  view:SetElementInitializer("Button", InitRow)
  view:SetPanExtent(ROW_HEIGHT * 3)
  ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

  statusText = scrollBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  statusText:SetPoint("CENTER")
  statusText:SetText("No saved profiles yet.\nClick Save current on the character to copy from.")

  frame:SetScript("OnShow", Window.Refresh)
end

function Window.Refresh()
  if not frame or not frame:IsShown() then
    return
  end
  local names = ns.SortedProfileNames()
  scrollBox:SetDataProvider(CreateDataProvider(names), ScrollBoxConstants.RetainScrollPosition)
  statusText:SetShown(#names == 0)
  UpdateButtons()
end

function Window.Toggle()
  if not frame then
    CreateWindow()
  end
  frame:SetShown(not frame:IsShown())
end
