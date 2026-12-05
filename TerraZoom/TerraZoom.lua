-- TerraZoom
-- Standardansicht der Zonenkarte: Die normale Karte bleibt sichtbar, nicht erkundete Bereiche
--   werden abgedunkelt, mit weichem Uebergang zu den erkundeten Bereichen.
-- Hineingezoomt (Zoom und Verschieben sind eingebaut, siehe TerraZoom_Zoom.lua): Das Minimap-Gelaende blendet ein,
--   in nicht erkundeten Bereichen abgedunkelt.
-- Funktioniert auch mit Mapsters FogClear (die Karte wird aufgedeckt, TerraZoom dunkelt
--   trotzdem alles ab, was du nicht erkundet hast).
-- Gatherer-/QuestHelper-Marker sitzen in eigenen Frames darueber und bleiben unberuehrt.
-- Die Kachel- und Zonendaten (TerraZoom_Data.lua) stammen aus Carbonite 3.34.

local D = TerraZoomData
local TILE = 256 * 0.416767770014   -- Kantenlaenge einer Minimap-Kachel in Carbonite-Einheiten
local MAPW, MAPH = 1002, 668        -- Koordinatensystem der Blizzard-Overlays

local defaults = {
    start = 1.15,    -- ab diesem Zoom beginnt das Einblenden des Gelaendes
    full = 1.8,      -- ab diesem Zoom voll sichtbar
    shade = 0.6,     -- Abdunklung nicht erkundeter Bereiche auf der normalen Karte (0..1)
    soft = 1,        -- Weichheit des Uebergangs zwischen erkundet/unerkundet (0 = hart)
    dim = 0.4,       -- Helligkeit des Gelaendes in nicht erkundeten Bereichen beim Hineinzoomen
    reveal = false,  -- true: nichts abdunkeln
    always = false,  -- true: Gelaende immer zeigen, unabhaengig vom Zoom
    dots = true,     -- QuestHelper-Wegpunkt-Punkte auf dem Gelaende aufhellen
    zoomstep = 0.1,  -- Zoomfaktor je Mausradraste (R-17)
    maxzoom = 4,     -- groesster Zoom (R-17)
}

-- Weiche Raender: vergroesserte, schwaechere Kopien der erkundeten Bereiche unter der scharfen Kopie
local HALOS = { { 1.04, 0.30 }, { 1.08, 0.18 }, { 1.12, 0.10 } }

local db
local frame, darkTex, fadeFrame, terrFrame
local baseTex, expTex, olTex, haloTex = {}, {}, {}, {}
local extFrame, extBaseTex, extExpTex = nil, {}, {}   -- Gelaende hinter dem Zonenrand (R-16), unabhaengig vom Zoom-Einblenden
local darkOn = false
local frameShown = false
local lastSig
local currentAlpha = -1
local elapsed = 0
local stats = { overlays = 0, rects = 0, unexplored = 0 }

local floor, ceil, max, min, mod, ipairs = floor, ceil, max, min, mod, ipairs

