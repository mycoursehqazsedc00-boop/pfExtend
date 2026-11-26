local compat = pfExtendCompat
local tooltip_limit = 5
local currentSortBy = "chance"   -- chance, id, quality
local currentSortOrder = "desc"  -- asc, desc
local filterMinQuality = -1      -- -1 = All, 2 = Uncommon+, 3 = Rare+, 4 = Epic+
local filterSearchText = ""

-- Snapshot of rows currently displayed in the browser window
local shownLootList = {}

-- Forward declaration
local PopulateLootList

-- Database shortcuts
local items = pfDB["items"]["data"]
local units = pfDB["units"]["data"]
local objects = pfDB["objects"]["data"]
local refloot = pfDB["refloot"]["data"]

local openTime = 0
local windowWidthWithoutID = 430

local function GetBrowserWidth()
    if PfExtend_Global.ReadSetting("ShowLoots", "showIds") then
        return windowWidthWithoutID + 60
    end
    return windowWidthWithoutID
end

-- Check if an item has direct or refloot sources of type "U", "O", or "V"
local function HasItemSource(id, sourceType)
    local item = items and items[id]
    if type(item) ~= "table" then return false end
    if type(item[sourceType]) == "table" then
        for _ in pairs(item[sourceType]) do
            return true
        end
    end
    if (sourceType == "U" or sourceType == "O") and type(item["R"]) == "table" and refloot then
        for ref in pairs(item["R"]) do
            if type(refloot[ref]) == "table" and type(refloot[ref][sourceType]) == "table" then
                for _ in pairs(refloot[ref][sourceType]) do
                    return true
                end
            end
        end
    end
    return false
end

local function ResultButtonEnter()
    this.tex:SetTexture(1, 1, 1, .1)
    if not this.id then return end
    GameTooltip:SetOwner(this, "ANCHOR_LEFT", -10, -5)
    if GetItemInfo(this.id) then
        GameTooltip:SetHyperlink("item:" .. this.id .. compat.itemsuffix)
    else
        pfExtendMods.RequestItemData(this.id)
        GameTooltip:SetText(this.name or ("item:" .. tostring(this.id)))
    end
    GameTooltip:Show()
end

local function ApplyRowItemVisual(btn)
    if not btn or not btn.id then return end
    local name, quality, texture = pfExtendMods.GetItemMeta(btn.id)
    local displayName = name or btn.name or ("item:" .. tostring(btn.id))
    btn.name = displayName

    if btn.icon then
        btn.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    end

    local link, color = pfExtendMods.BuildItemLink(btn.id, displayName)
    btn.itemColor = color
    local custom = pfQuest_server and pfQuest_server["items"] and pfQuest_server["items"][btn.id] and " [|cff33ffcc!|r]" or ""
    if color then
        btn.text:SetText(link .. custom)
    else
        btn.text:SetText("|cffff5555[?] |cffffffff" .. displayName .. custom)
    end
    btn.text:SetWidth(btn.text:GetStringWidth())
end

local function ResultButtonClick()
    if not this.id then return end
    local link = "item:" .. this.id .. compat.itemsuffix
    local text = pfExtendMods.BuildItemLink(this.id, this.name)
    SetItemRef(link, text, arg1)
end

local function ResultButtonClickFav()
    local parent = this:GetParent()
    if not parent or not parent.id or not pfBrowser_fav or not pfBrowser_fav["items"] then return end
    if pfBrowser_fav["items"][parent.id] then
        pfBrowser_fav["items"][parent.id] = nil
        this.icon:SetVertexColor(1, 1, 1, .1)
    else
        pfBrowser_fav["items"][parent.id] = parent.name
        this.icon:SetVertexColor(1, 1, 1, 1)
    end
end

local function ResultButtonLeave()
    if PFEXShowLoots.Browser.selectState then
        PFEXShowLoots.Browser.selectState = "clean"
    end

    if compat.mod(this:GetID(), 2) == 1 then
        this.tex:SetTexture(1, 1, 1, .02)
    else
        this.tex:SetTexture(1, 1, 1, .04)
    end
    GameTooltip:Hide()
end

