-- BananaLootRaiderUI.lua
-- Drei Fenster:
--   1) Roll-Sync-Popup: zeigt eingehende Rolls eines BananaLoot-
--      Lootmasters (Item, Countdown, laufende Wuerfe), MS/OS/TM-Buttons.
--   2) Loot-Historie: session-lokale Liste aller per Roll-Sync
--      empfangenen Vergaben.
--   3) SR-Sende-Fenster: sr/unsr per Shift-Klick an einen frei
--      eingetippten Lootmaster-Namen senden (reiner Sende-Komfort).
-- Dazu Minimap-Button und Sprachumschaltung.

BananaLootRaider_UI = {}

local function Trim(str)
    if not str then return str end
    local _, _, captured = string.find(str, "^%s*(.-)%s*$")
    return captured or str
end

local function AttachIconTooltip(row)
    row.iconFrame:SetScript("OnEnter", function()
        -- Fallback fuer Fragezeichen-Icons: Beim Drueberfahren das Item
        -- erneut aktiv beim Server anfragen und das Icon danach ein paar
        -- Sekunden lang neu aufloesen, bis die Textur da ist.
        if row.getItemID and row.refresh then
            local id = row.getItemID()
            if id then
                BananaLootRaider:QueryItem(id, true)
                row.hoverLeft = 4
                row.hoverTick = 0
                row.iconFrame:SetScript("OnUpdate", function()
                    row.hoverTick = row.hoverTick + arg1
                    if row.hoverTick < 0.5 then return end
                    row.hoverTick = 0
                    row.hoverLeft = row.hoverLeft - 0.5
                    row.refresh()
                    if row.hoverLeft <= 0 or BananaLootRaider:GetItemTexture(id) then
                        row.iconFrame:SetScript("OnUpdate", nil)
                    end
                end)
            end
        end
        if row.currentLink and string.find(row.currentLink, "|Hitem:") then
            local _, _, raw = string.find(row.currentLink, "item:([%d:%-]+)")
            local _, _, idStr = string.find(row.currentLink, "item:(%d+)")
            if idStr and BananaLootRaider.ShowItemTooltip then
                -- echter Tooltip, sonst lokal aus der Item-Datenbank (BananaLootRaiderItemTip.lua)
                BananaLootRaider:ShowItemTooltip(row.iconFrame, tonumber(idStr), "ANCHOR_RIGHT")
            else
                GameTooltip:SetOwner(row.iconFrame, "ANCHOR_RIGHT")
                if raw then
                    pcall(function() GameTooltip:SetHyperlink("item:" .. raw) end)
                end
                GameTooltip:Show()
            end
        end
    end)
    row.iconFrame:SetScript("OnLeave", function()
        row.iconFrame:SetScript("OnUpdate", nil)
        GameTooltip:Hide()
    end)
end

-- ============================================================
-- 1) ROLL-SYNC-POPUP
-- ============================================================
local rollSyncFrame = BBCreateFrame("Frame", "BananaLootRaiderRollSyncFrame", UIParent)
rollSyncFrame:SetWidth(260)
rollSyncFrame:SetHeight(320)
rollSyncFrame:SetPoint("CENTER", UIParent, "CENTER", -260, 0)
rollSyncFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 11, top = 11, bottom = 11 },
})
BananaLootRaider_Theme.Darken(rollSyncFrame)
rollSyncFrame:SetMovable(true)
rollSyncFrame:EnableMouse(true)
rollSyncFrame:RegisterForDrag("LeftButton")
rollSyncFrame:SetScript("OnDragStart", function() rollSyncFrame:StartMoving() end)
rollSyncFrame:SetScript("OnDragStop", function() rollSyncFrame:StopMovingOrSizing() end)
rollSyncFrame:SetFrameStrata("HIGH")
rollSyncFrame:Hide()

local rsCloseBtn = BBCreateFrame("Button", "BananaLootRaiderRollSyncCloseButton", rollSyncFrame, "UIPanelCloseButton")
rsCloseBtn:SetPoint("TOPRIGHT", rollSyncFrame, "TOPRIGHT", -4, -4)
rsCloseBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    rollSyncFrame:Hide()
end)

local rsTitle = rollSyncFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
rsTitle:SetPoint("TOP", rollSyncFrame, "TOP", 0, -12)
rsTitle:SetText(BananaLootRaider:L("RSWIN_TITLE"))

local rsIcon = rollSyncFrame:CreateTexture(nil, "ARTWORK")
rsIcon:SetWidth(28)
rsIcon:SetHeight(28)
rsIcon:SetPoint("TOPLEFT", rollSyncFrame, "TOPLEFT", 16, -36)

local rsIconFrame = BBCreateFrame("Frame", nil, rollSyncFrame)
rsIconFrame:SetWidth(28)
rsIconFrame:SetHeight(28)
rsIconFrame:SetPoint("TOPLEFT", rollSyncFrame, "TOPLEFT", 16, -36)
rsIconFrame:EnableMouse(true)
local rsIconRow = { iconFrame = rsIconFrame, currentLink = nil }
local rollSyncState, RefreshRollSyncPopup -- Vorwaertsdeklaration (unten befuellt)
rsIconRow.getItemID = function() return rollSyncState and rollSyncState.itemID end
rsIconRow.refresh = function() if RefreshRollSyncPopup then RefreshRollSyncPopup() end end
AttachIconTooltip(rsIconRow)

local rsItemText = rollSyncFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
rsItemText:SetPoint("LEFT", rsIcon, "RIGHT", 8, 0)
rsItemText:SetJustifyH("LEFT")
rsItemText:SetWidth(160)

local rsModeText = rollSyncFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
rsModeText:SetPoint("TOPLEFT", rsIcon, "BOTTOMLEFT", 0, -8)

local rsTimeText = rollSyncFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
rsTimeText:SetPoint("LEFT", rsModeText, "RIGHT", 12, 0)

local rsStatusText = rollSyncFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
rsStatusText:SetPoint("TOPLEFT", rsModeText, "BOTTOMLEFT", 0, -8)
rsStatusText:SetWidth(220)
rsStatusText:SetJustifyH("LEFT")

