-- Tooltip descriptions are inspected for missing glossary entries. This module only records text.
local _, ns = ...
local TooltipCollector = {}
ns.TooltipCollector = TooltipCollector
local L = setmetatable({}, { __index = function(_, key) return ns.L[key] end })
local COLLECT_MAX = 3000

function TooltipCollector.readable(v)
    if type(v) ~= "string" then return false end
    if issecretvalue then
        local isCallOk, secret = pcall(issecretvalue, v)
        if not isCallOk or secret then return false end
    end
    return true
end

-----------------------------------------------------------------------------
-- Trim
-----------------------------------------------------------------------------
function TooltipCollector.trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function TooltipCollector.cleanCodes(s)
    s = s:gsub("|cn[%w_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1")
    
    s = s:gsub("\194\160", " "):gsub("\r", ""):gsub("\n", " ")
    return s
end

local UNIT_FIX = {
    { "(%d+)%s*시간", "%1 hr" }, { "(%d+)%s*분", "%1 min" }, { "(%d+)%s*초", "%1 sec" },
    { "(%d+)%s*小时", "%1 hr" }, { "(%d+)%s*小時", "%1 hr" }, { "(%d+)%s*分钟", "%1 min" }, { "(%d+)%s*分鐘", "%1 min" }, { "(%d+)%s*秒", "%1 sec" },
    { "(%d+)%s*ч%.?", "%1 hr" }, { "(%d+)%s*мин%.?", "%1 min" }, { "(%d+)%s*сек%.?", "%1 sec" },
    { "(%d+)%s+hours?", "%1 hr" }, { "(%d+)%s+hrs?", "%1 hr" },
    { "(%d+)%s+minutes?", "%1 min" }, { "(%d+)%s+mins?", "%1 min" },
    { "(%d+)%s+seconds?", "%1 sec" }, { "(%d+)%s+secs?", "%1 sec" },
}

function TooltipCollector.canonEntry(s)
    s = s:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    
    s = s:gsub("\194\160", " "):gsub("\\n", " "):gsub("%s+", " ")
    for _, unitRef in ipairs(UNIT_FIX) do s = s:gsub(unitRef[1], unitRef[2]) end
    s = TooltipCollector.trim(s)
    s = TooltipCollector.trim(s:gsub('^"', ""):gsub('"$', ""))
    s = s:gsub("[%.!]+$", "")
    return s
end

