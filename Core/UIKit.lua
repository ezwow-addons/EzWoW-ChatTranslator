--===========================================================================
-- EzWoW - Chat Translator
-- Core/UIKit.lua : Unified EzWoW Surface, Widget & Event Dispatch Toolkit
--===========================================================================
local ADDON_NAME, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local UIKit = ns.UIKit or {}
ns.UIKit = UIKit

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"

UIKit.Theme = {
    bgPrimary   = { 0.071, 0.094, 0.122, 0.95 },
    bgSecondary = { 0.114, 0.157, 0.192, 0.96 },
    bgInput     = { 0.047, 0.067, 0.086, 0.96 },
    border      = { 0.204, 0.298, 0.357, 1.00 },
    textBody    = { 0.929, 0.957, 0.969, 1.00 },
    textMuted   = { 0.655, 0.725, 0.773, 1.00 },
    accent      = { 0.361, 0.878, 0.847, 1.00 },
    accentHex   = "5CE0D8",
    warning     = { 0.906, 0.486, 0.439, 1.00 },
    disabled    = { 0.388, 0.447, 0.482, 1.00 },
}

local SHARED_BACKDROPS = {}

function UIKit:GetBackdropSpec(edgeSize, insetSize, tileFlag, tileSize)
    local e = edgeSize or 1
    local i = insetSize or 0
    local key = e .. ":" .. i .. ":" .. (tileFlag and 1 or 0) .. ":" .. (tileSize or 0)
    local spec = SHARED_BACKDROPS[key]
    if not spec then
        spec = {
            bgFile   = WHITE8X8,
            edgeFile = e > 0 and WHITE8X8 or nil,
            tile     = tileFlag or false,
            tileSize = tileSize or 0,
            edgeSize = e > 0 and e or nil,
            insets   = { left = i, right = i, top = i, bottom = i },
        }
        SHARED_BACKDROPS[key] = spec
    end
    return spec
end

function UIKit:ApplyBackdrop(frame, edgeSize, insetSize, tileFlag, tileSize)
    if not frame or not frame.SetBackdrop then return frame end
    frame:SetBackdrop(self:GetBackdropSpec(edgeSize, insetSize, tileFlag, tileSize))
    return frame
end

function UIKit:ApplySurface(frame, bgRGBA, borderRGBA, edgeSize, insetSize)
    if not frame or not frame.SetBackdrop then return frame end
    frame:SetBackdrop(self:GetBackdropSpec(edgeSize or 1, insetSize or 0))
    local bg = bgRGBA or self.Theme.bgPrimary
    local bd = borderRGBA or self.Theme.border
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.95)
    if frame.SetBackdropBorderColor and bd then
        frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1.0)
    end
    return frame
end