local rsScroll = BBCreateFrame("ScrollFrame", "BananaLootRaiderRollSyncScroll", rollSyncFrame, "UIPanelScrollFrameTemplate")
rsScroll:SetPoint("TOPLEFT", rollSyncFrame, "TOPLEFT", 16, -112)
rsScroll:SetPoint("BOTTOMRIGHT", rollSyncFrame, "BOTTOMRIGHT", -30, 60)

local rsChild = BBCreateFrame("Frame", "BananaLootRaiderRollSyncScrollChild", rsScroll)
rsChild:SetWidth(200)
rsChild:SetHeight(1)
rsScroll:SetScrollChild(rsChild)

local RS_ROW_H = 18
local RS_MAX = 15
local rsRows = {}

local function CreateRSListRow(i)
    local r = BBCreateFrame("Frame", "BananaLootRaiderRollSyncRow" .. i, rsChild)
    r:SetWidth(200)
    r:SetHeight(RS_ROW_H)
    r:SetPoint("TOPLEFT", rsChild, "TOPLEFT", 0, -(i - 1) * RS_ROW_H)

    r.nameText = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.nameText:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.nameText:SetWidth(130)
    r.nameText:SetJustifyH("LEFT")

    r.valueText = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.valueText:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.valueText:SetJustifyH("RIGHT")

    return r
end

for i = 1, RS_MAX do
    rsRows[i] = CreateRSListRow(i)
    rsRows[i]:Hide()
end

local rsOverflowText = rollSyncFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
rsOverflowText:SetPoint("BOTTOM", rollSyncFrame, "BOTTOM", 0, 66)
rsOverflowText:SetText("")

local rsMsBtn = BBCreateFrame("Button", "BananaLootRaiderRollSyncMsBtn", rollSyncFrame, "UIPanelButtonTemplate")
rsMsBtn:SetWidth(60)
rsMsBtn:SetHeight(20)
rsMsBtn:SetPoint("BOTTOMLEFT", rollSyncFrame, "BOTTOMLEFT", 16, 16)
rsMsBtn:SetText(BananaLootRaider:L("RSWIN_MS_BTN"))
rsMsBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    RandomRoll(1, 100)
end)

local rsOsBtn = BBCreateFrame("Button", "BananaLootRaiderRollSyncOsBtn", rollSyncFrame, "UIPanelButtonTemplate")
rsOsBtn:SetWidth(60)
rsOsBtn:SetHeight(20)
rsOsBtn:SetPoint("LEFT", rsMsBtn, "RIGHT", 6, 0)
rsOsBtn:SetText(BananaLootRaider:L("RSWIN_OS_BTN"))
rsOsBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    RandomRoll(1, 99)
end)

local rsTmBtn = BBCreateFrame("Button", "BananaLootRaiderRollSyncTmBtn", rollSyncFrame, "UIPanelButtonTemplate")
rsTmBtn:SetWidth(60)
rsTmBtn:SetHeight(20)
rsTmBtn:SetPoint("LEFT", rsOsBtn, "RIGHT", 6, 0)
rsTmBtn:SetText(BananaLootRaider:L("RSWIN_TM_BTN"))
rsTmBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    RandomRoll(1, 98)
end)

rollSyncState = {
    active = false,
    itemID = nil,
    mode = 0,
    duration = 0,
    startTime = 0,
    resolved = false,
    tie = false,
    winner = nil, winnerScore = nil, winnerRoll = nil, winnerPoolCode = nil,
    rolls = {},
    hideAt = nil,
}

function RefreshRollSyncPopup()
    if not rollSyncState.active then return end

    local icon = BananaLootRaider:ResolveItemIcon(rollSyncState.itemID)
    local display = BananaLootRaider:ResolveItemDisplay(rollSyncState.itemID)
    rsIcon:SetTexture(icon)
    if string.find(display, "|Hitem:") then
        rsIconRow.currentLink = display
    else
        rsIconRow.currentLink = nil
    end
    rsItemText:SetText(display)

    local modeText
    if rollSyncState.mode == 1 then modeText = BananaLootRaider:L("RSWIN_MODE_SR")
    elseif rollSyncState.mode == 2 then modeText = BananaLootRaider:L("RSWIN_MODE_ARF")
    else modeText = BananaLootRaider:L("RSWIN_MODE_OPEN") end
    rsModeText:SetText(modeText)

    if rollSyncState.resolved then
        rsTimeText:SetText("")
    else
        local remaining = rollSyncState.duration - (GetTime() - rollSyncState.startTime)
        if remaining < 0 then remaining = 0 end
        rsTimeText:SetText(string.format(BananaLootRaider:L("RSWIN_TIME_LEFT"), math.ceil(remaining)))
    end

    if rollSyncState.resolved then
        rsStatusText:SetText(string.format(BananaLootRaider:L("RSWIN_WINNER"), BananaLootRaider:ColoredName(rollSyncState.winner), rollSyncState.winnerRoll, rollSyncState.winnerScore))
        rsMsBtn:Disable()
        rsOsBtn:Disable()
        rsTmBtn:Disable()
    elseif rollSyncState.tie then
        rsStatusText:SetText(BananaLootRaider:L("RSWIN_TIE"))
        rsMsBtn:Enable()
        rsOsBtn:Enable()
        rsTmBtn:Enable()
    else
        rsStatusText:SetText("")
        rsMsBtn:Enable()
        rsOsBtn:Enable()
        rsTmBtn:Enable()
    end

    -- Sortierung: Pool-Prioritaet zuerst (Hauptspec schlaegt Off-Spec
    -- schlaegt Transmog), erst innerhalb derselben Kategorie nach Wurf-
    -- Wert absteigend. Round Robin (nur wenn der Lootmaster RR-Stufen
    -- mitsendet, siehe RU~...~RR-Feld): niedrigste RR unter den MS-
    -- Wuerfen gewinnt, Wuerfe mit hoeherer RR sind "nicht gewertet".
    local POOL_SYNC_PRIORITY = { ms = 1, os = 2, tmog = 3 }
    local names = {}
    local minRR = nil
    for name, entry in pairs(rollSyncState.rolls) do
        table.insert(names, name)
        if entry.type == "ms" and entry.rr and (not minRR or entry.rr < minRR) then minRR = entry.rr end
    end
    table.sort(names, function(a, b)
        local ea, eb = rollSyncState.rolls[a], rollSyncState.rolls[b]
        local pa = POOL_SYNC_PRIORITY[ea.type] or 9
        local pb = POOL_SYNC_PRIORITY[eb.type] or 9
        if pa ~= pb then return pa < pb end
        if ea.type == "ms" and ea.rr and eb.rr and ea.rr ~= eb.rr then return ea.rr < eb.rr end
        return ea.value > eb.value
    end)

    local anyExcluded = false
    for name, entry in pairs(rollSyncState.rolls) do
        if entry.type == "ms" and entry.rr and minRR and entry.rr > minRR then anyExcluded = true end
    end
    if table.getn(names) > RS_MAX then
        rsOverflowText:SetText(string.format(BananaLootRaider:L("RSWIN_OVERFLOW"), table.getn(names) - RS_MAX))
    elseif anyExcluded then
        rsOverflowText:SetText(BananaLootRaider:L("RSWIN_RR_LEGEND"))
    else
        rsOverflowText:SetText("")
    end

    local shown = 0
    for i = 1, table.getn(names) do
        shown = shown + 1
        if shown > RS_MAX then break end
        local name = names[i]
        local entry = rollSyncState.rolls[name]
        local row = rsRows[shown]
        local poolSuffix = ""
        if entry.type == "os" then poolSuffix = " (" .. BananaLootRaider:L("POOL_OS") .. ")"
        elseif entry.type == "tmog" then poolSuffix = " (" .. BananaLootRaider:L("POOL_TMOG") .. ")" end
        if entry.type == "ms" and entry.rr and minRR and entry.rr > minRR then
            -- Round Robin: Wurf zaehlt nicht (hoehere RR als der beste MS-Roller)
            row.nameText:SetText("|cff888888" .. name .. "|r")
            row.valueText:SetText("|cff888888" .. tostring(entry.value) .. " RR" .. entry.rr .. "|r |cffff5555X|r")
        else
            row.nameText:SetText(BananaLootRaider:ColoredName(name))
            local rrTag = ""
            if entry.type == "ms" and entry.rr then rrTag = " |cffffcc00RR" .. entry.rr .. "|r" end
            row.valueText:SetText(tostring(entry.value) .. rrTag .. poolSuffix)
        end
        row:Show()
    end
    for i = shown + 1, RS_MAX do rsRows[i]:Hide() end
    rsChild:SetHeight(math.max(1, shown * RS_ROW_H))

    if shown == 0 then
        rsRows[1].nameText:SetText(BananaLootRaider:L("RSWIN_NO_ROLLS"))
        rsRows[1].valueText:SetText("")
        rsRows[1]:Show()
    end