local function ResultButtonClickSpecial()
    local param = this:GetParent()[this.parameter]
    local meta = { ["addon"] = "PFDB" }
    local maps = {}
    if this.buttonType == "O" or this.buttonType == "U" then
        if this.selectState then
            maps = pfDatabase:SearchItem(this:GetParent().name, meta)
        else
            maps = pfDatabase:SearchItemID(param, meta, nil, { [this.buttonType] = true })
        end
    elseif this.buttonType == "V" then
        maps = pfDatabase:SearchVendor(param, meta)
    end
    pfMap:UpdateNodes()
    pfMap:ShowMapID(pfDatabase:GetBestMap(maps))
end

local function ResultButtonEnterSpecial()
    local id = this:GetParent().id
    if not id or not items or type(items[id]) ~= "table" then return end

    local count = 0
    local skip = false
    local headerSet = false

    GameTooltip:SetOwner(PFEXShowLoots.Browser, "ANCHOR_CURSOR")

    if this.buttonType == "U" then
        if type(items[id]["U"]) == "table" then
            GameTooltip:SetText(pfExtend_Loc["Looted from"], .3, 1, .8)
            headerSet = true
            for unitID in pairs(items[id]["U"]) do
                count = count + 1
                if count > tooltip_limit then skip = true end
                if units[unitID] and not skip then
                    local name = (pfDB.units.loc and pfDB.units.loc[unitID]) or ("unit:" .. tostring(unitID))
                    local zone = units[unitID].coords and units[unitID].coords[1] and units[unitID].coords[1][3]
                    GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                end
            end
        end

        if type(items[id]["R"]) == "table" and refloot then
            for ref in pairs(items[id]["R"]) do
                if type(refloot[ref]) == "table" and type(refloot[ref]["U"]) == "table" then
                    if not headerSet then
                        GameTooltip:SetText(pfExtend_Loc["Looted from"], .3, 1, .8)
                        headerSet = true
                    end
                    for unit in pairs(refloot[ref]["U"]) do
                        count = count + 1
                        if count > tooltip_limit then skip = true end
                        if units[unit] and not skip then
                            local name = (pfDB.units.loc and pfDB.units.loc[unit]) or ("unit:" .. tostring(unit))
                            local zone = units[unit].coords and units[unit].coords[1] and units[unit].coords[1][3]
                            GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                        end
                    end
                end
            end
        end

    elseif this.buttonType == "O" then
        if type(items[id]["O"]) == "table" then
            GameTooltip:SetText(pfExtend_Loc["Looted from"], .3, 1, .8)
            headerSet = true
            for objectID in pairs(items[id]["O"]) do
                count = count + 1
                if count > tooltip_limit then skip = true end
                if objects[objectID] and not skip then
                    local name = (pfDB.objects.loc and pfDB.objects.loc[objectID]) or tostring(objectID)
                    local zone = objects[objectID].coords and objects[objectID].coords[1] and objects[objectID].coords[1][3]
                    GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                end
            end
        end

        if type(items[id]["R"]) == "table" and refloot then
            for ref in pairs(items[id]["R"]) do
                if type(refloot[ref]) == "table" and type(refloot[ref]["O"]) == "table" then
                    if not headerSet then
                        GameTooltip:SetText(pfExtend_Loc["Looted from"], .3, 1, .8)
                        headerSet = true
                    end
                    for obj in pairs(refloot[ref]["O"]) do
                        count = count + 1
                        if count > tooltip_limit then skip = true end
                        if objects[obj] and not skip then
                            local name = (pfDB.objects.loc and pfDB.objects.loc[obj]) or tostring(obj)
                            local zone = objects[obj].coords and objects[obj].coords[1] and objects[obj].coords[1][3]
                            GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                        end
                    end
                end
            end
        end

    elseif this.buttonType == "V" then
        if type(items[id]["V"]) == "table" then
            GameTooltip:SetText(pfExtend_Loc["Sold by"], .3, 1, .8)
            for unitID, sellcount in pairs(items[id]["V"]) do
                count = count + 1
                if count > tooltip_limit then skip = true end
                if units[unitID] and not skip then
                    local name = (pfDB.units.loc and pfDB.units.loc[unitID]) or ("unit:" .. tostring(unitID))
                    if sellcount and sellcount ~= 0 then
                        name = name .. " (" .. sellcount .. ")"
                    end
                    local zone = units[unitID].coords and units[unitID].coords[1] and units[unitID].coords[1][3]
                    GameTooltip:AddDoubleLine(name, (zone and pfMap:GetMapNameByID(zone) or UNKNOWN), 1, 1, 1, .5, .5, .5)
                end
            end
        end
    end

    if count > tooltip_limit then
        GameTooltip:AddLine("\n" .. pfExtend_Loc["ToolTips_and"] .. " " .. (count - tooltip_limit) .. " " .. pfExtend_Loc["ToolTips_others"],
            .8, .8, .8)
    end
    GameTooltip:Show()
