-- TerraZoom: Reisepunkte auf der Zonenkarte (R-20): Flugpunkte, Instanzeingaenge, Zeppeline und Schiffe
-- Daten: TerraZoomPois[<Karte>] (generiert, ADR-0010). Ein gruenes Ausrufezeichen kennzeichnet einen noch nicht
-- entdeckten Flugpunkt. Der Entdeckungsstand wird beim Oeffnen der Flugkarte gelesen und pro Charakter gespeichert.
-- Die Icons behalten ihre Bildschirmgroesse (Gegenskalierung) und fangen Mausereignisse nur auf ihrer Flaeche ab (R-07).

local G = {}
TerraZoomReise = G

local P = TerraZoomPois or {}
local db
local holder
local buttons = {}
local shownKey, shownScale, shownSig, elapsed = nil, nil, nil, 0
local scan, pinTop = 0, nil

local SIZE = 18
local LEVEL_ABOVE = 15     -- Ebenen ueber der Kartenflaeche (GatherMate-Pins liegen bei +5)
local ICONS = {
    fly = "Interface\\AddOns\\TerraZoom\\assets\\PoiFlug",
    portal = "Interface\\AddOns\\TerraZoom\\assets\\PoiPortal",
    inn = "Interface\\AddOns\\TerraZoom\\assets\\PoiGasthaus",
    dun = "Interface\\AddOns\\TerraZoom\\assets\\PoiInstanz",
    raid = "Interface\\AddOns\\TerraZoom\\assets\\PoiInstanz",
    boat = "Interface\\AddOns\\TerraZoom\\assets\\PoiSchiff",
    zep = "Interface\\AddOns\\TerraZoom\\assets\\PoiZeppelin",
}
local GROUP = { fly = "poifly", dun = "poidun", raid = "poidun", boat = "poiboat", portal = "poiportal", inn = "poiinn" }
local LABEL = {
    fly = { "Flugpunkt", "Flight point" }, dun = { "Instanz", "Dungeon" }, raid = { "Schlachtzug", "Raid" },
    boat = { "Schiff / Zeppelin", "Boat / zeppelin" }, portal = { "Portal", "Portal" }, inn = { "Gasthaus (Ruhestein)", "Inn (hearthstone)" },
}
local TOLERANCE = 0.02      -- Abstand (Anteil der Kontinentkarte) fuer die Zuordnung ueber die Position
local de = GetLocale and GetLocale() == "deDE"

local function msg(s)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffTerraZoom:|r " .. s)
end

local function charKey()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")
end

local function known()
    db.taxi = db.taxi or {}
    local k = charKey()
    db.taxi[k] = db.taxi[k] or {}
    return db.taxi[k]
end

local function poiId(zone, p)
    return format("%s:%.1f:%.1f", zone, p[2], p[3])
end

local function poiName(p)
    return de and p[9] or p[8]
end

-- eigene Fraktion: 1 Allianz, 2 Horde
local function myFaction()
    local f = UnitFactionGroup("player")
    return f == "Alliance" and 1 or (f == "Horde" and 2 or 0)
end