end

function BananaLootRaider_UI:HandleRollSync(msgType, fields, sender)
    if msgType == "RS" then
        rollSyncState.active = true
        rollSyncState.itemID = tonumber(fields[2]) or 0
        rollSyncState.duration = tonumber(fields[3]) or 60
        rollSyncState.mode = tonumber(fields[4]) or 0
        rollSyncState.startTime = GetTime()
        rollSyncState.resolved = false
        rollSyncState.tie = false
        rollSyncState.winner = nil
        rollSyncState.rolls = {}
        rollSyncState.hideAt = nil
        if BananaLootRaider_UI.ApplyScale then BananaLootRaider_UI:ApplyScale() end
        rollSyncFrame:Show()
        BananaLootRaider:PlayEventSound("RaidWarning", BananaLootRaider:GetSoundRollStartedEnabled())
        RefreshRollSyncPopup()

    elseif msgType == "RU" then
        local itemID = tonumber(fields[2])
        if not rollSyncState.active or itemID ~= rollSyncState.itemID then return end
        rollSyncState.rolls[fields[3]] = { value = tonumber(fields[4]) or 0, type = fields[5], rr = tonumber(fields[6]) }
        RefreshRollSyncPopup()

    elseif msgType == "RT" then
        local itemID = tonumber(fields[2])
        if not rollSyncState.active or itemID ~= rollSyncState.itemID then return end
        rollSyncState.rolls = {}
        rollSyncState.tie = true
        rollSyncState.startTime = GetTime()
        RefreshRollSyncPopup()

    elseif msgType == "RW" then
        local itemID = tonumber(fields[2])
        if not rollSyncState.active or itemID ~= rollSyncState.itemID then return end
        rollSyncState.resolved = true
        rollSyncState.winner = fields[3]
        rollSyncState.winnerScore = tonumber(fields[4]) or 0
        rollSyncState.winnerRoll = tonumber(fields[5]) or 0
        rollSyncState.winnerPoolCode = fields[6]
        rollSyncState.hideAt = GetTime() + 6
        BananaLootRaider:PlayEventSound("LEVELUP", BananaLootRaider:GetSoundWinnerEnabled())
        RefreshRollSyncPopup()

    elseif msgType == "RC" then
        local itemID = tonumber(fields[2])
        if not rollSyncState.active or itemID ~= rollSyncState.itemID then return end
        rollSyncState.active = false
        rollSyncFrame:Hide()
    end
end

-- ============================================================
-- 2) GETEILTE LOOT-HISTORIE
-- ============================================================
local historyFrame = BBCreateFrame("Frame", "BananaLootRaiderHistoryFrame", UIParent)
historyFrame:SetWidth(440)
historyFrame:SetHeight(420)
historyFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
historyFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 11, top = 11, bottom = 11 },
})
BananaLootRaider_Theme.Darken(historyFrame)
historyFrame:SetMovable(true)
historyFrame:EnableMouse(true)
historyFrame:RegisterForDrag("LeftButton")
historyFrame:SetScript("OnDragStart", function() historyFrame:StartMoving() end)
historyFrame:SetScript("OnDragStop", function() historyFrame:StopMovingOrSizing() end)
historyFrame:SetFrameStrata("HIGH")
historyFrame:Hide()

local historyTitleIcon = historyFrame:CreateTexture(nil, "ARTWORK")
historyTitleIcon:SetWidth(18)
historyTitleIcon:SetHeight(18)
historyTitleIcon:SetTexture(BananaLootRaider.IconPath("BananaLootRaider_Icon_64"))

local historyTitle = historyFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
historyTitle:SetText(BananaLootRaider:L("WIN_HISTORY_TITLE") .. " |cff9d9d9dv" .. BananaLootRaider.VERSION .. "|r")
historyTitle:SetPoint("TOP", historyFrame, "TOP", 0, -16)
historyTitleIcon:SetPoint("RIGHT", historyTitle, "LEFT", -6, 0)