end

local function ResultButtonLeaveSpecial()
    GameTooltip:Hide()
end

local function ApplyRowTextAnchor(btn)
    local showIds = PfExtend_Global.ReadSetting("ShowLoots", "showIds")
    btn.icon:ClearAllPoints()
    btn.text:ClearAllPoints()
    if showIds then
        btn.idText:Show()
        btn.icon:SetPoint("LEFT", btn.fav, "RIGHT", 66, 0)
    else
        btn.idText:Hide()
        btn.icon:SetPoint("LEFT", btn.fav, "RIGHT", 8, 0)
    end
    btn.text:SetPoint("LEFT", btn.icon, "RIGHT", 5, 0)
end

local function ResultButtonReload(self)
    self.btype = "items"
    self.idText:SetText("ID: " .. tostring(self.id))
    local chanceColor = "|c" .. string.format("%02x%02x%02x%02x", 255,
        math.floor((self.chanceR or 1) * 255 + 0.5),
        math.floor((self.chanceG or 1) * 255 + 0.5),
        math.floor((self.chanceB or 1) * 255 + 0.5))
    self.chanceText:SetText(" |cff555555[" .. chanceColor .. string.format("%.2f", self.chance or 0) .. "%|cff555555]")

    ApplyRowTextAnchor(self)

    if pfBrowser_fav and pfBrowser_fav[self.btype] and pfBrowser_fav[self.btype][self.id] then
        self.fav.icon:SetVertexColor(1, 1, 1, 1)
    else
        self.fav.icon:SetVertexColor(1, 1, 1, .1)
    end

    for _, key in ipairs({ "U", "O", "V" }) do
        if HasItemSource(self.id, key) then
            self[key]:Show()
        else
            self[key]:Hide()
        end
    end

    ApplyRowItemVisual(self)
    if not self.itemColor then
        pfExtendMods.RequestItemData(self.id)
    end
    self:Show()
end

local function RefreshView(i)
    PFEXShowLoots.Browser.scroll.list:Hide()
    PFEXShowLoots.Browser.scroll.list:SetHeight(math.max(i * 30, 1))
    PFEXShowLoots.Browser.scroll.list:Show()
    PFEXShowLoots.Browser.scroll.list:GetParent():SetScrollChild(PFEXShowLoots.Browser.scroll.list)
    PFEXShowLoots.Browser.scroll.list:GetParent():SetVerticalScroll(0)

    for j = i + 1, table.getn(PFEXShowLoots.Browser.scroll.buttons) do
        if PFEXShowLoots.Browser.scroll.buttons[j] then
            PFEXShowLoots.Browser.scroll.buttons[j]:Hide()
            PFEXShowLoots.Browser.scroll.buttons[j].id = nil
            PFEXShowLoots.Browser.scroll.buttons[j].name = nil
        end
    end
end

