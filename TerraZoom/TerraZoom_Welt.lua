-- TerraZoom: Weltansicht hinter dem Zonenrand, Vergleichsmodi (R-16, Test)
--   /tz welt 0  aus: hinter dem Rand nichts
--   /tz welt 1  Kontinentkarte (ein zusammenhaengendes Blizzard-Gemaelde) als Unterlage hinter dem Rand
--   /tz welt 2  Kontinentkarte als Unterlage, Nachbarzonen in voller Aufloesung darueber, Zonenraender weich
--               in die Kontinentkarte ausgeblendet (Farbverlauf ueber die Randstreifen)
--   /tz welt 3  nur die Zonenbilder der Nachbarn (bisheriger Stand, TerraZoom_Nachbarn.lua)
-- Die Lage der Kontinentkarten steht in TerraZoom_Kontinente.lua (tools/gen_kontinente.py).

local W = {}
TerraZoomWelt = W

local D = TerraZoomData
local K = TerraZoomKontinente or {}
local MAPW, MAPH = 1002, 668
local ART = 256
local BIG = 50
local FEATHER = 0.07   -- Breite des weichen Randes, Anteil der Zonenkante

local db
local contF, stripF
local cont, strip = {}, {}
local builtSig
local elapsed = 0

local max, min = max, min

local function tex(pool, i, parent, layer)
    local t = pool[i]
    if not t then
        t = parent:CreateTexture(nil, layer)
        pool[i] = t
    end
    return t
end

local function hideFrom(pool, from)
    for i = from, #pool do pool[i]:Hide() end
end

local function currentKey()
    local zone = GetCurrentMapZone()
    if not zone or zone <= 0 then return nil end
    local mapFile = GetMapInfo()
    return mapFile and strlower(mapFile) or nil
end

local function intersect(a, b)
    local r = { max(a[1], b[1]), max(a[2], b[2]), min(a[3], b[3]), min(a[4], b[4]) }
    if r[3] - r[1] > 0.0003 and r[4] - r[2] > 0.0003 then return r end
end

local BANDS = {
    { -BIG, -BIG, BIG, 0 }, { -BIG, 1, BIG, BIG }, { -BIG, 0, 0, 1 }, { 1, 0, BIG, 1 },
}

-- Zeichnet den Teil r (Bruchteile der eigenen Zone) der Kontinentkarte in den Pool.
-- grad = { achse ("x"/"y"), a0, a1 }: Deckkraft am Anfang/Ende von r (linear) fuer den weichen Rand. Gibt den neuen Zaehler zurueck.
local function drawCont(pool, parent, n, c, r, FW, FH, grad)
    local cw, ch = c[3] - c[1], c[4] - c[2]
    for row = 0, 2 do
        for col = 0, 3 do
            local u0, v0 = col * ART / MAPW, row * ART / MAPH
            local u1, v1 = min((col + 1) * ART / MAPW, 1), min((row + 1) * ART / MAPH, 1)
            if u1 > u0 and v1 > v0 then
                local tile = { c[1] + u0 * cw, c[2] + v0 * ch, c[1] + u1 * cw, c[2] + v1 * ch,
                    tw = (u1 - u0) / (ART / MAPW), th = (v1 - v0) / (ART / MAPH) }
                local ir = intersect(tile, r)
                if ir then
                    n = n + 1
                    local t = tex(pool, n, parent, "BACKGROUND")
                    local kw, kh = tile[3] - tile[1], tile[4] - tile[2]
                    t:SetTexture("Interface\\WorldMap\\" .. c.art .. "\\" .. c.art .. (row * 4 + col + 1))
                    t:SetTexCoord((ir[1] - tile[1]) / kw * tile.tw, (ir[3] - tile[1]) / kw * tile.tw,
                        (ir[2] - tile[2]) / kh * tile.th, (ir[4] - tile[2]) / kh * tile.th)
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", parent, "TOPLEFT", ir[1] * FW, -ir[2] * FH)
                    t:SetWidth((ir[3] - ir[1]) * FW)
                    t:SetHeight((ir[4] - ir[2]) * FH)
                    if grad then
                        local lo, hi = 1, 3
                        if grad[1] == "y" then lo, hi = 2, 4 end
                        local span = r[hi] - r[lo]
                        local f0, f1 = (ir[lo] - r[lo]) / span, (ir[hi] - r[lo]) / span
                        local a0, a1 = grad[2] + (grad[3] - grad[2]) * f0, grad[2] + (grad[3] - grad[2]) * f1
                        if grad[1] == "x" then
                            t:SetGradientAlpha("HORIZONTAL", 1, 1, 1, a0, 1, 1, 1, a1)
                        else
                            t:SetGradientAlpha("VERTICAL", 1, 1, 1, a1, 1, 1, 1, a0)   -- VERTICAL: erste Farbe = unten
                        end
                    else
                        t:SetGradientAlpha("HORIZONTAL", 1, 1, 1, 1, 1, 1, 1, 1)
                    end
                    t:Show()
                end
            end
        end
    end
    return n