local historyCloseBtn = BBCreateFrame("Button", "BananaLootRaiderHistoryCloseButton", historyFrame, "UIPanelCloseButton")
historyCloseBtn:SetPoint("TOPRIGHT", historyFrame, "TOPRIGHT", -6, -6)
historyCloseBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    this:GetParent():Hide()
end)

-- Kleine Sprach-Buttons "DE" / "EN" neben dem Schliessen-Kreuz (aktive Sprache golden)
local historyLangEn = BBCreateFrame("Button", "BananaLootRaiderHistoryLangEn", historyFrame, "UIPanelButtonTemplate")
historyLangEn:SetWidth(30)
historyLangEn:SetHeight(18)
historyLangEn:SetPoint("TOPRIGHT", historyFrame, "TOPRIGHT", -40, -9)
historyLangEn:SetText("EN")
local historyLangDe = BBCreateFrame("Button", "BananaLootRaiderHistoryLangDe", historyFrame, "UIPanelButtonTemplate")
historyLangDe:SetWidth(30)
historyLangDe:SetHeight(18)
historyLangDe:SetPoint("RIGHT", historyLangEn, "LEFT", -2, 0)
historyLangDe:SetText("DE")
function BananaLootRaider_UI:UpdateLangButtons()
    local fd = historyLangDe.GetFontString and historyLangDe:GetFontString()
    local fe = historyLangEn.GetFontString and historyLangEn:GetFontString()
    if not (fd and fe) then return end
    if BananaLootRaider:GetLanguage() == "en" then
        fd:SetTextColor(0.5, 0.5, 0.5); fe:SetTextColor(1, 0.82, 0)
    else
        fd:SetTextColor(1, 0.82, 0); fe:SetTextColor(0.5, 0.5, 0.5)
    end
end
local function PickLanguage(code)
    BananaLootRaider:PlayClickSound()
    BananaLootRaider:SetLanguage(code)
    DEFAULT_CHAT_FRAME:AddMessage(BananaLootRaider:L("OPT_LANGUAGE_SET"))
    if BananaLootRaider_UI.ApplyLocaleAll then BananaLootRaider_UI:ApplyLocaleAll() end
end
historyLangDe:SetScript("OnClick", function() PickLanguage("de") end)
historyLangEn:SetScript("OnClick", function() PickLanguage("en") end)
BananaLootRaider_UI:UpdateLangButtons()

-- Obere Buttonzeile (jeder Button haengt am vorherigen, in dieser Reihenfolge erzeugt):
-- Optionen | SR einreichen (Raid-Code) | Whisper-SR | ?
local historyOptBtn = BBCreateFrame("Button", "BananaLootRaiderHistoryOptBtn", historyFrame, "UIPanelButtonTemplate")
historyOptBtn:SetWidth(80)
historyOptBtn:SetHeight(22)
historyOptBtn:SetPoint("TOPLEFT", historyFrame, "TOPLEFT", 20, -44)
historyOptBtn:SetText(BananaLootRaider:L("UI_BTN_OPTIONS"))
historyOptBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    if BananaLootRaider_UI.ToggleOptions then BananaLootRaider_UI:ToggleOptions() end
end)

-- SR einreichen: oeffnet das Raid-Code-Fenster (wie "/blr code")
local historySubmitBtn = BBCreateFrame("Button", "BananaLootRaiderHistorySubmitBtn", historyFrame, "UIPanelButtonTemplate")
historySubmitBtn:SetWidth(112)
historySubmitBtn:SetHeight(22)
historySubmitBtn:SetPoint("LEFT", historyOptBtn, "RIGHT", 6, 0)
historySubmitBtn:SetText(BananaLootRaider:L("UI_BTN_SR_SUBMIT"))
historySubmitBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    if BananaLootRaider.ShowRaidCode then BananaLootRaider:ShowRaidCode() end
end)
historySubmitBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(historySubmitBtn, "ANCHOR_BOTTOM")
    GameTooltip:SetText(BananaLootRaider:L("UI_BTN_SR_SUBMIT_TOOLTIP"), 1, 1, 1, 1, 1)
    GameTooltip:Show()
end)
historySubmitBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Whisper-SR: das bisherige Sende-Fenster (sr/unsr per Shift-Klick an den Loot-Master)
local historySrBtn = BBCreateFrame("Button", "BananaLootRaiderHistorySrBtn", historyFrame, "UIPanelButtonTemplate")
historySrBtn:SetWidth(86)
historySrBtn:SetHeight(22)
historySrBtn:SetPoint("LEFT", historySubmitBtn, "RIGHT", 6, 0)
historySrBtn:SetText(BananaLootRaider:L("UI_BTN_SR_WHISPER"))
historySrBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    if BananaLootRaider_UI.ToggleSR then BananaLootRaider_UI:ToggleSR() end
end)

-- SR+ Liste: Uebersicht aller Reservierungen samt SR+ (vom Loot-Master synchronisiert)
local historyListBtn = BBCreateFrame("Button", "BananaLootRaiderHistoryListBtn", historyFrame, "UIPanelButtonTemplate")
historyListBtn:SetWidth(76)
historyListBtn:SetHeight(22)
historyListBtn:SetPoint("LEFT", historySrBtn, "RIGHT", 6, 0)
historyListBtn:SetText(BananaLootRaider:L("SRL_BTN"))
historyListBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    if BananaLootRaider.ToggleSRList then BananaLootRaider:ToggleSRList() end
end)
historyListBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(historyListBtn, "ANCHOR_BOTTOM")
    GameTooltip:SetText(BananaLootRaider:L("SRL_BTN_TIP"), 1, 1, 1, 1, 1)
    GameTooltip:Show()
end)
historyListBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local historyHelpBtn = BBCreateFrame("Button", "BananaLootRaiderHistoryHelpBtn", historyFrame, "UIPanelButtonTemplate")
historyHelpBtn:SetWidth(26)
historyHelpBtn:SetHeight(22)
historyHelpBtn:SetPoint("LEFT", historyListBtn, "RIGHT", 6, 0)
historyHelpBtn:SetText("?")
historyHelpBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    BananaLootRaider_UI:ShowHelp()
end)
historyHelpBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(historyHelpBtn, "ANCHOR_LEFT")
    GameTooltip:SetText(BananaLootRaider:L("UI_BTN_HELP_TOOLTIP"))
    GameTooltip:Show()