local function ResultButtonCreate(i)
    local f = CreateFrame("Button", nil, PFEXShowLoots.Browser.scroll.list)
    f:SetPoint("TOPLEFT", PFEXShowLoots.Browser.scroll.list, "TOPLEFT", 10, -i * 30 + 5)
    f:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.scroll.list, "TOPRIGHT", 10, -i * 30 - 15)
    f:Hide()
    f:SetID(i)

    f.btype = "items"
    f.pfResultButton = true

    f.tex = f:CreateTexture("BACKGROUND")
    f.tex:SetAllPoints(f)
    f.tex:SetTexture(1, 1, 1, (compat.mod(i, 2) == 1 and .02 or .04))

    f.fav = CreateFrame("Button", nil, f)
    f.fav:SetHitRectInsets(-3, -3, -3, -3)
    f.fav:SetPoint("LEFT", 0, 0)
    f.fav:SetWidth(16)
    f.fav:SetHeight(16)
    f.fav.icon = f.fav:CreateTexture("OVERLAY")
    f.fav.icon:SetTexture(pfExtend_Path .. "\\compat\\fav")
    f.fav.icon:SetAllPoints(f.fav)

    f.idText = f:CreateFontString("ID", "LOW", "GameFontDisable")
    f.idText:SetPoint("LEFT", f.fav, "RIGHT", 10, 0)

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetWidth(16)
    f.icon:SetHeight(16)

    f.text = f:CreateFontString("Caption", "LOW", "GameFontWhite")
    f.text:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")
    ApplyRowTextAnchor(f)

    f.chanceText = f:CreateFontString("Chance", "LOW", "GameFontWhite")
    f.chanceText:SetPoint("RIGHT", f, "RIGHT", -62, 0)

    local buttons = {
        ["U"] = { ["offset"] = -5, ["icon"] = "icon_npc", ["parameter"] = "id" },
        ["O"] = { ["offset"] = -24, ["icon"] = "icon_object", ["parameter"] = "id" },
        ["V"] = { ["offset"] = -43, ["icon"] = "icon_vendor", ["parameter"] = "name" },
    }

    for button, settings in pairs(buttons) do
        f[button] = CreateFrame("Button", nil, f)
        f[button]:SetHitRectInsets(-3, -3, -3, -3)
        f[button]:SetPoint("RIGHT", settings.offset, 0)
        f[button]:SetWidth(16)
        f[button]:SetHeight(16)

        f[button].buttonType = button
        f[button].parameter = settings.parameter

        f[button].icon = f[button]:CreateTexture("OVERLAY")
        f[button].icon:SetAllPoints(f[button])
        f[button].icon:SetTexture(pfExtend_Path .. "\\compat\\" .. settings.icon)

        f[button]:SetScript("OnEnter", ResultButtonEnterSpecial)
        f[button]:SetScript("OnLeave", ResultButtonLeaveSpecial)
        f[button]:SetScript("OnClick", ResultButtonClickSpecial)
    end

    f.Reload = ResultButtonReload
    f:SetScript("OnLeave", ResultButtonLeave)
    f:SetScript("OnEnter", ResultButtonEnter)
    f:SetScript("OnClick", ResultButtonClick)
    f.fav:SetScript("OnClick", ResultButtonClickFav)

    return f
end

-- Main Browser Frame
PFEXShowLoots.Browser = CreateFrame("Frame", "showLootsBrowser", UIParent)
PFEXShowLoots.Browser:Hide()
PFEXShowLoots.Browser:SetWidth(windowWidthWithoutID + 60)
PFEXShowLoots.Browser:SetHeight(500)
PFEXShowLoots.Browser:SetPoint("CENTER", 0, 0)
PFEXShowLoots.Browser:SetFrameStrata("FULLSCREEN_DIALOG")
PFEXShowLoots.Browser:SetMovable(true)
PFEXShowLoots.Browser:EnableMouse(true)
table.insert(UISpecialFrames, "showLootsBrowser")

PFEXShowLoots.Browser:SetScript("OnHide", function()
    PFEXShowLoots.isBrowse = false
    PFEXShowLoots.closeTime = GetTime()
end)
PFEXShowLoots.Browser:SetScript("OnMouseDown", function()
    this:StartMoving()
end)
PFEXShowLoots.Browser:SetScript("OnMouseUp", function()
    this:StopMovingOrSizing()
end)

