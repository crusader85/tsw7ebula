-- EBuLa fuer mehrere Fahrzeuge (BR 412 ICE 4, BR 101, ICE 1 BR 401, S-Bahn BR 430/431, BR 442 Talent 2, BR 143, BR 146.2, BR 440, BR 423/425, Vectron, Doppelstock-Steuerwagen) in Train Sim World 7
-- Inoffizielle Mod, KEIN Original der DB-EBuLa: sie nutzt nur die Daten, die das Spiel liefert.
-- Bedienung: startet automatisch. Strg+F5 = EBuLa manuell neu aufbauen.
--            Taste "i" auf der EBuLa (oder Strg+Alt+S) = Signalzeile ein/aus.
-- Debug-Tasten (Dumps, Sonde) nur mit DEBUG = true.
EBULA_VERSION = "1.0.5"
local DEBUG = false

local RADIUS_CM = 600
local KEYWORDS  = { "screen", "display", "mfd", "ebula", "monitor", "lcd",
                    "dmi", "tft", "glass", "emissive", "panel", "desk" }

local lines = {}

local function log(s)
    print("[EBuLa] " .. s .. "\n")
    lines[#lines + 1] = s
end

local function flush(file)
    local f = io.open(file, "w")
    if f then
        f:write(table.concat(lines, "\n"))
        f:close()
        print("[EBuLa] geschrieben: " .. file .. "\n")
    end
end

local function safe(fn, default)
    local ok, res = pcall(fn)
    if ok and res ~= nil then return res end
    return default
end

local function isInteresting(s)
    local l = string.lower(s or "")
    for _, k in ipairs(KEYWORDS) do
        if string.find(l, k, 1, true) then return true end
    end
    return false
end

local function dist(a, b)
    local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local cachedPc
local function getCameraLocation()
    if not (cachedPc and cachedPc:IsValid()) then cachedPc = FindFirstOf("PlayerController") end
    local pc = cachedPc
    if not pc or not pc:IsValid() then return nil end
    local cam = pc.PlayerCameraManager
    if not cam or not cam:IsValid() then return nil end
    return cam:GetCameraLocation()
end

---------------------------------------------------------------------------
-- Strg+F8: Display-Dump
---------------------------------------------------------------------------
local function dumpMaterial(prefix, mat)
    if not mat or not mat:IsValid() then
        log(prefix .. "<kein Material>")
        return
    end
    local name = mat:GetFullName()
    log(prefix .. name .. (isInteresting(name) and "   <<<" or ""))
    local tps = safe(function() return mat.TextureParameterValues end, nil)
    if tps then
        safe(function()
            tps:ForEach(function(_, e)
                local v = e:get()
                local pname = safe(function() return v.ParameterInfo.Name:ToString() end, "?")
                local tex = v.ParameterValue
                local tname = (tex and tex:IsValid()) and tex:GetFullName() or "nil"
                log(prefix .. "    TexParam '" .. pname .. "' = " .. tname)
            end)
            return true
        end)
    end
end

local function dumpComponent(comp, camLoc, className)
    local loc = safe(function() return comp:K2_GetComponentLocation() end, nil)
    if not loc then return false end
    local d = dist(loc, camLoc)
    if d > RADIUS_CM then return false end

    local fullName = comp:GetFullName()
    local owner = safe(function() return comp:GetOwner():GetFullName() end, "?")
    local mesh = safe(function()
        local m = comp.StaticMesh or comp.SkeletalMesh
        return (m and m:IsValid()) and m:GetFullName() or "-"
    end, "-")

    local flag = (isInteresting(fullName) or isInteresting(mesh)) and "   <<<" or ""
    log(string.format("[%s] %.0f cm  %s%s", className, d, fullName, flag))
    log("    Owner: " .. owner)
    log("    Mesh:  " .. mesh)

    if className == "WidgetComponent" then
        local w = safe(function() return comp:GetUserWidgetObject() end, nil)
        log("    Widget: " .. ((w and w:IsValid()) and w:GetFullName() or "nil"))
        local ds = safe(function() return comp.DrawSize end, nil)
        if ds then log(string.format("    DrawSize: %d x %d", ds.X, ds.Y)) end
    end

    local n = safe(function() return comp:GetNumMaterials() end, 0)
    for i = 0, n - 1 do
        dumpMaterial("    Mat[" .. i .. "] ", safe(function() return comp:GetMaterial(i) end, nil))
    end
    return true
end

local function runDump()
    lines = {}
    local camLoc = getCameraLocation()
    if not camLoc then
        log("Keine Kamera gefunden - bitte im Fuehrerstand ausfuehren.")
        return
    end
    log(string.format("=== EBuLa Display-Dump  %s  Kamera @ %.0f / %.0f / %.0f ===",
        os.date("%Y-%m-%d %H:%M:%S"), camLoc.X, camLoc.Y, camLoc.Z))

    local total = 0
    for _, cls in ipairs({ "WidgetComponent", "StaticMeshComponent", "SkeletalMeshComponent" }) do
        local comps = FindAllOf(cls)
        if comps then
            for _, c in ipairs(comps) do
                if c:IsValid() and safe(function() return dumpComponent(c, camLoc, cls) end, false) then
                    total = total + 1
                end
            end
        end
    end
    log("=== " .. total .. " Komponenten im Umkreis von " .. RADIUS_CM .. " cm ===")
    flush("ebula_dump.txt")
end

---------------------------------------------------------------------------
-- EbuLa-Display finden (naechstes WidgetComponent mit "ebula" im Namen)
---------------------------------------------------------------------------
local function findEbulaComponent()
    local comps = FindAllOf("WidgetComponent")
    if not comps then return nil end
    local camLoc = getCameraLocation()
    local best, bestD = nil, nil
    for _, c in ipairs(comps) do
        if c:IsValid() then
            local ln = string.lower(c:GetFullName())
            local d = camLoc and safe(function() return dist(c:K2_GetComponentLocation(), camLoc) end, 1e9) or 0
            -- auf 400 cm begrenzen, damit nicht der hintere Fuehrerstand erwischt wird (Idee: Heinz Kossok)
            if d <= 400 then
                local isE = string.find(ln, "ebula", 1, true)
                    or (string.find(ln, "br101", 1, true) and (string.find(ln, "f_display_r", 1, true) or string.find(ln, "b_display_r", 1, true)))   -- BR 101: je Fuehrerstand (F_ vorn, B_ hinten)
                    or (string.find(ln, "766pbzfa", 1, true) and string.find(ln, ".screen3", 1, true))   -- Doppelstock-Steuerwagen: EBuLa ist Screen3
                    or (string.find(ln, "br146", 1, true) and (string.find(ln, ".f_display_3", 1, true) or string.find(ln, ".b_display_3", 1, true)))   -- BR 146.2: EBuLa auf Display 3 (vorn F_, hinten B_)
                    or string.find(ln, "screen_baseline3_f", 1, true)   -- Heinz: Vectron / BR 423,425 (ungeprueft)
                    or string.find(ln, "dra_display_f_3", 1, true)      -- Heinz (ungeprueft)
                    or string.find(ln, "display_3_f", 1, true)          -- Heinz (ungeprueft)
                if isE then
                    if not best or d < bestD then best, bestD = c, d end
                end
            end
        end
    end
    return best, bestD
end

---------------------------------------------------------------------------
-- Strg+F9: Widget-Baum dumpen
---------------------------------------------------------------------------
local function className(obj)
    return safe(function() return obj:GetClass():GetFName():ToString() end, "?")
end

local function widgetInfo(w)
    local cls  = className(w)
    local name = safe(function() return w:GetFName():ToString() end, "?")
    local vis  = safe(function() return tostring(w:GetVisibility()) end, "?")
    local extra = ""
    if cls == "TextBlock" then
        extra = "  text='" .. safe(function() return w:GetText():ToString() end, "?") .. "'"
    end
    return cls .. "  '" .. name .. "'  vis=" .. vis .. extra
end

local function dumpProperties(obj, indent)
    local cls = safe(function() return obj:GetClass() end, nil)
    if not cls then return end
    safe(function()
        cls:ForEachProperty(function(prop)
            local pn = safe(function() return prop:GetFName():ToString() end, "?")
            local pc = safe(function() return prop:GetClass():GetFName():ToString() end, "?")
            log(indent .. "prop " .. pn .. " : " .. pc)
        end)
        return true
    end)
end

local visited = {}

local function dumpWidget(w, depth, maxDepth)
    if not w or not w:IsValid() or depth > maxDepth then return end
    local key = w:GetFullName()
    if visited[key] then return end
    visited[key] = true

    local indent = string.rep("  ", depth)
    log(indent .. widgetInfo(w))

    -- UserWidget: in den eigenen WidgetTree absteigen
    local tree = safe(function() return w.WidgetTree end, nil)
    if tree and tree:IsValid() then
        dumpProperties(w, indent .. "    ")
        local root = safe(function() return tree.RootWidget end, nil)
        if root and root:IsValid() then dumpWidget(root, depth + 1, maxDepth) end
    end

    -- PanelWidget: Kinder
    local n = safe(function() return w:GetChildrenCount() end, 0)
    for i = 0, n - 1 do
        dumpWidget(safe(function() return w:GetChildAt(i) end, nil), depth + 1, maxDepth)
    end
end

local function runWidgetDump()
    lines = {}
    visited = {}
    local comp, d = findEbulaComponent()
    if not comp then
        log("Kein EbuLa-Display gefunden - bitte im Fuehrerstand ausfuehren.")
        flush("ebula_widgets.txt")
        return
    end
    log(string.format("=== EbuLa Widget-Dump  %s  (%.0f cm) ===", os.date("%Y-%m-%d %H:%M:%S"), d or -1))
    log("Komponente: " .. comp:GetFullName())
    log("Sichtbar: " .. tostring(safe(function() return comp:IsVisible() end, "?")))
    log("Komponenten-Properties:")
    dumpProperties(comp, "    ")

    local uw = safe(function() return comp:GetUserWidgetObject() end, nil)
    if not uw or not uw:IsValid() then
        log("Kein UserWidget am EbuLa-Display.")
    else
        log("Widget-Baum:")
        dumpWidget(uw, 1, 12)
    end
    flush("ebula_widgets.txt")
end

---------------------------------------------------------------------------
-- Strg+F7: Testtext auf das EbuLa-Display
---------------------------------------------------------------------------
local function isPanel(w)
    return safe(function() return w:GetChildrenCount() end, nil) ~= nil
end

local function findPanel(w, depth)
    if not w or not w:IsValid() or depth > 12 then return nil, nil end
    local tree = safe(function() return w.WidgetTree end, nil)
    if tree and tree:IsValid() then
        local root = safe(function() return tree.RootWidget end, nil)
        if root and root:IsValid() then
            if isPanel(root) then return root, tree end
            local p, t = findPanel(root, depth + 1)
            if p then return p, t end
        end
    end
    local n = safe(function() return w:GetChildrenCount() end, 0)
    for i = 0, n - 1 do
        local p, t = findPanel(safe(function() return w:GetChildAt(i) end, nil), depth + 1)
        if p then return p, t end
    end
    return nil, nil
end

local testText = nil

local function makeText(outer, name, msg, r, g, b)
    local tbClass = StaticFindObject("/Script/UMG.TextBlock")
    local tb = StaticConstructObject(tbClass, outer, FName(name))
    tb:SetText(FText(msg))
    safe(function()
        tb:SetColorAndOpacity({ SpecifiedColor = { R = r, G = g, B = b, A = 1.0 }, ColorUseRule = 0 })
        return true
    end)
    return tb
end

local function getEbulaPage(uw)
    local ns = safe(function() return uw.MainPage_NamedSlot end, nil)
    if ns and ns:IsValid() then
        return safe(function() return ns:GetChildAt(0) end, nil)
    end
    -- BR 101: Seitenumschalter "WidgetPages", Seite WBP_SFS_DB_BR101_DD_Ebula
    local wp = safe(function() return uw.WidgetPages end, nil)
    if wp and wp:IsValid() then
        return safe(function() return wp:GetChildAt(0) end, nil)
    end
    -- ICE 1 (BR 401): PageSwitcher des PageContainerBase, Seite KWG_DB_ICE1_Ebula
    local ps = safe(function() return uw.PageSwitcher end, nil)
    if ps and ps:IsValid() then
        return safe(function() return ps:GetChildAt(0) end, nil)
    end
    -- Talent 2 (BR 442): das UserWidget ist selbst die Seite (WBP_Talent2_ESF mit Date_text/Time_Text)
    local dt = safe(function() return uw.Date_text end, nil)
    if dt and dt:IsValid() then return uw end
    return nil
end

-- Jeden leeren Slot (A3, B1, B2) mit seinem Namen beschriften.
local function runSlotLabels()
    local comp = findEbulaComponent()
    if not comp then print("[EBuLa] Kein EbuLa-Display gefunden.\n") return end
    local uw = safe(function() return comp:GetUserWidgetObject() end, nil)
    if not uw or not uw:IsValid() then print("[EBuLa] Kein UserWidget.\n") return end

    -- alten Testtext entfernen
    if testText and testText:IsValid() then
        safe(function() testText:RemoveFromParent() return true end)
        testText = nil
    end

    local page = getEbulaPage(uw)
    if not page or not page:IsValid() then print("[EBuLa] EbuLa-Seite nicht gefunden.\n") return end
    local tree = safe(function() return page.WidgetTree end, page)

    for _, sname in ipairs({ "Slot_A3", "Slot_B1", "Slot_B2" }) do
        local slotW = safe(function() return page[sname] end, nil)
        if slotW and slotW:IsValid() then
            local tb = makeText(tree, "EBuLaLabel_" .. sname, sname .. " " .. os.date("%H:%M:%S"), 0.0, 0.0, 0.0)
            local ok, err = pcall(function() slotW:SetContent(tb) end)
            print("[EBuLa] " .. sname .. (ok and " beschriftet" or (" FEHLER: " .. tostring(err))) .. "\n")
        else
            print("[EBuLa] " .. sname .. " nicht gefunden\n")
        end
    end
    safe(function() comp:RequestRedraw() return true end)
end

---------------------------------------------------------------------------
-- Strg+F6: Layout-Daten (Linien, Slots) dumpen -> ebula_layout.txt
---------------------------------------------------------------------------
local function fmt(x)
    local t = type(x)
    if t == "number" then return string.format("%.1f", x) end
    if t == "boolean" or t == "string" then return tostring(x) end
    if t == "nil" then return "nil" end
    local s = safe(function() return x:ToString() end, nil)
    if type(s) == "string" then return s end
    local X = safe(function() return x.X end, nil)
    if type(X) == "number" then
        return string.format("(%.1f,%.1f)", X, safe(function() return x.Y end, 0))
    end
    local L = safe(function() return x.Left end, nil)
    if type(L) == "number" then
        return string.format("[L%.1f T%.1f R%.1f B%.1f]", L,
            safe(function() return x.Top end, 0), safe(function() return x.Right end, 0),
            safe(function() return x.Bottom end, 0))
    end
    local full = safe(function() return x:GetFullName() end, nil)
    if full then return full end
    return tostring(x)
end

local function findProp(obj, propName)
    local found = nil
    safe(function()
        obj:GetClass():ForEachProperty(function(p)
            if p:GetFName():ToString() == propName then found = p end
        end)
        return true
    end)
    return found
end

local function structFields(structProp)
    local fields = {}
    local st = safe(function() return structProp:GetStruct() end, nil)
    if st then
        safe(function()
            st:ForEachProperty(function(f) fields[#fields + 1] = f:GetFName():ToString() end)
            return true
        end)
    end
    return fields
end

local function dumpField(obj, propName, indent)
    local prop = findProp(obj, propName)
    if not prop then log(indent .. propName .. ": nicht gefunden") return end
    local pclass = safe(function() return prop:GetClass():GetFName():ToString() end, "?")
    local val = safe(function() return obj[propName] end, nil)

    if pclass == "ArrayProperty" then
        local inner = safe(function() return prop:GetInner() end, nil)
        local fields = inner and structFields(inner) or {}
        local n = safe(function() return val:GetArrayNum() end, "?")
        log(indent .. propName .. " (" .. tostring(n) .. " Eintraege, Felder: " .. table.concat(fields, ",") .. ")")
        safe(function()
            val:ForEach(function(i, e)
                local v = e:get()
                if #fields > 0 then
                    local parts = {}
                    for _, fn in ipairs(fields) do
                        parts[#parts + 1] = fn .. "=" .. fmt(safe(function() return v[fn] end, nil))
                    end
                    log(indent .. "  [" .. i .. "] " .. table.concat(parts, "  "))
                else
                    log(indent .. "  [" .. i .. "] " .. fmt(v))
                end
            end)
            return true
        end)
    elseif pclass == "StructProperty" then
        local fields = structFields(prop)
        local parts = {}
        for _, fn in ipairs(fields) do
            parts[#parts + 1] = fn .. "=" .. fmt(safe(function() return val[fn] end, nil))
        end
        log(indent .. propName .. ": " .. table.concat(parts, "  "))
    else
        log(indent .. propName .. " = " .. fmt(val))
    end
end

local function dumpSlotLayout(w, indent)
    local slot = safe(function() return w.Slot end, nil)
    if not slot or not slot:IsValid() then return end
    log(indent .. "Slot " .. className(slot) ..
        "  Padding=" .. fmt(safe(function() return slot.Padding end, nil)) ..
        "  HAlign=" .. fmt(safe(function() return slot.HorizontalAlignment end, nil)) ..
        "  VAlign=" .. fmt(safe(function() return slot.VerticalAlignment end, nil)))
end

local function runLayoutDump()
    lines = {}
    local comp = findEbulaComponent()
    if not comp then log("Kein EbuLa-Display gefunden.") flush("ebula_layout.txt") return end
    local uw = safe(function() return comp:GetUserWidgetObject() end, nil)
    local page = uw and getEbulaPage(uw)
    if not page or not page:IsValid() then log("EbuLa-Seite nicht gefunden.") flush("ebula_layout.txt") return end
    log("=== EbuLa Layout-Dump " .. os.date("%Y-%m-%d %H:%M:%S") .. " ===")

    log("Slots der EbuLa-Seite:")
    for _, sname in ipairs({ "Slot_A1", "Slot_A2", "Slot_A3", "Slot_B1", "Slot_B2", "Slot_B3", "Slot_B4", "ESF" }) do
        local s = safe(function() return page[sname] end, nil)
        if s and s:IsValid() then
            log("  " .. sname)
            dumpSlotLayout(s, "    ")
        end
    end

    local lc = safe(function() return page.WBP_NWB_DB_BR412_DD_LayoutController end, nil)
    if lc and lc:IsValid() then
        log("LayoutController:")
        for _, p in ipairs({ "WidgetSize", "LayoutDefinition", "DMI_Lines", "DMI_Slots" }) do
            dumpField(lc, p, "  ")
        end
        local lr = safe(function() return lc.LineRenderer end, nil)
        if lr and lr:IsValid() then
            log("LineRenderer:")
            for _, p in ipairs({ "LayoutResolution", "LineThickness", "LineColor", "SecondaryLineColor", "Lines" }) do
                dumpField(lr, p, "  ")
            end
        end
    else
        log("LayoutController nicht gefunden.")
    end
    flush("ebula_layout.txt")
end

---------------------------------------------------------------------------
-- Strg+F5: EBuLa-Tabelle mit Beispieldaten aufbauen
---------------------------------------------------------------------------
-- Layout (640x480, aus LayoutController):
--   Tabelle y 50..415, Spalten: 0..110 | 111..500 | 501..580 | 581..640
-- ACHTUNG: Platzhalterdaten zum Testen des Layouts, NICHT die echten Streckendaten.
local DEMO = {
    zug    = "ICE 681",
    route  = "Nuernberg Hbf - Wuerzburg Hbf",
    info   = "Fpl Beispieldaten (Platzhalter)",
    rows   = {   -- von unten (aktuell) nach oben (voraus)
        { v = "60",  km = "0,0",  name = "Nuernberg Hbf",      an = "",      ab = "18:38" },
        { v = "100", km = "1,8",  name = "Nuernberg Rbf Abzw", an = "",      ab = "" },
        { v = "",    km = "4,2",  name = "Nuernberg-Doos",     an = "",      ab = "18:42" },
        { v = "160", km = "7,4",  name = "Fuerth (Bay) Hbf",   an = "",      ab = "18:44" },
        { v = "",    km = "14,9", name = "Siegelsdorf",        an = "",      ab = "18:48" },
        { v = "200", km = "21,6", name = "Emskirchen",         an = "",      ab = "18:51" },
        { v = "",    km = "33,0", name = "Neustadt (Aisch) Bf", an = "",     ab = "18:55" },
        { v = "",    km = "47,8", name = "Markt Bibart",       an = "",      ab = "19:00" },
        { v = "160", km = "61,2", name = "Iphofen",            an = "",      ab = "19:05" },
        { v = "",    km = "69,9", name = "Kitzingen",          an = "",      ab = "19:08" },
        { v = "100", km = "95,4", name = "Wuerzburg Hbf",      an = "19:18", ab = "" },
    },
}

local ROW_H      = 30
local TABLE_TOP  = 50
local TABLE_BOT  = 415
local FONT_ROW   = 14
local FONT_HEAD  = 14

local ebulaCanvas = nil
local uid = 0
local function uname(base)
    uid = uid + 1
    return FName(base .. "_" .. os.time() .. "_" .. uid)
end

local function styleText(tb, template, size)
    if template and template:IsValid() then
        local ok = pcall(function()
            local f = template.Font
            tb:SetFont({
                FontObject = f.FontObject,
                TypefaceFontName = f.TypefaceFontName,
                Size = size,
                LetterSpacing = 0,
            })
        end)
        if not ok then print("[EBuLa] SetFont fehlgeschlagen\n") end
        safe(function() tb:SetColorAndOpacity(template.ColorAndOpacity) return true end)
    end
end

local function newText(outer, template, msg, size)
    local tbClass = StaticFindObject("/Script/UMG.TextBlock")
    local tb = StaticConstructObject(tbClass, outer, uname("EBuLaText"))
    tb:SetText(FText(msg))
    styleText(tb, template, size)
    return tb
end

local function addToCanvas(canvas, tb, x, y)
    local slot = canvas:AddChildToCanvas(tb)
    if slot and slot:IsValid() then
        safe(function() slot:SetAutoSize(true) return true end)
        safe(function() slot:SetPosition({ X = x, Y = y }) return true end)
    end
    return slot
end

local function runBuildTable()
    local comp = findEbulaComponent()
    if not comp then print("[EBuLa] Kein EbuLa-Display gefunden.\n") return end
    local uw = safe(function() return comp:GetUserWidgetObject() end, nil)
    local page = uw and getEbulaPage(uw)
    if not page or not page:IsValid() then print("[EBuLa] EbuLa-Seite nicht gefunden.\n") return end
    local tree = page.WidgetTree
    local root = tree.RootWidget
    local template = safe(function() return page.Date end, nil)

    -- alten Aufbau entfernen
    if ebulaCanvas and ebulaCanvas:IsValid() then
        safe(function() ebulaCanvas:RemoveFromParent() return true end)
    end
    if testText and testText:IsValid() then
        safe(function() testText:RemoveFromParent() return true end)
        testText = nil
    end

    -- Kopfzeile / Meldezeile in Dovetails Slots
    local function fillSlot(sname, msg)
        local s = safe(function() return page[sname] end, nil)
        if s and s:IsValid() then
            local tb = newText(tree, template, msg, FONT_HEAD)
            safe(function() s:SetContent(tb) return true end)
        end
    end
    fillSlot("Slot_B1", DEMO.zug)
    fillSlot("Slot_B2", DEMO.route)
    fillSlot("Slot_A3", "Beispieldaten")

    -- Canvas ueber das ganze Display
    local cpClass = StaticFindObject("/Script/UMG.CanvasPanel")
    local canvas = StaticConstructObject(cpClass, tree, uname("EBuLaCanvas"))
    local oslot = root:AddChild(canvas)
    safe(function()   -- BR 101: Wurzel ist ein CanvasPanel -> volle Flaeche
        oslot:SetAnchors({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 1, Y = 1 } })
        oslot:SetOffsets({ Left = 0, Top = 0, Right = 0, Bottom = 0 })
        return true
    end)
    safe(function() oslot:SetHorizontalAlignment(0) return true end)
    safe(function() oslot:SetVerticalAlignment(0) return true end)
    ebulaCanvas = canvas

    -- Streifen unter der Kopfzeile
    addToCanvas(canvas, newText(tree, template, DEMO.info, 12), 6, 31)

    -- Tabellenzeilen, unten beginnend
    local maxRows = math.floor((TABLE_BOT - TABLE_TOP) / ROW_H)
    for i, r in ipairs(DEMO.rows) do
        if i > maxRows then break end
        local y = TABLE_BOT - i * ROW_H + 6
        if r.v ~= "" then addToCanvas(canvas, newText(tree, template, r.v, FONT_ROW), 6, y) end
        addToCanvas(canvas, newText(tree, template, r.km, FONT_ROW), 56, y)
        addToCanvas(canvas, newText(tree, template, r.name, FONT_ROW), 118, y)
        if r.an ~= "" then addToCanvas(canvas, newText(tree, template, r.an, FONT_ROW), 506, y) end
        if r.ab ~= "" then addToCanvas(canvas, newText(tree, template, r.ab, FONT_ROW), 586, y) end
    end

    safe(function() comp:RequestRedraw() return true end)
    print("[EBuLa] Tabelle aufgebaut (" .. math.min(#DEMO.rows, maxRows) .. " Zeilen)\n")
end

---------------------------------------------------------------------------
-- Strg+F4: Klassen-Suche (Fahrplan, Fahrhilfe, Strecke) -> ebula_classes.txt
---------------------------------------------------------------------------
local CLASS_KEYS = { "timetable", "service", "driveraid", "driver_aid", "stop", "marker",
                     "speedlimit", "speed_limit", "limit", "signal", "schedule", "waypoint",
                     "instruction", "platform", "station", "formation", "path", "trackdata",
                     "hud", "objective", "journey" }

local function runClassScan()
    lines = {}
    log("=== Klassen-Suche " .. os.date("%Y-%m-%d %H:%M:%S") .. " ===")
    local stats = {}
    local total = 0
    ForEachUObject(function(obj)
        total = total + 1
        local cls = safe(function() return obj:GetClass():GetFName():ToString() end, nil)
        if cls then
            local l = string.lower(cls)
            for _, k in ipairs(CLASS_KEYS) do
                if string.find(l, k, 1, true) then
                    local st = stats[cls]
                    if not st then st = { n = 0, samples = {} } stats[cls] = st end
                    st.n = st.n + 1
                    if #st.samples < 3 then
                        local fn = safe(function() return obj:GetFullName() end, "?")
                        if not string.find(fn, "Default__", 1, true) then
                            st.samples[#st.samples + 1] = fn
                        end
                    end
                    break
                end
            end
        end
    end)
    local names = {}
    for k in pairs(stats) do names[#names + 1] = k end
    table.sort(names)
    for _, k in ipairs(names) do
        log(string.format("%-60s %6d", k, stats[k].n))
        for _, s in ipairs(stats[k].samples) do log("      " .. s) end
    end
    log("=== " .. #names .. " Klassen, " .. total .. " Objekte durchsucht ===")
    flush("ebula_classes.txt")
end

---------------------------------------------------------------------------
-- Strg+F5 (v2): klassische DB-EBuLa-Optik
-- Koordinaten 640x480 (Referenzbild 1600x1200, Faktor 0,4)
-- ACHTUNG: DEMO2 sind Platzhalterdaten zum Testen der Optik.
---------------------------------------------------------------------------
local DEMO2 = {
    zugnr  = "681",
    titel  = "ICE Nürnberg Hbf - Würzburg Hbf",
    status = "+0.0 min",
    -- von unten (aktuelle Position) nach oben (voraus), km steigend
    rows = {
        { km = 0.0,  name = "Nürnberg Hbf",       ab = "18:38.0", halt = true },
        { km = 0.4,  name = "Asig" },
        { km = 1.2,  name = "" },
        { km = 1.8,  name = "Nürnberg Rbf Abzw",  ab = "18:40.1" },
        { km = 2.6,  name = "Sbk 12" },
        { km = 3.5,  name = "" },
        { km = 4.2,  name = "Nürnberg-Doos",      ab = "18:41.9" },
        { km = 4.9,  name = "Esig" },
        { km = 5.8,  name = "Asig" },
        { km = 7.4,  name = "Fürth (Bay) Hbf",    ab = "18:43.6" },
        { km = 8.1,  name = "Asig" },
        { km = 9.6,  name = "Sbk 34" },
        { km = 11.3, name = "" },
        { km = 12.0, name = "Vach Abzw",          ab = "18:45.8" },
        { km = 14.9, name = "Siegelsdorf",        ab = "18:47.5" },
    },
    speeds = {   -- gilt ab km (in Fahrtrichtung)
        { from = 0.0,  v = 60 },
        { from = 1.8,  v = 100 },
        { from = 4.9,  v = 80 },
        { from = 7.4,  v = 120 },
        { from = 11.3, v = 160 },
    },
    naechsterHalt = "Würzburg Hbf",
}

-- Farbschema: "ice4" (dunkelblau, passend zu den ICE-4-Displays) oder "classic" (Papier-EBuLa)
local THEME = "ice4"
local THEMES = {
    classic = { BG = { 0.86, 0.86, 0.86 }, BLACK = { 0.0, 0.0, 0.0 },
                YELLOW = { 1.0, 0.95, 0.78 }, GREY = { 0.62, 0.64, 0.70 },
                ACCENT = { 0.0, 0.0, 0.0 } },
    -- Farben vom linken ICE-4-Display: Schiefer-Hintergrund, hellblaue Balken, mittelblaue Tasten
    ice4    = { BG = { 0.015, 0.023, 0.052 }, BLACK = { 0.92, 0.94, 1.0 },
                YELLOW = { 0.045, 0.19, 0.43 }, GREY = { 0.20, 0.45, 0.70 },
                ACCENT = { 0.11, 0.38, 0.62 } },
}
-- ICE 1: das Display ist deutlich heller beleuchtet; Farben abgedunkelt, damit es wie das linke ICE-1-Display wirkt
THEMES.ice1 = { BG = { 0.0025, 0.0075, 0.016 }, BLACK = { 0.28, 0.29, 0.31 },
                YELLOW = { 0.02, 0.06, 0.16 }, GREY = { 0.04, 0.09, 0.20 },
                ACCENT = { 0.056, 0.105, 0.27 } }
-- S-Bahn BR 430/431: die anderen Displays sind schwarz mit weisser Schrift; die EBuLa leuchtet hell, daher stark abgedunkelt
THEMES.br430 = { BG = { 0.0005, 0.0007, 0.0014 }, BLACK = { 0.30, 0.30, 0.31 },
                 YELLOW = { 0.006, 0.008, 0.016 }, GREY = { 0.05, 0.05, 0.06 },
                 ACCENT = { 0.012, 0.05, 0.12 } }
local TH = THEMES[THEME] or THEMES.classic

local E = {
    BG      = TH.BG,
    BLACK   = TH.BLACK,   -- Vordergrundfarbe (Schrift, Linien)
    YELLOW  = TH.YELLOW,  -- Statuszeile
    GREY    = TH.GREY,
    ACCENT  = TH.ACCENT,  -- Balken im Geschwindigkeitsband
    T_TOP   = 52,   T_BOT = 414,  NROWS = 15,
    X_BAND  = 2,    W_BAND = 125,
    X_KM_R  = 184,
    X_SYM   = 240,
    X_NAME  = 270,  W_NAME = 184,
    X_V1    = 226,  X_V2 = 233,   X_V3 = 480,  X_V4 = 566,
    X_AN_R  = 560,  X_AB_R = 634,
}
E.RH = (E.T_BOT - E.T_TOP) / E.NROWS

-- Farbschema je nach Fahrzeug (Standard: Thema oben; ICE 1: eigenes, dunkleres)
THEMES.talent2 = { BG = { 0.80, 0.80, 0.82 }, BLACK = { 0.0, 0.0, 0.0 },
                   YELLOW = { 0.87, 0.83, 0.22 }, GREY = { 0.45, 0.45, 0.50 },
                   ACCENT = { 0.0, 0.0, 0.0 } }
-- BR 440 (Coradia Continental): linkes Display schwarzblau mit weisser Schrift und blauen Akzenten; EBuLa leuchtet heller -> abgedunkelt
THEMES.br440 = { BG = { 0.0032, 0.0034, 0.0037 }, BLACK = { 0.38, 0.38, 0.39 },
                 YELLOW = { 0.012, 0.016, 0.026 }, GREY = { 0.050, 0.052, 0.058 },
                 ACCENT = { 0.030, 0.065, 0.130 } }
-- BR 423/425 (S-Bahn): linkes Display ist weiss/hellgrau mit schwarzer Schrift und gelb-ochrefarbenen Balken (Werte geschaetzt, ungeprueft)
THEMES.br423 = { BG = { 0.82, 0.82, 0.83 }, BLACK = { 0.0, 0.0, 0.0 },
                 YELLOW = { 0.60, 0.60, 0.62 }, GREY = { 0.45, 0.45, 0.48 },
                 ACCENT = { 0.50, 0.36, 0.02 } }
local function applyTheme(compName)
    local t = THEMES[THEME] or THEMES.classic
    if compName and compName:find("ICE1", 1, true) and THEMES.ice1 then t = THEMES.ice1 end
    if compName and (compName:find("BR430", 1, true) or compName:find("BR431", 1, true)) then t = THEMES.br430 end
    if compName and (compName:find("BR442", 1, true) or compName:find("Talent", 1, true)) then t = THEMES.talent2 end
    if compName and (compName:find("BR440", 1, true) or compName:find("BR_440", 1, true) or compName:find("Coradia", 1, true)) then t = THEMES.br440 end
    if compName and (compName:find("BR423", 1, true) or compName:find("BR425", 1, true) or compName:find("BR_423", 1, true) or compName:find("BR_425", 1, true)) then t = THEMES.br423 end
    E.BG, E.BLACK, E.YELLOW, E.GREY, E.ACCENT = t.BG, t.BLACK, t.YELLOW, t.GREY, t.ACCENT
    E.isIce1 = (t == THEMES.ice1)
    E.regio = (t == THEMES.br440) or (compName ~= nil and compName:find("BR146", 1, true) ~= nil)   -- Regio-Zuege: Zuggattung "RE" statt "ICE"
end

local ebula = { canvas = nil, dateText = nil, timeText = nil, page = nil }

local function lin(c) return { R = c[1], G = c[2], B = c[3], A = 1.0 } end

local function addRect(canvas, tree, x, y, w, h, c)
    local img = StaticConstructObject(StaticFindObject("/Script/UMG.Image"), tree, uname("EBuLaRect"))
    safe(function() img:SetColorAndOpacity(lin(c)) return true end)
    local slot = canvas:AddChildToCanvas(img)
    safe(function() slot:SetAutoSize(false) return true end)
    safe(function() slot:SetPosition({ X = x, Y = y }) return true end)
    safe(function() slot:SetSize({ X = w, Y = h }) return true end)
    return img, slot
end

-- opts: size, bold, align ("l","r","c"), color
local function addLabel(canvas, tree, template, x, y, msg, opts)
    opts = opts or {}
    local tb = StaticConstructObject(StaticFindObject("/Script/UMG.TextBlock"), tree, uname("EBuLaTxt"))
    tb:SetText(FText(msg))
    if template and template:IsValid() then
        pcall(function()
            local f = template.Font
            local fontInfo = {
                FontObject = f.FontObject,
                Size = opts.size or 13,
                LetterSpacing = 0,
            }
            if opts.bold then
                fontInfo.TypefaceFontName = f.TypefaceFontName
            else
                fontInfo.TypefaceFontName = FName("Regular")
            end
            tb:SetFont(fontInfo)
        end)
    end
    local c = opts.color or E.BLACK
    safe(function()
        tb:SetColorAndOpacity({ SpecifiedColor = lin(c), ColorUseRule = 0 })
        return true
    end)
    local slot = canvas:AddChildToCanvas(tb)
    safe(function() slot:SetAutoSize(true) return true end)
    safe(function() slot:SetPosition({ X = x, Y = y }) return true end)
    local ax = (opts.align == "r") and 1.0 or ((opts.align == "c") and 0.5 or 0.0)
    safe(function() slot:SetAlignment({ X = ax, Y = 0.0 }) return true end)
    return tb
end

local function kmParts(km)
    local s = string.format("%.1f", km)
    local i, d = s:match("^(%-?%d+)%.(%d)$")
    return (i or s) .. ",", d or "0"
end

local function rowTop(i) return E.T_BOT - i * E.RH end   -- i = 1 unterste Zeile

local function speedAt(km, speeds)
    local v = nil
    for _, s in ipairs(speeds) do if km + 0.0001 >= s.from then v = s.v end end
    return v
end

-- Geschwindigkeit je Zeile fuer das Band (gleiche Logik fuer Aufbau und Struktur-Schluessel)
local function bandValues(data, n)
    local vals, lastKm, firstHalt = {}, 0, nil
    if data.live then
        for i = 1, n do if data.rows[i].halt then firstHalt = i break end end
    end
    for i = 1, n do
        if data.rows[i].km then lastKm = data.rows[i].km end
        local v = speedAt(lastKm, data.speeds)
        if firstHalt and i > firstHalt and not data.farKnown and not ebula.hideParent then v = nil end   -- BR 143 / Talent 2: letzte bekannte Begrenzung weiterziehen
        vals[i] = v
    end
    return vals
end

local function headerText(data)
    local nc = data.speeds[2]
    if not nc then return nil end
    local i, d = kmParts(nc.from)
    return data.live and ("in " .. i .. d .. " km: " .. nc.v .. " km/h")
                      or ("ab km " .. i .. d .. ": " .. nc.v .. " km/h")
end

local function buildEbula(page, data)
    local tree = page.WidgetTree
    local root = tree.RootWidget
    local tpl = safe(function() return page.Date end, nil)
    if not (tpl and tpl:IsValid()) then tpl = safe(function() return page.WBP_Date_112.Date end, nil) end
    if not (tpl and tpl:IsValid()) then tpl = safe(function() return page.Date_text end, nil) end
    if not (tpl and tpl:IsValid()) then
        -- keine Uhr/Datum auf der Seite (z.B. ICE 1): Schrift von einem beliebigen Text des Fahrzeugs borgen
        if not (ebula.fontTpl and safe(function() return ebula.fontTpl:IsValid() end, false)) then
            ebula.fontTpl = nil
            local cnt = 0
            for pass = 1, 2 do
                for _, t in ipairs(FindAllOf("TextBlock") or {}) do
                    cnt = cnt + 1
                    if cnt > 4000 then break end
                    if t:IsValid() and safe(function() return t.Font.FontObject:IsValid() end, false) then
                        if pass == 2 or t:GetFullName():find("ICE1", 1, true) then ebula.fontTpl = t break end
                    end
                end
                if ebula.fontTpl then break end
            end
            print("[EBuLa] Schrift-Vorlage: " .. (ebula.fontTpl and safe(function() return ebula.fontTpl:GetFullName():sub(-80) end, "?") or "keine") .. "\n")
        end
        tpl = ebula.fontTpl
    end

    if ebula.canvas and ebula.canvas:IsValid() then
        safe(function() ebula.canvas:RemoveFromParent() return true end)
    end
    if ebulaCanvas and ebulaCanvas:IsValid() then
        safe(function() ebulaCanvas:RemoveFromParent() return true end)
        ebulaCanvas = nil
    end
    for _, sname in ipairs({ "Slot_A3", "Slot_B1", "Slot_B2" }) do
        local s = safe(function() return page[sname] end, nil)
        if s and s:IsValid() then safe(function() s:ClearChildren() return true end) end
    end

    local canvas = StaticConstructObject(StaticFindObject("/Script/UMG.CanvasPanel"), tree, uname("EBuLaCanvas2"))
    -- Wurzel ist eine InvalidationBox (nur ein Kind, z.B. BR 143): in deren CanvasPanel einhaengen,
    -- sonst bleibt unsere Flaeche ohne Eltern und der Wachhund baut endlos neu auf
    local parent = root
    local rcls = safe(function() return root:GetClass():GetFName():ToString() end, "")
    if rcls == "InvalidationBox" then
        local ch = safe(function() return root:GetContent() end, nil)
        if ch and ch:IsValid() then parent = ch end
    end
    local oslot = parent:AddChild(canvas)
    if parent ~= root then
        safe(function() oslot:SetAnchors({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 1, Y = 1 } }) return true end)
        safe(function() oslot:SetOffsets({ Left = 0, Top = 0, Right = 0, Bottom = 0 }) return true end)
    end
    safe(function() oslot:SetHorizontalAlignment(0) return true end)
    safe(function() oslot:SetVerticalAlignment(0) return true end)
    print("[EBuLa] Einhaengen in " .. rcls .. "/" .. (parent == root and "Wurzel" or "Inhalt") .. (oslot and " ok" or " FEHLT") .. "\n")
    ebula.canvas, ebula.page = canvas, page
    ebula.hideParent = (parent ~= root) and parent or nil
    -- Display mit anderer Aufloesung (z.B. ICE 1): Zeichenflaeche auf 640x480 skalieren
    do
        local comp = findEbulaComponent()
        local cfn = comp and safe(function() return comp:GetFullName() end, "") or ""
        applyTheme(cfn)
        if ebula.lastCfn ~= cfn then
            ebula.lastCfn = cfn
            print("[EBuLa] Display: " .. cfn:sub(-100) .. "\n")
        end
        -- BR 143: Vorder-/Rueckseiten-Display (EbuLa_F / EbuLa_B) liegen am selben Ort -> beide werden gezeichnet und
        -- flackern gegeneinander (Z-Fighting). Das Zwillings-Display ohne unsere Tabelle ausblenden.
        if comp and ebula.hideParent then
            safe(function()
                local loc = comp:K2_GetComponentLocation()
                for _, c in ipairs(FindAllOf("WidgetComponent") or {}) do
                    if c:IsValid() and c:GetFullName() ~= cfn then
                        local ln = string.lower(c:GetFullName())
                        if ln:find("ebula", 1, true) then
                            local d = dist(c:K2_GetComponentLocation(), loc)
                            if d and d < 10 then
                                c:SetHiddenInGame(true, false)
                                print("[EBuLa] Zwillings-Display ausgeblendet: " .. c:GetFullName():sub(-60) .. string.format(" (%.1f cm)\n", d))
                            end
                        end
                    end
                end
                return true
            end)
        end
        -- S-Bahn BR 430/431: Aufloesung/Groesse des Displays nicht veraendern (Versuch mit doppelter Aufloesung verhinderte das
        -- Heranzoomen). Ein aus dem Versuch uebrig gebliebener Zustand (1280x960, halbe Skalierung) wird zurueckgestellt.
        if comp and (cfn:find("BR430", 1, true) or cfn:find("BR431", 1, true)) then
            local d0 = safe(function() return comp.DrawSize end, nil)
            local x0 = d0 and safe(function() return d0.X end, nil)
            if x0 and math.abs(x0 - 1280) < 1 then
                local sc = safe(function() return comp.RelativeScale3D end, nil)
                safe(function() comp:SetDrawSize({ X = 640.0, Y = 480.0 }) return true end)
                if sc and sc.X and sc.Y and sc.Z then
                    safe(function() comp:SetRelativeScale3D({ X = sc.X * 2, Y = sc.Y * 2, Z = sc.Z * 2 }) return true end)
                end
            end
        end
        local ds = comp and safe(function() return comp.DrawSize end, nil)
        local dx = ds and safe(function() return ds.X end, nil)
        local dy = ds and safe(function() return ds.Y end, nil)
        if dx and dy and dx > 0 and dy > 0 and (math.abs(dx - 640) > 1 or math.abs(dy - 480) > 1) then
            print(string.format("[EBuLa] Display %dx%d -> skaliere x%.2f / y%.2f\n", dx, dy, dx / 640, dy / 480))
            safe(function() canvas:SetRenderTransformPivot({ X = 0.0, Y = 0.0 }) return true end)
            safe(function() canvas:SetRenderTransform({ Translation = { X = 0, Y = 0 }, Scale = { X = dx / 640, Y = dy / 480 }, Shear = { X = 0, Y = 0 }, Angle = 0 }) return true end)
        end
    end
    ebula.kmLbl, ebula.hdrLbl, ebula.hdrS, ebula.statusLbl, ebula.statusS = {}, nil, nil, nil, nil
    ebula.lzbLbl, ebula.lzbS = nil, nil

    local B = E.BLACK

    -- Hintergrund (alles ausser Tastenleiste unten)
    addRect(canvas, tree, 0, 0, 640, 446, B)
    addRect(canvas, tree, 2, 2, 636, 26, E.BG)          -- Kopfzeile
    addRect(canvas, tree, 2, 31, 636, 18, E.BG)         -- Zeile 2
    addRect(canvas, tree, 0, E.T_TOP, 640, E.T_BOT - E.T_TOP, E.BG)  -- Tabelle
    addRect(canvas, tree, 0, 416, 448, 30, E.YELLOW)    -- Statuszeile
    addRect(canvas, tree, 450, 416, 190, 30, E.BG)
    if E.isIce1 or ebula.hideParent then addRect(canvas, tree, 0, 446, 640, 34, E.BG) end   -- ICE 1: Rand unten sonst hell

    -- Kopfzeile: Zugnr | Titel | Datum | Uhrzeit
    addRect(canvas, tree, 94, 0, 3, 29, B)
    addRect(canvas, tree, 402, 0, 3, 29, B)
    addRect(canvas, tree, 530, 0, 3, 29, B)
    addLabel(canvas, tree, tpl, 48, 4, data.zugnr, { size = 15, bold = true, align = "c" })
    do
        local tt = tostring(data.titel or "")
        tt = tt:gsub("%s+[Pp]latform%s*%d*%s*$", ""):gsub("%s+[Bb]ahnsteig%s*%d*%s*$", ""):gsub("%s+[Gg]leis%s*%d*%s*$", "")
        local okT, tl = pcall(utf8.len, tt)
        if okT and tl and tl > 32 then tt = tt:sub(1, utf8.offset(tt, 32) - 1) .. "." end
        addLabel(canvas, tree, tpl, 249, 4, tt, { size = 15, bold = true, align = "c" })
    end
    ebula.dateText = addLabel(canvas, tree, tpl, 466, 4, "", { size = 15, bold = true, align = "c" })
    ebula.timeText = addLabel(canvas, tree, tpl, 586, 4, "", { size = 15, bold = true, align = "c" })

    -- Zeile 2: "ab km ...: ... km/h" | ... | "Nächster Halt: ..."
    addRect(canvas, tree, 168, 29, 3, 21, B)
    addRect(canvas, tree, 398, 29, 3, 21, B)
    local hdr = headerText(data)
    if hdr then
        ebula.hdrLbl = addLabel(canvas, tree, tpl, 5, 32, hdr, { size = 11, bold = true })
        ebula.hdrS = hdr
    end
    do
        -- Platz zwischen den Linien: ca. 238 px -> Bahnsteig-/Gleis-Zusatz weglassen, Rest kuerzen
        local nh = tostring(data.naechsterHalt or "")
        nh = nh:gsub("%s+[Bb]ahnsteig%s*%d*%s*$", ""):gsub("%s+[Gg]leis%s*%d*%s*$", ""):gsub("%s+[Pp]latform.*$", "")
        if #nh > 24 then nh = nh:sub(1, 23) .. "." end
        addLabel(canvas, tree, tpl, 632, 32, "Nächster Halt: " .. nh, { size = 11, bold = true, align = "r" })
    end
    ebula.lzbLbl = addLabel(canvas, tree, tpl, 284, 32, (data.lzb and data.lzb ~= "") and data.lzb or " ", { size = 11, bold = true, align = "c" })
    ebula.lzbS = (data.lzb and data.lzb ~= "") and data.lzb or " "

    -- feste Spaltenlinien
    addRect(canvas, tree, 127, E.T_TOP, 2, E.T_BOT - E.T_TOP, B)          -- Band | km
    addRect(canvas, tree, E.X_V1, E.T_TOP, 1, E.T_BOT - E.T_TOP, B)
    addRect(canvas, tree, E.X_V2, E.T_TOP, 3, E.T_BOT - E.T_TOP, B)
    addRect(canvas, tree, E.X_V3, E.T_TOP, 3, E.T_BOT - E.T_TOP, B)
    addRect(canvas, tree, E.X_V4, E.T_TOP, 3, E.T_BOT - E.T_TOP, B)
    addRect(canvas, tree, 0, E.T_BOT, 640, 2, B)

    -- Zeilen
    local n = math.min(#data.rows, E.NROWS)
    for i = 1, n do
        local r = data.rows[i]
        local top = rowTop(i)
        local ty = top + 4
        -- km mit kleiner Nachkommastelle
        if r.km then
            local ip, dp = kmParts(r.km)
            ebula.kmLbl[i] = {
                ip = addLabel(canvas, tree, tpl, E.X_KM_R - 8, ty, ip, { size = 13 , align = "r" }),
                dp = addLabel(canvas, tree, tpl, E.X_KM_R - 8, ty + 3, dp, { size = 10, align = "l" }),
                ipS = ip, dpS = dp }
        end
        -- Betriebsstelle + Unterstrich
        if r.name ~= "" then
            local maxc = math.floor((E.W_NAME - (r.halt and 40 or 12)) / 6.8)
            local nm = r.name
            if ebula.hideParent then nm = nm:gsub("%s+[Pp]latform.*$", "") end   -- BR 143 / Talent 2: Platzgruende
            local okU, ulen = pcall(utf8.len, nm)
            if okU and ulen and ulen > maxc then
                nm = nm:sub(1, utf8.offset(nm, maxc) - 1) .. "."
            elseif not (okU and ulen) and #nm > maxc then
                nm = nm:sub(1, maxc - 1) .. "."
            end
            addLabel(canvas, tree, tpl, E.X_NAME + 4, ty, nm, { size = 13, bold = r.halt })
        end
        if r.name ~= "" or r.km then addRect(canvas, tree, E.X_NAME, top + E.RH - 1, E.W_NAME, 1, B) end
        if r.halt then
            addLabel(canvas, tree, tpl, 452, ty - 1, "<", { size = 14, bold = true, align = "r" })
        end
        if r.an then addLabel(canvas, tree, tpl, E.X_AN_R, ty, r.an, { size = 13, bold = r.halt, align = "r" }) end
        if r.ab then addLabel(canvas, tree, tpl, E.X_AB_R, ty, r.ab, { size = 13, bold = r.halt, align = "r" }) end
    end

    -- Geschwindigkeitsband
    local sections = {}
    local bandV = bandValues(data, n)
    for i = 1, n do
        local v = bandV[i]
        local last = sections[#sections]
        if not last or last.v ~= v then
            sections[#sections + 1] = { v = v, i0 = i, i1 = i }
        else
            last.i1 = i
        end
    end
    for si, s in ipairs(sections) do
        local yTop = rowTop(s.i1)
        local yBot = rowTop(s.i0) + E.RH
        if s.v then
            local bx = math.min(E.X_BAND + s.v * 0.52, 118)
            addRect(canvas, tree, bx, yTop, 8, yBot - yTop, E.ACCENT)
            local lx = (s.i0 == 1) and 112 or 124
            addLabel(canvas, tree, tpl, lx, yBot - E.RH + 4, tostring(s.v), { size = 13, bold = true, align = "r" })
        end
        if si > 1 then
            addRect(canvas, tree, 0, yBot - 2, 127, 3, B)          -- Querstrich im Band
            addRect(canvas, tree, 129, yBot - 1, 60, 2, B)          -- Strich unter km
        end
    end

    -- Positionsraute (unterste Zeile)
    local dia = addRect(canvas, tree, 122, rowTop(1) + E.RH / 2 - 6, 12, 12, B)
    safe(function() dia:SetRenderTransformAngle(45.0) return true end)
    addRect(canvas, tree, 0, rowTop(1), 8, E.RH, E.ACCENT)

    -- Statuszeile
    addLabel(canvas, tree, tpl, 6, 422, "Zeit", { size = 13 })
    ebula.statusLbl = addLabel(canvas, tree, tpl, 444, 422, data.status, { size = 13, align = "r" })
    ebula.statusS = data.status
    addLabel(canvas, tree, tpl, 470, 422, "ESF", { size = 13 })

    safe(function() page.WBP_NWB_DB_BR412_DD_LayoutController:SetVisibility(2) return true end)
end

-- Datum/Uhrzeit jede Sekunde aus Dovetails Anzeige uebernehmen
local function updateClock()
    if not (ebula.page and ebula.page:IsValid()) then return end
    -- Diagnose (nur DEBUG): Sichtbarkeits-/Zustandswechsel der Display-Teile protokollieren
    if DEBUG and ebula.canvas and ebula.canvas:IsValid() then
        local function v(o) return safe(function() return (o and o:IsValid()) and tostring(o:GetVisibility()) or "-" end, "?") end
        local par = safe(function() return ebula.canvas:GetParent() end, nil)
        local gp = safe(function() return par:GetParent() end, nil)
        local comp = L.comp
        local st = table.concat({
            "canvas=" .. v(ebula.canvas), "parent=" .. v(par), "grand=" .. v(gp), "page=" .. v(ebula.page),
            "comp=" .. tostring(safe(function() return comp:IsVisible() end, "?")),
            "opac=" .. tostring(safe(function() return ebula.canvas:GetRenderOpacity() end, "?")),
            "act=" .. tostring(ebula.hideParent ~= nil) }, " ")
        if st ~= ebula.dbgState then
            ebula.dbgState = st
            print("[EBuLa] ZUSTAND " .. st .. "\n")
        end
    end
    -- BR 143: Originalelemente der Seite (Uhr, Datum, Tastentexte) unter unserer Flaeche ausblenden (sonst flackert es)
    if ebula.hideParent and ebula.canvas and ebula.canvas:IsValid() then
        safe(function()
            local hp = ebula.hideParent
            if not hp:IsValid() then return true end
            local mine = ebula.canvas:GetFullName()
            for i = 0, hp:GetChildrenCount() - 1 do
                local ch = hp:GetChildAt(i)
                if ch and ch:IsValid() and ch:GetFullName() ~= mine and ch:GetVisibility() ~= 1 then ch:SetVisibility(1) end
            end
            return true
        end)
    end
    local d = safe(function() return ebula.page.Date:GetText():ToString() end, nil)
        or safe(function() return ebula.page.WBP_Date_112.Date:GetText():ToString() end, nil)
    if not d then d = safe(function() return ebula.page.Date_text:GetText():ToString() end, nil) end
    local t = safe(function() return ebula.page.Time:GetText():ToString() end, nil)
        or safe(function() return ebula.page.WBP_ClockDigital_53.Text:GetText():ToString() end, nil)
        or safe(function() return ebula.page.Time_Text:GetText():ToString() end, nil)
    if not t then
        -- Seite ohne eigene Uhr (z.B. ICE 1): Uhr-Text eines anderen Displays des Fahrzeugs verwenden
        local cur = ebula.clockTb
        local curTx = (cur and safe(function() return cur:IsValid() end, false)) and safe(function() return cur:GetText():ToString() end, nil) or nil
        if curTx then curTx = curTx:gsub("^(%d%d)%s(%d%d)%s(%d%d)$", "%1:%2:%3") end
        -- Uhr aus dem Rueckfall: steht sie still (> 5 s gleiche Zeit), war es ein falsches Widget -> verwerfen und neu suchen
        if curTx and ebula.clockFromFallback then
            if curTx == ebula.lastClockRaw then
                ebula.clockStuck = (ebula.clockStuck or 0) + 1
            else
                ebula.lastClockRaw, ebula.clockStuck = curTx, 0
            end
            if ebula.clockStuck >= 5 then
                ebula.clockBad = ebula.clockBad or {}
                ebula.clockBad[safe(function() return cur:GetFullName() end, "?")] = true
                print("[EBuLa] Uhr steht still, verworfen: " .. safe(function() return cur:GetFullName():sub(-80) end, "?") .. "\n")
                curTx = nil
                ebula.clockFromFallback, ebula.clockStuck = false, 0
                ebula.clockFallback, ebula.clockFind = -99, -99
            end
        end
        if not curTx or curTx == "00:00:00" then
            ebula.clockTb = nil
            if os.clock() - (ebula.clockFind or -99) > 10 then
                ebula.clockFind = os.clock()
                local best, cands = nil, {}
                -- gezielt nur Instanzen der Uhr-Widgets abfragen (kein Scan ueber alle TextBlocks)
                for _, cls in ipairs({ "WBP_FSN_DD_ClockDigital_C", "WBP_KWG_DB_ICE1_DD_Clock_C", "WBP_MAG_DD_ClockDigital_C",
                                       "WBP_KAH_DD_ClockDigital_C", "WBP_ClockDigital_C" }) do
                    if not best then
                        local list = safe(function() return FindAllOf(cls) end, nil) or {}
                        for _, w in ipairs(list) do
                            if w and w:IsValid() then
                                local tb = safe(function() return w.Text end, nil)
                                local tx = tb and safe(function() return tb:GetText():ToString() end, "") or ""
                                if #cands < 8 then cands[#cands + 1] = cls .. " [" .. tx .. "]" end
                                tx = tx:gsub("^(%d%d)%s(%d%d)%s(%d%d)$", "%1:%2:%3")
                                if tx:match("^%d%d:%d%d:%d%d$") and tx ~= "00:00:00" then
                                    if not best then best = tb end
                                end
                            end
                        end
                    end
                end
                -- Rueckfall (nur wenn die gezielten Klassen nichts liefern, hoechstens alle 30 s): TextBlock mit "clock" im Namen
                -- und Zeitformat suchen (Idee: Heinz Kossok, z.B. fuer den Vectron)
                if not best and os.clock() - (ebula.clockFallback or -99) > 30 then
                    ebula.clockFallback = os.clock()
                    local cnt, fc, hudBest, tddBest, anyBest = 0, {}, nil, nil, nil
                    for _, tb in ipairs(safe(function() return FindAllOf("TextBlock") end, nil) or {}) do
                        cnt = cnt + 1
                        if cnt > 6000 then break end
                        if tb and tb:IsValid() then
                            local fnr = safe(function() return tb:GetFullName() end, "")
                            local fnm = fnr:lower()
                            if fnm:find("clock", 1, true) and not fnm:find("objective", 1, true)
                               and not (ebula.clockBad and ebula.clockBad[fnr]) then
                                local tx = safe(function() return tb:GetText():ToString() end, "") or ""
                                tx = tx:gsub("^(%d%d)%s(%d%d)%s(%d%d)$", "%1:%2:%3")
                                if tx:match("^%d%d:%d%d:%d%d$") and tx ~= "00:00:00" then
                                    if #fc < 6 then fc[#fc + 1] = fnr:sub(-60) .. " [" .. tx .. "]" end
                                    if not anyBest then anyBest = tb end
                                    if not hudBest and fnm:find("hud", 1, true) then hudBest = tb end
                                    -- BR 423 (aus dem Log): die echte Uhr haengt am TDD-Display ("..._tdd_page...clock...time")
                                    if not tddBest and fnm:find("tdd_page", 1, true) then tddBest = tb end
                                end
                            end
                        end
                    end
                    best = hudBest or tddBest or anyBest   -- HUD-Uhr bevorzugen (zeigt die Spielzeit)
                    ebula.clockFromFallback, ebula.clockStuck, ebula.lastClockRaw = (best ~= nil), 0, nil
                    print("[EBuLa] Uhr-Rueckfall-Kandidaten: " .. table.concat(fc, " | ") .. "\n")
                    print("[EBuLa] Uhr-Rueckfall: " .. (best and safe(function() return best:GetFullName():sub(-90) end, "?") or "keine") .. "\n")
                end
                ebula.clockTb = best
                print("[EBuLa] Uhr-Kandidaten: " .. table.concat(cands, " | ") .. "\n")
                print("[EBuLa] Uhr-Quelle: " .. (best and safe(function() return best:GetFullName():sub(-80) end, "?") or "keine") .. "\n")
            end
        end
        if ebula.clockTb then
            t = safe(function() return ebula.clockTb:GetText():ToString() end, nil)
            if t then t = t:gsub("^(%d%d)%s(%d%d)%s(%d%d)$", "%1:%2:%3") end
        end
    end
    if d and ebula.dateText and ebula.dateText:IsValid() then
        local short = d:match(",%s*(.+)$") or d
        short = short:gsub("(%d)%.(%d%d%d)$", "%1%2")   -- BR 143: "01.02.2.019" -> "01.02.2019"
        if ebula.lastDate ~= short then ebula.lastDate = short ebula.dateText:SetText(FText(short)) end
    end
    if t and ebula.timeText and ebula.timeText:IsValid() then
        if ebula.lastTime ~= t then ebula.lastTime = t ebula.timeText:SetText(FText(t)) end
    end
end

-- Hilfsfunktionen (muessen vor dem Live-Modul stehen)
local function arrayCount(arr)
    local ok, n = pcall(function() return arr:GetArrayNum() end)
    return ok and n or -1
end

local kml
local function getKml()
    if kml and kml:IsValid() then return kml end
    kml = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
    return kml
end
local function tsSec(ts)   -- FTimespan -> Sekunden
    return safe(function() return getKml():GetTotalSeconds(ts) end, nil)
end
local function dtStr(dt)   -- FDateTime -> hh:mm:ss
    return safe(function()
        local k = getKml()
        return string.format("%02d:%02d:%02d", k:GetHour(dt), k:GetMinute(dt), k:GetSecond(dt))
    end, "?")
end
local function hms(sec)
    if not sec then return "?" end
    local neg = sec < 0 sec = math.floor(math.abs(sec))
    return string.format("%s%02d:%02d:%02d", neg and "-" or "", sec // 3600 % 24, sec // 60 % 60, sec % 60)
end

---------------------------------------------------------------------------
-- LIVE: Daten aus dem Szenario (Fahrplan, Fahrhilfe, Halte-Marker)
---------------------------------------------------------------------------
local L = { inited = false, active = false, stops = {}, idx = 1, marker = nil, markerLoc = nil,
            lastFind = 0, widget = nil, pc = nil, lastKey = "", tick = 0, comp = nil,
            zugnr = "ICE", final = "", showSignal = false }

local function cleanName(n)
    n = tostring(n or "")
    local gl = n:match("%s+Pl%s+(%d+)")
    n = n:gsub("%s+Pl%s+%d+", "")
    n = n:gsub("Fuerth", "Fürth"):gsub("Nuernberg", "Nürnberg"):gsub("Wuerzburg", "Würzburg")
    return n, gl
end

local function fmtTenth(sec)
    if not sec then return nil end
    local h = math.floor(sec / 3600) % 24
    local m = math.floor(sec / 60) % 60
    local z = math.floor((sec % 60) / 6)
    return string.format("%02d:%02d.%d", h, m, z)
end

local function nowSeconds()
    local txt = ebula.lastTime
    if not txt and ebula.page and ebula.page:IsValid() then
        txt = safe(function() return ebula.page.Time:GetText():ToString() end, nil)
    end
    local h, m, s2 = (txt or ""):match("(%d+):(%d+):?(%d*)")
    if not h then return nil end
    return tonumber(h) * 3600 + tonumber(m) * 60 + (tonumber(s2) or 0)
end

local function initLive()
    local sm = FindFirstOf("ScenarioManagerActor")
    if not (sm and sm:IsValid()) then return false, "kein Szenario aktiv" end
    local svcName = safe(function() return sm.TimetableServiceName:ToString() end, nil)
    if not svcName then return false, "kein Dienstname" end
    local full = sm:GetFullName()
    local mapName = full:match("^[^%s]+%s+/([^/]+)/") or ""
    local prefix = full:match("%.([%w_]-)_Objectives") or ""
    local tag = full:match("_(Sc%a)_") or ""
    local best
    local diag = {}
    local cand = {}   -- Diagnose: alle Definitionen, die den Dienst enthalten, mit Punktzahl
    for pass = 1, 2 do
        local maxN = (pass == 1) and 200 or 5000
        for _, d in ipairs(FindAllOf("RouteTimetableDefinition") or {}) do
            if d:IsValid() then
                local dfull = d:GetFullName()
                local dn = dfull:match("%.([^%.%s]+)$") or dfull:sub(-40)
                local dsvcs = safe(function() return d.Services end, nil)
                local n = dsvcs and arrayCount(dsvcs) or 0
                if pass == 1 then diag[#diag + 1] = dn .. "=" .. n end
                if n > 0 and n < maxN then
                    for i = 1, n do
                        local c = safe(function() return dsvcs[i] end, nil)
                        if c and safe(function() return c.Name:ToString() end, "") == svcName then
                            local score = 0
                            if mapName ~= "" and dfull:find("/" .. mapName .. "/", 1, true) then score = score + 10 end   -- Strecke passt (Heinz)
                            if prefix ~= "" and dn:find(prefix, 1, true) == 1 then score = score + 2
                            elseif tag ~= "" and dn:find(tag, 1, true) then score = score + 1 end
                            if #cand < 8 then cand[#cand + 1] = dn .. "(" .. score .. "," .. n .. " Dienste)" end
                            if not best or score > best.score then best = { score = score, svc = c, name = dn } end
                            break
                        end
                    end
                end
            end
        end
        if best then break end
    end
    if best and #cand > 1 then
        print("[EBuLa] Fahrplan-Kandidaten fuer '" .. tostring(svcName) .. "' (Karte '" .. mapName .. "'): " .. table.concat(cand, " | ") .. " -> gewaehlt " .. best.name .. "\n")
    end
    if not best then
        print("[EBuLa] Fahrplan-Suche: Dienst='" .. tostring(svcName) .. "' Szenario=" .. full:sub(-80)
            .. " Definitionen: " .. table.concat(diag, "; "):sub(1, 400) .. "\n")
    end
    if not best then return false, "Dienst nicht gefunden" end

    local stops, pending = {}, nil
    local ins = safe(function() return best.svc.Instructions end, nil)
    local n = ins and arrayCount(ins) or 0
    for k = 1, n do
        local e = ins[k]
        local typ = safe(function() return e.InstructionType end, -1)
        if typ == 0 then
            pending = safe(function() return e.Destination.Name:ToString() end, nil)
        elseif typ == 1 then
            local hasAn = safe(function() return e.bHasScheduledArrivalTime end, false) == true
            local hasAb = safe(function() return e.bHasScheduledCompletionTime end, false) == true
            if (hasAn or hasAb) and pending then
                local name, gl = cleanName(pending)
                local an = hasAn and tsSec(safe(function() return e.ArrivalTime end)) or nil
                local ab = hasAb and tsSec(safe(function() return e.CompletionTime end)) or nil
                if an and ab and ab < an then ab = nil end
                stops[#stops + 1] = { name = name, gl = gl, an = an, ab = ab }
            end
        end
    end
    -- Szenario ohne Fahrplanhalte (z.B. "An einem Ort anhalten"): trotzdem live, Halt kommt dann aus dem HUD-Ziel
    L.stops = stops
    L.final = (#stops > 0) and stops[#stops].name or ''
    L.zugnr = safe(function() return best.svc.ServiceNumber:ToString() end, "") 
    if L.zugnr == "" then
        local pfx = svcName:match("^([A-Za-z]+)")   -- Zuggattung aus dem Dienstnamen (Heinz)
        L.zugnr = (pfx and #pfx <= 4) and pfx:upper() or "ZUG"
    end
    local now = nowSeconds() or 0
    L.idx = #stops
    for i, st in ipairs(stops) do
        if (st.ab or st.an or 0) >= now - 60 then L.idx = i break end
    end
    L.marker, L.markerLoc = nil, nil
    L.pv = nil
    L.vmax = nil
    L.inited = true
    print("[EBuLa] Live-Fahrplan: " .. #stops .. " Halte aus " .. best.name .. "\n")
    return true
end

local function liveMarker(camLoc)
    local t = os.clock()
    if not (L.marker and L.marker:IsValid()) then
        if t - L.lastFind < 3 then return nil end
        L.lastFind = t
        for _, m in ipairs(FindAllOf("ObjectiveMarkerActor") or {}) do
            if m:IsValid() then L.marker = m break end
        end
    end
    if not (L.marker and L.marker:IsValid()) then return nil end
    local loc = safe(function() return L.marker:K2_GetActorLocation() end, nil)
    if not loc then return nil end
    L.markerLoc = loc
    return camLoc and dist(loc, camLoc) / 100000 or nil   -- km
end

local function hudObjective()
    if not (L.hud and L.hud:IsValid()) then
        local t = os.clock()
        if t - (L.lastHudFind or 0) < 3 then return nil end
        L.lastHudFind = t
        L.hud = FindFirstOf("HUDObjectiveWidget_C")
    end
    if not (L.hud and L.hud:IsValid()) then return nil end
    local desc = safe(function() return L.hud.Description:GetText():ToString() end, "")
    local dist = safe(function() return L.hud.DistanceText:GetText():ToString() end, "")
    local tm = safe(function() return L.hud.ObjectiveTime:GetText():ToString() end, "")
    return desc, dist, tm
end

local function nrm(x)
    return ((x or ""):lower():gsub("[%-%s]+", " "))
end

local function syncStopIndex(desc, tm)
    local dl = nrm(desc)
    if dl ~= "" then
        for i, st in ipairs(L.stops) do
            if dl:find(nrm(st.name), 1, true) == 1 then
                if L.idx ~= i then print("[EBuLa] Naechster Halt: " .. st.name .. "\n") end
                L.idx = i
                return true
            end
        end
    end
    if tm and tm ~= "" then
        for i, st in ipairs(L.stops) do
            for _, t in ipairs({ st.an, st.ab }) do
                if t and hms(t) == tm then
                    if L.idx ~= i then print("[EBuLa] Naechster Halt (Zeit): " .. st.name .. "\n") end
                    L.idx = i
                    return true
                end
            end
        end
    end
    return false
end

local function hudSpeedLimits()
    local now = os.clock()
    if not L.slList or now - (L.slFind or 0) > 10 then
        L.slList = safe(function() return FindAllOf("HUDRouteInfoSpeedLimitWidget_C") end, nil) or {}
        L.slFind = now
    end
    local out = {}
    for _, w in ipairs(L.slList) do
        if w and w:IsValid() then
            local vis = safe(function() return w:GetVisibility() end, nil)
            local v = safe(function() return w["Speed Quant"].Value end, nil)
            local d = safe(function() return w.DistanceToNextSpeedLimit end, nil)
            if vis == 0 and v and d and v > 0 and d > 0 then
                out[#out + 1] = { d = d / 100000, v = math.floor(v * 3.6 + 0.5) }
            end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

local function queryLimits(comp)
    local q = {
        MaxSearchDistance = { Value = 1500000.0 }, SearchDirection = 0,
        bWholeFormation = false, MaxReturnedSignals = 1, SignalFlags = 3,
        MaxReturnedSpeedLimits = 12, SpeedLimitFlags = 1,
    }
    if not pcall(function() comp:QueryTrackRestrictions(q) end) then return nil end
    local fl = q.FoundSpeedLimits
    local out = {}
    for k = 1, (type(fl) == "table" and #fl or 0) do
        local e = fl[k]
        local ee = safe(function() return e:get() end, nil) or e
        local v = safe(function() return ee.SpeedLimitMS end, nil)
        local d = safe(function() return ee.DistanceCM end, nil)
        if v and d and v > 0 and d > 0 then
            out[#out + 1] = { d = d / 100000, v = math.floor(v * 3.6 + 0.5) }
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

-- Spielerfahrzeug: das Fahrzeug, dessen naechstes Limit zur HUD-Leiste passt
local function playerVehicle(hud)
    -- Spielerfahrzeug: Fahrzeug, dessen Streckenabfrage zur HUD-Leiste passt (die ersten bis zu 2 Limits);
    -- bei mehreren Treffern das der Kamera naechste. Alle 15 s neu geprueft, solange das HUD Limits zeigt.
    local now = os.clock()
    local havePv = L.pv and L.pv:IsValid()
    if havePv and (now - (L.pvCheck or 0) < 15 or #hud == 0) then return L.pv end
    if #hud == 0 then return nil end
    if now - (L.pvFind or 0) < 5 then return havePv and L.pv or nil end
    L.pvFind = now
    L.pvCheck = now
    local cam = getCameraLocation()
    local all = FindAllOf("RailVehicleComponent") or {}
    local best, bestD, bestNm, nMatch = nil, nil, nil, 0
    for _, c in ipairs(all) do
        if c:IsValid() then
            local ql = queryLimits(c)
            local ok = ql and ql[1] and ql[1].v == hud[1].v and math.abs(ql[1].d - hud[1].d) < 0.03
            if ok and hud[2] and ql[2] then
                ok = ql[2].v == hud[2].v and math.abs(ql[2].d - hud[2].d) < 0.05
            end
            if ok then
                nMatch = nMatch + 1
                local owner = safe(function() return c:GetOwner() end, nil)
                local loc = owner and safe(function() return owner:K2_GetActorLocation() end, nil)
                local dd = (cam and loc) and dist(cam, loc) or 1e12
                if not bestD or dd < bestD then
                    best, bestD = c, dd
                    bestNm = owner and safe(function() return owner:GetFullName() end, "") or ""
                end
            end
        end
    end
    if best then
        if best ~= L.pv then
            L.pv = best
            L.lzbAt = nil
            L.vmax = nil
            print("[EBuLa] Spielerfahrzeug: " .. tostring(bestNm) .. string.format(" (%d Treffer, %.0f cm)", nMatch, bestD) .. "\n")
        end
        return L.pv
    end
    return havePv and L.pv or nil
end

local function trackStationsRaw()
    if not (L.pc and L.pc:IsValid()) then return {} end
    local td = {}
    if not pcall(function() L.pc:GetTrackData(td) end) then return {} end
    local best = {}
    for _, an in ipairs({ "Stations", "Markers" }) do
        local arr = td[an]
        for i = 1, (type(arr) == "table" and #arr or 0) do
            local e = arr[i]
            local ee = safe(function() return e:get() end, nil) or e
            local nm = safe(function() return ee.StationName:ToString() end, "")
            if nm == "" then nm = safe(function() return ee.MarkerName:ToString() end, "") end
            local d = safe(function() return ee.DistanceToStationCM end, nil)
            if nm ~= "" and d and d > 0 then
                nm = nm:gsub("%s+Bstg%s+%d+", ""):gsub("%s+Gleis%s+%d+", ""):gsub("%s+%d+$", ""):gsub("%s+nach%s+.*$", "")
                local cn = cleanName(nm)
                local key = cn:lower()
                if not best[key] or d / 100000 < best[key].d then
                    best[key] = { name = cn, d = d / 100000 }
                end
            end
        end
    end
    local out = {}
    for _, v in pairs(best) do out[#out + 1] = v end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

-- Streckendaten nur alle 8 s neu lesen (teuer); dazwischen Entfernungen mit der gefahrenen Strecke fortschreiben
local function trackStations()
    local now = os.clock()
    local loc = getCameraLocation()
    if not L.tsList or now - (L.tsAt or 0) > 8 then
        local raw = trackStationsRaw()
        local moved0 = (loc and L.tsLoc) and (dist(loc, L.tsLoc) / 100000) or 0
        -- Halte, die das Spiel gerade nicht mehr liefert, aber noch voraus liegen, behalten (klebend)
        local have = {}
        for _, t in ipairs(raw) do have[nrm(t.name)] = true end
        for _, t in ipairs(L.tsList or {}) do
            local d = t.d - moved0
            if not have[nrm(t.name)] and d > 0.2 and (now - (L.tsAt or 0)) < 120 then
                raw[#raw + 1] = { name = t.name, d = d }
            end
        end
        table.sort(raw, function(a, b) return a.d < b.d end)
        L.tsList, L.tsAt = raw, now
        L.tsLoc = loc and { X = loc.X, Y = loc.Y, Z = loc.Z } or nil
        return L.tsList
    end
    local moved = (loc and L.tsLoc) and (dist(loc, L.tsLoc) / 100000) or 0
    local out = {}
    for _, t in ipairs(L.tsList) do
        local d = t.d - moved
        if d > 0 then out[#out + 1] = { name = t.name, d = d } end
    end
    return out
end

-- LZB/GNT-Zustand des Spielerfahrzeugs (nur lesen, alle 2 s, gecachte Objekte)
local function lzbNum(obj, name)
    local out = {}
    if not pcall(function() obj[name](obj, out) end) then return nil end
    for _, v in pairs(out) do
        if type(v) == "userdata" then v = safe(function() return v:get() end, nil) end
        if type(v) == "number" then return v end
    end
    return nil
end

local function lzbLive()
    local now = os.clock()
    if L.lzbAt and now - L.lzbAt < 2 then return L.lzbText or "" end
    L.lzbAt = now
    local text = ""
    local ok = pcall(function()
        if not (L.pv and L.pv:IsValid()) then return end
        local actor = L.pv:GetOwner()
        if not (actor and actor:IsValid()) then return end
        local function okObj(o) return o ~= nil and safe(function() return o:IsValid() end, false) end
        local pzb = safe(function() return actor.PZB_Service_V3 end, nil)
        if not okObj(pzb) then pzb = safe(function() return actor.PZB_V2 end, nil) end
        if not okObj(pzb) then pzb = nil end
        local svc = safe(function() return actor.LZB_Service end, nil)
        if not okObj(svc) then svc = safe(function() return actor.LZB end, nil) end
        if not okObj(svc) then svc = nil end
        local lzb = pzb and safe(function() return pzb.bIsLZB_Active end, nil) == true
        if not lzb and svc then
            local o = {}
            if pcall(function() svc.LZB_GetIsActive(svc, o) end) then
                for _, v in pairs(o) do
                    if type(v) == "userdata" then v = safe(function() return v:get() end, nil) end
                    if v == true then lzb = true end
                end
            end
        end
        local gnt = pzb and safe(function() return pzb.bIsGNT_Active end, nil) == true
        local parts = {}
        if lzb then
            local t = "LZB"
            local v = svc and lzbNum(svc, "LZB_GetExpectedTargetSpeed")
            local d = svc and lzbNum(svc, "LZB_GetTargetSpeedDistance")
            if v and d and d > 50 and v < 1000 then
                local km = math.floor(d / 100 + 0.5) / 10
                t = string.format("LZB %d in %s km", math.floor(v * 3.6 + 0.5), tostring(km):gsub("%.", ","))
            end
            parts[#parts + 1] = t
        end
        if gnt then parts[#parts + 1] = "GNT" end
        text = table.concat(parts, "  ")
    end)
    L.lzbText = ok and text or ""
    return L.lzbText
end


local function buildLiveData()
    if not L.inited then return nil end
    local camLoc = getCameraLocation()
    local dMarker
    local desc, hudDist, hudTm = hudObjective()
    local synced = false
    if desc and desc ~= "" then
        synced = syncStopIndex(desc, hudTm)
        local num, unit = (hudDist or ""):match("([%d%.,]+)%s*(%a+)")
        if num then
            local v = tonumber((num:gsub(",", ".")))
            if v then dMarker = (unit:lower() == "m") and v / 1000 or v end
        end
    end
    -- Halt-Ziel des Spiels, das nicht im Fahrplan steht (z.B. "An einem Ort anhalten" ohne Zeit): als naechsten Halt zeigen
    local hudStop
    if desc and desc ~= "" and not synced and (hudTm == nil or hudTm == "" or hudTm:find("%-", 1, false)) then
        local nm = desc:gsub("[%s%-]+$", "")
        nm = nm:gsub("%s+[Bb]ahnsteig.*$", ""):gsub("%s+[Bb]stg.*$", ""):gsub("%s+[Gg]leis.*$", ""):gsub("%s+[Pp]latform.*$", "")
        if nm ~= "" then hudStop = { name = nm } end
    end
    dMarker = dMarker or liveMarker(camLoc)

    -- Fahrhilfe
    if not (L.widget and L.widget:IsValid()) then L.widget = (FindAllOf("TS2DriverAidWidget") or {})[1] end
    if not (L.pc and L.pc:IsValid()) then L.pc = FindFirstOf("PlayerController") end
    local cur, nxt, dNext, dSig
    if L.widget and L.pc then
        local d = {}
        if pcall(function() L.widget:GetDriverAidData(L.pc, d) end) then
            cur = safe(function() return math.floor(d.SpeedLimit.Value * 3.6 + 0.5) end, nil)
            nxt = safe(function() return math.floor(d.NextSpeedLimit.Value * 3.6 + 0.5) end, nil)
            dNext = safe(function() return d.DistanceToNextSpeedLimit / 100000 end, nil)
            dSig = safe(function() return d.DistanceToSignal / 100000 end, nil)
        end
    end
    cur = cur or 0

    -- kommende Tempolimits aus den HUD-Streifen-Widgets (wie "Entfernung"-Leiste)
    local limits = hudSpeedLimits()
    local hudL = {}
    for i, l in ipairs(limits) do hudL[i] = { d = l.d, v = l.v } end
    local pv = playerVehicle(limits)
    local farKnown = false
    if pv then
        local ql = queryLimits(pv)
        if ql and #ql > 0 then
            limits = ql farKnown = true
            local cp = {}
            for i, l in ipairs(ql) do cp[i] = { d = l.d, v = l.v } end
            L.limCache = { list = cp, at = os.clock(), loc = camLoc and { X = camLoc.X, Y = camLoc.Y, Z = camLoc.Z } or nil }
        elseif L.limCache and os.clock() - L.limCache.at < 15 then
            -- Abfrage kurz ausgefallen: letzte Liste mit gefahrener Strecke fortschreiben
            local mv = (camLoc and L.limCache.loc) and (dist(camLoc, L.limCache.loc) / 100000) or 0
            local ex = {}
            for _, l in ipairs(L.limCache.list) do
                if l.d - mv > 0.02 then ex[#ex + 1] = { d = l.d - mv, v = l.v } end
            end
            if #ex > 0 then limits = ex farKnown = true end
        end
    end
    if #limits == 0 and nxt and dNext and nxt ~= cur and dNext > 0.02 then
        limits[1] = { d = dNext, v = nxt }
    end
    -- Limits aus dem HUD-Streifen (enthaelt auch Signal-/Weichenbeschraenkungen, die die Streckenabfrage nicht kennt)
    if farKnown and #hudL > 0 then
        local merged, added = {}, false
        for _, l in ipairs(limits) do merged[#merged + 1] = { d = l.d, v = l.v } end
        for _, h in ipairs(hudL) do
            local known = false
            for _, l in ipairs(merged) do
                if l.v == h.v and math.abs(l.d - h.d) < 0.15 then known = true break end
            end
            if not known then merged[#merged + 1] = { d = h.d, v = h.v } added = true end
        end
        if added then
            table.sort(merged, function(a, b) return a.d < b.d end)
            limits = merged
        end
    end
    if DEBUG then
        local function fmt(t)
            local o = {}
            for _, l in ipairs(t or {}) do o[#o + 1] = string.format("%d@%.2f", l.v, l.d) end
            return table.concat(o, " ")
        end
        local line = "HUD[" .. fmt(hudL) .. "] ABF[" .. fmt(L.limCache and L.limCache.list) .. "] ERG[" .. fmt(limits) .. "] cur=" .. tostring(cur)
        if line ~= L.limLogLast and os.clock() - (L.limLogAt or 0) > 4 then
            L.limLogLast = line L.limLogAt = os.clock()
            local f = io.open("ebula_limits_log.txt", "a")
            if f then f:write(os.date("%H:%M:%S ") .. line .. "\n") f:close() end
        end
    end
    -- naechstes Limit der Fahrhilfe (enthaelt auch Signal-/Weichenbeschraenkungen wie "80"), falls die Streckenabfrage es nicht kennt
    if nxt and dNext and nxt > 0 and nxt ~= cur and dNext > 0.02 and #limits > 0 then
        local known = false
        for _, l in ipairs(limits) do
            if l.v == nxt and math.abs(l.d - dNext) < 0.15 then known = true break end
        end
        if not known then
            local merged = {}
            for _, l in ipairs(limits) do merged[#merged + 1] = { d = l.d, v = l.v } end
            merged[#merged + 1] = { d = dNext, v = nxt }
            table.sort(merged, function(a, b) return a.d < b.d end)
            limits = merged
        end
    end
    -- Hoechstgeschwindigkeit des Fahrzeugs: hoehere Streckenlimits sind fuer diesen Zug ohne Belang
    if not L.vmax and pv then
        local nm = safe(function() return pv:GetOwner():GetFullName() end, "")
        if nm:find("BR101", 1, true) then L.vmax = 200
        elseif nm:find("BR412", 1, true) then L.vmax = 250 end
    end
    if L.vmax then
        for _, l in ipairs(limits) do if l.v > L.vmax then l.v = L.vmax end end
        if cur > L.vmax then cur = L.vmax end
    end
    local ev = {}
    local prevV = cur
    local maxLim = math.max(1, E.NROWS - 3 - math.max(0, #L.stops - L.idx))
    for _, l in ipairs(limits) do
        if l.d > 0.02 and l.v ~= prevV and #ev < maxLim then
            ev[#ev + 1] = { d = l.d, name = "" }
        end
        prevV = l.v
    end
    -- Betriebsstellen mit echter Streckenentfernung aus dem Spiel
    if L.showSignal and dSig and dSig > 0.02 then ev[#ev + 1] = { d = dSig, name = "Signal" } end
    local tsts = trackStations()
    -- Position schlaegt Uhr: der fruehste Fahrplanhalt, der noch voraus liegt, ist der naechste Halt
    for i = 1, (synced and 0 or #L.stops) do   -- Ziel-Anzeige des Spiels hat Vorrang
        local a = nrm(L.stops[i].name)
        local hit = false
        for _, t in ipairs(tsts) do
            local b = nrm(t.name)
            if a == b or a:find(b, 1, true) == 1 or b:find(a, 1, true) == 1 then hit = true break end
        end
        if hit then
            if L.idx ~= i then print("[EBuLa] Naechster Halt (Position): " .. L.stops[i].name .. "\n") end
            L.idx = i
            break
        end
    end
    local used = {}
    local function matchStop(name)
        local a = nrm(name)
        for k, t in ipairs(tsts) do
            local b = nrm(t.name)
            if not used[k] and (a == b or a:find(b, 1, true) == 1 or b:find(a, 1, true) == 1) then
                used[k] = true
                return t.d
            end
        end
        return nil
    end
    local st = L.stops[L.idx]
    if hudStop then
        local dh = matchStop(hudStop.name)
        ev[#ev + 1] = { d = dMarker or dh or 1e9, name = hudStop.name, halt = true }
    end
    if st then
        local dd = matchStop(st.name)
        if dd and not hudStop then dMarker = dd end
        ev[#ev + 1] = { d = hudStop and (dd or 1e9) or dMarker or 1e9, name = st.name, an = fmtTenth(st.an), ab = fmtTenth(st.ab), halt = true }
    end
    local laterPlain = {}
    for i = L.idx + 1, #L.stops do
        local s2 = L.stops[i]
        local dd = matchStop(s2.name)
        if dd then
            ev[#ev + 1] = { d = dd, name = s2.name, an = fmtTenth(s2.an), ab = fmtTenth(s2.ab), halt = true }
        else
            laterPlain[#laterPlain + 1] = s2
        end
    end
    for k, t in ipairs(tsts) do
        if not used[k] then ev[#ev + 1] = { d = t.d, name = t.name } end
    end
    table.sort(ev, function(a, b) return a.d < b.d end)

    local rows = { { km = 0.0, name = "" } }
    for _, e in ipairs(ev) do
        e.km = e.d < 1e8 and (math.floor(e.d * 10 + 0.5) / 10) or nil
        rows[#rows + 1] = e
    end
    for _, s2 in ipairs(laterPlain) do
        rows[#rows + 1] = { name = s2.name, an = fmtTenth(s2.an), ab = fmtTenth(s2.ab), halt = true }
    end
    -- Eintraege gleichmaessig ueber das ganze Display verteilen (letzte Zeile = ganz oben)
    local real = math.min(#rows, E.NROWS)
    if real > 1 and real < E.NROWS then
        local gaps = E.NROWS - real
        local out = { rows[1] }
        for k = 2, real do
            local g = math.floor(gaps * (k - 1) / (real - 1)) - math.floor(gaps * (k - 2) / (real - 1))
            for _ = 1, g do out[#out + 1] = { name = "" } end
            out[#out + 1] = rows[k]
        end
        rows = out
    end

    -- Statuszeile: Soll-Ankunft und Restzeit
    local status = ""
    local now = nowSeconds()
    if hudStop then
        local dm = dMarker
        local dt = dm and (dm < 1 and string.format("%d m", math.floor(dm * 1000 + 0.5))
                           or (string.format("%.1f", dm):gsub("%.", ",") .. " km")) or ""
        status = hudStop.name .. (dt ~= "" and (" in " .. dt) or "")
    elseif st and now and (st.an or st.ab) then
        local soll = st.an or st.ab
        local rest = soll - now
        local sign = rest < 0 and "-" or ""
        rest = math.abs(rest)
        status = string.format("%s an %s  Rest %s%02d:%02d", st.name, fmtTenth(soll),
            sign, math.floor(rest / 60), math.floor(rest % 60))
    end

    local speeds = { { from = 0.0, v = cur } }
    prevV = cur
    for _, l in ipairs(limits) do
        if l.d > 0.02 and l.v ~= prevV then
            speeds[#speeds + 1] = { from = math.floor(l.d * 10 + 0.5) / 10, v = l.v }
        end
        prevV = l.v
    end

    return {
        live = true,
        farKnown = farKnown,
        zugnr = (E.regio and (L.zugnr == "" or L.zugnr == "ICE")) and "RE" or L.zugnr,
        titel = (function()
            local z = (L.final ~= "") and L.final or (hudStop and hudStop.name or "")
            return (z ~= "") and ("nach " .. z) or ""   -- ohne bekanntes Ziel kein verwaistes "nach"
        end)(),
        status = status,
        rows = rows,
        speeds = speeds,
        naechsterHalt = hudStop and hudStop.name or (st and st.name or ""),
        lzb = lzbLive(),
    }
end

-- Struktur-Schluessel: aendert sich nur, wenn die Tabelle neu aufgebaut werden muss
-- (Halte, Betriebsstellen, Bandabschnitte). Kilometer und Restzeit laufen separat.
local function dataKey(d, noBand)
    local p = { tostring(d.zugnr), tostring(d.titel), tostring(d.naechsterHalt), tostring(L.showSignal), tostring(d.live) }
    local n = math.min(#d.rows, E.NROWS)
    local bv = (not noBand) and bandValues(d, n) or nil
    for i = 1, n do
        local r = d.rows[i]
        p[#p + 1] = (r.km and "k" or "-") .. tostring(r.name) .. (r.halt and "H" or "") ..
                    tostring(r.an) .. tostring(r.ab) .. (bv and tostring(bv[i]) or "")
    end
    if not noBand then
        local nc = d.speeds[2]
        p[#p + 1] = nc and tostring(nc.v) or "-"
    end
    return table.concat(p, "|")
end

-- nur Texte aktualisieren (SetText nur bei Aenderung)
local function setIfChanged(lbl, old, new)
    if new == nil or old == new then return old, false end
    if lbl and lbl:IsValid() then lbl:SetText(FText(new)) end
    return new, true
end

local function updateDynamic(d)
    local changed = false
    local n = math.min(#d.rows, E.NROWS)
    for i = 1, n do
        local r, h = d.rows[i], ebula.kmLbl and ebula.kmLbl[i]
        if r.km and h then
            local ip, dp = kmParts(r.km)
            local c1, c2
            h.ipS, c1 = setIfChanged(h.ip, h.ipS, ip)
            h.dpS, c2 = setIfChanged(h.dp, h.dpS, dp)
            if c1 or c2 then changed = true end
        end
    end
    local c
    if ebula.hdrLbl then
        ebula.hdrS, c = setIfChanged(ebula.hdrLbl, ebula.hdrS, headerText(d))
        changed = changed or c
    end
    if ebula.lzbLbl then
        ebula.lzbS, c = setIfChanged(ebula.lzbLbl, ebula.lzbS, (d.lzb and d.lzb ~= "") and d.lzb or " ")
        changed = changed or c
    end
    if ebula.statusLbl then
        ebula.statusS, c = setIfChanged(ebula.statusLbl, ebula.statusS, d.status)
        changed = changed or c
    end
    return changed
end

local function liveTick()
    if not L.active then return end
    L.tick = L.tick + 1
    if L.tick % 3 ~= 0 then return end
    if not (ebula.page and ebula.page:IsValid()) then L.active = false return end
    local data = buildLiveData()
    if not data then return end
    local key = dataKey(data)
    if key == L.lastKey then
        -- gleiche Struktur: nur Zahlen/Zeiten austauschen, nichts neu erzeugen
        local ok, changed = pcall(updateDynamic, data)
        if ok and changed and L.comp and L.comp:IsValid() then safe(function() L.comp:RequestRedraw() return true end) end
        return
    end
    -- Der Neuaufbau erzeugt hunderte Widgets und belastet das Spiel. Aendert sich nur das Geschwindigkeitsband
    -- (Zeilen gleich), reicht es, Zahlen laufend zu aktualisieren und das Band hoechstens alle 10 s neu zu zeichnen.
    local nowT = os.clock()
    local rk = dataKey(data, true)
    if L.lastKey ~= "" and rk == L.lastRowsKey and nowT - (L.lastBuild or 0) < 10 then
        local ok, changed = pcall(updateDynamic, data)
        if ok and changed and L.comp and L.comp:IsValid() then safe(function() L.comp:RequestRedraw() return true end) end
        return
    end
    if DEBUG then
        local what = ""
        if rk ~= L.lastRowsKey then
            local function split(x) local t = {} for w in (x or ""):gmatch("[^|]*") do t[#t + 1] = w end return t end
            local o, n = split(L.lastRowsKey), split(rk)
            for i = 1, math.max(#o, #n) do
                if o[i] ~= n[i] then what = " Feld " .. i .. ": '" .. tostring(o[i]) .. "' -> '" .. tostring(n[i]) .. "'" break end
            end
        end
        print("[EBuLa] Neuaufbau (" .. (rk == L.lastRowsKey and "Band" or "Zeilen") .. ", " ..
              string.format("%.1f", nowT - (L.lastBuild or nowT)) .. " s seit letztem)" .. what .. "\n")
    end
    L.lastKey, L.lastRowsKey, L.lastBuild = key, rk, nowT
    buildEbula(ebula.page, data)
    if DEBUG then print(string.format("[EBuLa] Aufbau dauerte %.0f ms\n", (os.clock() - nowT) * 1000)) end
    ebula.lastDate, ebula.lastTime = nil, nil
    updateClock()
    if L.comp and L.comp:IsValid() then safe(function() L.comp:RequestRedraw() return true end) end
end

local function runBuildEbula(auto)
    local comp = findEbulaComponent()
    if not comp then if not auto then print("[EBuLa] Kein EbuLa-Display gefunden.\n") end return end
    local uw = safe(function() return comp:GetUserWidgetObject() end, nil)
    local page = uw and getEbulaPage(uw)
    if not page or not page:IsValid() then if not auto then print("[EBuLa] EbuLa-Seite nicht gefunden.\n") end return end
    L.comp = comp
    local data = DEMO2
    ebula.page = page
    local ok, why = true, nil
    if not L.inited then ok, why = initLive() end
    if ok then
        data = buildLiveData() or DEMO2
        L.active = (data ~= DEMO2)
    elseif auto then
        return
    else
        print("[EBuLa] Live nicht moeglich (" .. tostring(why) .. "), zeige Beispieldaten\n")
        L.active = false
    end
    if auto and data == DEMO2 then return end   -- Autostart nur mit echten Live-Daten
    buildEbula(page, data)
    L.lastKey = data.rows and dataKey(data) or ""
    L.lastRowsKey = data.rows and dataKey(data, true) or ""
    L.lastBuild = os.clock()
    ebula.lastDate, ebula.lastTime = nil, nil
    updateClock()
    safe(function() comp:RequestRedraw() return true end)
    print("[EBuLa] EBuLa aufgebaut (" .. (L.active and "LIVE" or "Demo") .. ")\n")
end

-- Autostart: alle 5 s pruefen, ob eine BR-412-EBuLa da ist und Live-Daten vorliegen
local autoTick = 0
local wasOutside = false
local function autoStart()
    autoTick = autoTick + 1
    -- Strecken- oder Szenariowechsel erkennen und alte Fahrplandaten verwerfen (Heinz; hier nur alle 3 s geprueft)
    if autoTick % 3 == 0 then
        local sm = FindFirstOf("ScenarioManagerActor")
        local smName = (sm and sm:IsValid()) and safe(function() return sm:GetFullName() end, "") or ""
        if smName ~= "" and smName ~= L.smName then
            L.smName = smName
            L.inited, L.active, L.lastKey, L.lastRowsKey, L.tsList, L.stops = false, false, "", "", nil, {}
            ebula.clockTb, ebula.lastClockRaw = nil, nil
        end
    end
    -- Tasten-Haken: erst alle 3 s versuchen, nach 20 Fehlversuchen nur noch alle 30 s (Klasse existiert nur bei passendem Fahrzeug)
    local hookEvery = (autoTick > 60) and 30 or 3
    if not btnHooked and hookButtons and autoTick % hookEvery == 0 then pcall(hookButtons) end
    if not btn101 and hookButtons101 and autoTick % hookEvery == 0 then pcall(hookButtons101) end
    -- Kamera-Wechsel (Aussenkamera <-> Fuehrerstand) sofort erkennen (Heinz)
    local camLoc = getCameraLocation()
    if camLoc and L.comp and L.comp:IsValid() then
        local dc = safe(function() return dist(L.comp:K2_GetComponentLocation(), camLoc) end, 9999)
        if dc > 350 then
            wasOutside = true
            return
        elseif wasOutside then
            wasOutside = false
            L.active = false
            L.lastKey = ""
            runBuildEbula(true)
            return
        end
    end
    if L.active then
        -- Wachhund: Aussenkamera/Szenenwechsel erzeugt das Display neu -> Tabelle ist weg
        if autoTick % 3 ~= 0 then return end
        local gone = not (ebula.canvas and ebula.canvas:IsValid()) or not (ebula.page and ebula.page:IsValid())
        if not gone then
            gone = safe(function()
                local par = ebula.canvas:GetParent()
                return not (par and par:IsValid())
            end, false)
        end
        if not gone and autoTick % 15 == 0 then
            -- Seite des bekannten Displays mit unserer vergleichen (ohne teure Suche ueber alle Widgets)
            local uw = L.comp and L.comp:IsValid() and safe(function() return L.comp:GetUserWidgetObject() end, nil)
            local page = uw and getEbulaPage(uw)
            if not (page and page:IsValid()) then gone = true
            elseif page:GetFullName() ~= ebula.page:GetFullName() then gone = true end
        end
        if not gone then return end
        L.active = false
        L.lastKey = ""
        L.tsList = nil
        print("[EBuLa] Display neu erzeugt, baue EBuLa neu auf\n")
        return
    end
    if autoTick % 10 ~= 0 then return end   -- Suche nach dem Display nur alle 10 s
    runBuildEbula(true)
end

-- Der Takt reiht nur dann einen neuen Durchlauf ein, wenn der letzte schon gelaufen ist.
-- Sonst staut sich beim Laden eines Szenarios (Spielthread blockiert) eine Schlange auf,
-- die danach auf einmal abgearbeitet wird.
local tickPending, tickSince = false, 0
LoopAsync(1000, function()
    if tickPending and os.clock() - tickSince < 10 then return false end
    tickPending, tickSince = true, os.clock()
    ExecuteInGameThread(function()
        pcall(updateClock)
        pcall(liveTick)
        pcall(autoStart)
        tickPending = false
    end)
    return false
end)

local function runTextTest()
    local comp = findEbulaComponent()
    if not comp then print("[EBuLa] Kein EbuLa-Display gefunden.\n") return end
    local uw = safe(function() return comp:GetUserWidgetObject() end, nil)
    if not uw or not uw:IsValid() then print("[EBuLa] Kein UserWidget.\n") return end

    local msg = "EBuLa-Test  ICE 4  " .. os.date("%H:%M:%S")

    if testText and testText:IsValid() then
        testText:SetText(FText(msg))
        print("[EBuLa] Testtext aktualisiert: " .. msg .. "\n")
        return
    end

    local panel, tree = findPanel(uw, 0)
    if not panel then print("[EBuLa] Kein Panel im Widget-Baum gefunden.\n") return end
    print("[EBuLa] Panel: " .. className(panel) .. " " .. panel:GetFullName() .. "\n")

    local tbClass = StaticFindObject("/Script/UMG.TextBlock")
    if not tbClass or not tbClass:IsValid() then print("[EBuLa] TextBlock-Klasse fehlt.\n") return end

    local tb = StaticConstructObject(tbClass, tree or uw, FName("EBuLaTestText"))
    if not tb or not tb:IsValid() then print("[EBuLa] TextBlock konnte nicht erzeugt werden.\n") return end
    tb:SetText(FText(msg))
    local slot = panel:AddChild(tb)
    safe(function() comp:SetVisibility(true, true) return true end)
    safe(function() comp:RequestRedraw() return true end)
    testText = tb
    print("[EBuLa] Testtext eingefuegt (Slot: " .. ((slot and slot:IsValid()) and className(slot) or "nil") .. ")\n")
end


---------------------------------------------------------------------------
-- Strg+Alt+P: Live-Daten-Sonde (nur lesen) -> ebula_live.txt
---------------------------------------------------------------------------
local function str(v)
    if v == nil then return "nil" end
    local t = type(v)
    if t == "number" or t == "boolean" or t == "string" then return tostring(v) end
    local ok, r = pcall(function() return v:ToString() end)
    if ok and r then return tostring(r) end
    ok, r = pcall(function() return v:get() end)
    if ok and r ~= nil and type(r) ~= "userdata" then return tostring(r) end
    return tostring(v)
end

local function try(label, fn)
    local ok, res = pcall(fn)
    if ok then log("  " .. label .. " = " .. str(res)) return res end
    log("  " .. label .. " -> FEHLER: " .. tostring(res):sub(1, 120))
    return nil
end

local function dumpResult(label, r, fn)
    log("   " .. label .. ": " .. type(r))
    local function walk(arr, prefix)
        local n = arrayCount(arr)
        log("   " .. prefix .. " Array: " .. n)
        for k = 1, math.min(n, 20) do log(string.format("   %s[%d] %s", prefix, k, fn(arr[k]))) end
    end
    if type(r) == "table" then
        for k, e in pairs(r) do
            log("   " .. label .. " key=" .. tostring(k) .. " typ=" .. type(e) .. " " .. str(e))
            if type(e) == "userdata" then
                local inner = safe(function() return e:get() end, nil)
                if inner ~= nil and type(inner) == "userdata" and arrayCount(inner) >= 0 then
                    walk(inner, label .. ".get")
                elseif arrayCount(e) >= 0 then walk(e, label .. "." .. tostring(k))
                else
                    log("     get() = " .. type(inner) .. " " .. str(inner))
                    log("     " .. fn(e))
                end
            elseif type(e) == "table" then
                for k2, e2 in pairs(e) do
                    log("     sub " .. tostring(k2) .. " " .. type(e2) .. " " .. fn(e2))
                end
            end
        end
    elseif type(r) == "userdata" then
        walk(r, label)
    end
end

local function detailService(tt, svc, name, svcIdx)
    local ci = safe(function() return svc.CurrentInstructionIndex end, 0)
    log("   CurrentInstructionIndex = " .. tostring(ci))
    log("   Verspaetung (s) = " .. str(tsSec(safe(function() return svc.EstimatedLateness end))))
    log("   LateState = " .. str(safe(function() return svc.CurrentInstructionState.LateState end)))
    log("   Spielzeit-Check: Start " .. dtStr(safe(function() return svc.StartTime end)))
    log("   DistanceOnPath (cm) = " .. str(safe(function() return svc.PathFollower.DistanceOnPath end)))
    log("   PathLength (cm)     = " .. str(safe(function() return svc.CurrentPath.PathLength end)))
    log("   bOffPath            = " .. str(safe(function() return svc.PathFollower.bOffPath end)))
    log("   MinimumNodeIndex    = " .. str(safe(function() return svc.PathFollower.MinimumNodeIndex end)))
    log("   ServiceTime         = " .. str(safe(function() return svc.ServiceTime end)))
    log("   InstrNodeIdx.Num    = " .. str(arrayCount(safe(function() return svc.CurrentPath.InstructionNodeIndices end))))
    local cam = getCameraLocation()
    if cam then log(string.format("   Kamera X=%.0f Y=%.0f Z=%.0f", cam.X, cam.Y, cam.Z)) end

    -- Fahrplan direkt aus der Definition lesen
    local defn = safe(function() return tt.Definition end, nil)
    local dsvcs = defn and safe(function() return defn.Services end, nil) or nil
    local dsvc = nil
    if dsvcs then
        local cand = svcIdx and safe(function() return dsvcs[svcIdx + 1] end, nil) or nil
        if cand and safe(function() return cand.Name:ToString() end, "") == name then dsvc = cand end
        if not dsvc then
            local n = arrayCount(dsvcs)
            log("   Suche Definition (" .. n .. " Dienste) ...")
            for i = 1, n do
                local c = safe(function() return dsvcs[i] end, nil)
                if c and safe(function() return c.Name:ToString() end, "") == name then dsvc = c break end
            end
        end
    end
    if dsvc then
        local ins = safe(function() return dsvc.Instructions end, nil)
        local n = ins and arrayCount(ins) or -1
        log("   Definition gefunden. Instruktionen: " .. n)
        for k = 1, math.min(n, 80) do
            local e = ins[k]
            log(string.format("   I[%d%s] typ=%s | %s | halt=%s | an %s | ab %s | warte %s | sollAn=%s sollAb=%s",
                k - 1, (k - 1 == ci) and " <<<" or "",
                str(safe(function() return e.InstructionType end)),
                str(safe(function() return e.DestinationDisplayName end)),
                str(safe(function() return e.bIsStopping end)),
                hms(tsSec(safe(function() return e.ArrivalTime end))),
                hms(tsSec(safe(function() return e.CompletionTime end))),
                str(tsSec(safe(function() return e.WaitingTime end))),
                str(safe(function() return e.bHasScheduledArrivalTime end)),
                str(safe(function() return e.bHasScheduledCompletionTime end))))
        end
    else
        log("   Definition fuer " .. name .. " NICHT gefunden (Definition " .. type(defn) .. ")")
    end

    local out = {}
    local ok2, a1, a2 = pcall(function() return tt:GetInstructionExpectedArrivalTime(FName(name), ci, out) end)
    log("   ExpArrival ok=" .. tostring(ok2) .. " r1=" .. str(a1) .. " r2=" .. type(a2))
    for k, v in pairs(out) do log("     out." .. tostring(k) .. " = " .. dtStr(v)) end
    if type(a2) == "userdata" then log("     r2 = " .. dtStr(a2)) end
    local out2 = {}
    local ok3, b1, b2 = pcall(function() return tt:GetInstructionDueArrivalTime(FName(name), ci, out2) end)
    log("   DueArrival ok=" .. tostring(ok3) .. " r1=" .. str(b1))
    for k, v in pairs(out2) do log("     out." .. tostring(k) .. " = " .. dtStr(v)) end
    if type(b2) == "userdata" then log("     r2 = " .. dtStr(b2)) end
end

local function dumpDefService(dsvc, ci)
    local ins = safe(function() return dsvc.Instructions end, nil)
    local n = ins and arrayCount(ins) or -1
    log("   Instruktionen: " .. n)
    for k = 1, math.min(n, 80) do
        local e = ins[k]
        log(string.format("   I[%d%s] typ=%s | %s / %s | halt=%s | an %s | ab %s | warte %s | sollAn=%s sollAb=%s",
            k - 1, (ci and k - 1 == ci) and " <<<" or "",
            str(safe(function() return e.InstructionType end)),
            str(safe(function() return e.Destination.Name:ToString() end)),
            str(safe(function() return e.DestinationDisplayName end)),
            str(safe(function() return e.bIsStopping end)),
            hms(tsSec(safe(function() return e.ArrivalTime end))),
            hms(tsSec(safe(function() return e.CompletionTime end))),
            str(tsSec(safe(function() return e.WaitingTime end))),
            str(safe(function() return e.bHasScheduledArrivalTime end)),
            str(safe(function() return e.bHasScheduledCompletionTime end))))
    end
end

local function scenarioProbe()
    log("[2] Szenario")
    local sm = FindFirstOf("ScenarioManagerActor")
    if not (sm and sm:IsValid()) then log("  kein ScenarioManagerActor") return end
    log("  " .. sm:GetFullName())
    local svcName = safe(function() return sm.TimetableServiceName:ToString() end, "?")
    log("  TimetableServiceName = " .. svcName)
    try("State", function() return sm.State end)
    try("CurrentFlowIndex", function() return sm.CurrentFlowIndex end)
    try("bUseStopAtMarkers", function() return sm.bUseStopAtMarkers end)
    try("ObjectiveFlowManagers.Num", function() return arrayCount(sm.ObjectiveFlowManagers) end)
    try("FormationName", function() return sm.FormationName:ToString() end)
    try("CurrentDrivenDistance", function() return sm.CurrentDrivenDistance end)

    local comp = FindFirstOf("ObjectiveComposerActor")
    if comp and comp:IsValid() then
        try("Composer.StartingServiceName", function() return comp.StartingServiceName:ToString() end)
        try("Composer.CachedServiceName", function() return comp.CachedServiceName:ToString() end)
        try("Composer.StartingInstructionIndex", function() return comp.StartingInstructionIndex end)
    end

    -- Marker (Halte, Wegpunkte)
    local markers = FindAllOf("ObjectiveMarkerActor") or {}
    log("  ObjectiveMarkerActor: " .. #markers)
    for i, m in ipairs(markers) do
        if i > 25 then break end
        if m:IsValid() then
            local loc = safe(function() return m:K2_GetActorLocation() end, nil)
            log(string.format("   M[%d] %s  (%s)", i, className(m),
                loc and string.format("%.0f,%.0f,%.0f", loc.X, loc.Y, loc.Z) or "?"))
        end
    end

    -- Fahrplan-Definitionen durchsuchen; Szenario-Kuerzel (z.B. ScB) bevorzugen
    local tag = sm:GetFullName():match("_(Sc%a)_") or "?"
    log("  Szenario-Kuerzel: " .. tag)
    local defs = FindAllOf("RouteTimetableDefinition") or {}
    log("  RouteTimetableDefinition: " .. #defs)
    local found = {}
    for _, d in ipairs(defs) do
        if d:IsValid() then
            local dsvcs = safe(function() return d.Services end, nil)
            local n = dsvcs and arrayCount(dsvcs) or -1
            local dn = d:GetFullName():match("%.([%w_]+)$") or d:GetFullName()
            local hit = nil
            if n > 0 and n < 200 then
                for i = 1, n do
                    local c = safe(function() return dsvcs[i] end, nil)
                    if c and safe(function() return c.Name:ToString() end, "") == svcName then hit = c break end
                end
            end
            log("   Def " .. dn .. " | Dienste " .. n .. (hit and " | enthaelt " .. svcName or ""))
            if hit then found[#found + 1] = { name = dn, svc = hit } end
        end
    end
    local prefix = sm:GetFullName():match("%.([%w_]-)_Objectives") or tag
    log("  Praefix: " .. prefix)
    for _, f in ipairs(found) do
        if f.name:find(prefix, 1, true) == 1 then
            log("   -> Dienst in " .. f.name)
            dumpDefService(f.svc, nil)
            return
        end
    end
    for _, f in ipairs(found) do
        if f.name:find(tag, 1, true) then
            log("   -> Dienst in " .. f.name)
            dumpDefService(f.svc, nil)
            return
        end
    end
    if found[1] then log("   (kein Treffer fuer " .. tag .. ", nehme " .. found[1].name .. ")") dumpDefService(found[1].svc, nil) end
end

local function runLiveProbe()
    lines = {}
    log("=== EBuLa Live-Sonde v11 (einmalig) ===")
    local pc = FindFirstOf("PlayerController")
    log("[0f] Funktionen der EBuLa-Seite (Tasten?)")
    pcall(function()
        local seen = {}
        local targets = {}
        local pg = (ebula.page and ebula.page:IsValid()) and ebula.page or FindFirstOf("WBP_NWB_DB_BR412_EbuLa_C")
        log("  Seite: " .. str(pg and pg:IsValid() and pg:GetFullName() or nil))
        if pg and pg:IsValid() then
            targets[#targets + 1] = pg
            local lc = safe(function() return pg.WBP_NWB_DB_BR412_DD_LayoutController end, nil)
            if lc and lc:IsValid() then targets[#targets + 1] = lc end
        end
        for _, o in ipairs(targets) do
            local c = o:GetClass()
            local depth = 0
            while c and depth < 8 do
                local cn = c:GetFullName()
                if seen[cn] then break end
                seen[cn] = true
                log("  Klasse " .. cn)
                local okF, eF = pcall(function()
                    c:ForEachFunction(function(fn)
                        log("     fn " .. fn:GetFName():ToString())
                    end)
                end)
                if not okF then log("     (ForEachFunction: " .. tostring(eF):sub(1, 80) .. ")") end
                c = safe(function() return c:GetSuperStruct() end, nil)
                depth = depth + 1
                if c and c:GetFullName():find("/Script/UMG") then break end
            end
        end
    end)
    log("[0t] GetTrackData / DriverAid-Listen")
    local okT, errT = pcall(function()
        local td = {}
        local okc, ec = pcall(function() pc:GetTrackData(td) end)
        log("  GetTrackData call=" .. tostring(okc and "ok" or ec):sub(1, 100))
        for _, an in ipairs({ "Stations", "Markers" }) do
            local arr = td[an]
            local n = type(arr) == "table" and #arr or -1
            log("  " .. an .. " n=" .. n)
            for i = 1, math.min(n, 25) do
                local e = arr[i]
                local ee = safe(function() return e:get() end, nil) or e
                log(string.format("   [%d] %s distCM=%s dist2D=%s,%s type=%s marker=%s", i,
                    str(safe(function() return ee.StationName:ToString() end)),
                    str(safe(function() return ee.DistanceToStationCM end)),
                    str(safe(function() return ee.DistanceToStation.X end)),
                    str(safe(function() return ee.DistanceToStation.Y end)),
                    str(safe(function() return ee.MarkerType end)),
                    str(safe(function() return ee.MarkerName:ToString() end))))
            end
        end
        local th = td.TrackHeights
        log("  TrackHeights n=" .. str(type(th) == "table" and #th or -1))
        local w = (FindAllOf("TS2DriverAidWidget") or {})[1]
        if w then
            local d = {}
            pcall(function() w:GetDriverAidData(pc, d) end)
            for _, an in ipairs({ "NextSpeedLimits", "NextSignals" }) do
                local arr = d[an]
                local n = type(arr) == "table" and #arr or -1
                log("  DriverAid." .. an .. " n=" .. n)
                for i = 1, math.min(n, 12) do
                    local e = arr[i]
                    local ee = safe(function() return e:get() end, nil) or e
                    log(string.format("   [%d] v=%s dist=%s", i,
                        str(safe(function() return ee.Value.Value end) or safe(function() return ee.Value end)),
                        str(safe(function() return ee.DistanceToNextSpeedLimit end) or safe(function() return ee.DistanceToNextSignal end))))
                end
            end
        end
    end)
    if not okT then log("  TrackData-Fehler: " .. tostring(errT):sub(1, 200)) end
    log("[0s] Stationen")
    local okS0, errS0 = pcall(function()
        local camLoc = getCameraLocation()
        local sts = FindAllOf("StationComponent") or {}
        log("  StationComponents: " .. #sts)
        local rows = {}
        for i, st in ipairs(sts) do
            if st:IsValid() then
                local nm = str(safe(function() return st.StationName:ToString() end))
                local loc = safe(function() return st:K2_GetComponentLocation() end, nil)
                local d = (loc and camLoc) and dist(loc, camLoc) / 100000 or -1
                local np = safe(function() return arrayCount(st.Platforms) end, -1)
                local pn = {}
                for k = 1, math.min(np, 4) do
                    pn[#pn + 1] = str(safe(function() return st.Platforms[k].PlatformName:ToString() end))
                end
                rows[#rows + 1] = { d = d, s = string.format("   %-34s d=%.2f km  plat=%s [%s]  xyz=%s,%s,%s", nm, d, str(np),
                    table.concat(pn, ","),
                    loc and string.format("%.0f", loc.X) or "?", loc and string.format("%.0f", loc.Y) or "?", loc and string.format("%.0f", loc.Z) or "?") }
            end
        end
        table.sort(rows, function(a, b) return a.d < b.d end)
        for i, r in ipairs(rows) do if i <= 60 then log(r.s) end end
        local sm = FindFirstOf("StationManagerActor")
        log("  StationManager: " .. str(sm and safe(function() return arrayCount(sm.RegisteredStations) end)))
    end)
    if not okS0 then log("  Stationen-Fehler: " .. tostring(errS0):sub(1, 200)) end
    log("[0a] QueryTrackRestrictions")
    local okQ, errQ = pcall(function()
        local camLoc = getCameraLocation()
        log("  Pawn: " .. str(safe(function() return pc.Pawn:GetFullName() end)))
        local comps = FindAllOf("RailVehicleComponent") or {}
        log("  RailVehicleComponents: " .. #comps)
        for i, c in ipairs(comps) do
            if i > 3 then break end
            if c:IsValid() then
                local owner = safe(function() return c:GetOwner() end, nil)
                local oname = owner and safe(function() return owner:GetFullName():sub(-50) end, "?") or "?"
                local dd = "?"
                if owner and camLoc then
                    local l = safe(function() return owner:K2_GetActorLocation() end, nil)
                    if l then dd = string.format("%.0f", dist(l, camLoc) / 100) .. "m" end
                end
                local q = {
                    MaxSearchDistance = { Value = 500000.0 }, SearchDirection = 0,
                    bWholeFormation = false, MaxReturnedSignals = 5, SignalFlags = 3,
                    MaxReturnedSpeedLimits = 12, SpeedLimitFlags = 1,
                }
                local okc, ec = pcall(function() c:QueryTrackRestrictions(q) end)
                local fl = okc and q.FoundSpeedLimits or nil
                if i <= 2 then
                    log("      type(FoundSpeedLimits)=" .. type(fl) .. " str=" .. str(fl))
                    log("      #=" .. str(safe(function() return #fl end)) ..
                        " GetArrayNum=" .. str(safe(function() return fl:GetArrayNum() end)) ..
                        " type(FoundSignals)=" .. type(q.FoundSignals) .. " #sig=" .. str(safe(function() return #q.FoundSignals end)) ..
                        " [1]=" .. str(safe(function() return fl[1] end)))
                    for k, v in pairs(q) do log("      q." .. tostring(k) .. " = " .. tostring(v):sub(1, 60)) end
                end
                local n = okc and safe(function() return fl:GetArrayNum() end, nil) or nil
                if n == nil then n = safe(function() return #fl end, -1) end
                log(string.format("  [%d] %s dist=%s call=%s n=%s cur=%s", i, oname, dd, tostring(okc and "ok" or ec):sub(1, 80),
                    str(n), str(safe(function() return q.OutCurrentTrackSpeedLimit end))))
                if okc and n and n > 0 then
                    for k = 1, math.min(n, 8) do
                        local e = q.FoundSpeedLimits[k]
                        log(string.format("      v=%s m/s dist=%s cm type=%s",
                            str(safe(function() return e.SpeedLimitMS end)),
                            str(safe(function() return e.DistanceCM end)),
                            str(safe(function() return e.RestrictionType end))))
                    end
                end
            end
        end
    end)
    if not okQ then log("  Query-Fehler: " .. tostring(errQ):sub(1, 200)) end
    log("[0] HUDRouteInfoPanelWidget")
    local okP, errP = pcall(function()
        local panel = FindFirstOf("HUDRouteInfoPanelWidget_C")
        if not (panel and panel:IsValid()) then log("  KEIN Panel") return end
        log("  Panel: " .. panel:GetFullName())
        log("  MaxDist=" .. str(safe(function() return panel.MaximumDistanceShown end)) ..
            " Target=" .. str(safe(function() return panel.MaximumDistanceShownTarget end)) ..
            " Visible=" .. str(safe(function() return panel.SpeedLimitVisible end)))
        for _, cn in ipairs({ "HUDRouteInfoSpeedLimitWidget_C", "HUDRouteInfoMarkerWidget_C", "HUDRouteInfoSignaleWidget_C" }) do
            local all = safe(function() return FindAllOf(cn) end, nil) or {}
            log("  Klasse " .. cn .. " Instanzen=" .. #all)
            for i, w in ipairs(all) do
                if i > 8 then break end
                if i == 1 then
                    safe(function()
                        w:GetClass():ForEachProperty(function(p)
                            log("      prop " .. p:GetFName():ToString() .. " : " .. p:GetClass():GetFName():ToString())
                        end)
                        return true
                    end)
                end
                local vis = str(safe(function() return w:GetVisibility() end))
                log("   [" .. i .. "] " .. w:GetFullName():sub(-70) .. " vis=" .. vis)
                for _, f in ipairs({ "Speed Quant", "DistanceToNextSpeedLimit", "LookAheadDistance", "SpeedQuant", "Distance", "Speed" }) do
                    local v = safe(function() return w[f] end, nil)
                    if v ~= nil then
                        local vv = safe(function() return v.Value end, nil)
                        log("      " .. f .. " = " .. str(vv ~= nil and vv or v))
                    end
                end
                for _, tn in ipairs({ "TextBlock_28", "SpeedText", "Text", "DistanceText" }) do
                    local tb = safe(function() return w[tn] end, nil)
                    if tb and type(tb) == "userdata" then
                        log("      " .. tn .. " = " .. str(safe(function() return tb:GetText():ToString() end)))
                    end
                end
            end
        end
        for _, ov in ipairs({ "NextSpeeds", "NextMarker", "NextSignals" }) do
            local o = safe(function() return panel[ov] end, nil)
            local cnt = o and safe(function() return o:GetChildrenCount() end, -1) or -1
            log("  Overlay " .. ov .. " children=" .. str(cnt))
            for i = 0, (cnt or 0) - 1 do
                local c = safe(function() return o:GetChildAt(i) end, nil)
                if c and c:IsValid() then
                    log(string.format("   [%d] %s vis=%s", i, c:GetFullName():sub(-60), str(safe(function() return c:GetVisibility() end))))
                    for _, f in ipairs({ "Speed Quant", "DistanceToNextSpeedLimit", "LookAheadDistance", "AspectClass" }) do
                        local v = safe(function() return c[f] end, nil)
                        if v ~= nil then
                            local vv = safe(function() return v.Value end, nil)
                            log("      " .. f .. " = " .. str(vv ~= nil and vv or v))
                        end
                    end
                    for _, tn in ipairs({ "TextBlock_28", "Speed", "SpeedText", "Distance", "DistanceText", "Name" }) do
                        local tb = safe(function() return c[tn] end, nil)
                        if tb and type(tb) == "userdata" then
                            log("      " .. tn .. " = " .. str(safe(function() return tb:GetText():ToString() end)))
                        end
                    end
                    local sl = safe(function() return c.Slot end, nil)
                    if sl then
                        log("      slot margin L=" .. str(safe(function() return sl.Padding.Left end)) ..
                            " T=" .. str(safe(function() return sl.Padding.Top end)))
                    end
                end
            end
        end
        local arr = safe(function() return panel["Next Speed Limits"] end, nil)
        local n = arr and arrayCount(arr) or -1
        log("  Next Speed Limits n=" .. n)
        for i = 1, math.max(n, 0) do
            local e = arr[i]
            log(string.format("   [%d] v=%s m/s dist=%s pos=%s,%s,%s type=%s", i,
                str(safe(function() return e.Value.Value end)),
                str(safe(function() return e.DistanceToNextSpeedLimit end)),
                str(safe(function() return e.NextSpeedLimitPosition.X end)),
                str(safe(function() return e.NextSpeedLimitPosition.Y end)),
                str(safe(function() return e.NextSpeedLimitPosition.Z end)),
                str(safe(function() return e.RestrictionType end))))
        end
        local st = safe(function() return panel.Stations end, nil)
        local m = st and arrayCount(st) or -1
        log("  Stations n=" .. m)
        for i = 1, math.max(m, 0) do
            local e = st[i]
            log(string.format("   [%d] %s distCM=%s dist2D=%s,%s type=%s", i,
                str(safe(function() return e.StationName:ToString() end)),
                str(safe(function() return e.DistanceToStationCM end)),
                str(safe(function() return e.DistanceToStation.X end)),
                str(safe(function() return e.DistanceToStation.Y end)),
                str(safe(function() return e.MarkerType end))))
        end
    end)
    if not okP then log("  Panel-Fehler: " .. tostring(errP):sub(1, 200)) end
    log("[1] RouteTimetable")
    local tt = FindFirstOf("SandboxRouteTimetable") or FindFirstOf("RouteTimetable")
    if tt and tt:IsValid() then
        local nAct = arrayCount(tt.ActiveServices)
        for i = 1, nAct do
            local idx = safe(function() return tt.ActiveServices[i] end, nil)
            local svc = idx ~= nil and safe(function() return tt.Services[idx + 1] end, nil) or nil
            if svc then
                local name = safe(function() return svc.Name:ToString() end, "?")
                local hasPlayer = safe(function() return tt:FindPlayerForService(FName(name), true) end, nil)
                if hasPlayer ~= nil and type(hasPlayer) == "userdata" and hasPlayer:IsValid() then
                    log("  Spieler-Dienst: " .. name .. " | " .. str(safe(function() return svc.FriendlyName end)))
                    detailService(tt, svc, name, idx)
                end
            end
        end
    else log("  KEIN RouteTimetable") end

    local okS, errS = pcall(scenarioProbe)
    if not okS then log("  Szenario-Fehler: " .. tostring(errS):sub(1, 200)) end

    log("[3] FTS2DriverAidData")
    local cand = (FindAllOf("TS2DriverAidWidget") or {})[1]
    if cand and pc then
        local d = {}
        pcall(function() cand:GetDriverAidData(pc, d) end)
        log("    SpeedLimit km/h     = " .. str(safe(function() return d.SpeedLimit.Value * 3.6 end)))
        log("    NextSpeedLimit km/h = " .. str(safe(function() return d.NextSpeedLimit.Value * 3.6 end)))
        log("    DistToNextLimit m   = " .. str(safe(function() return d.DistanceToNextSpeedLimit / 100 end)))
        log("    DistToSignal m      = " .. str(safe(function() return d.DistanceToSignal / 100 end)))
    end
    flush("ebula_live.txt")
end

---------------------------------------------------------------------------
local runDump101
if DEBUG then
---------------------------------------------------------------------------
-- Strg+F10: Ausstiegsseiten-Sonde (nur lesen) -> ebula_side_probe.txt
-- Am besten kurz vor oder in einem Halt ausloesen. Liest alle Felder von Station, Bahnsteigen, Haltemarker
-- und HUD-Ziel und markiert Namen mit Seite/Tuer/Links/Rechts.
---------------------------------------------------------------------------
local function sideProbe()
    lines = {}
    local hits = {}
    log("=== Ausstiegsseiten-Sonde " .. os.date("%Y-%m-%d %H:%M:%S") .. " ===")
    local pat = { "side", "door", "left", "right", "exit", "tuer", "seite", "platform", "direction", "facing" }
    local function isHit(n)
        local l = n:lower()
        for _, p in ipairs(pat) do if l:find(p, 1, true) then return true end end
        return false
    end
    local function dumpObj(label, obj)
        if not (obj and safe(function() return obj:IsValid() end, false)) then log(label .. ": ungueltig") return end
        log(label .. ": " .. safe(function() return obj:GetFullName() end, "?"))
        local c = safe(function() return obj:GetClass() end, nil)
        local depth = 0
        while c and depth < 8 do
            depth = depth + 1
            local cn = safe(function() return c:GetFName():ToString() end, "?")
            if cn == "Object" or cn == "Actor" or cn == "ActorComponent" or cn == "SceneComponent" then break end
            log("  [" .. cn .. "]")
            safe(function()
                c:ForEachProperty(function(p)
                    local pn = safe(function() return p:GetFName():ToString() end, "?")
                    local pt = safe(function() return p:GetClass():GetFName():ToString() end, "?")
                    local v = safe(function() return obj[pn] end, nil)
                    local vs = (pt:find("Array", 1, true) or pt:find("Struct", 1, true) or pt:find("Map", 1, true)) and "" or str(v)
                    if pt:find("Array", 1, true) then vs = "n=" .. tostring(arrayCount(v)) end
                    log("    " .. pn .. " : " .. pt .. (vs ~= "" and (" = " .. vs:sub(1, 80)) or ""))
                    if isHit(pn) then hits[#hits + 1] = label .. " / " .. cn .. "." .. pn .. " : " .. pt .. " = " .. vs:sub(1, 80) end
                end)
                return true
            end)
            c = safe(function() return c:GetSuperStruct() end, nil)
        end
    end
    local camLoc = getCameraLocation()
    -- naechste Stationen
    local sts, rows = FindAllOf("StationComponent") or {}, {}
    for _, st in ipairs(sts) do
        if st:IsValid() then
            local loc = safe(function() return st:K2_GetComponentLocation() end, nil)
            rows[#rows + 1] = { o = st, d = (loc and camLoc) and dist(loc, camLoc) / 100000 or 1e9 }
        end
    end
    table.sort(rows, function(a, b) return a.d < b.d end)
    for i = 1, math.min(2, #rows) do
        local st = rows[i].o
        log(string.format("--- Station %d (%.2f km) ---", i, rows[i].d))
        dumpObj("Station" .. i, st)
        local np = safe(function() return arrayCount(st.Platforms) end, -1)
        log("  Platforms: " .. tostring(np))
        for k = 1, math.min(np, 6) do
            local pl = safe(function() return st.Platforms[k] end, nil)
            if pl then
                log("  -- Platform " .. k .. " --")
                local sc = safe(function() return pl:GetClass() end, nil) or safe(function() return pl:GetStruct() end, nil)
                if sc then
                    safe(function()
                        sc:ForEachProperty(function(p)
                            local pn = safe(function() return p:GetFName():ToString() end, "?")
                            local pt = safe(function() return p:GetClass():GetFName():ToString() end, "?")
                            local v = safe(function() return pl[pn] end, nil)
                            local vs = (pt:find("Array", 1, true) or pt:find("Struct", 1, true)) and "" or str(v)
                            log("    " .. pn .. " : " .. pt .. (vs ~= "" and (" = " .. vs:sub(1, 80)) or ""))
                            if isHit(pn) then hits[#hits + 1] = "Platform" .. k .. "." .. pn .. " : " .. pt .. " = " .. vs:sub(1, 80) end
                        end)
                        return true
                    end)
                else
                    log("    (Felder nicht lesbar) " .. str(pl))
                end
            end
        end
    end
    -- Haltemarker und HUD-Ziel
    local mk = FindFirstOf("ObjectiveMarkerActor")
    if mk then dumpObj("Marker", mk) end
    local hud = FindFirstOf("HUDObjectiveWidget_C")
    if hud then dumpObj("HUDZiel", hud) end
    local sm = FindFirstOf("StationManagerActor")
    if sm then dumpObj("StationManager", sm) end
    log("")
    log("=== TREFFER (Seite/Tuer/Links/Rechts/Plattform) ===")
    for _, h in ipairs(hits) do log(h) end
    log("=== Ende (" .. #hits .. " Treffer) ===")
    flush("ebula_side_probe.txt")
end
if DEBUG then RegisterKeyBind(Key.F10, { ModifierKey.CONTROL }, function() ExecuteInGameThread(function() local ok, e = pcall(sideProbe) if not ok then print("[EBuLa] Sonde-Fehler: " .. tostring(e) .. "\n") end end) end) end

RegisterKeyBind(Key.F8, { ModifierKey.CONTROL }, function() ExecuteInGameThread(runDump) end)
RegisterKeyBind(Key.F9, { ModifierKey.CONTROL }, function()
    ExecuteInGameThread(function()
        pcall(runWidgetDump)
        local ok, err = pcall(runDump101)
        if not ok then print("[EBuLa] Fehler beim 101-Dump: " .. tostring(err) .. "\n") end
    end)
end)
end
-- Strg+F4 (Klassen-Suche) deaktiviert: ForEachUObject in TSW 7 fuehrt zum Absturz.
RegisterKeyBind(Key.F5, { ModifierKey.CONTROL }, function()
    ExecuteInGameThread(function()
        L.inited, L.active, L.lastKey, L.lastRowsKey, L.tsList = false, false, "", "", nil
        local ok, err = pcall(runBuildEbula)
        if not ok then print("[EBuLa] Fehler beim Tabellenaufbau: " .. tostring(err) .. "\n") end
    end)
end)
-- F5 allein: EBuLa ein-/ausblenden (Heinz)
RegisterKeyBind(Key.F5, {}, function()
    ExecuteInGameThread(function()
        if ebula.canvas and ebula.canvas:IsValid() then
            ebula.visible = (ebula.visible == false)
            safe(function() ebula.canvas:SetVisibility(ebula.visible and 0 or 2) return true end)
            if L.comp and L.comp:IsValid() then safe(function() L.comp:RequestRedraw() return true end) end
            print("[EBuLa] Anzeige " .. (ebula.visible and "eingeblendet" or "ausgeblendet") .. "\n")
        else
            pcall(runBuildEbula)
        end
    end)
end)
if DEBUG then
RegisterKeyBind(Key.F6, { ModifierKey.CONTROL }, function()
    ExecuteInGameThread(function()
        local ok, err = pcall(runLayoutDump)
        if not ok then print("[EBuLa] Fehler beim Layout-Dump: " .. tostring(err) .. "\n") end
    end)
end)
RegisterKeyBind(Key.F7, { ModifierKey.CONTROL }, function()
    ExecuteInGameThread(function()
        local ok, err = pcall(runSlotLabels)
        if not ok then print("[EBuLa] Fehler beim Testtext: " .. tostring(err) .. "\n") end
    end)
end)

end


---------------------------------------------------------------------------
-- Strg+Alt+L: LZB/GNT-Sonde (nur lesen) -> ebula_lzb.txt, ebula_lzb_log.txt
-- Einmal: Komponenten + LZB-relevante Eigenschaften. Danach alle 2 s ein
-- Verlauf (nur Aenderungen) in ebula_lzb_log.txt; erneut druecken = stoppen.
---------------------------------------------------------------------------
local LZB_KEYS = { "lzb", "pzb", "gnt", "etcs", "ctcs", "atp", "atc", "sifa", "zub",
                   "protection", "indusi", "zugbeeinfl", "dmi" }
local function lzbMatch(n)
    local l = string.lower(n or "")
    for _, k in ipairs(LZB_KEYS) do if string.find(l, k, 1, true) then return true end end
    return false
end

local LZ = { on = false, last = {}, buf = {} }

local function lzbVehicleActor()
    local all = FindAllOf("RailVehicleComponent") or {}
    for pass = 1, 2 do
        for _, c in ipairs(all) do
            if c:IsValid() then
                local o = safe(function() return c:GetOwner() end, nil)
                local nm = o and safe(function() return o:GetFullName() end, "") or ""
                if o and (pass == 2 or nm:find("BR412", 1, true) or nm:find("BR101", 1, true)) then return o, nm, c end
            end
        end
    end
    return nil
end

local function lzbProps(obj, label, depth, seen)
    if not (obj and safe(function() return obj:IsValid() end, false)) then return end
    local full = safe(function() return obj:GetFullName() end, "?")
    if seen[full] then return end
    seen[full] = true
    local cls = safe(function() return obj:GetClass() end, nil)
    local c = cls
    local hits = 0
    local guard = 0
    while c and guard < 8 do
        guard = guard + 1
        local cn = safe(function() return c:GetFullName() end, "")
        if cn:find("/Script/Engine.Actor", 1, true) or cn:find("/Script/CoreUObject", 1, true)
           or cn:find("/Script/Engine.ActorComponent", 1, true) then break end
        pcall(function()
            c:ForEachProperty(function(p)
                local pn = p:GetFName():ToString()
                local match = lzbMatch(pn)
                local isObj = safe(function() return p:GetClass():GetFName():ToString() end, ""):find("ObjectProperty", 1, true)
                if match or isObj then
                    local v = safe(function() return obj[pn] end, nil)
                    if match then
                        hits = hits + 1
                        log(string.format("  %s%s = %s", label, pn, str(v)))
                    end
                    if isObj and depth < 2 and type(v) == "userdata" then
                        local okv = safe(function() return v:IsValid() end, false)
                        if okv and (match or lzbMatch(safe(function() return v:GetFullName() end, ""))) then
                            lzbProps(v, label .. pn .. ".", depth + 1, seen)
                        end
                    end
                end
            end)
        end)
        pcall(function()
            c:ForEachFunction(function(f)
                local fn = f:GetFName():ToString()
                if lzbMatch(fn) then log("  FUNC " .. label .. fn) end
            end)
        end)
        c = safe(function() return c:GetSuperStruct() end, nil)
    end
end

local function lzbOnce()
    lines = {}
    log("=== LZB/GNT-Sonde " .. os.date("%Y-%m-%d %H:%M:%S") .. " ===")
    local actor, aname, rvc = lzbVehicleActor()
    if not actor then log("Kein Fahrzeug gefunden.") flush("ebula_lzb.txt") return end
    log("Fahrzeug: " .. aname)
    log("[1] Komponenten am Fahrzeug (Klassenname)")
    local seenC, cnt = {}, 0
    for _, comp in ipairs(FindAllOf("ActorComponent") or {}) do
        if comp:IsValid() then
            local o = safe(function() return comp:GetOwner() end, nil)
            if o and safe(function() return o:GetFullName() end, "") == aname then
                cnt = cnt + 1
                local cn = safe(function() return comp:GetClass():GetFName():ToString() end, "?")
                local nm = safe(function() return comp:GetFName():ToString() end, "?")
                if not seenC[cn] then seenC[cn] = true end
                if lzbMatch(cn) or lzbMatch(nm) then
                    log("  *** " .. cn .. " | " .. nm)
                    lzbProps(comp, nm .. ".", 1, {})
                end
            end
        end
    end
    local names = {}
    for k in pairs(seenC) do names[#names + 1] = k end
    table.sort(names)
    log("  " .. cnt .. " Komponenten, Klassen: " .. table.concat(names, ", "))
    log("[2] LZB-Eigenschaften am Fahrzeug-Actor")
    lzbProps(actor, "", 0, {})
    log("[3] Komponenten-Klassen mit LZB-Bezug im ganzen Spiel")
    for _, k in ipairs({ "LZB", "PZB", "GNT", "ETCS", "ATP", "SIFA" }) do
        for _, comp in ipairs(FindAllOf("ActorComponent") or {}) do
            local cn = safe(function() return comp:GetClass():GetFName():ToString() end, "")
            if cn ~= "" and cn:upper():find(k, 1, true) and not LZ["seen" .. cn] then
                LZ["seen" .. cn] = true
                log("  " .. cn .. " | " .. safe(function() return comp:GetFullName() end, "?"))
                lzbProps(comp, "", 1, {})
            end
        end
    end
    log("[4] Marker/Stationen (alle Typen, bis 400 m Abstand -> bis ca. 15 km)")
    local td = {}
    if pcall(function() L.pc = (L.pc and L.pc:IsValid()) and L.pc or FindFirstOf("PlayerController") L.pc:GetTrackData(td) end) then
        for k, v in pairs(td) do log("  td." .. tostring(k) .. " typ=" .. type(v) .. " n=" .. (type(v) == "table" and #v or -1)) end
        for _, an in ipairs({ "Stations", "Markers" }) do
            local arr = td[an]
            for i = 1, math.min(type(arr) == "table" and #arr or 0, 60) do
                local ee = safe(function() return arr[i]:get() end, nil) or arr[i]
                log(string.format("  %s[%d] type=%s name=%s marker=%s distCM=%s", an, i,
                    str(safe(function() return ee.MarkerType end)),
                    str(safe(function() return ee.StationName:ToString() end)),
                    str(safe(function() return ee.MarkerName:ToString() end)),
                    str(safe(function() return ee.DistanceToStationCM end))))
            end
        end
    end
    log("=== Ende ===")
    flush("ebula_lzb.txt")
end

local LZ_FNS = { "LZB_GetIsActive", "LZB_GetIsEnabled", "LZB_GetIsReady", "LZB_GetIsIsolated",
                  "LZB_GetFault", "LZB_GetMaxPermissibleSpeed", "LZB_GetExpectedTargetSpeed",
                  "LZB_GetTargetSpeedDistance", "LZB_GetCurrentSpeedLimit", "LZB_GetMonitoringSpeed" }

local function lzbCall(obj, name)
    local ok, r = pcall(function() return obj[name](obj) end)
    if ok and r ~= nil then return str(r) end
    local out = {}
    local ok2, r2 = pcall(function() return obj[name](obj, out) end)
    if ok2 then
        if r2 ~= nil then return str(r2) end
        local parts = {}
        for k, v in pairs(out) do parts[#parts + 1] = tostring(k) .. "=" .. str(v) end
        if #parts > 0 then return table.concat(parts, ",") end
        return "(leer)"
    end
    return "FEHLER " .. tostring(r2):sub(1, 60)
end

-- schlank: nur gecachte Objekte, keine Komponentensuche, kein ForEachProperty
local function lzbSample()
    if not (LZ.actor and safe(function() return LZ.actor:IsValid() end, false)) then
        LZ.actor = (L.pv and safe(function() return L.pv:IsValid() end, false)) and safe(function() return L.pv:GetOwner() end, nil) or lzbVehicleActor()
        LZ.svc, LZ.pzb = nil, nil
    end
    local actor = LZ.actor
    if not actor then return end
    if not (LZ.svc and safe(function() return LZ.svc:IsValid() end, false)) then
        LZ.svc = safe(function() return actor.LZB_Service end, nil)
        if LZ.svc and not safe(function() return LZ.svc:IsValid() end, false) then LZ.svc = safe(function() return actor.LZB end, nil) end
        if LZ.svc and not safe(function() return LZ.svc:IsValid() end, false) then LZ.svc = nil end
    end
    if not (LZ.pzb and safe(function() return LZ.pzb:IsValid() end, false)) then
        LZ.pzb = safe(function() return actor.PZB_Service_V3 end, nil)
        if LZ.pzb and not safe(function() return LZ.pzb:IsValid() end, false) then LZ.pzb = safe(function() return actor.PZB_V2 end, nil) end
        if LZ.pzb and not safe(function() return LZ.pzb:IsValid() end, false) then LZ.pzb = nil end
    end
    local out = {}
    local function add(k, v) out[#out + 1] = { k, v } end
    if not (LZ.svc and safe(function() return LZ.svc:IsValid() end, false)) and not LZ.listed then
        LZ.listed = true
        local f = io.open("ebula_lzb_log.txt", "a")
        if f then
            f:write(string.format("=== Fahrzeug ohne LZB_Service: %s ===\n", safe(function() return actor:GetFullName() end, "?")))
            local c, g = safe(function() return actor:GetClass() end, nil), 0
            while c and g < 6 do
                g = g + 1
                f:write("class " .. safe(function() return c:GetFullName() end, "?") .. "\n")
                pcall(function()
                    c:ForEachProperty(function(p)
                        local pn = p:GetFName():ToString()
                        local cn = safe(function() return p:GetClass():GetFName():ToString() end, "")
                        if cn:find("ObjectProperty", 1, true) or lzbMatch(pn) then
                            local v = safe(function() return actor[pn] end, nil)
                            local vn = (type(v) == "userdata" and safe(function() return v:IsValid() end, false)) and safe(function() return v:GetFullName() end, "?") or tostring(v)
                            f:write("  " .. pn .. " : " .. cn .. " = " .. tostring(vn):sub(1, 160) .. "\n")
                        end
                    end)
                end)
                c = safe(function() return c:GetSuperStruct() end, nil)
                local cn2 = c and safe(function() return c:GetFullName() end, "") or ""
                if cn2:find("/Script/Engine.Actor", 1, true) then break end
            end
            f:close()
        end
    end
    if LZ.pzb then
        add("PZB.bIsLZB_Active", str(safe(function() return LZ.pzb.bIsLZB_Active end)))
        add("PZB.bIsPZB_Active", str(safe(function() return LZ.pzb.bIsPZB_Active end)))
        add("PZB.bIsGNT_Active", str(safe(function() return LZ.pzb.bIsGNT_Active end)))
    end
    if LZ.svc then
        add("LZB.bSpawnedOnLZB", str(safe(function() return LZ.svc.bSpawnedOnLZB end)))
        add("LZB.bShowLZBDistance", str(safe(function() return LZ.svc.bShowLZBDistance end)))
        add("LZB.PZBMode", str(safe(function() return LZ.svc["PZB Mode"] end)))
        for _, fn in ipairs(LZ_FNS) do add("LZB." .. fn, lzbCall(LZ.svc, fn)) end
    end
    local changed = {}
    for _, kv in ipairs(out) do
        if LZ.last[kv[1]] ~= kv[2] then
            changed[#changed + 1] = kv[1] .. " = " .. tostring(kv[2])
            LZ.last[kv[1]] = kv[2]
        end
    end
    if #changed > 0 then
        local f = io.open("ebula_lzb_log.txt", "a")
        if f then
            f:write(string.format("--- %s ---\n%s\n", os.date("%H:%M:%S"), table.concat(changed, "\n")))
            f:close()
        end
    end
end

RegisterKeyBind(Key.L, { ModifierKey.CONTROL, ModifierKey.ALT }, function()
    if not DEBUG then return end   -- LZB-Sonde nur im Entwicklermodus
    ExecuteInGameThread(function()
        if LZ.on then
            LZ.on = false
            print("[EBuLa] LZB-Sonde gestoppt\n")
            return
        end
        LZ.on = true
        LZ.last = {}
        LZ.listed = false
        LZ.actor, LZ.svc, LZ.pzb = nil, nil, nil
        print("[EBuLa] LZB-Sonde laeuft -> ebula_lzb_log.txt (Strg+Alt+L = stoppen)\n")
        pcall(lzbSample)
        if not LZ.loop then
            LZ.loop = true
            LoopAsync(2000, function()
                if LZ.on then pcall(lzbSample) end
                return false
            end)
        end
    end)
end)


---------------------------------------------------------------------------
-- (ueber Strg+F9 mit ausgeloest): Displays der BR 101 (F_Display_L / F_Display_R) -> ebula_101.txt
---------------------------------------------------------------------------
runDump101 = function()
    lines = {}
    visited = {}
    log("=== BR101 Display-Dump " .. os.date("%Y-%m-%d %H:%M:%S") .. " ===")
    local n = 0
    local camLoc = getCameraLocation()
    local all = FindAllOf("WidgetComponent") or {}
    log("WidgetComponents gesamt: " .. #all)
    for i, c in ipairs(all) do
        if i > 120 then break end
        if c:IsValid() then
            local d = camLoc and safe(function() return dist(c:K2_GetComponentLocation(), camLoc) end, -1) or -1
            log(string.format("  [%d] %.0f cm  %s", i, d, c:GetFullName():sub(-110)))
        end
    end
    for _, c in ipairs(all) do
        local fn = c:IsValid() and c:GetFullName() or ""
        local near = camLoc and safe(function() return dist(c:K2_GetComponentLocation(), camLoc) < 400 end, false)
        if (fn:find("BR101", 1, true) and fn:find("F_Display", 1, true)) or fn:find("BR403", 1, true) or fn:find("BR406", 1, true) or near then
            n = n + 1
            log("--- " .. fn)
            log("Sichtbar: " .. tostring(safe(function() return c:IsVisible() end, "?")))
            local uw = safe(function() return c:GetUserWidgetObject() end, nil)
            if uw and uw:IsValid() then
                -- Funktionen mit Tasten-Bezug (Klassenkette bis UserWidget) fuer den Tasten-Hook
                local function fnList(obj, label)
                    local cl, g = safe(function() return obj:GetClass() end, nil), 0
                    while cl and g < 6 do
                        g = g + 1
                        local cn = safe(function() return cl:GetFullName() end, "")
                        if cn:find("/Script/UMG", 1, true) or cn:find("/Script/CoreUObject", 1, true) then break end
                        log("  [Klasse] " .. label .. " " .. cn)
                        pcall(function()
                            cl:ForEachFunction(function(f)
                                local fnm = f:GetFName():ToString()
                                local l = fnm:lower()
                                if l:find("button") or l:find("press") or l:find("key") or l:find("click")
                                   or l:find("input") or l:find("softkey") or l:find("event") then
                                    log("    FUNC " .. fnm)
                                end
                            end)
                        end)
                        cl = safe(function() return cl:GetSuperStruct() end, nil)
                    end
                end
                fnList(uw, "Main")
                local pg = safe(function() return uw.WidgetPages:GetChildAt(0) end, nil)
                if pg and safe(function() return pg:IsValid() end, false) then fnList(pg, "Page") end
                dumpWidget(uw, 1, 14)
            else
                log("kein UserWidget")
            end
        end
    end
    log("=== " .. n .. " Displays ===")
    flush("ebula_101.txt")
end

-- Tastendruecke auf der EBuLa abgreifen (DigitalDisplay_V1_PageClient:OnButtonPress)
btnHooked = false
local function logButton(msg)
    if not DEBUG then return end
    print("[EBuLa] TASTE " .. msg .. "\n")
    local f = io.open("ebula_buttons.txt", "a")
    if f then f:write(os.date("%H:%M:%S") .. " " .. msg .. "\n") f:close() end
end
function hookButtons()
    if btnHooked then return end
    local ok, err = pcall(function()
        RegisterHook("/Game/Core/RailVehicles/DigitalDisplays/V1/DigitalDisplay_V1_PageClient.DigitalDisplay_V1_PageClient_C:OnButtonPress",
            function(self, ...)
                local parts, vals = {}, {}
                for i, a in ipairs({ ... }) do
                    local v = safe(function() return a:get() end, a)
                    vals[i] = v
                    local sv = safe(function() return v:ToString() end, nil) or tostring(v)
                    parts[#parts + 1] = i .. "=" .. sv
                end
                local nm = safe(function() return self:get():GetFullName():sub(-70) end, "?")
                logButton(nm .. " | " .. table.concat(parts, ", "))
                -- Taste "i" (Nr. 1): Signalzeile ein/aus (nur Seiten-Instanz, nur beim Druecken)
                if vals[1] == 1 and vals[2] == true and not nm:find("LayoutController", 1, true) then
                    L.showSignal = not L.showSignal
                    L.lastKey = ""
                    print("[EBuLa] Signalzeile " .. (L.showSignal and "AN" or "AUS") .. " (Taste i)\n")
                end
            end)
    end)
    if ok then
        btnHooked = true
        if DEBUG then print("[EBuLa] Tasten-Hook aktiv\n") end
    else
        if DEBUG then print("[EBuLa] Tasten-Hook (noch) nicht moeglich: " .. tostring(err):sub(1, 120) .. "\n") end
    end
end
hookButtons()

-- BR 101: Tasten kommen ueber WBP_SFS_DB_BR101_DD_Main/Base :ButtonPressed (Parameter noch unbekannt -> erst mitloggen)
btn101 = not DEBUG   -- 101-Tastenprotokoll nur im Entwicklermodus
local B101_PATHS = {
    "/SFS_DB_BR101/DigitalDisplays/Widgets/WBP_SFS_DB_BR101_DD_Main.WBP_SFS_DB_BR101_DD_Main_C:ButtonPressed",
    "/SFS_DB_BR101/DigitalDisplays/Widgets/WBP_SFS_DB_BR101_DD_Base.WBP_SFS_DB_BR101_DD_Base_C:ButtonPressed",
}
local B101_DONE = {}
function hookButtons101()
    if btn101 then return end
    for i, path in ipairs(B101_PATHS) do
        if not B101_DONE[i] then
            local ok = pcall(function()
                RegisterHook(path, function(self, ...)
                    local parts = {}
                    for k, a in ipairs({ ... }) do
                        local v = safe(function() return a:get() end, a)
                        local sv = safe(function() return v:ToString() end, nil) or tostring(v)
                        parts[#parts + 1] = k .. "=" .. sv
                    end
                    local nm = safe(function() return self:get():GetFullName():sub(-60) end, "?")
                    logButton("101 " .. (i == 1 and "Main" or "Base") .. " " .. nm .. " | " .. table.concat(parts, ", "))
                end)
            end)
            if ok then B101_DONE[i] = true end
        end
    end
    if B101_DONE[1] or B101_DONE[2] then
        btn101 = true
        if DEBUG then print("[EBuLa] 101-Tasten-Hook aktiv\n") end
    end
end
hookButtons101()

local function probeKey()
    ExecuteInGameThread(function()
        hookButtons()
        local ok, err = pcall(runLiveProbe)
        if not ok then print("[EBuLa] Fehler in der Sonde: " .. tostring(err) .. "\n") end
    end)
end
if DEBUG then RegisterKeyBind(Key.P, { ModifierKey.CONTROL, ModifierKey.ALT }, probeKey) end
RegisterKeyBind(Key.S, { ModifierKey.CONTROL, ModifierKey.ALT }, function()
    L.showSignal = not L.showSignal
    print("[EBuLa] Signalzeile " .. (L.showSignal and "AN" or "AUS") .. "\n")
    L.lastKey = ""   -- Neuzeichnen beim naechsten Tick erzwingen
end)
-- Automatisch alle 30 s (zum Testen, ohne Tastendruck)


print("[EBuLa] v" .. EBULA_VERSION .. " geladen (Autostart; Strg+F5 = manuell, Taste i = Signalzeile)\n")