end)
historyHelpBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local historyHint = historyFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
historyHint:SetPoint("TOP", historyFrame, "TOP", 0, -72)
historyHint:SetWidth(400)
historyHint:SetJustifyH("CENTER")
historyHint:SetText(BananaLootRaider:L("WIN_HISTORY_HINT"))

-- Kleiner Rahmen um die Liste
local historyBox = BBCreateFrame("Frame", "BananaLootRaiderHistoryBox", historyFrame)
historyBox:SetPoint("TOPLEFT", historyFrame, "TOPLEFT", 10, -118)
historyBox:SetPoint("BOTTOMRIGHT", historyFrame, "BOTTOMRIGHT", -8, 16)
historyBox:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
historyBox:SetBackdropColor(0, 0, 0, 0.6)
historyBox:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)

local historyScroll = BBCreateFrame("ScrollFrame", "BananaLootRaiderHistoryScroll", historyFrame, "UIPanelScrollFrameTemplate")
historyScroll:SetPoint("TOPLEFT", historyFrame, "TOPLEFT", 16, -124)
historyScroll:SetPoint("BOTTOMRIGHT", historyFrame, "BOTTOMRIGHT", -30, 22)

local historyChild = BBCreateFrame("Frame", "BananaLootRaiderHistoryScrollChild", historyScroll)
historyChild:SetWidth(380)
historyChild:SetHeight(1)
historyScroll:SetScrollChild(historyChild)

local HISTORY_ROW_H = 36
local HISTORY_MAX = 200          -- maximal gespeicherte Vergaben
local HISTORY_W = 380
-- Spalten: Zeit | Item | Gewinner | Pool (x-Anfang, Breite)
local COLS = { { 0, 44 }, { 44, 166 }, { 210, 102 }, { 312, 68 } }
local historyRows = {}
local historyGroups = {}         -- neueste zuerst: { name=, expanded=, entries={neueste zuerst} }

historyScroll:EnableMouseWheel(true)
historyScroll:SetScript("OnMouseWheel", function()
    local cur = historyScroll:GetVerticalScroll()
    local max = historyScroll:GetVerticalScrollRange()
    local nv = cur - arg1 * HISTORY_ROW_H * 1.5
    if nv < 0 then nv = 0 end
    if nv > max then nv = max end
    historyScroll:SetVerticalScroll(nv)
    local bar = BBGetGlobal("BananaLootRaiderHistoryScrollScrollBar")
    if bar then bar:SetValue(nv) end
end)
historyBox:EnableMouseWheel(true)
historyBox:SetScript("OnMouseWheel", function()
    local f = historyScroll:GetScript("OnMouseWheel")
    if f then f() end
end)

local function CreateHistoryRow(i)
    local r = BBCreateFrame("Button", "BananaLootRaiderHistoryRow" .. i, historyChild)
    r:SetWidth(HISTORY_W)
    r:SetHeight(HISTORY_ROW_H - 2)
    r:SetPoint("TOPLEFT", historyChild, "TOPLEFT", 0, -(i - 1) * HISTORY_ROW_H)
    r:EnableMouseWheel(true)
    r:SetScript("OnMouseWheel", function()
        local f = historyScroll:GetScript("OnMouseWheel")
        if f then f() end
    end)
    r:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    r.dividers = {}
    for k = 2, 4 do
        local t = r:CreateTexture(nil, "ARTWORK")
        t:SetTexture(0.45, 0.45, 0.45, 0.9)
        t:SetWidth(1)
        t:SetPoint("TOP", r, "TOPLEFT", COLS[k][1], -3)
        t:SetPoint("BOTTOM", r, "BOTTOMLEFT", COLS[k][1], 3)
        r.dividers[k] = t
    end
    local function Cell(k, font)
        local fs = r:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("LEFT", r, "LEFT", COLS[k][1] + 3, 0)
        fs:SetWidth(COLS[k][2] - 6)
        fs:SetHeight(28)
        fs:SetJustifyH("CENTER")
        fs:SetJustifyV("MIDDLE")
        return fs
    end
    r.timeText = Cell(1, "GameFontDisableSmall")
    r.itemText = Cell(2, "GameFontHighlightSmall")
    r.winnerText = Cell(3, "GameFontHighlightSmall")
    r.poolText = Cell(4, "GameFontHighlightSmall")
    -- Gruppenkopf (Boss/Mob): ein breiter, zentrierter Text
    r.headText = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.headText:SetPoint("LEFT", r, "LEFT", 6, 0)
    r.headText:SetWidth(HISTORY_W - 12)
    r.headText:SetHeight(28)
    r.headText:SetJustifyH("CENTER")
    r.headText:SetJustifyV("MIDDLE")
    r:SetScript("OnClick", function()
        local g = this.group
        if g then
            g.expanded = not g.expanded
            BananaLootRaider_UI:RefreshHistory()
        end
    end)
    return r
end

local function GetHistoryRow(i)
    if not historyRows[i] then historyRows[i] = CreateHistoryRow(i) end
    return historyRows[i]
end

local historyOverflowText = historyFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
historyOverflowText:SetPoint("BOTTOM", historyFrame, "BOTTOM", 0, 4)
historyOverflowText:SetText("")

local HISTORY_POOL_LABEL_KEY = {
    ms = "POOL_MS", os = "POOL_OS", tmog = "POOL_TMOG",
    manual = "POOL_MANUAL", bank = "POOL_BANK", raidroll = "POOL_RAIDROLL",
}

local function SetRowMode(row, isHead)
    if isHead then
        row:SetBackdropColor(0.25, 0.18, 0.02, 0.9)
        row:SetBackdropBorderColor(0.9, 0.7, 0.2, 1)
        row.headText:Show()
        row.timeText:Hide(); row.itemText:Hide(); row.winnerText:Hide(); row.poolText:Hide()
        for k = 2, 4 do row.dividers[k]:Hide() end
        row:EnableMouse(true)
    else
        row:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
        row:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)
        row.headText:Hide()
        row.timeText:Show(); row.itemText:Show(); row.winnerText:Show(); row.poolText:Show()
        for k = 2, 4 do row.dividers[k]:Show() end
        row:EnableMouse(false)
        row.group = nil
    end
end