local closeWatchElapsed = 0
PFEXShowLoots.Browser:SetScript("OnUpdate", function()
    if not PFEXShowLoots.isBrowse then return end
    closeWatchElapsed = closeWatchElapsed + arg1
    if closeWatchElapsed < 0.05 then return end
    closeWatchElapsed = 0
    if GetTime() - openTime > 0.25 and IsAltKeyDown() and IsControlKeyDown() then
        this:Hide()
    end
end)

pfUI.api.CreateBackdrop(PFEXShowLoots.Browser, nil, true, 0.75)

PFEXShowLoots.Browser.title = PFEXShowLoots.Browser:CreateFontString("Status", "LOW", "GameFontNormal")
PFEXShowLoots.Browser.title:SetFontObject(GameFontWhite)
PFEXShowLoots.Browser.title:SetPoint("TOP", PFEXShowLoots.Browser, "TOP", 0, -8)
PFEXShowLoots.Browser.title:SetJustifyH("LEFT")
PFEXShowLoots.Browser.title:SetFont(pfUI.font_default, 14)
PFEXShowLoots.Browser.title:SetText("|cff33ffccpf|rExtend-" .. pfExtend_Loc["windowTitle_ShowLoots"])

PFEXShowLoots.Browser.MobName = PFEXShowLoots.Browser:CreateFontString("Status", "LOW", "GameFontNormal")
PFEXShowLoots.Browser.MobName:SetFontObject(GameFontWhite)
PFEXShowLoots.Browser.MobName:SetPoint("TOP", PFEXShowLoots.Browser, "TOP", 0, -28)
PFEXShowLoots.Browser.MobName:SetJustifyH("CENTER")
PFEXShowLoots.Browser.MobName:SetFont(pfUI.font_default, 16)

PFEXShowLoots.Browser.close = CreateFrame("Button", "showLootsBrowserClose", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.close:SetPoint("TOPRIGHT", -5, -5)
PFEXShowLoots.Browser.close:SetHeight(20)
PFEXShowLoots.Browser.close:SetWidth(20)
PFEXShowLoots.Browser.close.texture = PFEXShowLoots.Browser.close:CreateTexture("showLootsBrowserCloseTex")
PFEXShowLoots.Browser.close.texture:SetTexture(pfExtend_Path .. "\\compat\\close")
PFEXShowLoots.Browser.close.texture:ClearAllPoints()
PFEXShowLoots.Browser.close.texture:SetVertexColor(1, .25, .25, 1)
PFEXShowLoots.Browser.close.texture:SetPoint("TOPLEFT", PFEXShowLoots.Browser.close, "TOPLEFT", 4, -4)
PFEXShowLoots.Browser.close.texture:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.close, "BOTTOMRIGHT", -4, 4)
PFEXShowLoots.Browser.close:SetScript("OnClick", function()
    this:GetParent():Hide()
end)
PfExtend_Global.EnableTooltips(PFEXShowLoots.Browser.close, {
    pfExtend_Loc["Close"],
    pfExtend_Loc["Hide browser window"],
})
pfUI.api.SkinButton(PFEXShowLoots.Browser.close, 1, .5, .5)

PFEXShowLoots.Browser.search = CreateFrame("Button", "showLootsSearchOpen", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.search:SetPoint("TOPRIGHT", -30, -5)
PFEXShowLoots.Browser.search:SetHeight(20)
PFEXShowLoots.Browser.search:SetWidth(20)
PFEXShowLoots.Browser.search.texture = PFEXShowLoots.Browser.search:CreateTexture("showLootsSearchOpenTex")
PFEXShowLoots.Browser.search.texture:SetTexture(pfExtend_Path .. "\\compat\\tracker_search")
PFEXShowLoots.Browser.search.texture:ClearAllPoints()
PFEXShowLoots.Browser.search.texture:SetPoint("TOPLEFT", PFEXShowLoots.Browser.search, "TOPLEFT", 2, -2)
PFEXShowLoots.Browser.search.texture:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.search, "BOTTOMRIGHT", -2, 2)
PFEXShowLoots.Browser.search:SetScript("OnClick", function()
    PFEXShowLoots.Browser:Hide()
    if pfBrowser then pfBrowser:Show() end
end)
PfExtend_Global.EnableTooltips(PFEXShowLoots.Browser.search, {
    pfExtend_Loc["Search"],
    pfExtend_Loc["Show pfQuest Browser"],
})
pfUI.api.SkinButton(PFEXShowLoots.Browser.search)