-- Flugkarte gelesen: bekannte Knoten den Daten zuordnen (erst ueber den Namen, sonst die naechste Position)
local function onTaxiMap()
    local num = NumTaxiNodes and NumTaxiNodes() or 0
    if num == 0 then return end
    local nodes, tally = {}, {}
    for i = 1, num do
        local name = TaxiNodeName(i)
        local x, y = TaxiNodePosition(i)
        local typ = TaxiNodeGetType(i)
        local hit
        for zone, list in pairs(P) do
            for _, p in ipairs(list) do
                if poiName(p) == name then hit = { zone, p } end
            end
        end
        if hit then tally[hit[2][5]] = (tally[hit[2][5]] or 0) + 1 end
        nodes[#nodes + 1] = { name = name, x = x, y = y, known = typ ~= "NONE", hit = hit }
    end
    local cont, most = nil, 0
    for c, n in pairs(tally) do
        if n > most then cont, most = c, n end
    end
    local mine = known()
    local added = 0
    for _, n in ipairs(nodes) do
        local hit = n.hit
        if not hit and cont and n.x then
            local best = TOLERANCE * TOLERANCE
            for zone, list in pairs(P) do
                for _, p in ipairs(list) do
                    if p[5] == cont then
                        local d = (p[6] - n.x) ^ 2 + (p[7] - n.y) ^ 2
                        if d < best then best, hit = d, { zone, p } end
                    end
                end
            end
        end
        if hit and n.known then
            local id = poiId(hit[1], hit[2])
            if not mine[id] then
                mine[id] = true
                added = added + 1
            end
        end
    end
    shownKey = nil
    if db.poidebug then
        msg(format("Flugkarte: %d Knoten, Kontinent %s, %d neu zugeordnet", num, tostring(cont), added))
    end
end

local function getButton(i)
    local b = buttons[i]
    if b then return b end
    local anchor = CreateFrame("Frame", nil, holder)
    anchor:SetWidth(1)
    anchor:SetHeight(1)
    b = CreateFrame("Button", nil, anchor)
    b.anchor = anchor
    b:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    b:SetWidth(SIZE)
    b:SetHeight(SIZE)
    b.tex = b:CreateTexture(nil, "OVERLAY")
    b.tex:SetAllPoints(b)
    b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b.mark:SetPoint("LEFT", b, "RIGHT", -2, 3)
    b.mark:SetText("|cff20ff20!|r")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local name = poiName(self.poi)
        GameTooltip:AddLine(strmatch(name, "^[^,]+") or name, 1, 1, 1)
        local sub = de and self.poi[11] or self.poi[10]
        if sub and sub ~= "" and sub ~= LABEL.dun[1] and sub ~= LABEL.dun[2] then
            GameTooltip:AddLine(sub, 0.7, 0.7, 0.7, 1)
        end
        local lab = LABEL[self.poi[1]]
        if lab then GameTooltip:AddLine(de and lab[1] or lab[2], 0.5, 0.5, 0.5) end
        if self.unknown then
            GameTooltip:AddLine(de and "Noch nicht entdeckt" or "Not yet discovered", 0.2, 1, 0.2)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    buttons[i] = b
    return b
end

local function layout(key, scale)
    local list = db.pois and key and P[key]
    local w, h = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local mine, fac, n = known(), myFaction(), 0
    local placed = {}
    if list then
        for _, p in ipairs(list) do
            if db[GROUP[p[1]] or "poifly"] and (p[4] == 0 or p[4] == fac) then
                n = n + 1
                local b = getButton(n)
                b.poi = p
                local icon = p[1]
                if icon == "boat" and strmatch(p[8], "^Zeppelin") then icon = "zep" end
                b.tex:SetTexture(ICONS[icon] or ICONS.fly)
                b.unknown = p[1] == "fly" and not mine[poiId(key, p)]
                b:SetScale(1 / (scale > 0 and scale or 1))
                b.anchor:ClearAllPoints()
                b.anchor:SetPoint("CENTER", holder, "TOPLEFT", p[2] / 100 * w, -p[3] / 100 * h)
                b.tex:SetVertexColor(1, 1, 1)
                -- liegen Punkte fast aufeinander (z. B. drei Zeppeline am selben Turm), nebeneinander setzen
                local idx = 0
                for j = 1, n - 1 do
                    local q = placed[j]
                    if abs(q[2] - p[2]) < 2.5 and abs(q[3] - p[3]) < 2.5 then idx = idx + 1 end
                end
                placed[n] = p
                b:ClearAllPoints()
                b:SetPoint("CENTER", b.anchor, "CENTER", idx * SIZE, 0)
                if b.unknown and db.poiknown then b.mark:Show() else b.mark:Hide() end
                b:Show()
            end
        end
    end
    for i = n + 1, #buttons do buttons[i]:Hide() end
end

-- hoechste Ebene unter den Fenstern der Kartenflaeche (Pins anderer Addons) in derselben Strata, zwei Ebenen tief
local function topLevel()
    local strata, top = WorldMapButton:GetFrameStrata(), 0
    for _, ch in ipairs({ WorldMapButton:GetChildren() }) do
        if ch ~= holder then
            if ch:GetFrameStrata() == strata then top = max(top, ch:GetFrameLevel()) end
            for _, c2 in ipairs({ ch:GetChildren() }) do
                if c2:GetFrameStrata() == strata then top = max(top, c2:GetFrameLevel()) end
            end
        end
    end
    return top
end

local function currentKey()
    local zone = GetCurrentMapZone()
    if not zone or zone <= 0 then return nil end
    local mapFile = GetMapInfo()
    return mapFile and strlower(mapFile) or nil
end

local function refresh()
    local key = currentKey()
    local scale = WorldMapDetailFrame:GetScale() or 1
    local sig = format("%s%s%s%s%s%s%s", tostring(db.pois), tostring(db.poifly), tostring(db.poidun), tostring(db.poiboat), tostring(db.poiportal), tostring(db.poiinn), tostring(db.poiknown))
    if key == shownKey and scale == shownScale and sig == shownSig then return end
    shownKey, shownScale, shownSig = key, scale, sig
    layout(key, scale)
end

function G.Init(savedVars)
    db = savedVars
    if db.pois == nil then db.pois = true end
    if db.poifly == nil then db.poifly = true end
    if db.poidun == nil then db.poidun = true end
    if db.poiboat == nil then db.poiboat = true end
    if db.poiportal == nil then db.poiportal = true end
    if db.poiinn == nil then db.poiinn = true end
    if db.poiknown == nil then db.poiknown = true end
    holder = CreateFrame("Frame", "TerraZoomPoiFrame", WorldMapDetailFrame)
    holder:SetAllPoints(WorldMapDetailFrame)
    -- Strata der Kartenflaeche (HIGH), Ebene deutlich ueber Gatherer und GatherMate (Pins: Ebene 30);
    -- QuestHelper liegt ausdruecklich in FULLSCREEN und damit darueber
    holder:SetFrameStrata(WorldMapButton:GetFrameStrata())
    holder:SetFrameLevel(WorldMapButton:GetFrameLevel() + LEVEL_ABOVE)
    holder:EnableMouse(false)
    holder:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        -- das Kartenfenster setzt die Ebenen seiner Kinder beim Anzeigen neu: Ebene nachziehen
        scan = scan + 1
        if scan >= 5 or not pinTop then scan, pinTop = 0, topLevel() end
        local want = max(WorldMapButton:GetFrameLevel() + LEVEL_ABOVE, pinTop + 1)
        if holder:GetFrameLevel() ~= want then holder:SetFrameLevel(want) end
        if holder:GetFrameStrata() ~= WorldMapButton:GetFrameStrata() then holder:SetFrameStrata(WorldMapButton:GetFrameStrata()) end
        refresh()
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("TAXIMAP_OPENED")
    ev:SetScript("OnEvent", onTaxiMap)
end

-- /tz pois on|off|fly|dun|boat|portal|inn|known|debug|dump|focus|probe
function G.Command(arg)
    arg = strlower(arg or "")
    if arg == "on" then db.pois = true
    elseif arg == "off" then db.pois = false
    elseif arg == "fly" then db.poifly = not db.poifly
    elseif arg == "dun" then db.poidun = not db.poidun
    elseif arg == "boat" then db.poiboat = not db.poiboat
    elseif arg == "portal" then db.poiportal = not db.poiportal
    elseif arg == "inn" then db.poiinn = not db.poiinn
    elseif arg == "known" then db.poiknown = not db.poiknown
    elseif arg == "debug" then db.poidebug = not db.poidebug
    elseif arg == "probe" then
        -- alle sichtbaren Fenster unter dem Mauszeiger (auch ohne Mausabfrage), oberstes zuerst
        local cx, cy = GetCursorPosition()
        local found = {}
        local f = EnumerateFrames()
        while f do
            if f:IsShown() and f.GetRect then
                local l, b, w, h = f:GetRect()
                local sc = f:GetEffectiveScale()
                if l and w and w > 0 and h > 0 then
                    local x, y = cx / sc, cy / sc
                    if x >= l and x <= l + w and y >= b and y <= b + h and w < 120 and h < 120 then
                        local par = f:GetParent()
                        found[#found + 1] = { f:GetFrameStrata(), f:GetFrameLevel(),
                            format("%s (%s) %dx%d, Eltern %s", tostring(f:GetName() or "?"), f:GetObjectType(), w, h,
                                tostring(par and (par:GetName() or par:GetObjectType()))) }
                    end
                end
            end
            f = EnumerateFrames(f)
        end
        local order = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
        table.sort(found, function(x, y)
            if x[1] ~= y[1] then return (order[x[1]] or 0) > (order[y[1]] or 0) end
            return x[2] > y[2]
        end)
        for i = 1, min(#found, 14) do msg(format("  %s/%d  %s", found[i][1], found[i][2], found[i][3])) end
        msg(format("Fenster unter dem Mauszeiger (hoechstens 120 px gross): %d", #found))
        return
    elseif arg == "focus" then
        -- Maus ueber ein Icon halten, dann ausfuehren: zeigt das oberste Fenster unter dem Mauszeiger und seine Eltern
        local f = GetMouseFocus()
        local n = 0
        while f and n < 6 do
            msg(format("  %s: %s/%d%s", tostring(f:GetName() or f:GetObjectType()), f:GetFrameStrata(), f:GetFrameLevel(),
                f:IsShown() and "" or " (verborgen)"))
            f = f:GetParent()
            n = n + 1
        end
        return
    elseif arg == "dump" then
        local key = currentKey()
        local list = key and P[key]
        local shown = 0
        for _, b in ipairs(buttons) do if b:IsShown() then shown = shown + 1 end end
        msg(format("Karte=%s, Fraktion=%s (%s), Eintraege=%d, Buttons=%d, sichtbar=%d, pois=%s fly=%s dun=%s boat=%s, Strata=%s",
            tostring(key), tostring(myFaction()), tostring(UnitFactionGroup("player")), list and #list or 0, #buttons, shown,
            tostring(db.pois), tostring(db.poifly), tostring(db.poidun), tostring(db.poiboat), holder:GetFrameStrata()))
        for i, b in ipairs(buttons) do
            if b:IsShown() then
                local x, y = b.anchor:GetCenter()
                msg(format("  %d: %s %s tex=%s unbekannt=%s Position=%.0f,%.0f Groesse=%.0f", i, tostring(b.poi[1]), tostring(b.poi[8]),
                    tostring(b.tex:GetTexture()), tostring(b.unknown), x or -1, y or -1, b:GetWidth() * b:GetScale()))
            end
        end
        local gp = GathererMapOverlayParent
        local g1 = GatherMain1
        msg(format("EBENEN: Karte %s/%d, Gatherer-Halter %s/%s, Gatherer-Button %s/%s, TerraZoom-Halter %s/%d, Button %s",
            WorldMapButton:GetFrameStrata(), WorldMapButton:GetFrameLevel(),
            gp and gp:GetFrameStrata() or "-", gp and tostring(gp:GetFrameLevel()) or "-",
            g1 and g1:GetFrameStrata() or "-", g1 and tostring(g1:GetFrameLevel()) or "-",
            holder:GetFrameStrata(), holder:GetFrameLevel(),
            buttons[1] and (buttons[1]:GetFrameStrata() .. "/" .. buttons[1]:GetFrameLevel()) or "-"))
        msg(format("Hoechste Ebene unter den Karten-Fenstern: %d (Ziel fuer TerraZoom: %d)", topLevel(), holder:GetFrameLevel()))
        local cnt = {}
        for _, ch in ipairs({ WorldMapButton:GetChildren() }) do
            if ch ~= holder and ch:IsShown() then
                local k = ch:GetFrameStrata()
                cnt[k] = (cnt[k] or 0) + 1
            end
        end
        local parts = {}
        for k, v in pairs(cnt) do parts[#parts + 1] = k .. "=" .. v end
        msg("Sichtbare Kinder der Kartenflaeche nach Strata: " .. table.concat(parts, ", "))
        local seen = 0
        for _, ch in ipairs({ WorldMapButton:GetChildren() }) do
            local nm = ch:GetName()
            if nm and ch:IsShown() and seen < 6 and not strfind(nm, "^GatherMatePin") then
                seen = seen + 1
                msg(format("  Kind von WorldMapButton: %s %s/%d", nm, ch:GetFrameStrata(), ch:GetFrameLevel()))
            end
        end
        return
    else db.pois = not db.pois end
    msg(format("Reisepunkte: %s, Flugpunkte: %s, Instanzen: %s, Schiffe/Zeppeline: %s, Portale: %s, Gasthäuser: %s, Ausrufezeichen bei unentdeckten: %s",
        db.pois and "an" or "aus", db.poifly and "an" or "aus", db.poidun and "an" or "aus",
        db.poiboat and "an" or "aus", db.poiportal and "an" or "aus", db.poiinn and "an" or "aus", db.poiknown and "an" or "aus"))
end