function BananaLootRaider_UI:RefreshHistory()
    local shown = 0
    local ng = table.getn(historyGroups)
    for gi = 1, ng do
        local g = historyGroups[gi]
        shown = shown + 1
        local row = GetHistoryRow(shown)
        SetRowMode(row, true)
        row.group = g
        row.headText:SetText((g.expanded and "[-] " or "[+] ") .. g.name .. "  |cffaaaaaa" .. (g.time or "") .. "  (" .. table.getn(g.entries) .. ")|r")
        row:Show()
        if g.expanded then
            for ei = 1, table.getn(g.entries) do
                local entry = g.entries[ei]
                shown = shown + 1
                local er = GetHistoryRow(shown)
                SetRowMode(er, false)
                er.timeText:SetText(entry.time)
                er.itemText:SetText(BananaLootRaider:ResolveItemDisplay(entry.itemID))
                er.winnerText:SetText(BananaLootRaider:ColoredName(entry.winner))
                local labelKey = HISTORY_POOL_LABEL_KEY[entry.poolCode]
                er.poolText:SetText(labelKey and BananaLootRaider:L(labelKey) or (entry.poolCode or ""))
                er:Show()
            end
        end
    end
    for i = shown + 1, table.getn(historyRows) do historyRows[i]:Hide() end

    if shown == 0 then
        local row = GetHistoryRow(1)
        SetRowMode(row, true)
        row.group = nil
        row:EnableMouse(false)
        row.headText:SetText(BananaLootRaider:L("HISTORY_EMPTY"))
        row:Show()
        shown = 1
    end
    historyOverflowText:SetText("")
    historyChild:SetHeight(math.max(1, shown * HISTORY_ROW_H))
    historyScroll:UpdateScrollChildRect()
end
local function RefreshHistoryList() BananaLootRaider_UI:RefreshHistory() end

function BananaLootRaider_UI:AddHistoryEntry(itemID, winner, poolCode, source, seq)
    local unknown = (not source or source == "")
    if unknown then source = "?" end
    seq = tonumber(seq) or 0
    local now = GetTime and GetTime() or 0
    local g = historyGroups[1]
    -- gleiche Gruppe: gleicher Mob UND gleiche Kill-Nummer (gleichnamige, nacheinander getoetete Mobs
    -- bleiben getrennt); ohne Kill-Nummer (aeltere BananaLoot-Version) trennt eine Pause von 5 Minuten
    local same = g and g.src == source and g.seq == seq
    if same and seq == 0 and (now - (g.last or now)) > 300 then same = false end
    if not same then
        -- neue Gruppe: neueste aufgeklappt, die bisherigen bleiben wie sie sind
        g = { src = source, seq = seq, name = unknown and BananaLootRaider:L("HISTORY_UNKNOWN_SOURCE") or source,
              expanded = true, entries = {}, time = date("%H:%M") }
        table.insert(historyGroups, 1, g)
    end
    g.last = now
    table.insert(g.entries, 1, {
        time = date("%H:%M"),
        itemID = itemID,
        winner = winner,
        poolCode = poolCode,
    })
    -- Gesamtzahl begrenzen: aelteste Gruppen/Eintraege verwerfen
    local total = 0
    for gi = 1, table.getn(historyGroups) do total = total + table.getn(historyGroups[gi].entries) end
    while total > HISTORY_MAX and table.getn(historyGroups) > 0 do
        local last = historyGroups[table.getn(historyGroups)]
        table.remove(last.entries)
        total = total - 1
        if table.getn(last.entries) == 0 then table.remove(historyGroups) end
    end
    if historyFrame:IsShown() then RefreshHistoryList() end
end

function BananaLootRaider_UI:Toggle()
    if historyFrame:IsShown() then
        historyFrame:Hide()
    else
        if BananaLootRaider_UI.ApplyScale then BananaLootRaider_UI:ApplyScale() end
        RefreshHistoryList()
        historyFrame:Show()
    end
end

-- ============================================================
-- 3) SR-SENDE-FENSTER (sr/unsr per Shift-Klick, reiner Sende-Komfort)
-- ============================================================
local srSendFrame = BBCreateFrame("Frame", "BananaLootRaiderSRSendFrame", UIParent)
srSendFrame:SetWidth(360)
srSendFrame:SetHeight(200)
srSendFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
srSendFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 11, top = 11, bottom = 11 },
})
BananaLootRaider_Theme.Darken(srSendFrame)
srSendFrame:SetMovable(true)
srSendFrame:EnableMouse(true)
srSendFrame:RegisterForDrag("LeftButton")
srSendFrame:SetScript("OnDragStart", function() srSendFrame:StartMoving() end)
srSendFrame:SetScript("OnDragStop", function() srSendFrame:StopMovingOrSizing() end)
srSendFrame:SetFrameStrata("DIALOG")
srSendFrame:Hide()

local srSendCloseBtn = BBCreateFrame("Button", "BananaLootRaiderSRSendCloseButton", srSendFrame, "UIPanelCloseButton")
srSendCloseBtn:SetPoint("TOPRIGHT", srSendFrame, "TOPRIGHT", -4, -4)
srSendCloseBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    this:GetParent():Hide()
end)

local srSendTitle = srSendFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
srSendTitle:SetPoint("TOP", srSendFrame, "TOP", 0, -16)
srSendTitle:SetText(BananaLootRaider:L("UI_SR_TITLE"))

local srSendHint = srSendFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
srSendHint:SetPoint("TOP", srSendFrame, "TOP", 0, -38)
srSendHint:SetWidth(320)
srSendHint:SetJustifyH("CENTER")
srSendHint:SetText(BananaLootRaider:L("UI_SR_HINT"))

local srSendNameLabel = srSendFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
srSendNameLabel:SetPoint("TOPLEFT", srSendFrame, "TOPLEFT", 20, -80)
srSendNameLabel:SetText(BananaLootRaider:L("UI_SR_NAME_LABEL"))

local srSendNameBox = BBCreateFrame("EditBox", "BananaLootRaiderSRSendNameBox", srSendFrame, "InputBoxTemplate")
srSendNameBox:SetWidth(180)
srSendNameBox:SetHeight(20)
srSendNameBox:SetPoint("TOPLEFT", srSendNameLabel, "BOTTOMLEFT", 6, -6)
srSendNameBox:SetAutoFocus(false)
srSendNameBox:SetMaxLetters(24)