function TooltipCollector.resolveKeyOf(canon)
    local nums = {}
    local lookupKey = canon:gsub("%d+%.?%d*", function(n) nums[#nums + 1] = n; return "#" end)
    return lookupKey, nums
end

function TooltipCollector.populateGlossaryTable(tpl, nums)
    return (tpl:gsub("{(%d)}", function(i) return nums[tonumber(i)] or "?" end))
end

-----------------------------------------------------------------------------
-- Assemble Fuzzy
-----------------------------------------------------------------------------
local STOP = {}
for boxWidth in ("a an the of to and or in on by for with your you is are be it its this that from as at into"):gmatch("%S+") do STOP[boxWidth] = true end
local fuzzyIndex, fuzzySize

local KEYWORD = {}
for boxWidth in ([[attack healing heal spell spells stamina strength agility intellect spirit mana health energy rage
    fire frost nature shadow arcane holy physical damage armor critical crit hit dodge parry block speed movement
    defense resistance haste power ranged melee weapon shield bear cat moonkin travel aquatic party raid enemy
    enemies friendly target targets increases increased decreases decreased reduces reduced]]):gmatch("%S+") do KEYWORD[boxWidth] = true end

function TooltipCollector.assembleFuzzy()
    fuzzyIndex, fuzzySize = {}, {}
    for i, recordEntry in ipairs(ns.TipDBFuzzy or {}) do
        local n = 0
        for boxWidth in recordEntry[1]:gmatch("%S+") do
            n = n + 1
            local itemList = fuzzyIndex[boxWidth]
            if not itemList then itemList = {}; fuzzyIndex[boxWidth] = itemList end
            itemList[#itemList + 1] = i
        end
        fuzzySize[i] = n
    end
end

function TooltipCollector.findSimilar(lookupKey, target)
    if not ns.TipDBFuzzy then return nil end
    if not fuzzyIndex then TooltipCollector.assembleFuzzy() end
    local words, nqVal = {}, 0
    for boxWidth in lookupKey:gmatch("[%a']+") do
        if #boxWidth > 1 and not STOP[boxWidth] and not words[boxWidth] then words[boxWidth] = true; nqVal = nqVal + 1 end
    end
    if nqVal < 4 then return nil end
    local sigParts = {}
    for pct in lookupKey:gmatch("#(%%?)") do sigParts[#sigParts + 1] = (pct == "%") and "p" or "n" end
    local sig = table.concat(sigParts, ",")
    local totalCount = {}
    for boxWidth in pairs(words) do
        local itemList = fuzzyIndex[boxWidth]
        if itemList and #itemList <= 600 then
            for _, i in ipairs(itemList) do totalCount[i] = (totalCount[i] or 0) + 1 end
        end
    end
    local best, bestScore = nil, 0
    for i, themeColor in pairs(totalCount) do
        if themeColor >= 4 then
            local score = themeColor / (nqVal + fuzzySize[i] - themeColor)
            local recordEntry = ns.TipDBFuzzy[i]
            if score > bestScore and recordEntry[2][target] and (recordEntry[3] or "") == sig then best, bestScore = i, score end
        end
    end
    if not best or bestScore < 0.85 then return nil end
    
    local cand = {}
    for boxWidth in ns.TipDBFuzzy[best][1]:gmatch("%S+") do cand[boxWidth] = true end
    for boxWidth in pairs(words) do if not cand[boxWidth] and KEYWORD[boxWidth] then return nil end end
    for boxWidth in pairs(cand) do if not words[boxWidth] and KEYWORD[boxWidth] then return nil end end
    return ns.TipDBFuzzy[best][2][target]
end

function TooltipCollector.resolveEnglishWords(text)
    
    local low = text:lower()
    if low:find("id[%s:#]*%d") then return 0 end
    if text:find("^■") or text:find("^◆") or text:find("^◇") or text:find("|cff0001%x%x|r") then return 0 end
    local n = 0
    for boxWidth in text:gmatch("%a+") do
        if #boxWidth >= 2 then n = n + 1 end
    end
    return n
end

function TooltipCollector.looksEnglishName(text)
    return not text:find("[\228-\239][\128-\191][\128-\191]") and text:find("%a%a") ~= nil
end

function TooltipCollector.looksEnglish(piece)
    local latin = select(2, piece:gsub("%a", ""))
    local other = select(2, piece:gsub("[\228-\239][\128-\191][\128-\191]", ""))
    return latin >= 6 and latin > other * 3
end

function TooltipCollector.splitPrefix(text)
    local kinds = { ["ITEM_SPELL_TRIGGER_ONUSE"] = "use", ["ITEM_SPELL_TRIGGER_ONEQUIP"] = "equip", ["ITEM_SPELL_TRIGGER_ONPROC"] = "proc" }
    for greenVal, kind in pairs(kinds) do
        local anchorTarget = _G[greenVal]
        if type(anchorTarget) == "string" and anchorTarget ~= "" and text:sub(1, #anchorTarget) == anchorTarget then
            return kind, TooltipCollector.trim(text:sub(#anchorTarget + 1))
        end
    end
    local enVal, rest = text:match("^(%a[%a ]-:)%s*(.+)$")
    local map = { ["Use:"] = "use", ["Equip:"] = "equip", ["Chance on hit:"] = "proc" }
    if enVal and map[enVal] then return map[enVal], rest end
    return nil, text
end

function TooltipCollector.resolveSentences(text)
    local outputList, buf = {}, text
    while true do
        
        local s, recordEntry = buf:find("[%.!%?]%s+[^%s%d]")
        if not s then break end
        outputList[#outputList + 1] = buf:sub(1, s)
        buf = buf:sub(recordEntry)
    end
    outputList[#outputList + 1] = buf
    return outputList
end

-----------------------------------------------------------------------------
-- Collect Matching Entries
-----------------------------------------------------------------------------
function TooltipCollector.collectMatchingEntries(piece)
    local savedDB = ns.db
    if not savedDB or not savedDB.tooltip or not savedDB.tooltip.collect then return end
    if not TooltipCollector.looksEnglish(piece) then return end
    savedDB.collected = savedDB.collected or {}
    local lookupKey = TooltipCollector.resolveKeyOf(TooltipCollector.canonEntry(piece))
    if savedDB.collected[lookupKey] then return end
    if not savedDB.collectedCount or savedDB.collectedCount > COLLECT_MAX then
        local n = 0; for _ in pairs(savedDB.collected) do n = n + 1 end
        savedDB.collectedCount = n
    end
    if savedDB.collectedCount >= COLLECT_MAX then return end
    savedDB.collected[lookupKey] = TooltipCollector.trim(piece)
    savedDB.collectedCount = savedDB.collectedCount + 1
end

local addonLabels
function TooltipCollector.hasAddonLabel(text)
    local formatLocalizedLabel = TooltipCollector.trim(TooltipCollector.cleanCodes(text)):lower():gsub("%s+", " ")
    if formatLocalizedLabel == "wow smart fishing" or formatLocalizedLabel == "ezwow - smart fishing"
        or formatLocalizedLabel == "ezwow - best gear finder" or formatLocalizedLabel == "ezwow - tooltip"
        or formatLocalizedLabel == "ezwow - chat translator" then return true end
    if not addonLabels then
        addonLabels = {}
        local api = C_AddOns or {}
        local totalCount = api.GetNumAddOns or GetNumAddOns
        local apiInfo = api.GetAddOnInfo or GetAddOnInfo
        if totalCount and apiInfo then
            local isCallOk, grandTotal = pcall(totalCount)
            if isCallOk and type(grandTotal) == "number" then
                for i = 1, grandTotal do
                    local success, name, titleStr = pcall(apiInfo, i)
                    if success then
                        if type(name) == "table" then name, titleStr = name.name, name.title end
                        for _, value in ipairs({name or "", titleStr or ""}) do
                            if TooltipCollector.readable(value) then
                                value = TooltipCollector.trim(TooltipCollector.cleanCodes(value)):lower():gsub("%s+", " ")
                                if #value >= 4 then addonLabels[value] = true end
                            end
                        end
                    end
                end
            end
        end
    end
    return addonLabels[formatLocalizedLabel] == true
end

function ns.IsTooltipSectionBoundary(text)
    if not TooltipCollector.readable(text) then return false end
    text = TooltipCollector.trim(TooltipCollector.cleanCodes(text))
    local lower = text:lower()
    if TooltipCollector.hasAddonLabel(text) then return true end
    for _, lookupKey in ipairs({ "ITEM_MIN_LEVEL", "SELL_PRICE", "SELL_PRICE_COLON", "ITEM_SELL_PRICE", "ITEM_REQ_SKILL", "ITEM_REQ_SKILL_RANK" }) do
        local fmt = _G[lookupKey]
        if TooltipCollector.readable(fmt) then
            local prefix = TooltipCollector.trim(TooltipCollector.cleanCodes(fmt)):match("^(.-)%%") or TooltipCollector.trim(TooltipCollector.cleanCodes(fmt))
            prefix = TooltipCollector.trim(prefix):lower()
            if prefix ~= "" and lower:sub(1, #prefix) == prefix then return true end
        end
    end
    for _, prefix in ipairs({ "최소 요구 레벨", "요구 레벨", "판매 가격", "판매가격", "상점가:", "상점가",
        "requires level", "required level", "sell price", "selling price", "요구 사항:", "요구사항:",
        "erfordert stufe", "stufe benötigt", "verkaufspreis", "niveau requis", "prix de vente",
        "necesita nivel", "precio de venta", "需要等级", "需要等級", "售价", "售價", "требуется уровень", "цена продажи" }) do
        if lower:sub(1, #prefix) == prefix then return true end
    end
    
    return lower:match("^att%s*>") ~= nil or lower:match("^all the things") ~= nil
        or lower:match("^best gear finder") ~= nil or lower:match("^ezwow%s*%-") ~= nil or lower:match("^item%s*id") ~= nil
        or lower:find("item%s*id%s*#?%d") ~= nil or lower:find("spell%s*id%s*#?%d") ~= nil
        or lower:match("^아이템%s*id") ~= nil or lower:match("^주문%s*id") ~= nil
        or text:find("^■") ~= nil or text:find("^◆") ~= nil or text:find("^◇") ~= nil or text:find("|cff0001%x%x|r") ~= nil
        or lower:match("^added with patch") ~= nil
        or lower:match("^icon%s*id") ~= nil or lower:match("^itemlevel") ~= nil
        or text == "WoW Chat Translator"
end



function TooltipCollector.isEnabled()
    return ns.db and ns.db.tooltip and ns.db.tooltip.collect and not ns.LATIN_NON_EN_CLIENT
end

local function knownKey(key, target)
    local entry = ns.TipText and ns.TipText[key]
    if entry and entry[target] then return true end
    entry = ns.TipDBText and ns.TipDBText[key]
    return entry and entry[target] ~= nil
end

local function knownSimilar(key, nums, target)
    local template = TooltipCollector.findSimilar(key, target)
    return template and not TooltipCollector.populateGlossaryTable(template, nums):find("?", 1, true)
end

local function knownSentence(piece, target)
    local canonical = TooltipCollector.canonEntry(piece)
    local key, nums = TooltipCollector.resolveKeyOf(canonical)
    if knownKey(key, target) or knownSimilar(key, nums, target) then return true end
    for _, pattern in ipairs(ns.TipPatterns or {}) do
        if pattern[2][target] and canonical:match(pattern[1]) then return true end
    end
    return false
end

local function knownName(text, target)
    local key = text:lower()
    local entry = (ns.TipNames or {})[key]
    if entry and entry[target] then return true end
    entry = (ns.TipDBNames or {})[key]
    if entry and entry[target] then return true end
    local function covered(name)
        local result = ns.TranslateChatMessageLine(name, "en", target)
        return result and result.found > 0 and result.cover >= 100
    end
    local head, tail = text:match("^(.+) of the (.+)$")
    if not head then head, tail = text:match("^(.+) of (.+)$") end
    return (head and covered(head) and covered(tail)) or covered(text)
end

local checkedLines, checkedCount, checkedTarget = {}, 0, nil

function TooltipCollector.collectLine(text, target)
    if checkedTarget ~= target or checkedCount >= COLLECT_MAX then
        checkedLines, checkedCount, checkedTarget = {}, 0, target
    end
    if checkedLines[text] then return end
    checkedLines[text], checkedCount = true, checkedCount + 1
    local body = text:match("^%(%d+%)%s*[Ss]et:%s*(.+)$")
        or text:match("^%(%d+%)%s*세트 효과:%s*(.+)$") or text
    local _, description = TooltipCollector.splitPrefix(body)
    local key, nums = TooltipCollector.resolveKeyOf(TooltipCollector.canonEntry(description))
    if knownKey(key, target) then return end
    local pieces = TooltipCollector.resolveSentences(description)
    if #pieces > 1 and knownSimilar(key, nums, target) then return end

    local index = 1
    while index <= #pieces do
        local nextIndex = index + 1
        for last = #pieces, index + 1, -1 do
            local group = TooltipCollector.canonEntry(table.concat(pieces, " ", index, last))
            if knownKey(TooltipCollector.resolveKeyOf(group), target) then
                nextIndex = last + 1
                break
            end
        end
        if nextIndex == index + 1 then
            local piece = pieces[index]
            if TooltipCollector.resolveEnglishWords(piece) > 0 and not knownSentence(piece, target) then
                TooltipCollector.collectMatchingEntries(piece)
            end
        end
        index = nextIndex
    end
end

local function mostlyOwnScript(text)
    local latin = select(2, text:gsub("%a", ""))
    local wide = select(2, text:gsub("[\194-\244][\128-\191]*", ""))
    return wide > 0 and wide >= latin
end

function TooltipCollector.collectTooltip(tooltip)
    if not TooltipCollector.isEnabled() then return end
    if tooltip.GetUnit then
        local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
        if ok and unit then return end
    end
    local name = tooltip.GetName and tooltip:GetName()
    if not name then return end
    local target = ns.ResolveTargetLanguageCode()
    if target == "en" then target = "ko" end
    for index = 1, tooltip:NumLines() do
        local region = _G[name .. "TextLeft" .. index]
        if region and region.GetText then
            local ok, text = pcall(region.GetText, region)
            if ok and TooltipCollector.readable(text) then
                text = TooltipCollector.trim(TooltipCollector.cleanCodes(text))
                if ns.IsTooltipSectionBoundary(text) then break end
                if index == 1 then
                    if TooltipCollector.looksEnglishName(text) and not knownName(text, target) then
                        TooltipCollector.collectMatchingEntries(text)
                    end
                elseif not mostlyOwnScript(text) then
                    TooltipCollector.collectLine(text, target)
                end
            end
        end
    end
end

local hooked = {}

local SETTERS = {
    "SetAction", "SetBagItem", "SetInventoryItem", "SetHyperlink", "SetItemByID", "SetSpellByID",
    "SetSpellBookItem", "SetShapeshift", "SetPetAction", "SetTalent", "SetUnitAura", "SetUnitBuff",
    "SetUnitDebuff", "SetTotem", "SetTrainerService", "SetCraftSpell", "SetCraftItem", "SetTradeSkillItem",
    "SetMerchantItem", "SetBuybackItem", "SetLootItem", "SetLootRollItem", "SetQuestItem", "SetQuestLogItem",
    "SetQuestRewardSpell", "SetQuestLogRewardSpell", "SetAuctionItem", "SetInboxItem", "SetSendMailItem",
    "SetTradePlayerItem", "SetTradeTargetItem", "SetMountBySpellID", "SetToyByItemID", "SetCompanionPet",
}

function TooltipCollector.bindTooltip(tt)
    if not tt or hooked[tt] then return end
    hooked[tt] = true
    tt:HookScript("OnShow", function(self) pcall(TooltipCollector.collectTooltip, self) end)
    pcall(tt.HookScript, tt, "OnTooltipSetItem", TooltipCollector.collectTooltip)
    pcall(tt.HookScript, tt, "OnTooltipSetSpell", TooltipCollector.collectTooltip)
    for _, setter in ipairs(SETTERS) do
        if type(tt[setter]) == "function" then
            pcall(hooksecurefunc, tt, setter, function(self) pcall(TooltipCollector.collectTooltip, self) end)
        end
    end
end

function TooltipCollector.registerTooltipHooks()
    local processor = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
    for _, tt in pairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2,
        ItemRefShoppingTooltip1, ItemRefShoppingTooltip2, EmbeddedItemTooltip }) do
        pcall(TooltipCollector.bindTooltip, tt)
    end
    if processor then
        -- The background scanner reads its own hidden tooltip explicitly.
        local function isDisplayedTooltip(tt)
            if not tt then return false end
            if hooked[tt] then return true end
            if tt.IsForbidden and tt:IsForbidden() then return false end
            if not (tt.GetName and tt:GetName()) then return false end
            if not (tt.IsVisible and tt:IsVisible()) then return false end
            if tt.GetAlpha and tt:GetAlpha() <= 0 then return false end
            local okLeft, left = pcall(tt.GetLeft, tt)
            return okLeft and left ~= nil
        end
        local function post(tt, data)
            if data and Enum.TooltipDataType.Unit and data.type == Enum.TooltipDataType.Unit then return end
            if not isDisplayedTooltip(tt) then return end
            pcall(TooltipCollector.collectTooltip, tt)
        end
        if TooltipDataProcessor.AllTypes then
            TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, post)
        else
            for name, entityID in pairs(Enum.TooltipDataType) do
                if name ~= "Unit" and type(entityID) == "number" then
                    pcall(TooltipDataProcessor.AddTooltipPostCall, entityID, post)
                end
            end
        end
    end
end

function ns.HandleTooltipCollectCommand(arg)
    local savedDB = ns.db
    if not savedDB then return end
    local function printStatus(text)
        DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[EzWoW - Chat Translator]|r " .. text)
    end
    if arg == "clear" or arg == "초기화" or arg == "reset" then
        savedDB.collected, savedDB.collectedCount = {}, 0
        checkedLines, checkedCount = {}, 0
        if ns.RestartBackgroundLexiconScan then ns.RestartBackgroundLexiconScan() end
        printStatus(L.collectCleared)
        return
    end
    local n = 0
    for _ in pairs(savedDB.collected or {}) do n = n + 1 end
    printStatus(L.collectCount:format(n))
    printStatus(L.collectHow)
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then prevLogin() end
    local isCallOk, errorObj = pcall(TooltipCollector.registerTooltipHooks)
    if not isCallOk and ns.status then ns.status.lastError = "tooltip: " .. tostring(errorObj) end
end
