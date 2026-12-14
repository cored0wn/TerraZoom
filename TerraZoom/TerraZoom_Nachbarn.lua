-- TerraZoom: Nachbarzonen hinter dem Zonenrand (R-16, ADR-0011)
-- Wird die Karte ueber den Zonenrand geschoben, erscheinen die Nachbarzonen mit ihrem Blizzard-Kartenbild
-- (Interface\WorldMap\<Zone>\<Zone>1..12), an ihrer Weltposition (TerraZoomData.zones) angesetzt. Nicht erkundete
-- Nachbarzonen werden abgedunkelt; erkundete Bereiche stammen aus dem Zwischenspeicher db.explored (ADR-0009).
-- Gebaut werden nur Zonen, die den sichtbaren Ausschnitt (plus Rand) schneiden; Texturen werden wiederverwendet.

local N = {}
TerraZoomNachbarn = N

local D = TerraZoomData
local MAPW, MAPH = 1002, 668     -- Koordinatensystem der Blizzard-Karte
local ART = 256                  -- Kantenlaenge einer Kartenkachel (4 x 3 Kacheln je Zone)
local BIG = 50                   -- "unendlich" fuer die Baender um die eigene Zone

local db
local root, artF, darkF, ovF
local art, dark, ovl = {}, {}, {}
local builtSig
local elapsed = 0

local floor, ceil, max, min, mod = floor, ceil, max, min, mod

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

-- vier Baender um die eigene Zone (0..1): dort liegt nur Nachbargelaende
local BANDS = {
    { -BIG, -BIG, BIG, 0 }, { -BIG, 1, BIG, BIG }, { -BIG, 0, 0, 1 }, { 1, 0, BIG, 1 },
}

-- Setzt Textur t auf den Teil r (Bruchteile der eigenen Zone) einer Kachel k (gleiches System); crop = Texturausschnitt der Kachel
local function put(t, path, k, r, FW, FH)
    local kw, kh = k[3] - k[1], k[4] - k[2]
    t:SetTexture(path)
    t:SetTexCoord((r[1] - k[1]) / kw * k.tw, (r[3] - k[1]) / kw * k.tw, (r[2] - k[2]) / kh * k.th, (r[4] - k[2]) / kh * k.th)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", root, "TOPLEFT", r[1] * FW, -r[2] * FH)
    t:SetWidth((r[3] - r[1]) * FW)
    t:SetHeight((r[4] - r[2]) * FH)
    t:Show()
end

local function intersect(a, b)
    local r = { max(a[1], b[1]), max(a[2], b[2]), min(a[3], b[3]), min(a[4], b[4]) }
    if r[3] - r[1] > 0.0003 and r[4] - r[2] > 0.0003 then return r end
end

-- Zeichnet ein erkundetes Overlay der Nachbarzone (in 256er-Stuecken); gibt den neuen Zaehler zurueck
local function drawOverlay(n, o, nx, ny, nw, nh, FW, FH)
    local name, w, h, ox, oy = o[1], o[2], o[3], o[4], o[5]
    local cols, rows = ceil(w / ART), ceil(h / ART)
    for j = 1, rows do
        local ph, fh = ART, ART
        if j == rows then
            ph = mod(h, ART)
            if ph == 0 then ph = ART end
            fh = 16
            while fh < ph do fh = fh * 2 end
        end
        for k = 1, cols do
            local pw, fw = ART, ART
            if k == cols then
                pw = mod(w, ART)
                if pw == 0 then pw = ART end
                fw = 16
                while fw < pw do fw = fw * 2 end
            end
            n = n + 1
            local t = tex(ovl, n, ovF, "ARTWORK")
            local px, py = ox + ART * (k - 1), oy + ART * (j - 1)
            t:SetTexture(name .. ((j - 1) * cols + k))
            t:SetTexCoord(0, pw / fw, 0, ph / fh)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", root, "TOPLEFT", (nx + px / MAPW * nw) * FW, -(ny + py / MAPH * nh) * FH)
            t:SetWidth(pw / MAPW * nw * FW)
            t:SetHeight(ph / MAPH * nh * FH)
            t:Show()
        end
    end
    return n
end

