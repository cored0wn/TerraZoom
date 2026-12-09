-- TerraZoom: durchgehende Weltkarte (R-22, ADR-0012, ADR-0013)
-- Liegt das Datenaddon TerraZoom_Weltkarte vor (lokal erzeugt mit tools/worldbake/), ersetzt es auf den enthaltenen
-- Zonen Zonenbild, Nachbarzonen, Gelaende und Abdunklung. Alles liegt auf EINEM Frame, die Reihenfolge ergibt sich
-- nur aus den Zeichenebenen: Weltkarte (BACKGROUND), Minimap-Gelaende (BORDER), Abdunklung (ARTWORK).
-- Gerechnet wird in Pixeln der Weltkarte; die Minimap-Daten haben denselben Massstab.

local W = {}
TerraZoomWelt = W

local PATH = "Interface\\AddOns\\TerraZoom_Weltkarte\\"
local TERRAIN_TILE = 256 * 0.416767770014   -- Kantenlaenge einer Minimap-Kachel (wie in TerraZoom.lua)
local BLOCK = 8                             -- Abdunklung wird in Bloecken von 8 Rasterzellen nachgebaut
local STRIDE = 4096                         -- Schluessel eines Rasterpunkts: zeile * STRIDE + spalte

local db, data, D
local zoneOf                                -- Zonenschluessel -> Lage auf der Weltkarte (mit z.cont = Kontinent)
local root
local map = { layer = "BACKGROUND", n = 0 }
local terr = { layer = "BORDER", n = 0 }
local dark = { layer = "ARTWORK", n = 0 }
local lights = {}                           -- je Kontinent: Rasterpunkt -> 0 (hell) oder 1 (halb); fehlt = dunkel
local mapSig, terrSig, darkSig
local terrain = 0                           -- Einblendung des Minimap-Gelaendes (0..1)
local elapsed = 0

local pairs, ipairs, strlower, strmatch, floor, ceil, max, min = pairs, ipairs, strlower, strmatch, floor, ceil, max, min

local function currentKey()
    local zone = GetCurrentMapZone()
    if not zone or zone <= 0 then return nil end
    local mapFile = GetMapInfo()
    return mapFile and strlower(mapFile) or nil
end

-- true, wenn fuer die angezeigte Karte die durchgehende Weltkarte gezeichnet wird
function W.Active()
    if not (root and db.welt) then return false end
    local key = currentKey()
    return key ~= nil and zoneOf[key] ~= nil
end

-- Rand der Weltkarte als Bruchteile der angezeigten Zone (links, oben, rechts, unten); nil, wenn nicht aktiv
function W.Bounds()
    if not W.Active() then return nil end
    local z = zoneOf[currentKey()]
    return -z.x / z.w, -z.y / z.h, (z.cont.width - z.x) / z.w, (z.cont.height - z.y) / z.h
end

-- der Erkundungsstand hat sich geaendert
function W.Dirty()
    lights, darkSig = {}, nil
end

local function take(pool)
    pool.n = pool.n + 1
    local t = pool[pool.n]
    if not t then
        t = root:CreateTexture(nil, pool.layer)
        pool[pool.n] = t
    end
    return t
end

local function finish(pool)
    for i = pool.n + 1, #pool do pool[i]:Hide() end
end

-- Setzt t auf das Rechteck (Pixel der Weltkarte), umgerechnet in die angezeigte Zone
local function put(t, view, x, y, w, h)
    local z = view.zone
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", root, "TOPLEFT", (x - z.x) / z.w * view.fw, -(y - z.y) / z.h * view.fh)
    t:SetWidth(w / z.w * view.fw)
    t:SetHeight(h / z.h * view.fh)
    t:Show()
end

-- Deckkraft der Abdunklung: auf der Karte shade, auf dem Gelaende entsprechend dim
local function darkness()
    return db.shade * (1 - terrain) + (1 - db.dim) * terrain
end

local function applyAlphas()
    for i = 1, terr.n do terr[i]:SetAlpha(terrain) end
    local a = darkness()
    for i = 1, dark.n do dark[i]:SetAlpha(a) end
end

-- vom Kern bei jeder Aenderung der Gelaende-Einblendung aufgerufen
function W.SetTerrain(a)
    terrain = a
    if root then applyAlphas() end