PFEXShowLoots.Browser.setting = CreateFrame("Button", "showLootsSettingOpen", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.setting:SetPoint("TOPRIGHT", -55, -5)
PFEXShowLoots.Browser.setting:SetHeight(20)
PFEXShowLoots.Browser.setting:SetWidth(20)
PFEXShowLoots.Browser.setting.texture = PFEXShowLoots.Browser.setting:CreateTexture("showLootsSettingOpenTex")
PFEXShowLoots.Browser.setting.texture:SetTexture(pfExtend_Path .. "\\compat\\tracker_settings")
PFEXShowLoots.Browser.setting.texture:ClearAllPoints()
PFEXShowLoots.Browser.setting.texture:SetPoint("TOPLEFT", PFEXShowLoots.Browser.setting, "TOPLEFT", 2, -2)
PFEXShowLoots.Browser.setting.texture:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.setting, "BOTTOMRIGHT", -2, 2)
PFEXShowLoots.Browser.setting:SetScript("OnClick", function()
    PFEXShowLoots.Browser:Hide()
    pfExtendConfig:Show()
    PfExtend_Global.CaptionClick("ShowLoots")
end)
PfExtend_Global.EnableTooltips(PFEXShowLoots.Browser.setting, {
    pfExtend_Loc["Setting"],
    pfExtend_Loc["Open Config Window"],
})
pfUI.api.SkinButton(PFEXShowLoots.Browser.setting)

-- Search box + Quick Quality Filter row (y = -52)
local searchBox = CreateFrame("EditBox", "showLootsFilterBox", PFEXShowLoots.Browser)
searchBox:SetPoint("TOPLEFT", PFEXShowLoots.Browser, "TOPLEFT", 12, -52)
searchBox:SetHeight(18)
searchBox:SetWidth(155)
searchBox:SetFontObject(GameFontWhite)
searchBox:SetFont(pfUI.font_default, 11)
searchBox:SetTextInsets(5, 5, 2, 2)
searchBox:SetAutoFocus(false)
pfUI.api.CreateBackdrop(searchBox, nil, true)
searchBox:SetScript("OnEscapePressed", function() this:ClearFocus() end)
searchBox:SetScript("OnEnterPressed", function() this:ClearFocus() end)
searchBox:SetScript("OnTextChanged", function()
    filterSearchText = string.lower(this:GetText() or "")
    if PFEXShowLoots.Browser:IsShown() then
        PopulateLootList()
    end
end)
PFEXShowLoots.Browser.searchBox = searchBox

local qualityFilters = {
    { label = pfExtend_Loc["Filter_All"], q = -1, w = 36 },
    { label = "|cff1eff002+|r", q = 2, w = 32 },
    { label = "|cff0070dd3+|r", q = 3, w = 32 },
    { label = "|cffa335ee4+|r", q = 4, w = 32 },
}
local qButtons = {}
local qOffset = 175
for idx, qf in ipairs(qualityFilters) do
    local qbtn = CreateFrame("Button", nil, PFEXShowLoots.Browser)
    qbtn:SetPoint("TOPLEFT", PFEXShowLoots.Browser, "TOPLEFT", qOffset, -52)
    qbtn:SetHeight(18)
    qbtn:SetWidth(qf.w)
    qbtn.qVal = qf.q
    qbtn.text = qbtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    qbtn.text:SetFont(pfUI.font_default, 11, "OUTLINE")
    qbtn.text:SetPoint("CENTER", 0, 0)
    qbtn.text:SetText(qf.label)
    qbtn.tex = qbtn:CreateTexture("BACKGROUND")
    qbtn.tex:SetAllPoints(qbtn)
    qbtn.tex:SetTexture(1, 1, 1, qf.q == filterMinQuality and 0.3 or 0.08)
    pfUI.api.SkinButton(qbtn)
    qbtn:SetScript("OnClick", function()
        filterMinQuality = this.qVal
        for _, b in ipairs(qButtons) do
            b.tex:SetTexture(1, 1, 1, b.qVal == filterMinQuality and 0.3 or 0.08)
        end
        PopulateLootList()
    end)
    qButtons[idx] = qbtn
    qOffset = qOffset + qf.w + 4