local srSendItemLabel = srSendFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
srSendItemLabel:SetPoint("TOPLEFT", srSendNameBox, "BOTTOMLEFT", -6, -14)
srSendItemLabel:SetText(BananaLootRaider:L("UI_SR_ITEM_LABEL"))

local srSendItemBox = BBCreateFrame("EditBox", "BananaLootRaiderSRSendItemBox", srSendFrame, "InputBoxTemplate")
srSendItemBox:SetWidth(300)
srSendItemBox:SetHeight(20)
srSendItemBox:SetPoint("TOPLEFT", srSendItemLabel, "BOTTOMLEFT", 6, -6)
srSendItemBox:SetAutoFocus(false)

-- Shift-Klick auf ein Item traegt normalerweise ueber ChatEdit_InsertLink
-- automatisch in die aktuell fokussierte EditBox ein, sobald sie sich
-- selbst als Ziel meldet (siehe globale ChatEdit_InsertLink-Kette in
-- Blizzards FrameXML). SetAutoFocus(false) reicht dafuer nicht aus --
-- die Box muss beim Klicken den Fokus tatsaechlich halten, daher wird
-- der Fokus explizit beim Betreten des Fensters gesetzt.
srSendFrame:SetScript("OnShow", function()
    srSendItemBox:SetFocus()
end)

local srSendSendBtn = BBCreateFrame("Button", "BananaLootRaiderSRSendSendBtn", srSendFrame, "UIPanelButtonTemplate")
srSendSendBtn:SetWidth(100)
srSendSendBtn:SetHeight(20)
srSendSendBtn:SetPoint("BOTTOMLEFT", srSendFrame, "BOTTOMLEFT", 20, 16)
srSendSendBtn:SetText(BananaLootRaider:L("UI_SR_SEND_BTN"))
srSendSendBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    local name = Trim(srSendNameBox:GetText())
    local item = srSendItemBox:GetText()
    local ok, err = BananaLootRaider:SendSR(name, item)
    if ok then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLootRaider:L("UI_SR_SENT"), item, name))
    elseif err == "need_name" then
        DEFAULT_CHAT_FRAME:AddMessage(BananaLootRaider:L("UI_SR_NEED_NAME"))
    else
        DEFAULT_CHAT_FRAME:AddMessage(BananaLootRaider:L("UI_SR_NEED_ITEM"))
    end
end)

local srSendUnsendBtn = BBCreateFrame("Button", "BananaLootRaiderSRSendUnsendBtn", srSendFrame, "UIPanelButtonTemplate")
srSendUnsendBtn:SetWidth(100)
srSendUnsendBtn:SetHeight(20)
srSendUnsendBtn:SetPoint("LEFT", srSendSendBtn, "RIGHT", 10, 0)
srSendUnsendBtn:SetText(BananaLootRaider:L("UI_SR_UNSEND_BTN"))
srSendUnsendBtn:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    local name = Trim(srSendNameBox:GetText())
    local item = srSendItemBox:GetText()
    local ok, err = BananaLootRaider:SendUnSR(name, item)
    if ok then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(BananaLootRaider:L("UI_SR_UNSENT"), item, name))
    elseif err == "need_name" then
        DEFAULT_CHAT_FRAME:AddMessage(BananaLootRaider:L("UI_SR_NEED_NAME"))
    else
        DEFAULT_CHAT_FRAME:AddMessage(BananaLootRaider:L("UI_SR_NEED_ITEM"))
    end
end)

function BananaLootRaider_UI:ToggleSR()
    if srSendFrame:IsShown() then
        srSendFrame:Hide()
    else
        srSendFrame:Show()
    end
end

-- ============================================================
-- 4) BEFEHLSUEBERSICHT (wiederverwendet dieselbe Copy-Box wie Export
-- in BananaLootRaiderExtra.lua -- hier nur der Aufrufer, das eigentliche
-- Fenster wird dort gebaut, damit CreateCopyBoxFrame nicht doppelt
-- gepflegt werden muss).
-- ============================================================
-- (BananaLootRaider_UI:ShowHelp wird in BananaLootRaiderExtra.lua definiert.)

-- ============================================================
-- 5) SPRACHUMSCHALTUNG + SKALIERUNG
-- ============================================================
function BananaLootRaider_UI:ApplyLocale()
    rsTitle:SetText(BananaLootRaider:L("RSWIN_TITLE"))
    rsMsBtn:SetText(BananaLootRaider:L("RSWIN_MS_BTN"))
    rsOsBtn:SetText(BananaLootRaider:L("RSWIN_OS_BTN"))
    rsTmBtn:SetText(BananaLootRaider:L("RSWIN_TM_BTN"))
    if rollSyncState.active then RefreshRollSyncPopup() end

    historyTitle:SetText(BananaLootRaider:L("WIN_HISTORY_TITLE") .. " |cff9d9d9dv" .. BananaLootRaider.VERSION .. "|r")
    historyHint:SetText(BananaLootRaider:L("WIN_HISTORY_HINT"))
    historyOptBtn:SetText(BananaLootRaider:L("UI_BTN_OPTIONS"))
    if historyFrame:IsShown() then RefreshHistoryList() end

    srSendTitle:SetText(BananaLootRaider:L("UI_SR_TITLE"))
    srSendHint:SetText(BananaLootRaider:L("UI_SR_HINT"))
    srSendNameLabel:SetText(BananaLootRaider:L("UI_SR_NAME_LABEL"))
    srSendItemLabel:SetText(BananaLootRaider:L("UI_SR_ITEM_LABEL"))
    srSendSendBtn:SetText(BananaLootRaider:L("UI_SR_SEND_BTN"))
    srSendUnsendBtn:SetText(BananaLootRaider:L("UI_SR_UNSEND_BTN"))
end

function BananaLootRaider_UI:ApplyScale()
    rollSyncFrame:SetScale(BananaLootRaider:GetUIScale())
    historyFrame:SetScale(BananaLootRaider:GetUIScale())
    srSendFrame:SetScale(BananaLootRaider:GetUIScale())
end