local function msg(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffTerraZoom:|r " .. text)
end

local function getTex(pool, idx, layer, parent)
    local t = pool[idx]
    if not t then
        t = (parent or (layer == "OVERLAY" and terrFrame or fadeFrame)):CreateTexture(nil, layer)
        pool[idx] = t
    end
    return t
end

local function hideFrom(pool, from)
    for i = from, #pool do
        pool[i]:Hide()
    end
end

-- Anzahl der wirklich erkundeten Overlays (Mapsters FogClear meldet sonst 0)
local function realOverlayCount()
    local n = GetNumMapOverlays() or 0
    if n == 0 and LibStub then
        local ace = LibStub("AceAddon-3.0", true)
        local mapster = ace and ace:GetAddon("Mapster", true)
        local fog = mapster and mapster.GetModule and mapster:GetModule("FogClear", true)
        if fog and fog.hooks and fog.hooks.GetNumMapOverlays then
            n = fog.hooks.GetNumMapOverlays() or 0
        end
    end
    return n
end

-- Farben/Deckkraft. a = Zoom-Einblendung des Gelaendes (0..1).
local function baseColor(t)
    t:SetVertexColor(db.dim, db.dim, db.dim, 1)
end

local function expColor(t)
    t:SetVertexColor(1, 1, 1, 1)
end

-- Ein-/Ausblenden laeuft ueber Frame-Alpha (zuverlaessig), nicht ueber Vertex-Alpha
local function applyAlphas()
    local a = min(max(currentAlpha, 0), 1)
    fadeFrame:SetAlpha(1 - a)
    terrFrame:SetAlpha(a)
    if a <= 0.01 then terrFrame:Hide() else terrFrame:Show() end
    if a >= 0.99 then fadeFrame:Hide() else fadeFrame:Show() end
    darkTex:SetAlpha(darkOn and db.shade or 0)
    for i = 1, #haloTex do haloTex[i]:SetAlpha(haloTex[i].tzA or 1) end
    for i = 1, #olTex do olTex[i]:SetAlpha(olTex[i].tzA or 1) end
    for i = 1, #baseTex do baseColor(baseTex[i]) end
    for i = 1, #expTex do expColor(expTex[i]) end
    for i = 1, #extBaseTex do baseColor(extBaseTex[i]) end
    for i = 1, #extExpTex do expColor(extExpTex[i]) end
end

-- Liefert die nicht erkundeten Rechtecke (Komplement der Vereinigung aller erkundeten).
local function unexploredRects(rects)
    local xs, ys = { 0, 1 }, { 0, 1 }
    for _, r in ipairs(rects) do
        xs[#xs + 1], xs[#xs + 2] = min(max(r[1], 0), 1), min(max(r[3], 0), 1)
        ys[#ys + 1], ys[#ys + 2] = min(max(r[2], 0), 1), min(max(r[4], 0), 1)
    end
    table.sort(xs)
    table.sort(ys)
    local function uniq(a)
        local o = {}
        for i = 1, #a do
            if #o == 0 or a[i] - o[#o] > 0.0001 then o[#o + 1] = a[i] end
        end
        return o
    end
    xs, ys = uniq(xs), uniq(ys)

    local out = {}
    for j = 1, #ys - 1 do
        local cy = (ys[j] + ys[j + 1]) / 2
        local runStart
        for i = 1, #xs do
            local open = false
            if i < #xs then
                local cx = (xs[i] + xs[i + 1]) / 2
                open = true
                for _, r in ipairs(rects) do
                    if cx >= r[1] and cx <= r[3] and cy >= r[2] and cy <= r[4] then
                        open = false
                        break
                    end
                end
            end
            if open then
                if not runStart then runStart = xs[i] end
            elseif runStart then
                out[#out + 1] = { runStart, ys[j], xs[i], ys[j + 1] }
                runStart = nil
            end
        end
    end
    return out
end

-- Setzt Textur t auf den Schnitt von Kachel (tu0..tv1) und Ausschnitt (ru0..rv1),
-- alle Werte als Bruchteile der Zonenkarte (0..1); lo/hi erweitern die Grenzen ueber den Zonenrand (R-16).
local function place(t, name, tu0, tv0, tu1, tv1, ru0, rv0, ru1, rv1, FW, FH, lo, hi)
    lo, hi = lo or 0, hi or 1
    local cu0, cv0 = max(tu0, ru0, lo), max(tv0, rv0, lo)
    local cu1, cv1 = min(tu1, ru1, hi), min(tv1, rv1, hi)
    if (cu1 - cu0) <= 0.0005 or (cv1 - cv0) <= 0.0005 then
        t:Hide()
        return false
    end
    local w, h = tu1 - tu0, tv1 - tv0
    t:SetTexture(name)
    t:SetTexCoord((cu0 - tu0) / w, (cu1 - tu0) / w, (cv0 - tv0) / h, (cv1 - tv0) / h)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", cu0 * FW, -cv0 * FH)
    t:SetWidth((cu1 - cu0) * FW)
    t:SetHeight((cv1 - cv0) * FH)
    t:Show()
    return true
end

-- Zeichnet ein erkundetes Blizzard-Overlay (in seiner echten Form) erneut, optional
-- um seinen Mittelpunkt vergroessert (fuer den weichen Rand). Gibt den neuen Zaehler zurueck.
local function drawOverlay(pool, layer, n, o, scale, alpha)
    local name, w, h, ox, oy = o[1], o[2], o[3], o[4], o[5]
    local cx, cy = ox + w / 2, oy + h / 2
    local nw, nh = ceil(w / 256), ceil(h / 256)
    for j = 1, nh do
        local ph, fh = 256, 256
        if j == nh then
            ph = mod(h, 256)
            if ph == 0 then ph = 256 end
            fh = 16
            while fh < ph do fh = fh * 2 end
        end
        for k = 1, nw do
            local pw, fw = 256, 256
            if k == nw then
                pw = mod(w, 256)
                if pw == 0 then pw = 256 end
                fw = 16
                while fw < pw do fw = fw * 2 end
            end
            n = n + 1
            local t = getTex(pool, n, layer)
            local px, py = ox + 256 * (k - 1), oy + 256 * (j - 1)
            t:SetTexture(name .. ((j - 1) * nw + k))
            t:SetTexCoord(0, pw / fw, 0, ph / fh)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", frame, "TOPLEFT", cx + (px - cx) * scale, -(cy + (py - cy) * scale))
            t:SetWidth(pw * scale)
            t:SetHeight(ph * scale)
            t.tzA = alpha
            t:Show()
        end
    end
    return n
end

local function currentZone()
    if not GetMapInfo then return nil end
    local zoneIndex = GetCurrentMapZone()
    if not zoneIndex or zoneIndex <= 0 then return nil end
    local mapFile = GetMapInfo()
    if not mapFile then return nil end
    return D.zones[strlower(mapFile)], mapFile
end

local wantExtension   -- unten definiert (R-16)

local function signature()
    local z, mapFile = currentZone()
    if not z then return "none" end
    return table.concat({ mapFile, realOverlayCount(), floor(WorldMapDetailFrame:GetWidth()),
        floor(WorldMapDetailFrame:GetHeight()), tostring(db.reveal), db.soft, tostring(wantExtension()) }, "|")
end

-- Erkundungsstand der angezeigten Zone je Charakter merken (ADR-0009, Grundlage fuer R-16).
-- Staedte gelten immer als erkundet und werden nicht gespeichert.
local function saveExplored(z, mapFile, ovs)
    if z.cit or not mapFile then return end
    local char = (GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")
    local all = db.explored
    all[char] = all[char] or {}
    local copy = {}
    for i, o in ipairs(ovs) do
        copy[i] = { o[1], o[2], o[3], o[4], o[5] }
    end
    all[char][strlower(mapFile)] = copy
end

-- Gelaende hinter dem Zonenrand (R-16): nur mit eigenem Zoom und erst, wenn die Karte ueber den Rand geschoben wurde
wantExtension = function()
    return TerraZoomZoom and TerraZoomZoom.Active and TerraZoomZoom.Active() and TerraZoomZoom.Outside()
end

-- Erkundete Bereiche der Nachbarzonen als Rechtecke in Bruchteilen der aktuellen Zone (aus dem Zwischenspeicher);
-- Staedte gelten als erkundet, Zonen ohne gespeicherte Daten als unerkundet.
local function neighborRects(z, mapFile)
    local out = {}
    local cache = db.explored[(GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")] or {}
    local own = strlower(mapFile)
    local ext = TerraZoomZoom.MARGIN
    for key, n in pairs(D.zones) do
        if key ~= own and n.set == z.set then
            local nx, ny, nw, nh = (n.x - z.x) / z.w, (n.y - z.y) / z.h, n.w / z.w, n.h / z.h
            if nx < 1 + ext and nx + nw > -ext and ny < 1 + ext and ny + nh > -ext then
                if n.cit or db.reveal then
                    out[#out + 1] = { nx, ny, nx + nw, ny + nh }
                else
                    for _, o in ipairs(cache[key] or {}) do
                        out[#out + 1] = { nx + o[4] / MAPW * nw, ny + o[5] / MAPH * nh,
                            nx + (o[4] + o[2]) / MAPW * nw, ny + (o[5] + o[3]) / MAPH * nh }
                    end
                end
            end
        end
    end
    return out
end

-- Zeichnet die Gelaende-Kacheln im Rechteck r (Bruchteile der Zone, auch ausserhalb 0..1) in den Pool.
local function drawRegion(pool, layer, n, r, z, ts, FW, FH, ext)
    local size = TILE * ts.sc
    local x0 = floor((z.x + r[1] * z.w - ts.bx) / size)
    local x1 = floor((z.x + r[3] * z.w - ts.bx) / size)
    local y0 = floor((z.y + r[2] * z.h - ts.by) / size)
    local y1 = floor((z.y + r[4] * z.h - ts.by) / size)
    for tx = x0, x1 do
        for ty = y0, y1 do
            local hash = ts.t[tx * 100 + ty + ts.off]
            if hash then
                local wx, wy = ts.bx + tx * size, ts.by + ty * size
                local t = getTex(pool, n + 1, layer, extFrame)
                if place(t, "Textures\\Minimap\\" .. hash, (wx - z.x) / z.w, (wy - z.y) / z.h,
                    (wx + size - z.x) / z.w, (wy + size - z.y) / z.h, r[1], r[2], r[3], r[4], FW, FH, -ext, 1 + ext) then
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function rebuild()
    local z, mapFile = currentZone()
    if not z then
        darkOn = false
        hideFrom(baseTex, 1)
        hideFrom(expTex, 1)
        hideFrom(extBaseTex, 1)
        hideFrom(extExpTex, 1)
        hideFrom(olTex, 1)
        hideFrom(haloTex, 1)
        return
    end
    local ts = D.tilesets[z.set]
    if not ts then return end

    local FW, FH = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local size = TILE * ts.sc

    -- erkundete Overlays (echte Formen)
    local ovs = {}
    local nOver = realOverlayCount()
    for i = 1, nOver do
        local name, tw, th, ox, oy = GetMapOverlayInfo(i)
        if name and name ~= "" and tw and th and tw > 0 and th > 0 then
            ovs[#ovs + 1] = { name, tw, th, ox, oy }
        end
    end

    saveExplored(z, mapFile, ovs)

    local allKnown = db.reveal or z.cit   -- dann gilt alles als erkundet

    -- Standardansicht: normale Karte abdunkeln, erkundete Bereiche darueber erneut zeichnen
    darkOn = not allKnown
    local no, nh = 0, 0
    if darkOn then
        if db.soft > 0 then
            for i = #HALOS, 1, -1 do
                for _, o in ipairs(ovs) do
                    nh = drawOverlay(haloTex, "BORDER", nh, o, HALOS[i][1], min(HALOS[i][2] * db.soft, 1))
                end
            end
        end
        for _, o in ipairs(ovs) do
            no = drawOverlay(olTex, "ARTWORK", no, o, 1, 1)
        end
    end
    hideFrom(haloTex, nh + 1)
    hideFrom(olTex, no + 1)

    -- Hineingezoomt: Gelaende-Kacheln (erkundet hell, unerkundet abgedunkelt)
    local rects = {}
    if allKnown then
        rects[1] = { 0, 0, 1, 1 }
    else
        for _, o in ipairs(ovs) do
            rects[#rects + 1] = { o[4] / MAPW, o[5] / MAPH, (o[4] + o[2]) / MAPW, (o[5] + o[3]) / MAPH }
        end
    end
    local un = allKnown and {} or unexploredRects(rects)
    stats.overlays, stats.rects, stats.unexplored = nOver, #rects, #un

    local x0 = floor((z.x - ts.bx) / size)
    local x1 = floor((z.x + z.w - ts.bx) / size)
    local y0 = floor((z.y - ts.by) / size)
    local y1 = floor((z.y + z.h - ts.by) / size)

    local nb, ne = 0, 0
    for tx = x0, x1 do
        for ty = y0, y1 do
            local hash = ts.t[tx * 100 + ty + ts.off]
            if hash then
                local name = "Textures\\Minimap\\" .. hash
                local wx, wy = ts.bx + tx * size, ts.by + ty * size
                local tu0, tv0 = (wx - z.x) / z.w, (wy - z.y) / z.h
                local tu1, tv1 = (wx + size - z.x) / z.w, (wy + size - z.y) / z.h

                for _, r in ipairs(un) do
                    local t = getTex(baseTex, nb + 1, "OVERLAY")
                    if place(t, name, tu0, tv0, tu1, tv1, r[1], r[2], r[3], r[4], FW, FH) then
                        nb = nb + 1
                    end
                end
                for _, r in ipairs(rects) do
                    local e = getTex(expTex, ne + 1, "OVERLAY")
                    if place(e, name, tu0, tv0, tu1, tv1, r[1], r[2], r[3], r[4], FW, FH) then
                        ne = ne + 1
                    end
                end
            end
        end
    end

    -- hinter dem Zonenrand: vier Baender um die Zone; Basis abgedunkelt, erkundete Nachbarbereiche hell darueber
    local xb, xe = 0, 0
    if wantExtension() then
        local ext = TerraZoomZoom.MARGIN
        local bands = { { -ext, -ext, 1 + ext, 0 }, { -ext, 1, 1 + ext, 1 + ext }, { -ext, 0, 0, 1 }, { 1, 0, 1 + ext, 1 } }
        for _, b in ipairs(bands) do
            xb = drawRegion(extBaseTex, "BACKGROUND", xb, b, z, ts, FW, FH, ext)
        end
        for _, r in ipairs(neighborRects(z, mapFile)) do
            for _, b in ipairs(bands) do
                local ir = { max(r[1], b[1]), max(r[2], b[2]), min(r[3], b[3]), min(r[4], b[4]) }
                if ir[3] - ir[1] > 0.0005 and ir[4] - ir[2] > 0.0005 then
                    xe = drawRegion(extExpTex, "ARTWORK", xe, ir, z, ts, FW, FH, ext)
                end
            end
        end
    end
    hideFrom(extBaseTex, xb + 1)
    hideFrom(extExpTex, xe + 1)
    hideFrom(baseTex, nb + 1)
    hideFrom(expTex, ne + 1)
    applyAlphas()
end

local function zoomAlpha()
    if db.always then return 1 end
    local z = WorldMapDetailFrame:GetScale() or 1
    local a = (z - db.start) / max(db.full - db.start, 0.01)
    if a < 0 then a = 0 elseif a > 1 then a = 1 end
    return a
end

-- QuestHelper zeichnet die Wegpunkt-Punkte schwarz mit 35 % Deckkraft (auf dunklem Gelaende
-- unsichtbar). Je sichtbarer das Gelaende, desto heller und deckender machen wir sie.
local dots = setmetatable({}, { __mode = "k" })

local function applyDot(t)
    local k = (db and db.dots and currentAlpha > 0) and currentAlpha or 0
    t:SetVertexColor(k, k, k, 0.35 + 0.55 * k)
end

local function refreshDots()
    for t in pairs(dots) do
        if t.tzdot then applyDot(t) end   -- QuestHelper loescht tzdot beim Freigeben der Textur
    end
end

local hooked = false
local function hookQuestHelper()
    if hooked or not (QuestHelper and QuestHelper.CreateDotTexture) then return end
    hooked = true
    local orig = QuestHelper.CreateDotTexture
    QuestHelper.CreateDotTexture = function(self, parent)
        local t = orig(self, parent)
        t.tzdot = true
        dots[t] = true
        applyDot(t)
        return t
    end
end

local function update()
    if not WorldMapFrame:IsVisible() then return end
    local sig = signature()
    if sig ~= lastSig then
        lastSig = sig
        rebuild()
    end
    local a = zoomAlpha()
    if sig == "none" then a = 0 end
    if a ~= currentAlpha then
        currentAlpha = a
        applyAlphas()
        refreshDots()
    end
    -- Der Frame bleibt in jeder bekannten Zone sichtbar (die Abdunklung wirkt auch ohne Zoom)
    local want = (sig ~= "none")
    if want ~= frameShown then
        frameShown = want
        if want then frame:Show() else frame:Hide() end
    end
end

local function onUpdate(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.1 then return end
    elapsed = 0
    update()
end

local function init()
    TerraZoomDB = TerraZoomDB or {}
    db = TerraZoomDB
    for k, v in pairs(defaults) do
        if db[k] == nil then db[k] = v end
    end
    -- Version 5: neue Standardwerte (Abdunklung der normalen Karte mit weichem Rand)
    if (db.version or 1) < 5 then
        db.start, db.full, db.dim, db.shade, db.soft = defaults.start, defaults.full, defaults.dim,
            defaults.shade, defaults.soft
        db.version = 5
    end
    -- Version 6: eingebauter Zoom (zoomstep, maxzoom kommen aus den Standardwerten)
    if (db.version or 1) < 6 then
        db.version = 6
    end
    -- Version 7: Erkundungs-Zwischenspeicher je Charakter (explored); andere Werte bleiben
    if (db.version or 1) < 7 then
        db.version = 7
    end
    db.explored = db.explored or {}

    frame = CreateFrame("Frame", "TerraZoomFrame", WorldMapDetailFrame)
    frame:SetAllPoints(WorldMapDetailFrame)
    frame:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 1)
    frame:EnableMouse(false)
    frame:SetAlpha(1)
    frame:Hide()

    fadeFrame = CreateFrame("Frame", nil, frame)
    fadeFrame:SetAllPoints(frame)
    fadeFrame:SetFrameLevel(frame:GetFrameLevel() + 1)
    fadeFrame:EnableMouse(false)
    terrFrame = CreateFrame("Frame", nil, frame)
    terrFrame:SetAllPoints(frame)
    terrFrame:SetFrameLevel(frame:GetFrameLevel() + 2)
    terrFrame:EnableMouse(false)
    terrFrame:SetAlpha(0)
    terrFrame:Hide()
    extFrame = CreateFrame("Frame", nil, frame)
    extFrame:SetAllPoints(frame)
    extFrame:SetFrameLevel(frame:GetFrameLevel() + 1)
    extFrame:EnableMouse(false)

    darkTex = fadeFrame:CreateTexture(nil, "BACKGROUND")
    darkTex:SetTexture(0, 0, 0, 1)
    darkTex:SetAllPoints(fadeFrame)
    darkTex:SetAlpha(0)

    hookQuestHelper()
    TerraZoomPfeile.Init(db)
    TerraZoomGebiet.Init(db)
    TerraZoomReise.Init(db)

    -- Zoom und Verschieben: eingebaut, ausser Magnify-WotLK ist geladen (ADR-0007)
    if IsAddOnLoaded("Magnify-WotLK") then
        msg("Magnify-WotLK erkannt: Zoom und Verschieben uebernimmt Magnify, die eigene Mechanik ist aus.")
    else
        TerraZoomZoom.Init(db)
    end

    -- Der Update-Takt laeuft auf einem eigenen, immer sichtbaren Frame
    local driver = CreateFrame("Frame", nil, UIParent)
    driver:SetScript("OnUpdate", onUpdate)
    driver:RegisterEvent("WORLD_MAP_UPDATE")
    driver:SetScript("OnEvent", function() lastSig = nil end)
end

-- Slash-Befehle
SLASH_TERRAZOOM1 = "/tz"
SLASH_TERRAZOOM2 = "/terrazoom"
SlashCmdList["TERRAZOOM"] = function(input)
    if not db then return end
    local cmd, arg = strmatch(input or "", "^(%S*)%s*(%S*)$")
    cmd = strlower(cmd or "")
    local num = tonumber(arg)
    if cmd == "start" and num then
        db.start = num
    elseif cmd == "full" and num then
        db.full = num
    elseif cmd == "dim" and num then
        db.dim = min(max(num, 0), 1)
    elseif cmd == "shade" and num then
        db.shade = min(max(num, 0), 1)
    elseif cmd == "soft" and num then
        db.soft = min(max(num, 0), 2)
    elseif cmd == "zoomstep" and num then
        db.zoomstep = min(max(num, 0.05), 0.5)
    elseif cmd == "maxzoom" and num then
        db.maxzoom = min(max(num, 2), 8)
    elseif cmd == "reveal" then
        db.reveal = not db.reveal
    elseif cmd == "always" then
        db.always = not db.always
    elseif cmd == "dots" then
        db.dots = not db.dots
        refreshDots()
    elseif cmd == "info" or cmd == "skills" then
        TerraZoomGebiet.Command(cmd, arg)
        return
    elseif cmd == "arrows" then
        TerraZoomPfeile.Command(arg)
    elseif cmd == "pois" then
        TerraZoomReise.Command(arg)
        return
    elseif cmd == "debug" then
        local z, mapFile = currentZone()
        msg(format("Karte=%s, Zone gefunden=%s, Zoom=%.2f, Alpha=%.2f, erkundete Overlays=%d, Abdunklung an=%s, Overlay-Texturen=%d/%d, Gelaende-Kacheln=%d/%d, Frame sichtbar=%s",
            tostring(mapFile), tostring(z ~= nil), WorldMapDetailFrame:GetScale() or 0, currentAlpha,
            stats.overlays, tostring(darkOn), #olTex, #haloTex, #baseTex, #expTex, tostring(frameShown)))
        msg(format("Nachbargelaende: an=%s, Basis-Kacheln=%d, erkundete Kacheln=%d", tostring(wantExtension() and true or false), #extBaseTex, #extExpTex))
        return
    else
        msg("Befehle: /tz shade <0-1>, /tz soft <0-2>, /tz dim <0-1>, /tz start <zoom>, /tz full <zoom>, /tz reveal, /tz always, /tz dots, /tz arrows on|off, /tz info on|off, /tz skills on|off|all, /tz pois on|off|fly|dun|boat|portal|inn|known, /tz zoomstep <0.05-0.5>, /tz maxzoom <2-8>, /tz debug")
    end
    lastSig, currentAlpha = nil, -1
    msg(format("Abdunklung %.2f, Weichheit %.2f, Gelaende-Helligkeit Unerkundetes %.2f, Zoom ab %.2f / voll %.2f, nichts abdunkeln: %s, Gelaende immer: %s, QH-Punkte aufhellen: %s, Zoomschritt %.2f, maximaler Zoom %.1f",
        db.shade, db.soft, db.dim, db.start, db.full, db.reveal and "ja" or "nein", db.always and "ja" or "nein",
        db.dots and "ja" or "nein", db.zoomstep, db.maxzoom))
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name == "TerraZoom" then
        self:UnregisterEvent("ADDON_LOADED")
        init()
    end
end)