end

-- Sort buttons row (y = -76)
local function UpdateSortButtonText(btn)
    local baseText = pfExtend_Loc["Sort_" .. btn.sortByKey]
    if btn.sortBy == currentSortBy then
        local arrow = currentSortOrder == "asc" and "^" or "v"
        btn.text:SetText(baseText .. " " .. arrow)
    else
        btn.text:SetText(baseText)
    end
end

local function CreateSortButton(textKey, sortBy, xOffset)
    local btn = CreateFrame("Button", nil, PFEXShowLoots.Browser)
    btn:SetPoint("TOPLEFT", PFEXShowLoots.Browser, "TOPLEFT", 12 + xOffset, -76)
    btn:SetHeight(20)
    btn:SetWidth(68)

    btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    btn.text:SetFont(pfUI.font_default, 11, "OUTLINE")
    btn.text:SetPoint("CENTER", btn, "CENTER", 0, 0)

    btn.sortBy = sortBy
    btn.sortByKey = textKey

    btn.tex = btn:CreateTexture("BACKGROUND")
    btn.tex:SetAllPoints(btn)
    btn.tex:SetTexture(1, 1, 1, 0.1)

    pfUI.api.SkinButton(btn)

    btn:SetScript("OnClick", function()
        if currentSortBy == sortBy then
            currentSortOrder = (currentSortOrder == "desc") and "asc" or "desc"
        else
            currentSortBy = sortBy
            if sortBy == "chance" or sortBy == "quality" then
                currentSortOrder = "desc"
            else
                currentSortOrder = "asc"
            end
        end
        PopulateLootList()
    end)

    return btn
end

PFEXShowLoots.Browser.sortByChance = CreateSortButton("Chance", "chance", 0)
PFEXShowLoots.Browser.sortById = CreateSortButton("ID", "id", 72)
PFEXShowLoots.Browser.sortByQuality = CreateSortButton("Quality", "quality", 144)

-- Scroll frame cleanly positioned below sort buttons (y = -104, zero overlap)
PFEXShowLoots.Browser.scroll = pfUI.api.CreateScrollFrame("showLootsBrowserScroll", PFEXShowLoots.Browser)
PFEXShowLoots.Browser.scroll:SetPoint("TOPLEFT", PFEXShowLoots.Browser, "TOPLEFT", 10, -104)
PFEXShowLoots.Browser.scroll:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser, "BOTTOMRIGHT", -10, 10)
PFEXShowLoots.Browser.scroll:Show()
PFEXShowLoots.Browser.scroll.buttons = {}
PFEXShowLoots.Browser.scroll.backdrop = CreateFrame("Frame", "showLootsBrowserScrollBackdrop", PFEXShowLoots.Browser.scroll)
PFEXShowLoots.Browser.scroll.backdrop:SetFrameLevel(1)
PFEXShowLoots.Browser.scroll.backdrop:SetPoint("TOPLEFT", PFEXShowLoots.Browser.scroll, "TOPLEFT", -5, 5)
PFEXShowLoots.Browser.scroll.backdrop:SetPoint("BOTTOMRIGHT", PFEXShowLoots.Browser.scroll, "BOTTOMRIGHT", 5, -5)
pfUI.api.CreateBackdrop(PFEXShowLoots.Browser.scroll.backdrop, nil, true)
PFEXShowLoots.Browser.scroll.list = pfUI.api.CreateScrollChild("showLootsBrowserScrollScroll", PFEXShowLoots.Browser.scroll)
PFEXShowLoots.Browser.scroll.list:SetWidth(PFEXShowLoots.Browser:GetWidth() - 40)

function PFEXShowLoots.Browser:ApplyLayoutSettings()
    local w = GetBrowserWidth()
    self:SetWidth(w)
    self.scroll.list:SetWidth(w - 40)
    for _, btn in ipairs(self.scroll.buttons) do
        ApplyRowTextAnchor(btn)
    end