function UIKit:CreateLabel(parent, template, point, relFrame, relPoint, offsetX, offsetY, colorRGBA, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    if point then
        if type(relFrame) == "number" then
            fs:SetPoint(point, relFrame, relPoint or 0)
        else
            fs:SetPoint(point, relFrame or parent, relPoint or point, offsetX or 0, offsetY or 0)
        end
    end
    local col = colorRGBA or self.Theme.textBody
    fs:SetTextColor(col[1], col[2], col[3], col[4] or 1.0)
    if text then fs:SetText(text) end
    return fs
end

function UIKit:BindEvents(frame, handlerMap)
    if not frame or type(handlerMap) ~= "table" then return frame end
    for eventName in pairs(handlerMap) do
        pcall(frame.RegisterEvent, frame, eventName)
    end
    frame:SetScript("OnEvent", function(selfFrame, eventName, ...)
        local fn = handlerMap[eventName]
        if fn then fn(selfFrame, ...) end
    end)
    return frame
end

function UIKit:ElevateModal(frame, baseLevel)
    if not frame then return end
    local lvl = tonumber(baseLevel) or 260
    if frame.SetFrameStrata then frame:SetFrameStrata("TOOLTIP") end
    if frame.SetToplevel then frame:SetToplevel(true) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    if frame.SetFrameLevel then frame:SetFrameLevel(lvl) end
    if frame.Raise then frame:Raise() end
end

-----------------------------------------------------------------------------
-- Text Fitting (long translations such as German must not spill out)
-----------------------------------------------------------------------------
local FIT_MIN_SCALE = 0.7

local function setFitScale(fs, scale)
    if fs.SetTextScale then
        fs:SetTextScale(scale)            -- keeps the font object, so font addons still apply
    else
        local base = fs.ezFitBase
        fs:SetFont(base[1], base[2] * scale, base[3])
    end
end

-- Shrinks the text (down to 70%) until it fits maxWidth on maxLines lines.
-- Call again after every SetText.
function UIKit:FitFontString(fs, maxWidth, maxLines)
    if not (fs and fs.GetStringWidth and maxWidth and maxWidth > 0) then return end
    if not fs.SetTextScale and not fs.ezFitBase then
        local path, size, flags = fs:GetFont()
        if not path then return end
        fs.ezFitBase = { path, size, flags }
    end
    maxLines = maxLines or 1
    local scale = 1
    setFitScale(fs, scale)
    local _, baseSize = fs:GetFont()
    local function fits()
        if maxLines <= 1 then
            local width = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
            return width <= maxWidth
        end
        local lineHeight = (baseSize or 10) * scale * 1.3
        return fs:GetStringHeight() <= lineHeight * maxLines + 1
    end
    while not fits() and scale > FIT_MIN_SCALE do
        scale = scale - 0.05
        setFitScale(fs, scale)
    end
end

-- Button grows with its text between minWidth and maxWidth; beyond that the text shrinks.
function UIKit:SizeButtonToText(button, fs, minWidth, maxWidth, padding)
    if not (button and fs) then return end
    padding = padding or 12
    setFitScale(fs, 1)
    local textWidth = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
    local width = math.min(maxWidth, math.max(minWidth, math.ceil((textWidth or 0) + padding)))
    button:SetWidth(width)
    self:FitFontString(fs, width - padding + 4, 1)
end

-- The "EzWoW - ..." name line at the end of tooltip additions is drawn small.
-- Shared by the EzWoW addons: the first one loaded sets it up.
if not (_G.EzWoWTooltipTagSizer and (tonumber(_G.EzWoWTooltipTagSizer.version) or 0) >= 4) then
    local sizer = {}
    sizer.version = 4
    _G.EzWoWTooltipTagSizer = sizer
    local smallFont
    local original = setmetatable({}, { __mode = "k" })   -- font string -> its own font object
    local function tagFont()
        if not smallFont and CreateFont then
            smallFont = _G.EzWoWTooltipTagFont or CreateFont("EzWoWTooltipTagFont")
            smallFont:CopyFontObject(GameTooltipTextSmall or GameTooltipText)
            local path, _, flags = smallFont:GetFont()
            if path then smallFont:SetFont(path, 8, flags) end
        end
        return smallFont
    end
    local function isTag(text)
        if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return false end
        return text:find("^EzWoW %- ") ~= nil
    end
    -- the size goes on the line itself too: a size another addon put on the
    -- line (a font addon) would stay over the font object otherwise
    local function setSize(fs, font)
        if not (font and font.GetFont and fs.SetFont) then return end
        local path, size, flags = font:GetFont()
        if path and size then fs:SetFont(path, size, flags or "") end
    end
    local function fit(fs, tag)
        if not fs then return end
        if tag then
            if not original[fs] then original[fs] = fs:GetFontObject() or GameTooltipText end
            if tagFont() then
                fs:SetFontObject(smallFont)
                setSize(fs, smallFont)
            end
            fs:SetTextColor(0.5, 0.5, 0.5)
        elseif original[fs] then
            fs:SetFontObject(original[fs])
            setSize(fs, original[fs])
            original[fs] = nil
        end
    end
    function sizer.Refit(tip)
        local name = tip and tip.GetName and tip:GetName()
        if type(name) ~= "string" then return end
        local ok, count = pcall(tip.NumLines, tip)
        if not ok or type(count) ~= "number" or (issecretvalue and issecretvalue(count)) then return end
        for i = 1, count do
            local right = _G[name .. "TextRight" .. i]
            if right then fit(right, isTag(right:GetText())) end
            -- line 1 is the tooltip's title: a left "EzWoW - ..." there stays big
            local left = _G[name .. "TextLeft" .. i]
            if left then fit(left, i > 1 and isTag(left:GetText())) end
        end
    end
    local function restore(tip)
        local name = tip and tip.GetName and tip:GetName()
        if type(name) ~= "string" then return end
        local rightPrefix, leftPrefix = name .. "TextRight", name .. "TextLeft"
        for fs, font in pairs(original) do
            local fsName = fs.GetName and fs:GetName()
            if type(fsName) == "string" and (fsName:find(rightPrefix, 1, true) == 1 or fsName:find(leftPrefix, 1, true) == 1) then
                fs:SetFontObject(font)
                setSize(fs, font)
                original[fs] = nil
            end
        end
    end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
        if tip then
            pcall(hooksecurefunc, tip, "Show", function(self) pcall(sizer.Refit, self) end)
            pcall(tip.HookScript, tip, "OnTooltipCleared", function(self) pcall(restore, self) end)
        end
    end
end
