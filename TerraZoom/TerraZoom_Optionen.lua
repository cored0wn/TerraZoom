-- TerraZoom: Optionsfenster unter Interface -> AddOns -> TerraZoom (R-18)
-- Jede Einstellung, die es auch als /tz-Befehl gibt, ist hier Regler oder Schalter. Aenderungen wirken sofort und
-- stehen in TerraZoomDB; Fenster und Chatbefehle zeigen denselben Stand. "Standard" setzt alle Werte zurueck.

local O = {}
TerraZoomOptionen = O

local db
local panel
local loading = false
local magnify = false
local widgets = {}     -- Schluessel -> Regler oder Schalter
local skillsButton

local SKILLS = { "own", "all", "off" }
local SKILL_TEXT = { own = "eigene Berufe", all = "alle Berufe", off = "aus" }

-- kind: slider | check; zoom = Zoom-Einstellung (bei geladenem Magnify-WotLK ausgegraut); core = Kern neu zeichnen
local SLIDERS = {
    { key = "shade", label = "Abdunklung", min = 0, max = 1, step = 0.05, fmt = "%.2f", core = true },
    { key = "soft", label = "Weichheit", min = 0, max = 2, step = 0.1, fmt = "%.1f", core = true },
    { key = "dim", label = "Gelände-Helligkeit", min = 0, max = 1, step = 0.05, fmt = "%.2f", core = true },
    { key = "start", label = "Gelände ab Zoom", min = 1, max = 3, step = 0.05, fmt = "%.2f", core = true },
    { key = "full", label = "Gelände voll ab", min = 1, max = 4, step = 0.05, fmt = "%.2f", core = true },
    { key = "zoomstep", label = "Zoomschritt", min = 0.05, max = 0.5, step = 0.05, fmt = "%.2f", zoom = true },
    { key = "maxzoom", label = "Maximaler Zoom", min = 2, max = 8, step = 0.5, fmt = "%.1f", zoom = true },
    { key = "homezoom", label = "Start-Zoom der Zone", min = 0.4, max = 1, step = 0.05, fmt = "%.2f", zoom = true, home = true },
}

local LEFT = {
    { key = "reveal", label = "Nichts abdunkeln", core = true },
    { key = "always", label = "Gelände immer zeigen", core = true },
    { key = "dots", label = "QuestHelper-Punkte aufhellen", core = true },
    { key = "welt", label = "Durchgehende Weltkarte", core = true },
    { key = "info", label = "Level-Anzeige", def = true },
    { key = "arrows", label = "Pfeile an den Zonenübergängen", def = true, arrows = true },
    { key = "keepzoom", label = "Zoom beim Schließen der Karte merken", def = false, zoom = true },
    { key = "rclicklock", label = "Rechtsklick-Herauszoomen sperren", zoom = true },
}

local RIGHT = {
    { key = "pois", label = "Reisepunkte anzeigen", def = true },
    { key = "poifly", label = "Flugpunkte", def = true, sub = true },
    { key = "poidun", label = "Dungeons und Schlachtzüge", def = true, sub = true },
    { key = "poiboat", label = "Schiffe und Zeppeline", def = true, sub = true },
    { key = "poiportal", label = "Portale", def = true, sub = true },
    { key = "poiinn", label = "Gasthäuser", def = true, sub = true },
    { key = "poiknown", label = "Unbekannte Flugpunkte markieren", def = true, sub = true },
}

local function default(e)
    if e.def ~= nil then return e.def end
    return TerraZoomCore.defaults[e.key]
end

local function applyChange(e)
    if e.core then TerraZoomCore.Refresh() end
    if e.arrows and TerraZoomPfeile.Refresh then TerraZoomPfeile.Refresh() end
    if e.home and not magnify and TerraZoomZoom.Home then TerraZoomZoom.Home() end
end

local function enable(w, on)
    w:SetAlpha(on and 1 or 0.45)
    w:EnableMouse(on)
end

local function sliderText(e, v)
    _G["TerraZoomOpt_" .. e.key .. "Text"]:SetText(e.label .. ": " .. format(e.fmt, v))
end