end

-- weiche Randstreifen innen an einem Zonenrechteck z (Bruchteile der eigenen Zone)
local function feather(n, c, z, FW, FH)
    local fx, fy = (z[3] - z[1]) * FEATHER, (z[4] - z[2]) * FEATHER
    local parts = {
        { { z[1], z[2], z[3], z[2] + fy }, { "y", 1, 0 } },                          -- oben
        { { z[1], z[4] - fy, z[3], z[4] }, { "y", 0, 1 } },                          -- unten
        { { z[1], z[2] + fy, z[1] + fx, z[4] - fy }, { "x", 1, 0 } },                -- links
        { { z[3] - fx, z[2] + fy, z[3], z[4] - fy }, { "x", 0, 1 } },                -- rechts
    }
    for _, p in ipairs(parts) do
        n = drawCont(strip, stripF, n, c, p[1], FW, FH, p[2])
    end
    return n
end

local function clear()
    if builtSig then
        builtSig = nil
        hideFrom(cont, 1)
        hideFrom(strip, 1)
    end
end

local function update()
    local mode = db.welt
    local key = currentKey()
    local z = key and D.zones[key]
    local k = z and K[z.set]
    if (mode ~= 1 and mode ~= 2) or not k or not TerraZoomZoom.Outside() then
        clear()
        return
    end
    local FW, FH = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local c = { (k.x - z.x) / z.w, (k.y - z.y) / z.h, (k.x + k.w - z.x) / z.w, (k.y + k.h - z.y) / z.h, art = k.art }
    local list = {}
    if mode == 2 then
        local l, t, r, b = TerraZoomZoom.ViewBox()
        local w, h = r - l, b - t
        list = TerraZoomNachbarn.List(key, z, { l - w / 2, t - h / 2, r + w / 2, b + h / 2 })
    end
    local keys = {}
    for i, e in ipairs(list) do keys[i] = e[1] end
    local sig = key .. "|" .. mode .. "|" .. floor(FW) .. "|" .. table.concat(keys, ",")
    if sig == builtSig then return end
    builtSig = sig

    local nc = 0
    for _, b in ipairs(BANDS) do
        local ir = intersect(c, b)
        if ir then nc = drawCont(cont, contF, nc, c, ir, FW, FH) end
    end
    hideFrom(cont, nc + 1)

    local ns = 0
    if mode == 2 then
        ns = feather(ns, c, { 0, 0, 1, 1 }, FW, FH)           -- eigene Zone
        for _, e in ipairs(list) do ns = feather(ns, c, e[3], FW, FH) end
    end
    hideFrom(strip, ns + 1)
    W.stats = { mode = mode, cont = nc, strips = ns, zones = #list }
end

function W.Init(savedVars)
    db = savedVars
    if db.welt == nil then db.welt = 3 end
    contF = CreateFrame("Frame", "TerraZoomWeltFrame", WorldMapDetailFrame)
    contF:SetAllPoints(WorldMapDetailFrame)
    contF:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 1)
    contF:EnableMouse(false)
    stripF = CreateFrame("Frame", nil, WorldMapDetailFrame)
    stripF:SetAllPoints(WorldMapDetailFrame)
    stripF:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 4)
    stripF:EnableMouse(false)
    contF:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.2 then return end
        elapsed = 0
        update()
    end)
end

local MODES = {
    [0] = "aus", [1] = "Kontinentkarte als Unterlage", [2] = "Kontinentkarte + Zonenbilder, weiche Raender",
    [3] = "nur Zonenbilder",
}

-- /tz welt 0|1|2|3
function W.Command(arg)
    local m = tonumber(arg)
    if m and MODES[m] then
        db.welt = m
        builtSig = nil
    end
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffTerraZoom:|r Weltansicht " .. tostring(db.welt) .. " = " .. MODES[db.welt]
        .. "  (0 aus, 1 Kontinentkarte, 2 Kontinent + Zonen weich, 3 nur Zonenbilder)")
end

function W.Debug()
    local s = W.stats
    return s and format("Welt: Modus=%d, Kontinentkacheln=%d, Randstreifen=%d, Nachbarzonen=%d", s.mode, s.cont, s.strips, s.zones)
        or "Welt: nicht aufgebaut"
end