-- ============================================================
-- 6) TICKER: Live-Update waehrend ein Roll laeuft + Icon-Retry
-- ============================================================
local ticker = BBCreateFrame("Frame")
local lastUpdate = 0
ticker:SetScript("OnUpdate", function()
    lastUpdate = lastUpdate + arg1
    if lastUpdate > 1 then
        lastUpdate = 0

        if rollSyncFrame:IsShown() then
            if rollSyncState.hideAt and GetTime() >= rollSyncState.hideAt then
                rollSyncFrame:Hide()
                rollSyncState.active = false
            else
                RefreshRollSyncPopup()
            end
        end

        local needRefresh = false
        for id, tries in pairs(BananaLootRaider.pendingIcons) do
            local itemTexture = BananaLootRaider:GetItemTexture(id)
            if itemTexture then
                BananaLootRaider.pendingIcons[id] = nil
                needRefresh = true
            elseif tries >= 15 then
                BananaLootRaider.pendingIcons[id] = nil
            else
                BananaLootRaider.pendingIcons[id] = tries + 1
                if BananaLootRaider.QueryItem then BananaLootRaider:QueryItem(id, true) end
            end
        end

        if needRefresh then
            if rollSyncFrame:IsShown() then RefreshRollSyncPopup() end
            if historyFrame:IsShown() then RefreshHistoryList() end
        end
    end
end)

-- ============================================================
-- 7) MINIMAP-BUTTON
-- ============================================================
local mmButton = BBCreateFrame("Button", "BananaLootRaiderMinimapButton", Minimap)
mmButton:SetWidth(31)
mmButton:SetHeight(31)
mmButton:SetFrameStrata("MEDIUM")
mmButton:SetFrameLevel(8)
mmButton:SetToplevel(true)
mmButton:SetMovable(true)
mmButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mmButton:RegisterForDrag("LeftButton")

local mmIcon = mmButton:CreateTexture(nil, "BACKGROUND")
mmIcon:SetWidth(20)
mmIcon:SetHeight(20)
mmIcon:SetPoint("CENTER", mmButton, "CENTER", 0, 0)
mmIcon:SetTexture(BananaLootRaider.IconPath("BananaLootRaider_Icon_64"))

local mmBorder = mmButton:CreateTexture(nil, "OVERLAY")
mmBorder:SetWidth(54)
mmBorder:SetHeight(54)
mmBorder:SetPoint("TOPLEFT", mmButton, "TOPLEFT", 0, 0)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

mmButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local function GetSavedAngle()
    BananaLootRaider.EnsureDB()
    return BananaLootRaider_DB.settings.minimapAngle or 220
end

local function SetSavedAngle(angle)
    BananaLootRaider.EnsureDB()
    BananaLootRaider_DB.settings.minimapAngle = angle
end

local function UpdateMinimapButtonPosition(angle)
    local radius = 80
    if BB_FOREVER and Minimap and Minimap.GetWidth then radius = Minimap:GetWidth() / 2 + 10 end
    local rad = angle * (math.pi / 180)
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

mmButton:SetScript("OnDragStart", function()
    this.dragging = true
end)

mmButton:SetScript("OnDragStop", function()
    this.dragging = false
end)

mmButton:SetScript("OnUpdate", function()
    if this.dragging then
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        px, py = px / scale, py / scale
        local angle = math.deg(math.atan2(py - my, px - mx))
        UpdateMinimapButtonPosition(angle)
        SetSavedAngle(angle)
    end
end)

mmButton:SetScript("OnClick", function()
    BananaLootRaider:PlayClickSound()
    if arg1 == "RightButton" then
        BananaLootRaider_UI:ToggleOptions()
    elseif IsShiftKeyDown() then
        BananaLootRaider_UI:ToggleSR()
    else
        BananaLootRaider_UI:Toggle()
    end
end)

mmButton:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_LEFT")
    GameTooltip:SetText("BananaLoot Raider")
    GameTooltip:AddLine(BananaLootRaider:L("MM_TOOLTIP_LEFT"), 1, 1, 1)
    GameTooltip:AddLine(BananaLootRaider:L("MM_TOOLTIP_SHIFT"), 1, 1, 1)
    GameTooltip:AddLine(BananaLootRaider:L("MM_TOOLTIP_RIGHT"), 1, 1, 1)
    GameTooltip:AddLine(BananaLootRaider:L("MM_TOOLTIP_DRAG"), 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
mmButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Sofort beim Laden mit dem Standardwinkel positionieren und anzeigen
-- (SavedVariables sind zu diesem Zeitpunkt noch nicht geladen), damit
-- der Button nie ohne Anker/unsichtbar bleibt. Der gespeicherte Winkel
-- wird danach bei ADDON_LOADED/PLAYER_LOGIN/PLAYER_ENTERING_WORLD
-- nachgezogen (mehrfach schadet nicht, z.B. falls ein Minimap-Addon
-- wie pfUI die Minimap erst spaeter umbaut).
UpdateMinimapButtonPosition(220)
mmButton:SetFrameLevel(Minimap:GetFrameLevel() + 8)
mmButton:Show()

local mmInitFrame = BBCreateFrame("Frame")
mmInitFrame:RegisterEvent("ADDON_LOADED")
mmInitFrame:RegisterEvent("PLAYER_LOGIN")
mmInitFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
mmInitFrame:SetScript("OnEvent", function()
    if event == "ADDON_LOADED" and not BananaLootRaider.IsOwnAddon(arg1) then return end
    UpdateMinimapButtonPosition(GetSavedAngle())
    mmButton:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    mmButton:Show()
end)

-- ============================================================
-- 8) ZENTRALER SPRACH-EINSTIEGSPUNKT (auch fuer Extra.lua)
-- ============================================================
function BananaLootRaider_UI:ApplyLocaleAll()
    if self.UpdateLangButtons then self:UpdateLangButtons() end
    if self.RefreshHistory then self:RefreshHistory() end
    historySubmitBtn:SetText(BananaLootRaider:L("UI_BTN_SR_SUBMIT"))
    historySrBtn:SetText(BananaLootRaider:L("UI_BTN_SR_WHISPER"))
    historyListBtn:SetText(BananaLootRaider:L("SRL_BTN"))
    if BananaLootRaider.RefreshSRList then BananaLootRaider:RefreshSRList() end
    if BananaLootRaider.ApplyLocaleCode then BananaLootRaider:ApplyLocaleCode() end
    if self.ApplyLocale then self:ApplyLocale() end
    if self.ApplyLocaleExtra then self:ApplyLocaleExtra() end
end