local function makeSlider(e, x, y)
    local name = "TerraZoomOpt_" .. e.key
    local s = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    s:SetWidth(180)
    s:SetMinMaxValues(e.min, e.max)
    s:SetValueStep(e.step)
    _G[name .. "Low"]:SetText(format(e.fmt, e.min))
    _G[name .. "High"]:SetText(format(e.fmt, e.max))
    s:SetScript("OnValueChanged", function(_, v)
        v = floor(v / e.step + 0.5) * e.step
        sliderText(e, v)
        if loading then return end
        db[e.key] = v
        applyChange(e)
    end)
    s.entry = e
    widgets[e.key] = s
end

local function makeCheck(e, x, y)
    local name = "TerraZoomOpt_" .. e.key
    local c = CreateFrame("CheckButton", name, panel, "InterfaceOptionsCheckButtonTemplate")
    c:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    _G[name .. "Text"]:SetText(e.label)
    c:SetScript("OnClick", function(self)
        db[e.key] = self:GetChecked() and true or false
        applyChange(e)
        O.Refresh()
    end)
    c.entry = e
    widgets[e.key] = c
end

local function skillsText()
    skillsButton:SetText("Berufs-Skills: " .. SKILL_TEXT[db.skills or "own"])
end

-- Stand aus TerraZoomDB in die Bedienelemente uebernehmen
function O.Refresh()
    if not panel then return end
    loading = true
    for _, w in pairs(widgets) do
        local e = w.entry
        local v = db[e.key]
        if v == nil then v = default(e) end
        if e.min then
            w:SetValue(v)
            sliderText(e, v)
        else
            w:SetChecked(v and true or false)
        end
        local on = true
        if e.zoom and magnify then on = false end
        if e.sub and not db.pois then on = false end
        enable(w, on)
    end
    skillsText()
    loading = false
end

local function reset()
    for _, e in ipairs(SLIDERS) do db[e.key] = default(e) end
    for _, e in ipairs(LEFT) do db[e.key] = default(e) end
    for _, e in ipairs(RIGHT) do db[e.key] = default(e) end
    db.skills = "own"
    TerraZoomCore.Refresh()
    if TerraZoomPfeile.Refresh then TerraZoomPfeile.Refresh() end
    if not magnify and TerraZoomZoom.Home then TerraZoomZoom.Home() end
    O.Refresh()
end

function O.Open()
    if not panel then return end
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)   -- der erste Aufruf springt in 3.3.5 oft nur auf die Seite "AddOns"
end

function O.Init(savedVars)
    db = savedVars
    magnify = IsAddOnLoaded("Magnify-WotLK") and true or false

    panel = CreateFrame("Frame", "TerraZoomOptionsPanel", UIParent)
    panel.name = "TerraZoom"
    panel.default = reset
    panel.refresh = O.Refresh
    panel.okay = function() end
    panel.cancel = function() end
    panel:SetScript("OnShow", O.Refresh)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("TerraZoom")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText(magnify and "Magnify-WotLK ist geladen: Zoom und Verschieben übernimmt Magnify, die Zoom-Einstellungen sind aus."
        or "Änderungen wirken sofort. Dieselben Einstellungen gibt es als /tz-Befehle.")

    for i, e in ipairs(SLIDERS) do
        local col, row = (i - 1) % 3, floor((i - 1) / 3)
        makeSlider(e, 24 + col * 200, -76 - row * 44)
    end

    local y0 = -214
    local h1 = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h1:SetPoint("TOPLEFT", 16, y0)
    h1:SetText("Darstellung")
    local h2 = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h2:SetPoint("TOPLEFT", 316, y0)
    h2:SetText("Reisepunkte")
    for i, e in ipairs(LEFT) do makeCheck(e, 12, y0 - 14 - (i - 1) * 22) end
    for i, e in ipairs(RIGHT) do makeCheck(e, e.sub and 332 or 312, y0 - 14 - (i - 1) * 22) end

    skillsButton = CreateFrame("Button", "TerraZoomOpt_skills", panel, "UIPanelButtonTemplate")
    skillsButton:SetPoint("TOPLEFT", 20, y0 - 14 - #LEFT * 22 - 6)
    skillsButton:SetWidth(240)
    skillsButton:SetHeight(22)
    skillsButton:SetScript("OnClick", function()
        local cur = db.skills or "own"
        for i, v in ipairs(SKILLS) do
            if v == cur then
                db.skills = SKILLS[i % #SKILLS + 1]
                break
            end
        end
        skillsText()
    end)

    InterfaceOptions_AddCategory(panel)
    O.Refresh()
end