end

local function SortLootList(lootList)
    local starred = {}
    local normal = {}

    if not lootList then return {} end

    for _, l in ipairs(lootList) do
        local id = l[1]
        local itemName, quality = pfExtendMods.GetItemMeta(id)
        local matchesQuality = (filterMinQuality < 0) or (type(quality) ~= "number") or (quality >= filterMinQuality)
        local matchesSearch = true
        if filterSearchText ~= "" then
            local lowerName = string.lower(itemName or tostring(id))
            if not string.find(lowerName, filterSearchText, 1, true) and
               not string.find(tostring(id), filterSearchText, 1, true) then
                matchesSearch = false
            end
        end

        if matchesQuality and matchesSearch then
            if pfBrowser_fav and pfBrowser_fav["items"] and pfBrowser_fav["items"][id] then
                table.insert(starred, l)
            else
                table.insert(normal, l)
            end
        end
    end

    local sortFunc
    if currentSortBy == "chance" then
        if currentSortOrder == "desc" then
            sortFunc = function(a, b) return (a[2] or 0) > (b[2] or 0) end
        else
            sortFunc = function(a, b) return (a[2] or 0) < (b[2] or 0) end
        end
    elseif currentSortBy == "id" then
        if currentSortOrder == "asc" then
            sortFunc = function(a, b) return a[1] < b[1] end
        else
            sortFunc = function(a, b) return a[1] > b[1] end
        end
    elseif currentSortBy == "quality" then
        sortFunc = function(a, b)
            local _, qualityA = pfExtendMods.GetItemMeta(a[1])
            local _, qualityB = pfExtendMods.GetItemMeta(b[1])
            qualityA = qualityA or 0
            qualityB = qualityB or 0
            if currentSortOrder == "desc" then
                return qualityA > qualityB
            else
                return qualityA < qualityB
            end
        end
    end

    table.sort(starred, sortFunc)
    table.sort(normal, sortFunc)

    local result = {}
    for _, l in ipairs(starred) do table.insert(result, l) end
    for _, l in ipairs(normal) do table.insert(result, l) end
    return result
end

PopulateLootList = function()
    for _, button in ipairs({ "sortByChance", "sortById", "sortByQuality" }) do
        local b = PFEXShowLoots.Browser[button]
        if b then
            b.tex:SetTexture(1, 1, 1, b.sortBy == currentSortBy and 0.3 or 0.1)
            UpdateSortButtonText(b)
        end
    end

    local sortedLootList = SortLootList(shownLootList)
    local i = 0
    for _, l in ipairs(sortedLootList) do
        local id, chance, r, g, b = unpack(l)
        i = i + 1
        local btn = PFEXShowLoots.Browser.scroll.buttons[i] or ResultButtonCreate(i)
        PFEXShowLoots.Browser.scroll.buttons[i] = btn
        btn.id = id
        btn.name = (pfDB.items.loc and pfDB.items.loc[id]) or ("item:" .. tostring(id))
        btn.chance = chance
        btn.chanceR = r
        btn.chanceG = g
        btn.chanceB = b
        btn:Reload()
    end
    RefreshView(i)
end

function PFEXShowLoots.Browser:RefreshFromCurrent()
    self:ApplyLayoutSettings()
    self.MobName:SetText(PFEXShowLoots.focus_name or "")
    shownLootList = PFEXShowLoots.LootListShown or {}
    PopulateLootList()
end

PFEXShowLoots.Browser:SetScript("OnShow", function()
    PFEXShowLoots.isBrowse = true
    openTime = GetTime()
    PFEXShowLoots.Browser:RefreshFromCurrent()
end)

-- Refresh rows automatically when ClassicAPI finishes loading uncached item info
pfExtendMods.RegisterItemLoadCallback(function(loadedId)
    if not PFEXShowLoots.Browser:IsShown() then return end
    for _, btn in ipairs(PFEXShowLoots.Browser.scroll.buttons) do
        if btn:IsShown() and btn.id == loadedId then
            ApplyRowItemVisual(btn)
        end
    end
end)