end

local function buildMap(view, cont, i0, i1, j0, j1)
    map.n = 0
    for j = j0, j1 do
        for i = i0, i1 do
            local t = take(map)
            t:SetTexture(PATH .. cont.prefix .. "_" .. i .. "_" .. j)
            put(t, view, i * data.tile, j * data.tile, data.tile, data.tile)
        end
    end
    finish(map)
end

local function buildTerrain(view, ts, dx, dy, i0, i1, j0, j1)
    terr.n = 0
    if ts then
        local size = TERRAIN_TILE * ts.sc
        for tx = i0, i1 do
            for ty = j0, j1 do
                local hash = ts.t[tx * 100 + ty + ts.off]
                if hash then
                    local t = take(terr)
                    t:SetTexture("Textures\\Minimap\\" .. hash)
                    t:SetAlpha(terrain)
                    put(t, view, ts.bx + tx * size + dx, ts.by + ty * size + dy, size, size)
                end
            end
        end
    end
    finish(terr)
end

local function mark(shape, light, value)
    for i = 1, #shape, 3 do
        local base = shape[i] * STRIDE
        for gx = shape[i + 1], shape[i + 2] do
            local k = base + gx
            if not light[k] or value < light[k] then light[k] = value end
        end
    end
end

-- Erkundetes aller Zonen des Kontinents (db.explored, ADR-0009) und seine Hauptstaedte ins Raster eintragen
local function buildLight(cont)
    local light = {}
    lights[cont] = light
    for _, city in ipairs(cont.cities) do
        mark(city[1], light, 0)
        mark(city[2], light, 1)
    end
    local cache = db.explored[(GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")] or {}
    for key, list in pairs(cache) do
        if zoneOf[key] and zoneOf[key].cont == cont then
            for _, o in ipairs(list) do
                local piece = strmatch(o[1], "([^\\]+)$")
                local p = piece and data.pieces[key .. "/" .. strlower(piece)]
                if p then
                    mark(p[1], light, 0)
                    mark(p[2], light, 1)
                end
            end
        end
    end
    return light
end

local function solid(view, g0, g1, row0, row1)
    local t = take(dark)
    t:SetTexture(0, 0, 0, 1)
    t:SetTexCoord(0, 1, 0, 1)
    local c = data.cell
    put(t, view, g0 * c, row0 * c, (g1 - g0) * c, (row1 - row0) * c)
end

-- Rasterzellen [i0, i1) x [j0, j1): ganz dunkle Flaechen zu Rechtecken zusammenfassen, Raender als Muster
local function buildDark(view, cont, i0, i1, j0, j1)
    dark.n = 0
    if not db.reveal then
        local light = lights[cont] or buildLight(cont)
        local c = data.cell
        local open = {}   -- noch wachsende dunkle Rechtecke: Schluessel aus Spaltenbereich -> Startzeile
        for j = j0, j1 do
            local rows = {}
            if j < j1 then
                local top, bottom = j * STRIDE, (j + 1) * STRIDE
                local start
                for i = i0, i1 do
                    local code = 0
                    if i < i1 then
                        code = (light[top + i] or 2) + 3 * (light[top + i + 1] or 2)
                            + 9 * (light[bottom + i] or 2) + 27 * (light[bottom + i + 1] or 2)
                    end
                    if code == 80 then
                        start = start or i
                    else
                        if start then
                            rows[start * STRIDE + i] = true
                            start = nil
                        end
                        if code > 0 then
                            local t = take(dark)
                            t:SetTexture(PATH .. "schatten")
                            local u, v = (code % 9) * 32, floor(code / 9) * 32
                            t:SetTexCoord((u + 0.5) / 512, (u + 31.5) / 512, (v + 0.5) / 512, (v + 31.5) / 512)
                            put(t, view, i * c, j * c, c, c)
                        end
                    end
                end
            end
            for span, row in pairs(open) do
                if not rows[span] then
                    solid(view, floor(span / STRIDE), span % STRIDE, row, j)
                    open[span] = nil
                end
            end
            for span in pairs(rows) do
                if not open[span] then open[span] = j end
            end
        end
    end
    finish(dark)
    applyAlphas()
end

local function clear()
    if mapSig then
        mapSig, terrSig, darkSig = nil, nil, nil
        root:Hide()
    end
end

local function keepLevel()
    local want = TerraZoomFrame:GetFrameLevel()
    if root:GetFrameLevel() ~= want then root:SetFrameLevel(want) end
end

local function update()
    keepLevel()
    if not W.Active() then
        clear()
        return
    end
    local key = currentKey()
    local z = zoneOf[key]
    local cont = z.cont
    local view = { zone = z, fw = WorldMapDetailFrame:GetWidth(), fh = WorldMapDetailFrame:GetHeight() }
    local base = key .. "|" .. floor(view.fw)

    -- sichtbarer Ausschnitt plus Rand, in Pixeln der Weltkarte
    local l, t, r, b = TerraZoomZoom.ViewBox()
    local mx, my = (r - l) / 4, (b - t) / 4
    local x0, x1 = max(0, z.x + (l - mx) * z.w), min(cont.width, z.x + (r + mx) * z.w)
    local y0, y1 = max(0, z.y + (t - my) * z.h), min(cont.height, z.y + (b + my) * z.h)

    local i0, i1 = floor(x0 / data.tile), min(cont.cols - 1, floor(x1 / data.tile))
    local j0, j1 = floor(y0 / data.tile), min(cont.rows - 1, floor(y1 / data.tile))
    local sig = base .. "|" .. i0 .. "," .. i1 .. "," .. j0 .. "," .. j1
    if sig ~= mapSig then
        mapSig = sig
        buildMap(view, cont, i0, i1, j0, j1)
    end

    -- Gelaende nur, wenn es eingeblendet ist
    local zone = D.zones[key]
    local ts = terrain > 0 and zone and D.tilesets[zone.set] or nil
    if ts then
        local size = TERRAIN_TILE * ts.sc
        local dx, dy = z.x - zone.x, z.y - zone.y   -- Versatz zwischen Minimap-Daten und Weltkarte
        local a0, a1 = floor((x0 - dx - ts.bx) / size), floor((x1 - dx - ts.bx) / size)
        local c0, c1 = floor((y0 - dy - ts.by) / size), floor((y1 - dy - ts.by) / size)
        sig = base .. "|" .. a0 .. "," .. a1 .. "," .. c0 .. "," .. c1
        if sig ~= terrSig then
            terrSig = sig
            buildTerrain(view, ts, dx, dy, a0, a1, c0, c1)
        end
    elseif terrSig then
        terrSig = nil
        buildTerrain(view)
    end

    local block = data.cell * BLOCK
    local g0, g1 = floor(x0 / block) * BLOCK, ceil(x1 / block) * BLOCK
    local h0, h1 = floor(y0 / block) * BLOCK, ceil(y1 / block) * BLOCK
    sig = table.concat({ base, g0, g1, h0, h1, tostring(db.reveal), db.shade, db.dim }, "|")
    if sig ~= darkSig then
        darkSig = sig
        buildDark(view, cont, g0, g1, h0, h1)
    end
    root:Show()
end

-- nur zusammen mit dem eingebauten Zoom aufrufen: dessen Kartenrahmen schneidet alles ausserhalb ab
function W.Init(savedVars)
    db = savedVars
    data = TerraZoomWeltData
    D = TerraZoomData
    if not (data and data.version == 3) then
        data = nil
        return
    end
    zoneOf = {}
    for _, cont in pairs(data.continents) do
        for key, z in pairs(cont.zones) do
            z.cont = cont
            zoneOf[key] = z
        end
    end
    root = CreateFrame("Frame", "TerraZoomWeltFrame", TerraZoomFrame)
    root:SetAllPoints(WorldMapDetailFrame)
    root:EnableMouse(false)
    root:Hide()
    keepLevel()

    -- eigener Takt, damit der Frame auch aus dem ausgeblendeten Zustand wieder erscheint
    local driver = CreateFrame("Frame", nil, WorldMapDetailFrame)
    driver:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        update()
    end)
end

function W.Debug()
    if not data then return "Weltkarte: kein passendes Datenaddon TerraZoom_Weltkarte geladen" end
    return format("Weltkarte: an=%s, aktiv=%s, Texturen: Karte=%d, Gelaende=%d, Abdunklung=%d",
        tostring(db.welt), tostring(W.Active()), map.n, terr.n, dark.n)
end