-- Nachbarzonen, die das Rechteck box (Bruchteile der eigenen Zone) schneiden
local function neighbors(key, z, box)
    local out = {}
    for k, n in pairs(D.zones) do
        -- Stadtkarten (eigene Gemaelde mit Rahmen) passen nicht ins Gelaende: dort bleibt das Bild der umgebenden Zone
        if k ~= key and n.set == z.set and not n.cit then
            local r = { (n.x - z.x) / z.w, (n.y - z.y) / z.h, (n.x + n.w - z.x) / z.w, (n.y + n.h - z.y) / z.h }
            if intersect(r, box) then out[#out + 1] = { k, n, r } end
        end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

local function build(list)
    local FW, FH = WorldMapDetailFrame:GetWidth(), WorldMapDetailFrame:GetHeight()
    local cache = db.explored[(GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")] or {}
    local na, nd, no = 0, 0, 0
    for _, e in ipairs(list) do
        local k, n, r = e[1], e[2], e[3]
        local nx, ny, nw, nh = r[1], r[2], r[3] - r[1], r[4] - r[2]
        -- Kartenbild: 4 x 3 Kacheln; die rechte Spalte und die untere Zeile ragen ueber die Karte hinaus (1002 x 668)
        for row = 0, 2 do
            for col = 0, 3 do
                local u0, v0 = col * ART / MAPW, row * ART / MAPH
                local u1, v1 = min((col + 1) * ART / MAPW, 1), min((row + 1) * ART / MAPH, 1)
                if u1 > u0 and v1 > v0 then
                    local tile = { nx + u0 * nw, ny + v0 * nh, nx + u1 * nw, ny + v1 * nh,
                        tw = (u1 - u0) / (ART / MAPW), th = (v1 - v0) / (ART / MAPH) }
                    for _, b in ipairs(BANDS) do
                        local ir = intersect(tile, b)
                        if ir then
                            na = na + 1
                            put(tex(art, na, artF, "BACKGROUND"), "Interface\\WorldMap\\" .. k .. "\\" .. k .. (row * 4 + col + 1),
                                tile, ir, FW, FH)
                        end
                    end
                end
            end
        end
        -- nicht erkundete Zonen abdunkeln, erkundete Bereiche (Zwischenspeicher) wieder aufdecken; Staedte sind erkundet
        if not (n.cit or db.reveal) then
            for _, b in ipairs(BANDS) do
                local ir = intersect(r, b)
                if ir then
                    nd = nd + 1
                    local t = tex(dark, nd, darkF, "BACKGROUND")
                    t:SetTexture(0, 0, 0, 1)
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT", root, "TOPLEFT", ir[1] * FW, -ir[2] * FH)
                    t:SetWidth((ir[3] - ir[1]) * FW)
                    t:SetHeight((ir[4] - ir[2]) * FH)
                    t:Show()
                end
            end
            for _, o in ipairs(cache[k] or {}) do
                no = drawOverlay(no, o, nx, ny, nw, nh, FW, FH)
            end
        end
    end
    hideFrom(art, na + 1)
    hideFrom(dark, nd + 1)
    hideFrom(ovl, no + 1)
    darkF:SetAlpha(db.shade)
    N.stats = { zones = #list, art = na, dark = nd, overlays = no }
end

local function clear()
    if builtSig then
        builtSig = nil
        hideFrom(art, 1)
        hideFrom(dark, 1)
        hideFrom(ovl, 1)
    end
end

local function update()
    local key = currentKey()
    local z = key and D.zones[key]
    if not z or TerraZoomZoom.CityMap() or not TerraZoomZoom.Outside() or TerraZoomWelt.Active() then
        clear()
        return
    end
    local l, t, r, b = TerraZoomZoom.ViewBox()
    local w, h = r - l, b - t
    -- sichtbarer Ausschnitt plus ein halber Ausschnitt Rand
    local list = neighbors(key, z, { l - w / 2, t - h / 2, r + w / 2, b + h / 2 })
    local keys = {}
    for i, e in ipairs(list) do keys[i] = e[1] end
    local sig = key .. "|" .. table.concat(keys, ",") .. "|" .. tostring(db.reveal) .. "|" .. db.shade
        .. "|" .. floor(WorldMapDetailFrame:GetWidth())
    if sig ~= builtSig then
        builtSig = sig
        build(list)
    end
end

function N.Init(savedVars)
    db = savedVars
    root = CreateFrame("Frame", "TerraZoomNachbarnFrame", WorldMapDetailFrame)
    root:SetAllPoints(WorldMapDetailFrame)
    root:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 1)
    root:EnableMouse(false)
    artF = CreateFrame("Frame", nil, root)
    artF:SetAllPoints(root)
    artF:SetFrameLevel(root:GetFrameLevel() + 1)
    artF:EnableMouse(false)
    darkF = CreateFrame("Frame", nil, root)
    darkF:SetAllPoints(root)
    darkF:SetFrameLevel(root:GetFrameLevel() + 2)
    darkF:EnableMouse(false)
    ovF = CreateFrame("Frame", nil, root)
    ovF:SetAllPoints(root)
    ovF:SetFrameLevel(root:GetFrameLevel() + 3)
    ovF:EnableMouse(false)
    root:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.2 then return end
        elapsed = 0
        update()
    end)
end

function N.Debug()
    local s = N.stats
    return s and format("Nachbarn: Zonen=%d, Kartenkacheln=%d, Abdunklung=%d, erkundete Stuecke=%d", s.zones, s.art, s.dark, s.overlays)
        or "Nachbarn: nicht aufgebaut"
end
