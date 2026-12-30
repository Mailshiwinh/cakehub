--[[
    CAKEHUB - Fling Things and People, unified hub (Luau)

    Merge of the 20 FTAP hubs in this folder:
      SAVITAR v5, Fosfor, VIZER v2.1.1, Pluton V2, Allun, PoopHub V5.1.5, Faldes_X V3,
      FTAP Hub, lax hub v1, Faldes Hub V1, Matter, Cucumber_BEBFT, Noob hub FTAP kickz,
      Destroy Panel, CombinedLock, Z-lock.

    Run: loadstring(game:HttpGet("https://raw.githubusercontent.com/Mailshiwinh/cakehub/main/cakehub.lua"))()
         or paste the file into an executor.
    UI: Obsidian (Linoria fork, pinned to the Resonance commit). RightShift toggles the window.
    Layout follows Resonance v2.9: Home / Player / Combat / Invincibility / Target / Blobman /
    Visual / Keybinds / Misc / Lists / Settings; Target and Blobman tabs use the
    Target + Apply + Method Settings layout with dependency boxes.

    Remotes verified against remote.txt (dump 2026-12-30): GrabEvents.{SetNetworkOwner,
    CreateGrabLine, DestroyGrabLine, ExtendGrabLine, EndGrabEarly}, CharacterEvents.{Struggle,
    RagdollRemote}, PlayerEvents.StickyPartEvent, GameCorrectionEvents.{GameCorrectionsNotify,
    StopAllVelocity}, DataEvents.UpdateLineColorsEvent, CreatureEvents.CreatureGrab,
    GamepassEvents.CheckForGamepass (20837132), MenuToys.{SpawnToyRemoteFunction, DestroyToy}.
    [ExploitTest]FireAllRemotes (detection LocalScript in PlayerScripts) is removed on load.

    Optional executor functions; the feature degrades with a notice when absent:
      hookmetamethod + newcclosure + getnamecallmethod  -> gamepass bypass
      queue_on_teleport                                  -> re-attach after hop (needs Script URL)
      request / http_request                             -> server hop
      gethui                                             -> ESP host (falls back to PlayerGui)

    Keys (Obsidian key pickers, rebindable in the Keybinds menu):
      RightShift    window
      E             player aimlock
      Q             toy aimlock
      Z             z-lock
      F             fly
      1             pallet clutch
      RMB (hold)    fling the grabbed object
      Scroll        line distance while line extend is on
      Keybinds tab  Blob Kick Player / Kick Player (NK) / Void Player / Sit / Unragdoll / Toggle UI
]]

if getgenv and getgenv().CAKEHUB_LOADED then
    warn("[CAKEHUB] already loaded")
    return
end
if getgenv then getgenv().CAKEHUB_LOADED = true end
pcall(function() if setfpscap then setfpscap(999) end end)

-- ============================================================================
-- 1. services, library, window
-- ============================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local Debris = game:GetService("Debris")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer

-- Obsidian pinned to the commit Resonance ships: DependencyBox, DraggableLabel, Animations, TabButtonsStyle
local LIB_BASE = "https://raw.githubusercontent.com/deividcomsono/Obsidian/fb0b7b22604664ab94bea7c67e2a14ab1a47ec27/"
local function loadLib(path)
    local ok, lib = pcall(function()
        return loadstring(game:HttpGet(LIB_BASE .. path))()
    end)
    if not ok then
        warn("[CAKEHUB] failed to load " .. path .. ": " .. tostring(lib))
        return nil
    end
    return lib
end

local Library = loadLib("Library.lua")
local ThemeManager = loadLib("addons/ThemeManager.lua")
local SaveManager = loadLib("addons/SaveManager.lua")
if not Library then return end

Library.ShowToggleFrameInKeybinds = true
Library.ForceCheckbox = true

local Window = Library:CreateWindow({
    Title = "<b>CAKEHUB</b>",
    Footer = "<b>CAKEHUB v2 | FTAP</b>",
    ToggleKeybind = Enum.KeyCode.RightShift,
    Center = true,
    AutoShow = true,
    EnableSidebarResize = true,
    Icon = 79685990879972,
    IconSize = UDim2.fromOffset(32, 32),
    CornerRadius = 6,
    Compact = true,
    Animations = {
        ToggleWindow = false,
        TabSwitch = true,
        Dropdown = true,
        Groupbox = true,
        KeyPicker = true,
    },
    TabSwipeFrom = "Auto",
    TabButtonsStyle = {
        Gap = 3,
        Padding = 8,
        CornerRadius = 6,
        Indicator = true,
        IndicatorWidth = 2,
        IndicatorHeight = 20,
    },
})

local Toggles = Library.Toggles
local Options = Library.Options

local Tabs = {
    Home = Window:AddTab("<b>Home</b>", "house", "Status, statistics"),
    Player = Window:AddTab("<b>Player</b>", "person-standing", "Things you can apply to yourself"),
    Combat = Window:AddTab("<b>Combat</b>", "hand", "Grab/Line/Lag stuff"),
    Invincibility = Window:AddTab("<b>Invincibility</b>", "shield", "Defense"),
    Target = Window:AddTab("<b>Target</b>", "crosshair", "Single/multiple target actions"),
    Blobman = Window:AddTab("<b>Blobman</b>", "venetian-mask", "Single/multiple Blobman target actions"),
    Visual = Window:AddTab("<b>Visual</b>", "eye", "Stuff only you can see"),
    Keybinds = Window:AddTab("<b>Keybinds</b>", "keyboard", "Keybinds for specific actions"),
    Misc = Window:AddTab("<b>Misc</b>", "funnel", "Other things"),
    Lists = Window:AddTab("<b>Lists</b>", "scroll-text", "Miscellaneous useful dropdowns"),
    Settings = Window:AddTab("<b>Settings</b>", "settings", "GUI Settings"),
}
-- aliases for sections written before the Resonance layout
Tabs.Grab = Tabs.Combat
Tabs.Defense = Tabs.Invincibility
Tabs.Teleport = Tabs.Misc
Tabs.Server = Tabs.Misc
Tabs.UI = Tabs.Settings

-- watermark (Resonance)
if Library.AddDraggableLabel then
    local Watermark = Library:AddDraggableLabel("CAKEHUB", 79685990879972)
    Watermark:SetVisible(true)
    task.spawn(function()
        local Stats = game:GetService("Stats")
        while Watermark and Watermark.Label and Watermark.Label.Parent do
            local okF, fps = pcall(function() return math.floor(Stats.Workspace.Heartbeat:GetValue()) end)
            local okP, ping = pcall(function() return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
            Watermark:SetText(("CAKEHUB v2 | %s fps | %s ms"):format(okF and fps or 0, okP and ping or 0))
            task.wait(1)
        end
    end)
end

local HomeL = Tabs.Home:AddLeftGroupbox("Greetings", "chess-queen")
local HomeStat = Tabs.Home:AddRightGroupbox("Statistics", "chart-no-axes-combined")
local HomeR = Tabs.Lists:AddLeftGroupbox("Whitelist", "shield-check")

if HomeL.AddImage then
    HomeL:AddImage("Avatar", {
        Image = ("rbxthumb://type=AvatarBust&id=%d&w=180&h=180"):format(LocalPlayer.UserId),
        Height = 120,
        Color = Color3.new(1, 1, 1),
        Transparency = 0,
        BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
    })
end

-- ============================================================================
-- 2. state and helpers
-- ============================================================================
local R = {}
local S = {
    char = nil,
    hrp = nil,
    hum = nil,
    toys = nil,
    whitelisted = {},
    targets = {},
    onSpawn = {},
    cleanup = {},
    scriptUrl = "https://raw.githubusercontent.com/Mailshiwinh/cakehub/main/cakehub.lua",
    status = "resolving remotes...",
}

-- forward declarations (assigned in later sections, referenced from callbacks)
local refreshTargetLists, scanStaff, setAfkTimer, setLocalScript, antiBlobSeatCharacter
local startLineLag, stopLineLag, installGamepassHook

-- kick engine state (Resonance layout)
local K = {
    methods = {},            -- Target tab: [method name] = true
    delayMode = "Normal",
    ragdoll = true,
    removeAntiKick = true,
    eki = false,
    height = 15,
    serverMethod = "Circle + Lag",
    blobMethod = "Kick",
    blobKick = "Grab-Drop",
    blobRemoveSticky = true,
    blobNetSpam = false,
    freezeBlob = false,
    bx, by, bz = 0, 25, 0,
    kicked = 0,
    cooldowns = setmetatable({}, { __mode = "k" }),
}

local function onUnload(fn) table.insert(S.cleanup, fn) end

local function notify(title, desc, t)
    Library:Notify({ Title = title, Description = desc, Time = t or 3 })
end

local function flag(name)
    local t = Toggles[name]
    return t ~= nil and t.Value == true
end

local function fire(remote, ...)
    if remote == nil then return false end
    local args = table.pack(...)
    return (pcall(function()
        remote:FireServer(table.unpack(args, 1, args.n))
    end))
end

local function invoke(remote, ...)
    if remote == nil then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function()
        return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if ok then return res end
    return nil
end

local function myToys()
    if S.toys and S.toys.Parent then return S.toys end
    S.toys = Workspace:FindFirstChild(LocalPlayer.Name .. "SpawnedInToys")
    return S.toys
end

local function bindCharacter(c)
    S.char = c
    S.hrp = c:WaitForChild("HumanoidRootPart", 5) or c:FindFirstChild("HumanoidRootPart")
    S.hum = c:WaitForChild("Humanoid", 5) or c:FindFirstChildOfClass("Humanoid")
    for _, fn in ipairs(S.onSpawn) do
        task.spawn(fn, c)
    end
end

if LocalPlayer.Character then task.spawn(bindCharacter, LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(bindCharacter)

-- ============================================================================
-- 3. players
-- ============================================================================
local function labelOf(p) return p.DisplayName .. " [" .. p.Name .. "]" end

local function nameFromLabel(s)
    return tostring(s):match("%[(.-)%]")
end

local function playerLabels()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then table.insert(list, labelOf(p)) end
    end
    table.sort(list)
    return list
end

local function selectionToNames(tbl)
    local set = {}
    local function add(s)
        local n = nameFromLabel(s)
        if n then set[n] = true end
    end
    if type(tbl) == "string" then
        add(tbl)
    elseif type(tbl) == "table" then
        for k, v in pairs(tbl) do
            if type(k) == "string" then add(k) end
            if type(v) == "string" then add(v) end
        end
    end
    return set
end

local function isWhitelisted(p) return S.whitelisted[p.Name] == true end

local function isAlive(p)
    local c = p.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local r = c and c:FindFirstChild("HumanoidRootPart")
    return (h ~= nil and r ~= nil and h.Health > 0), c, r, h
end

local function otherPlayers(aliveOnly)
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not isWhitelisted(p) then
            local ok = isAlive(p)
            if not aliveOnly or ok then table.insert(list, p) end
        end
    end
    return list
end

local function targetPlayers(aliveOnly)
    local list = {}
    for name in pairs(S.targets) do
        local p = Players:FindFirstChild(name)
        if p and not isWhitelisted(p) then
            local ok = isAlive(p)
            if not aliveOnly or ok then table.insert(list, p) end
        end
    end
    return list
end

local function firstTarget()
    local list = targetPlayers(true)
    if #list == 0 then
        notify("CAKEHUB", "no living target selected")
        return nil
    end
    return list[1]
end

-- ============================================================================
-- 4. remotes
-- ============================================================================
local statusLabel = HomeL:AddLabel(S.status, true)

local function resolveRemotes()
    local found, missing = {}, {}
    local function want(parent, name, key, timeout)
        if not parent then
            table.insert(missing, name)
            return
        end
        local inst = parent:FindFirstChild(name) or parent:WaitForChild(name, timeout or 5)
        if inst then
            R[key] = inst
            table.insert(found, name)
        else
            table.insert(missing, name)
        end
    end

    local ce = ReplicatedStorage:FindFirstChild("CharacterEvents") or ReplicatedStorage:WaitForChild("CharacterEvents", 10)
    want(ce, "Struggle", "Struggle")
    want(ce, "RagdollRemote", "Ragdoll", 2)

    local ge = ReplicatedStorage:FindFirstChild("GrabEvents") or ReplicatedStorage:WaitForChild("GrabEvents", 10)
    want(ge, "SetNetworkOwner", "SetNetworkOwner")
    want(ge, "CreateGrabLine", "CreateGrabLine")
    want(ge, "DestroyGrabLine", "DestroyGrabLine")
    want(ge, "ExtendGrabLine", "ExtendGrabLine", 2)
    want(ge, "EndGrabEarly", "EndGrabEarly", 2)

    local pe = ReplicatedStorage:FindFirstChild("PlayerEvents") or ReplicatedStorage:WaitForChild("PlayerEvents", 10)
    want(pe, "StickyPartEvent", "StickyPart", 2)

    local gce = ReplicatedStorage:FindFirstChild("GameCorrectionEvents")
    want(gce, "GameCorrectionsNotify", "AntiCheat", 2)
    want(gce, "StopAllVelocity", "StopAllVelocity", 2)

    local de = ReplicatedStorage:FindFirstChild("DataEvents")
    want(de, "UpdateLineColorsEvent", "LineColors", 2)

    local cre = ReplicatedStorage:FindFirstChild("CreatureEvents")
    want(cre, "CreatureGrab", "CreatureGrab", 2)

    local gp = ReplicatedStorage:FindFirstChild("GamepassEvents")
    want(gp, "CheckForGamepass", "CheckForGamepass", 2)

    local mt = ReplicatedStorage:FindFirstChild("MenuToys") or ReplicatedStorage:WaitForChild("MenuToys", 10)
    want(mt, "SpawnToyRemoteFunction", "SpawnToy", 5)
    want(mt, "DestroyToy", "DestroyToy", 5)

    S.status = ("remotes: %d found, %d missing%s"):format(
        #found, #missing, #missing > 0 and ("\n" .. table.concat(missing, ", ")) or "")
    statusLabel:SetText(S.status)
    return #missing == 0
end

task.spawn(resolveRemotes)

-- [ExploitTest]FireAllRemotes: a detection LocalScript shipped in PlayerScripts.
-- Removed on load and on respawn (SAVITAR method). Returns how many were removed.
local function killExploitTest()
    local removed = 0
    local function sweep(container)
        if not container then return end
        local s = container:FindFirstChild("[ExploitTest]FireAllRemotes")
        if s then
            pcall(function() s:Destroy() end)
            removed += 1
        end
    end
    sweep(LocalPlayer:FindFirstChildOfClass("PlayerScripts"))
    local ok, sp = pcall(function() return game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts") end)
    if ok then sweep(sp) end
    return removed
end

killExploitTest()
table.insert(S.onSpawn, function()
    task.wait(0.5)
    killExploitTest()
end)

-- anti-cheat warnings (VIZER): "Flying" -> optional reset / leave
task.spawn(function()
    local t0 = os.clock()
    while not R.AntiCheat and os.clock() - t0 < 15 do task.wait(0.25) end
    if not R.AntiCheat then return end
    local warnings = {}
    R.AntiCheat.OnClientEvent:Connect(function(kind)
        if kind ~= "Flying" then return end
        local now = os.clock()
        table.insert(warnings, now)
        for i = #warnings, 1, -1 do
            if now - warnings[i] > 1 then table.remove(warnings, i) end
        end
        local limit = Options.LeaveSensitivity and Options.LeaveSensitivity.Value or 3
        if flag("AutoLeave") and #warnings >= limit then
            LocalPlayer:Kick("CAKEHUB: auto leave (anti-cheat)")
            return
        end
        if flag("AutoReset") then
            fire(R.Struggle, LocalPlayer)
            if S.hum then S.hum.Health = 0 end
            notify("CAKEHUB", "anti-cheat warning: reset")
        end
    end)
end)

-- ============================================================================
-- 5. primitives
-- ============================================================================
local function claim(root)
    if not root then return false end
    return fire(R.SetNetworkOwner, root, root.CFrame)
end

local function freeze(root)
    if not root then return end
    pcall(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function tpSelf(cf)
    if not S.hrp then return false end
    pcall(function()
        S.hrp.CFrame = cf
        freeze(S.hrp)
    end)
    return true
end

local function tpNear(root)
    return tpSelf(root.CFrame * CFrame.new(0, 5, 5))
end

setLocalScript = function(name, enabled)
    local ps = LocalPlayer:FindFirstChildOfClass("PlayerScripts")
    local s = ps and ps:FindFirstChild(name)
    if not s then return false end
    pcall(function() s.Enabled = enabled end)
    return true
end

local function bringPlayer(p, offset)
    local ok, c, root = isAlive(p)
    if not ok or not S.hrp then return false end
    local home = S.hrp.CFrame
    tpNear(root)
    task.wait(0.2)
    claim(root)
    task.wait(0.1)
    pcall(function()
        root.CFrame = home * (offset or CFrame.new(0, 0, 4))
        freeze(root)
    end)
    tpSelf(home)
    return true
end

local function voidKill(p)
    local ok, c, root = isAlive(p)
    if not ok or not S.hrp then return false end
    local home = S.hrp.CFrame
    tpNear(root)
    task.wait(0.2)
    claim(root)
    task.wait(0.1)
    pcall(function()
        root.CFrame = CFrame.new(root.Position.X, 5000, root.Position.Z)
        freeze(root)
    end)
    tpSelf(home)
    return true
end

-- ============================================================================
-- 6. blobman (Noob hub FTAP kickz)
-- ============================================================================
local function myBlob()
    local inv = myToys()
    if inv then
        local v = inv:FindFirstChild("CreatureBlobman")
        if v and v:FindFirstChild("VehicleSeat") then return v end
    end
    local plotItems = Workspace:FindFirstChild("PlotItems")
    if plotItems then
        for _, p in ipairs(plotItems:GetChildren()) do
            local m = p:FindFirstChild("CreatureBlobman")
            local pv = m and m:FindFirstChild("PlayerValue")
            if m and pv and pv.Value == LocalPlayer.Name then return m end
        end
    end
    return nil
end

local function spawnBlob()
    if not S.hrp then return nil end
    local cf = S.hrp.CFrame
    task.spawn(function() invoke(R.SpawnToy, "CreatureBlobman", cf, Vector3.zero) end)
    local t0 = os.clock()
    while os.clock() - t0 < 3 do
        local b = myBlob()
        if b then return b end
        task.wait(0.1)
    end
    return myBlob()
end

local function destroyBlob()
    local b = myBlob()
    if b then fire(R.DestroyToy, b) end
end

local function sittingOn(b)
    if not S.hum or not b then return false end
    local seat = b:FindFirstChild("VehicleSeat")
    return seat ~= nil and S.hum.SeatPart == seat and S.hum.Sit
end

local function sitOn(b)
    if not S.hum or not b then return false end
    local seat = b:FindFirstChild("VehicleSeat")
    if not seat then return false end
    if not sittingOn(b) then
        pcall(function() seat:Sit(S.hum) end)
        local t0 = os.clock()
        while not sittingOn(b) and os.clock() - t0 < 2 do task.wait(0.1) end
    end
    return sittingOn(b)
end

local function blobGrab(b, target, side)
    if not b or not target then return end
    local det = b:FindFirstChild(side .. "Detector")
    local weld = det and det:FindFirstChild(side .. "Weld")
    local scr = b:FindFirstChild("BlobmanSeatAndOwnerScript", true)
    local remote = (scr and scr:FindFirstChild("CreatureGrab")) or R.CreatureGrab
    if det and weld and remote then fire(remote, det, target, weld) end
end

local function blobDrop(b, target, side)
    if not b or not target then return end
    local det = b:FindFirstChild(side .. "Detector")
    local weld = det and det:FindFirstChild(side .. "Weld")
    local scr = b:FindFirstChild("BlobmanSeatAndOwnerScript", true)
    local remote = scr and scr:FindFirstChild("CreatureDrop")
    if det and weld and remote then fire(remote, weld, target) end
end

local function blobRelease(b, target, side)
    if not b or not target then return end
    local det = b:FindFirstChild(side .. "Detector")
    local weld = det and det:FindFirstChild(side .. "Weld")
    local scr = b:FindFirstChild("BlobmanSeatAndOwnerScript", true)
    local remote = scr and scr:FindFirstChild("CreatureRelease")
    if det and weld and remote then fire(remote, weld, target) end
end

local function blobKickSequence(b, targetRoot, side)
    blobGrab(b, S.hrp, side)
    task.wait(0.08)
    claim(targetRoot)
    task.wait(0.08)
    pcall(function() targetRoot.CFrame = targetRoot.CFrame + Vector3.new(0, 16, 0) end)
    task.wait(0.08)
    fire(R.DestroyGrabLine, targetRoot)
    task.wait(0.08)
    blobGrab(b, targetRoot, side)
    task.wait(0.08)
    blobDrop(b, targetRoot, side)
    task.wait(0.08)
    fire(R.DestroyGrabLine, targetRoot)
end

local function kickPlayer(p, keepBlob)
    local ok, c, root = isAlive(p)
    if not ok or not S.hrp then return false end
    local b = myBlob() or spawnBlob()
    if not b then
        notify("CAKEHUB", "blobman: spawn failed")
        return false
    end
    if not sitOn(b) then
        notify("CAKEHUB", "blobman: could not sit")
        return false
    end
    local home = S.hrp.CFrame
    tpSelf(root.CFrame)
    task.wait(0.07)
    blobKickSequence(b, root, "Left")
    task.wait(0.25)
    tpSelf(home)
    if not keepBlob then destroyBlob() end
    return true
end

-- powerful kick: PoopHub "Blobman Kick V2" phases 1-3 + VIZER "Kick All" hold phase.
-- CreatureGrab / CreatureRelease spam next to each target, gather at Y 90, 10x ownership,
-- drop, re-grab burst, then lift the Blobman to Y 250 and pin the targets for `hold` seconds.
local Kick = { spam = 5, hold = 3, busy = false }

local function powerfulKick(list)
    if Kick.busy then
        notify("CAKEHUB", "powerful kick: already running")
        return false
    end
    local victims = {}
    for _, p in ipairs(list) do
        local ok, c, root = isAlive(p)
        if ok then table.insert(victims, { player = p, root = root }) end
    end
    if #victims == 0 or not S.hrp or not S.char then
        notify("CAKEHUB", "powerful kick: no living targets")
        return false
    end
    Kick.busy = true
    task.spawn(function()
        local inv = myToys()
        local old = inv and inv:FindFirstChild("CreatureBlobman")
        if old then
            pcall(function() old:Destroy() end)
            task.wait(0.15)
        end
        local b = spawnBlob()
        if not b then
            notify("CAKEHUB", "powerful kick: blobman spawn failed")
            Kick.busy = false
            return
        end
        task.wait(0.1)
        if not sitOn(b) then
            notify("CAKEHUB", "powerful kick: could not sit")
            Kick.busy = false
            return
        end
        task.wait(0.3)

        local savedCollide = {}
        for _, p in ipairs(S.char:GetDescendants()) do
            if p:IsA("BasePart") then
                savedCollide[p] = p.CanCollide
                p.CanCollide = false
            end
        end

        -- phase 1: grab / release spam next to each target
        for _, v in ipairs(victims) do
            pcall(function()
                S.hrp.CFrame = v.root.CFrame
                S.hrp.AssemblyAngularVelocity = Vector3.zero
            end)
            task.wait(0.11)
            if (S.hrp.Position - v.root.Position).Magnitude <= 35 then
                for _ = 1, Kick.spam do
                    if not (v.root.Parent and b.Parent) then break end
                    blobGrab(b, v.root, "Left")
                    blobGrab(b, v.root, "Right")
                    task.wait()
                    blobRelease(b, v.root, "Left")
                    blobRelease(b, v.root, "Right")
                end
            end
        end

        -- phase 2: gather in a ring at Y 90 around me, claim ownership 10x, drop
        tpSelf(CFrame.new(0, 90, 0))
        task.wait(0.2)
        S.hrp.Anchored = true
        local n = #victims
        for i, v in ipairs(victims) do
            local a = (math.pi * 2 / n) * (i - 1)
            pcall(function()
                v.root.CFrame = CFrame.new(math.cos(a) * 22, 90, math.sin(a) * 22)
                freeze(v.root)
            end)
        end
        task.wait(0.2)
        for _, v in ipairs(victims) do
            for _ = 1, 10 do fire(R.SetNetworkOwner, v.root, v.root.CFrame) end
        end
        task.wait(0.1)
        for _, v in ipairs(victims) do fire(R.DestroyGrabLine, v.root) end
        for _, v in ipairs(victims) do
            blobDrop(b, v.root, "Left")
            blobDrop(b, v.root, "Right")
        end
        S.hrp.Anchored = false

        -- phase 3: re-grab burst
        local t0 = os.clock()
        while os.clock() - t0 < 0.05 do
            for _, v in ipairs(victims) do
                task.spawn(function()
                    if v.root.Parent and b.Parent then blobGrab(b, v.root, "Left") end
                end)
            end
            task.wait()
        end

        for p, c in pairs(savedCollide) do
            if p.Parent then p.CanCollide = c end
        end

        -- phase 4 (VIZER): lift the Blobman to Y 250, pin the targets around it
        if Kick.hold > 0 and b.Parent then
            local blobRoot = b:FindFirstChild("HumanoidRootPart") or b.PrimaryPart or b:FindFirstChildWhichIsA("BasePart", true)
            local holds = {}
            local lift, gyro = nil, nil
            if blobRoot then
                pcall(function()
                    blobRoot.CFrame = CFrame.new(0, 250, 0)
                    freeze(blobRoot)
                end)
                lift = Instance.new("BodyPosition")
                lift.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                lift.D = 100
                lift.Position = Vector3.new(0, 250, 0)
                lift.Parent = blobRoot
                gyro = Instance.new("BodyGyro")
                gyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
                gyro.Parent = blobRoot
            end
            for i, v in ipairs(victims) do
                local a = (math.pi * 2 / n) * (i - 1)
                local bp = Instance.new("BodyPosition")
                bp.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                bp.D = 100
                bp.Position = Vector3.new(math.cos(a) * 20, 250, math.sin(a) * 20)
                bp.Parent = v.root
                local bg = Instance.new("BodyGyro")
                bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
                bg.Parent = v.root
                holds[#holds + 1] = bp
                holds[#holds + 1] = bg
            end
            task.wait(Kick.hold)
            for _, o in ipairs(holds) do pcall(function() o:Destroy() end) end
            if lift then pcall(function() lift:Destroy() end) end
            if gyro then pcall(function() gyro:Destroy() end) end
        end

        notify("CAKEHUB", ("powerful kick: %d targets processed"):format(n))
        Kick.busy = false
    end)
    return true
end

-- ============================================================================
-- 7. staff lists (FTAP Hub)
-- ============================================================================
local STAFF = {
    Caca = { 923966831 },
    Blitz = {
        2219572186, 90063030, 3037300800, 779443300, 55960935, 6166604182, 5518109188,
        3876624202, 5333134516, 1232132139, 1432007658, 2298910483, 6228315528, 7346686860,
        6168002069, 7769517148, 5096830050, 1684474366, 2738032063, 3714108493, 7714746437,
        3856013232, 2260874946, 7566930708, 8574463898, 1174673092, 115211703, 1325117607,
        1047546351, 2795574352, 7197612236, 3774740358, 8257887218, 4633127905, 4677516859,
        1656527356, 4736659862, 463805978, 3892170520, 1340824300, 8070573089, 3931453699,
        9415770424, 4300907235, 9584241219, 8437777008, 3606734034, 1762306425, 3791956,
        1390422876, 1137443778, 6183926320, 9903166160,
    },
    Posral = { 7612639370, 8545847274, 2036489330, 593390769, 1990214639, 9561147814, 9295114805, 8651981299, 3734312245 },
    Verbal = {
        4080908195, 7693276571, 1277915393, 5137818116, 3033633286, 6173344543, 4777732061,
        4502456808, 8040246662, 7229405846, 4170228367, 3428335004, 7280113503, 8012068320,
        8316412573, 8318397204, 8131985649, 2329903035, 2313046401, 4072061820, 7278735072,
        8341012133, 3535592249, 5044473020, 2300589071, 5240193892, 3541618333, 8565978728,
        7207364682, 9535225511, 3026548993, 5515789455, 5552154255, 8300674795, 10001821251,
        10018288235, 3136812354, 2887850840, 8954510075, 3783162167, 927232182, 9909274366,
    },
    Cosmic = {
        6191318395, 2219572186, 8012068320, 4736659862, 5776338932, 3037300800, 7672223472,
        7489561619, 1256211715, 4961330154, 7592963747, 10081518368, 1286354240, 5599697741,
    },
}
local STAFF_INDEX = {}
for tag, ids in pairs(STAFF) do
    for _, id in ipairs(ids) do STAFF_INDEX[id] = tag end
end

scanStaff = function()
    local lines = {}
    for _, p in ipairs(Players:GetPlayers()) do
        local tag = STAFF_INDEX[p.UserId]
        if tag then table.insert(lines, ("%s: %s (%d)"):format(tag, p.Name, p.UserId)) end
    end
    return lines
end

refreshTargetLists = function()
    if Options.Targets then
        local active = Options.Targets:GetActiveValues()
        Options.Targets:SetValues(playerLabels())
        Options.Targets:SetValue(active)
    end
    if Options.BlobTargets then
        local active = Options.BlobTargets:GetActiveValues()
        Options.BlobTargets:SetValues(playerLabels())
        Options.BlobTargets:SetValue(active)
    end
end

-- ============================================================================
-- 8. HOME
-- ============================================================================
HomeL:AddParagraph("RightShift toggles the window. Remotes resolve in the background; a feature that needs a missing remote does nothing. [ExploitTest]FireAllRemotes is removed from PlayerScripts on load and respawn. F9 for the console.")
HomeL:AddButton({
    Text = "Refresh Remotes",
    Tooltip = "Re-scan ReplicatedStorage and sweep the detection script again",
    Func = function()
        killExploitTest()
        local ok = resolveRemotes()
        notify("CAKEHUB", ok and "remotes: all found" or "remotes: some missing, see Home")
    end,
})
HomeL:AddButton({
    Text = "Block EndGrabEarly (one-way)",
    Tooltip = "Replaces the remote that ends grabs early (VIZER). Stays until rejoin.",
    Func = function()
        if not R.EndGrabEarly then
            notify("CAKEHUB", "EndGrabEarly not found")
            return
        end
        pcall(function()
            local parent = R.EndGrabEarly.Parent
            R.EndGrabEarly:Clone().Parent = parent
            R.EndGrabEarly:Destroy()
            R.EndGrabEarly = nil
        end)
        notify("CAKEHUB", "EndGrabEarly blocked")
    end,
})
HomeL:AddDivider()
local staffLabel = HomeL:AddLabel("Staff scan: not run", true)
HomeL:AddButton({
    Text = "Scan Staff",
    Tooltip = "UserIds against the Caca / Blitz / Posral / Verbal / Cosmic lists",
    Func = function()
        local found = scanStaff()
        staffLabel:SetText(#found > 0 and ("STAFF:\n" .. table.concat(found, "\n")) or "Staff scan: none")
        if #found > 0 then notify("CAKEHUB", ("staff in server: %d"):format(#found), 5) end
    end,
})
HomeL:AddDivider()
HomeL:AddButton({
    Text = "Unload",
    Func = function() Library:Unload() end,
})

local kickedLabel = HomeStat:AddLabel("Kicked players: 0", true)
HomeStat:AddLabel("Counts BlackHoleKick parts: the server spawns one when it kicks a player.", true)

Workspace.ChildAdded:Connect(function(child)
    if child.Name ~= "BlackHoleKick" then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local root = p.Character:FindFirstChild("HumanoidRootPart")
            if root and root.Anchored then
                K.kicked += 1
                kickedLabel:SetText("Kicked players: " .. K.kicked)
                notify("CAKEHUB", "kicked: " .. p.Name)
                break
            end
        end
    end
end)

HomeR:AddDropdown("Whitelist", {
    Text = "Whitelist",
    Values = playerLabels(),
    Default = nil,
    Multi = true,
    AllowNull = true,
    MaxVisibleDropdownItems = 15,
    Tooltip = "Kill / loop / kick / bring / silent aim skip these players",
    Callback = function(v)
        S.whitelisted = selectionToNames(v)
    end,
})
HomeR:AddButton({
    Text = "Refresh Player Lists",
    Func = function()
        local active = Options.Whitelist:GetActiveValues()
        Options.Whitelist:SetValues(playerLabels())
        Options.Whitelist:SetValue(active)
        refreshTargetLists()
    end,
})
HomeR:AddToggle("StaffNotify", {
    Text = "Notify when staff joins",
    Default = true,
    Callback = function() end,
})

Players.PlayerAdded:Connect(function(p)
    task.wait(1)
    refreshTargetLists()
    local tag = STAFF_INDEX[p.UserId]
    if tag and flag("StaffNotify") then
        notify("CAKEHUB", ("staff joined: %s %s (%d)"):format(tag, p.Name, p.UserId), 6)
    end
end)
Players.PlayerRemoving:Connect(function()
    task.wait(1)
    refreshTargetLists()
end)

-- ============================================================================
-- 9. GRAB
-- ============================================================================
local GrabL = Tabs.Combat:AddLeftGroupbox("Grabs", "hand-grab")
local GrabR = Tabs.Combat:AddLeftGroupbox("Grab Mods", "hand")
local LineBox = Tabs.Combat:AddRightGroupbox("Line", "spline")

local Reach = { enabled = false, distance = 30 }
local SilentAim = { enabled = false, range = 30 }
local raycastHooked = false
local GRAB_LIMBS = { "Head", "Torso", "Left Leg", "Right Leg", "Left Arm", "Right Arm", "LeftUpperArm", "RightUpperArm", "LeftLowerLeg", "RightLowerLeg" }

local function getRaycastModule()
    local ps = LocalPlayer:FindFirstChildOfClass("PlayerScripts")
    local m = ps and ps:FindFirstChild("RaycastModule")
    if not m then return nil end
    local ok, lib = pcall(require, m)
    if ok and type(lib) == "table" and type(lib.RaycastFromCam) == "function" then return lib end
    return nil
end

local function installRaycastHook()
    if raycastHooked then return true end
    local lib = getRaycastModule()
    if not lib then return false end
    local original = lib.RaycastFromCam
    lib.RaycastFromCam = function(a, b, ...)
        if SilentAim.enabled and S.hrp then
            local best, bestD = nil, SilentAim.range
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and not isWhitelisted(p) then
                    local ok, c, root = isAlive(p)
                    if ok then
                        local d = (root.Position - S.hrp.Position).Magnitude
                        if d < bestD then best, bestD = p, d end
                    end
                end
            end
            if best and best.Character then
                local limb = best.Character:FindFirstChild(GRAB_LIMBS[math.random(#GRAB_LIMBS)])
                if limb then
                    return { Instance = limb, Position = limb.Position, Normal = Vector3.new(0, 1, 0) },
                        limb.CFrame:ToObjectSpace(CFrame.new(limb.Position))
                end
            end
        end
        if Reach.enabled then
            return original(a, Reach.distance, ...)
        end
        return original(a, b, ...)
    end
    raycastHooked = true
    onUnload(function() lib.RaycastFromCam = original end)
    return true
end

local function restartGrabbingScript()
    if not S.char then return end
    local gs = S.char:FindFirstChild("GrabbingScript")
    if gs then
        pcall(function()
            gs.Disabled = true
            task.wait()
            gs.Disabled = false
        end)
    end
end

local function setFartherReach(on)
    local flagValue = LocalPlayer:FindFirstChild("FartherReach")
    if on then
        if not flagValue then
            flagValue = Instance.new("BoolValue")
            flagValue.Name = "FartherReach"
            flagValue.Parent = LocalPlayer
        end
        flagValue.Value = true
    elseif flagValue then
        flagValue.Value = false
    end
end

GrabL:AddToggle("Reach", {
    Text = "Reach",
    Default = false,
    Tooltip = "RaycastModule.RaycastFromCam distance override (FTAP Hub). Restarts GrabbingScript on change.",
    Callback = function(v)
        if v and not installRaycastHook() then
            notify("CAKEHUB", "RaycastModule not found")
            Toggles.Reach:SetValue(false)
            return
        end
        Reach.enabled = v
        setFartherReach(v)
        restartGrabbingScript()
    end,
})
GrabL:AddSlider("ReachDistance", {
    Text = "Reach studs",
    Default = 30,
    Min = 6,
    Max = 120,
    Rounding = 0,
    Compact = true,
    Callback = function(v) Reach.distance = v end,
})
GrabL:AddDivider()
GrabL:AddToggle("SilentAim", {
    Text = "Silent Aim (grab)",
    Default = false,
    Tooltip = "Grab raycast returns the nearest foreign limb within range",
    Callback = function(v)
        if v and not installRaycastHook() then
            notify("CAKEHUB", "RaycastModule not found")
            Toggles.SilentAim:SetValue(false)
            return
        end
        SilentAim.enabled = v
    end,
})
GrabL:AddSlider("SilentAimRange", {
    Text = "Silent aim range",
    Default = 30,
    Min = 6,
    Max = 100,
    Rounding = 0,
    Compact = true,
    Callback = function(v) SilentAim.range = v end,
})

local Fling = { strength = 1000 }
local LineExtend = { distance = 11, step = 2 }
local grabbedPart = nil

GrabR:AddToggle("KillGrab", {
    Text = "Kill Grab",
    Default = false,
    Tooltip = "RigType swap on the grabbed character (Matter). Respects whitelist.",
    Callback = function() end,
})
GrabR:AddToggle("Fling", {
    Text = "Fling (hold RMB)",
    Default = false,
    Tooltip = "BodyVelocity along the camera on the object you are holding",
    Callback = function() end,
})
GrabR:AddSlider("FlingStrength", {
    Text = "Fling strength",
    Default = 1000,
    Min = 100,
    Max = 10000,
    Rounding = 0,
    Compact = true,
    Callback = function(v) Fling.strength = v end,
})
GrabR:AddDivider()
GrabR:AddToggle("LineExtend", {
    Text = "Infinite Line Extend",
    Default = false,
    Tooltip = "Scroll wheel sets the grab line distance (Matter)",
    Callback = function() end,
})
GrabR:AddSlider("LineStep", {
    Text = "Scroll step",
    Default = 2,
    Min = 1,
    Max = 10,
    Rounding = 0,
    Compact = true,
    Callback = function(v) LineExtend.step = v end,
})
GrabR:AddDivider()
local lineColor = { a = Color3.fromRGB(0, 0, 0), b = Color3.fromRGB(0, 255, 195) }
local function applyLineColor()
    fire(R.LineColors, ColorSequence.new({
        ColorSequenceKeypoint.new(0, lineColor.a),
        ColorSequenceKeypoint.new(1, lineColor.b),
    }))
end
LineBox:AddLabel("Color 1"):AddColorPicker("LineColorA", {
    Default = lineColor.a,
    Callback = function(v)
        lineColor.a = v
        applyLineColor()
    end,
})
LineBox:AddLabel("Color 2"):AddColorPicker("LineColorB", {
    Default = lineColor.b,
    Callback = function(v)
        lineColor.b = v
        applyLineColor()
    end,
})

Workspace.ChildAdded:Connect(function(model)
    if model.Name ~= "GrabParts" then return end
    task.defer(function()
        local gp = model:FindFirstChild("GrabPart")
        local wc = gp and gp:FindFirstChild("WeldConstraint")
        local target = wc and wc.Part1
        if not target then return end
        grabbedPart = target

        if flag("KillGrab") then
            local m = target:FindFirstAncestorOfClass("Model")
            local h = m and m:FindFirstChildOfClass("Humanoid")
            local owner = m and Players:FindFirstChild(m.Name)
            if h and owner and owner ~= LocalPlayer and not isWhitelisted(owner) then
                pcall(function() h.RigType = Enum.RigType.R15 end)
            end
        end

        if flag("LineExtend") then
            local drag = model:FindFirstChild("DragPart")
            if drag then
                local clone = drag:Clone()
                clone.Name = "DragPart1"
                local ap = clone:FindFirstChild("AlignPosition")
                local da = clone:FindFirstChild("DragAttach")
                if ap and da then ap.Attachment1 = da end
                clone.Parent = model
                local oap = drag:FindFirstChild("AlignPosition")
                local oao = drag:FindFirstChild("AlignOrientation")
                if oap then oap.Enabled = false end
                if oao then oao.Enabled = false end
                task.spawn(function()
                    while model.Parent and clone.Parent do
                        local cam = Workspace.CurrentCamera
                        clone.Position = cam.CFrame.Position + cam.CFrame.LookVector * LineExtend.distance
                        task.wait()
                    end
                end)
            end
        end

        model:GetPropertyChangedSignal("Parent"):Connect(function()
            if not model.Parent and grabbedPart == target then grabbedPart = nil end
        end)
    end)
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed or input.UserInputType ~= Enum.UserInputType.MouseButton2 then return end
    if not flag("Fling") or not grabbedPart then return end
    local cam = Workspace.CurrentCamera
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    bv.Velocity = cam.CFrame.LookVector * Fling.strength
    bv.Parent = grabbedPart
    Debris:AddItem(bv, 1)
end)

UserInputService.InputChanged:Connect(function(input)
    if not flag("LineExtend") then return end
    if input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
    if input.Position.Z > 0 then
        LineExtend.distance += LineExtend.step
    elseif input.Position.Z < 0 then
        LineExtend.distance = math.max(3, LineExtend.distance - LineExtend.step)
    end
end)

-- ============================================================================
-- 10. DEFENSE
-- ============================================================================
local DefL = Tabs.Invincibility:AddLeftGroupbox("Antis", "brick-wall-shield")
local DefR = Tabs.Invincibility:AddRightGroupbox("Miscellaneous", "bolt")

antiBlobSeatCharacter = function(c)
    local root = c and (c:FindFirstChild("HumanoidRootPart") or c:WaitForChild("HumanoidRootPart", 5))
    if not root then return end
    local att = root:FindFirstChild("RootAttachment")
    if att and att:IsA("Attachment") then
        task.wait(0.1)
        att:Destroy()
        local f = Instance.new("Folder")
        f.Name = "RootAttachment"
        f.Parent = root
    end
end

DefL:AddToggle("AntiGrab", {
    Text = "Anti Grab",
    Default = false,
    Tooltip = "Struggle spam while IsHeld; optional root anchor (Matter / lax hub)",
    Callback = function() end,
})
DefL:AddToggle("AntiGrabAnchor", {
    Text = "Anchor while held",
    Default = true,
    Callback = function() end,
})
DefL:AddToggle("AntiBlob", {
    Text = "Anti Blob (detectors)",
    Default = false,
    Tooltip = "Destroy Left/RightDetector on foreign CreatureBlobman (Matter)",
    Callback = function() end,
})
DefL:AddToggle("AntiBlobSeat", {
    Text = "Anti Blob (seat)",
    Default = false,
    Tooltip = "Replace HumanoidRootPart.RootAttachment with a Folder on spawn (VIZER)",
    Callback = function(v)
        if v and S.char then antiBlobSeatCharacter(S.char) end
    end,
})
DefL:AddToggle("AntiExplode", {
    Text = "Anti Explode",
    Default = false,
    Tooltip = "Anchor when an explosion part spawns within 20 studs",
    Callback = function() end,
})
DefL:AddDivider()
DefL:AddToggle("AntiVoid", {
    Text = "Anti Void",
    Default = false,
    Tooltip = "Return to the last grounded position below Void Y",
    Callback = function() end,
})
DefL:AddSlider("VoidY", {
    Text = "Void Y",
    Default = -100,
    Min = -500,
    Max = 0,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})

table.insert(S.onSpawn, function(c)
    if flag("AntiBlobSeat") then antiBlobSeatCharacter(c) end
    if flag("AntiPaint") and c then
        for _, p in ipairs(c:GetChildren()) do
            if p:IsA("BasePart") then p.CanTouch = false end
        end
    end
end)

task.spawn(function()
    while true do
        if flag("AntiGrab") and S.hrp then
            local held = LocalPlayer:FindFirstChild("IsHeld")
            if held and held.Value then
                local anchor = flag("AntiGrabAnchor")
                if anchor then pcall(function() S.hrp.Anchored = true end) end
                local t0 = os.clock()
                while held.Value and flag("AntiGrab") and os.clock() - t0 < 10 do
                    fire(R.Struggle, LocalPlayer)
                    RunService.Heartbeat:Wait()
                end
                if anchor and S.hrp then pcall(function() S.hrp.Anchored = false end) end
            end
        end
        task.wait(0.05)
    end
end)

Workspace.DescendantAdded:Connect(function(inst)
    if not flag("AntiBlob") then return end
    if inst.Name ~= "CreatureBlobman" then return end
    local inv = myToys()
    if inv and inst.Parent == inv then return end
    task.wait()
    pcall(function()
        local l = inst:FindFirstChild("LeftDetector")
        local r = inst:FindFirstChild("RightDetector")
        if l then l:Destroy() end
        if r then r:Destroy() end
    end)
end)

Workspace.ChildAdded:Connect(function(inst)
    if not flag("AntiExplode") or not S.hrp then return end
    if inst.Name ~= "Part" or not inst:IsA("BasePart") then return end
    if (inst.Position - S.hrp.Position).Magnitude > 20 then return end
    task.spawn(function()
        pcall(function() S.hrp.Anchored = true end)
        local t0 = os.clock()
        while os.clock() - t0 < 2 do
            local rag = S.char and S.char:FindFirstChild("Right Arm")
            local rp = rag and rag:FindFirstChild("RagdollLimbPart")
            if not (rp and rp.CanCollide) then break end
            task.wait(0.01)
        end
        if S.hrp then pcall(function() S.hrp.Anchored = false end) end
    end)
end)

task.spawn(function()
    local safe = nil
    while true do
        if flag("AntiVoid") and S.hrp and S.hum then
            local y = Options.VoidY and Options.VoidY.Value or -100
            if S.hrp.Position.Y > y + 20 and S.hum.FloorMaterial ~= Enum.Material.Air then
                safe = S.hrp.CFrame
            elseif S.hrp.Position.Y < y and safe then
                pcall(function()
                    S.hrp.CFrame = safe
                    freeze(S.hrp)
                end)
            end
        end
        task.wait(0.1)
    end
end)

-- AFK timer HUD (Cucumber)
local afk = { gui = nil, runId = 0 }

setAfkTimer = function(on)
    afk.runId += 1
    local myId = afk.runId
    if afk.gui then
        afk.gui:Destroy()
        afk.gui = nil
    end
    if not on then return end

    local gui = Instance.new("ScreenGui")
    gui.Name = "CAKEHUB_AFK"
    gui.ResetOnSpawn = false
    gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0, 240, 0, 42)
    label.Position = UDim2.new(0, 10, 0, 10)
    label.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    label.BackgroundTransparency = 0.3
    label.TextColor3 = Color3.new(1, 1, 1)
    label.Font = Enum.Font.SourceSansBold
    label.TextSize = 20
    label.Text = "AFK kick in 20:00"
    label.Parent = gui
    afk.gui = gui

    local last = os.clock()
    local conns = {}
    local function reset() last = os.clock() end
    table.insert(conns, UserInputService.InputBegan:Connect(reset))
    table.insert(conns, UserInputService.InputChanged:Connect(reset))
    table.insert(conns, UserInputService.InputEnded:Connect(reset))

    task.spawn(function()
        while afk.runId == myId and gui.Parent and flag("AFKTimer") do
            local remain = 20 * 60 - (os.clock() - last)
            if remain <= 0 then
                label.Text = "AFK: kick soon"
                label.TextColor3 = Color3.fromRGB(255, 0, 0)
            else
                local m = math.floor(remain / 60)
                local s = math.floor(remain % 60)
                label.TextColor3 = remain <= 120 and Color3.fromRGB(255, 80, 80) or Color3.new(1, 1, 1)
                label.Text = ("AFK kick in %02d:%02d"):format(m, s)
            end
            task.wait(1)
        end
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        table.clear(conns)
    end)
end

onUnload(function()
    if afk.gui then
        afk.gui:Destroy()
        afk.gui = nil
    end
end)

local afkIdleConn = nil

DefR:AddToggle("AntiLag", {
    Text = "Anti Lag",
    Default = false,
    Tooltip = "Disable PlayerScripts.CharacterAndBeamMove",
    Callback = function(v) setLocalScript("CharacterAndBeamMove", not v) end,
})
DefR:AddToggle("AntiSticky", {
    Text = "Anti Sticky",
    Default = false,
    Tooltip = "Disable PlayerScripts.StickyPartsTouchDetection",
    Callback = function(v) setLocalScript("StickyPartsTouchDetection", not v) end,
})
DefR:AddToggle("AntiPaint", {
    Text = "Anti Paint / Sticky Touch",
    Default = false,
    Tooltip = "CanTouch = false on character parts (VIZER)",
    Callback = function(v)
        if v and S.char then
            for _, p in ipairs(S.char:GetChildren()) do
                if p:IsA("BasePart") then p.CanTouch = false end
            end
        end
    end,
})
DefR:AddDivider()
DefR:AddToggle("AntiAFK", {
    Text = "Anti AFK",
    Default = false,
    Callback = function(v)
        if v then
            afkIdleConn = LocalPlayer.Idled:Connect(function()
                pcall(function() VirtualUser:ClickButton2(Vector2.new()) end)
            end)
        elseif afkIdleConn then
            afkIdleConn:Disconnect()
            afkIdleConn = nil
        end
    end,
})
DefR:AddToggle("AFKTimer", {
    Text = "AFK Timer HUD",
    Default = false,
    Callback = function(v) setAfkTimer(v) end,
})
DefR:AddDivider()
DefR:AddToggle("AutoReset", {
    Text = "Auto Reset on AC warning",
    Default = false,
    Tooltip = "Resets when GameCorrectionsNotify sends Flying",
    Callback = function() end,
})
DefR:AddToggle("AutoLeave", {
    Text = "Auto Leave on AC warnings",
    Default = false,
    Callback = function() end,
})
DefR:AddSlider("LeaveSensitivity", {
    Text = "Warnings before leave",
    Default = 3,
    Min = 1,
    Max = 10,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})

onUnload(function()
    setLocalScript("CharacterAndBeamMove", true)
    setLocalScript("StickyPartsTouchDetection", true)
    if afkIdleConn then afkIdleConn:Disconnect() end
end)

-- ============================================================================
-- 11. PLAYER
-- ============================================================================
local PlL = Tabs.Player:AddLeftGroupbox("Values", "user")
local PlR = Tabs.Player:AddLeftGroupbox("Character", "badge")

local walkConn = nil
local flyBV = nil
local floatPart = nil
local jumpSaved = nil
local noclipSaved = {}

PlL:AddToggle("WalkSpeed", {
    Text = "WalkSpeed (shift)",
    Default = false,
    Tooltip = "CFrame shift along MoveDirection every Stepped (VIZER). Does not touch Humanoid.WalkSpeed.",
    Callback = function(v)
        if v then
            walkConn = RunService.Stepped:Connect(function()
                if S.hum and S.hrp and flag("WalkSpeed") then
                    local factor = Options.WalkSpeedValue and Options.WalkSpeedValue.Value or 10
                    S.hrp.CFrame += S.hum.MoveDirection * 16 * factor / 150
                end
            end)
        elseif walkConn then
            walkConn:Disconnect()
            walkConn = nil
        end
    end,
})
PlL:AddSlider("WalkSpeedValue", {
    Text = "Shift factor",
    Default = 10,
    Min = 1,
    Max = 50,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})
PlL:AddToggle("JumpPower", {
    Text = "JumpPower",
    Default = false,
    Tooltip = "UseJumpPower = true, JumpPower forced every Heartbeat",
    Callback = function(v)
        if v and S.hum then
            jumpSaved = { use = S.hum.UseJumpPower, power = S.hum.JumpPower, height = S.hum.JumpHeight }
        elseif not v and S.hum and jumpSaved then
            S.hum.UseJumpPower = jumpSaved.use
            S.hum.JumpPower = jumpSaved.power
            S.hum.JumpHeight = jumpSaved.height
            jumpSaved = nil
        end
    end,
})
PlL:AddSlider("JumpPowerValue", {
    Text = "Jump power",
    Default = 50,
    Min = 24,
    Max = 300,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})

local flyToggle = PlL:AddToggle("Fly", {
    Text = "Fly (Space up / Shift down)",
    Default = false,
    Tooltip = "BodyVelocity. The game's anti-cheat flags Flight; pair with Auto Reset.",
    Callback = function(v)
        if v then
            if not S.hrp then
                Toggles.Fly:SetValue(false)
                return
            end
            S.hrp.Anchored = false
            flyBV = Instance.new("BodyVelocity")
            flyBV.MaxForce = Vector3.new(1e6, 1e6, 1e6)
            flyBV.Velocity = Vector3.zero
            flyBV.Parent = S.hrp
        elseif flyBV then
            flyBV:Destroy()
            flyBV = nil
        end
    end,
})
flyToggle:AddKeyPicker("FlyKey", {
    Default = "F",
    Mode = "Toggle",
    SyncToggleState = false,
    Text = "Fly",
    Callback = function() Toggles.Fly:SetValue(not Toggles.Fly.Value) end,
})
PlL:AddSlider("FlySpeed", {
    Text = "Fly speed",
    Default = 5,
    Min = 1,
    Max = 50,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})
PlL:AddToggle("InfJump", {
    Text = "Infinite Jump",
    Default = false,
    Callback = function() end,
})

RunService.RenderStepped:Connect(function()
    if not flyBV or not flyBV.Parent or not flag("Fly") then return end
    local speed = (Options.FlySpeed and Options.FlySpeed.Value or 5) * 10
    local dir = S.hum and S.hum.MoveDirection or Vector3.zero
    local v = dir * speed
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then v += Vector3.new(0, speed, 0) end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then v -= Vector3.new(0, speed, 0) end
    flyBV.Velocity = v
end)

UserInputService.JumpRequest:Connect(function()
    if flag("InfJump") and S.hum then
        S.hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

RunService.Heartbeat:Connect(function()
    if flag("JumpPower") and S.hum then
        S.hum.UseJumpPower = true
        S.hum.JumpPower = Options.JumpPowerValue and Options.JumpPowerValue.Value or 50
    end
    if floatPart and floatPart.Parent and S.hrp then
        local off = Options.FloatOffset and Options.FloatOffset.Value or 3.5
        floatPart.CFrame = CFrame.new(S.hrp.Position - Vector3.new(0, off, 0))
    end
end)

RunService.Stepped:Connect(function()
    if not flag("Noclip") or not S.char then return end
    for _, p in ipairs(S.char:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
            noclipSaved[p] = true
            p.CanCollide = false
        end
    end
end)

PlR:AddToggle("Noclip", {
    Text = "Noclip",
    Default = false,
    Callback = function(v)
        if not v then
            for p in pairs(noclipSaved) do
                if p.Parent then p.CanCollide = true end
            end
            table.clear(noclipSaved)
        end
    end,
})
PlR:AddToggle("Float", {
    Text = "Float (platform under feet)",
    Default = false,
    Callback = function(v)
        if v then
            floatPart = Instance.new("Part")
            floatPart.Name = "CAKEHUB_Float"
            floatPart.Size = Vector3.new(4, 1, 4)
            floatPart.Anchored = true
            floatPart.CanCollide = true
            floatPart.Transparency = 1
            floatPart.Parent = Workspace
        elseif floatPart then
            floatPart:Destroy()
            floatPart = nil
        end
    end,
})
PlR:AddSlider("FloatOffset", {
    Text = "Float offset",
    Default = 3.5,
    Min = 2.5,
    Max = 6,
    Rounding = 1,
    Compact = true,
    Callback = function() end,
})
PlR:AddToggle("Massless", {
    Text = "Massless character",
    Default = false,
    Callback = function(v)
        if S.char then
            for _, p in ipairs(S.char:GetDescendants()) do
                if p:IsA("BasePart") then p.Massless = v end
            end
        end
    end,
})
PlR:AddDivider()

local function unragdollSelf()
    fire(R.Ragdoll, S.hrp, 0)
    fire(R.StopAllVelocity)
    if S.hum then
        S.hum.PlatformStand = false
        local flagged = S.hum:FindFirstChild("Ragdolled")
        if flagged then flagged.Value = false end
    end
    if S.hrp then freeze(S.hrp) end
    local rpc = S.char and S.char:FindFirstChild("RagdollPlayerCharacter")
    local unrag = rpc and rpc:FindFirstChild("UnragdollThisCharacter")
    if unrag then pcall(function() unrag:Fire() end) end
end

PlR:AddToggle("PermRagdoll", {
    Text = "Perm Ragdoll (self)",
    Default = false,
    Tooltip = "RagdollRemote 1 every 0.5 s + PlatformStand",
    Callback = function(v)
        if v then
            task.spawn(function()
                while flag("PermRagdoll") do
                    if S.hrp then fire(R.Ragdoll, S.hrp, 1) end
                    if S.hum then S.hum.PlatformStand = true end
                    task.wait(0.5)
                end
                unragdollSelf()
            end)
        end
    end,
})
PlR:AddButton({
    Text = "Unragdoll",
    Tooltip = "RagdollRemote 0, StopAllVelocity, Ragdolled flag, UnragdollThisCharacter",
    Func = unragdollSelf,
})
PlR:AddButton({
    Text = "Stop Velocity",
    Tooltip = "GameCorrectionEvents.StopAllVelocity + zero own velocity (anti-fling)",
    Func = function()
        fire(R.StopAllVelocity)
        if S.hrp then freeze(S.hrp) end
    end,
})

onUnload(function()
    if walkConn then walkConn:Disconnect() end
    if flyBV then flyBV:Destroy() end
    if floatPart then floatPart:Destroy() end
    for p in pairs(noclipSaved) do
        if p.Parent then p.CanCollide = true end
    end
    table.clear(noclipSaved)
    if S.hum and jumpSaved then
        S.hum.UseJumpPower = jumpSaved.use
        S.hum.JumpPower = jumpSaved.power
    end
end)

-- ============================================================================
-- 12. TARGET (Resonance layout: Target / Apply / Method Settings)
-- ============================================================================
local TgL = Tabs.Target:AddLeftGroupbox("Target", "circle-user-round")
local TgA = Tabs.Target:AddLeftGroupbox("Apply", "dock")
local TgM = Tabs.Target:AddRightGroupbox("Method Settings", "apple")

local function selectionToSet(tbl)
    local set = {}
    if type(tbl) == "string" then
        set[tbl] = true
    elseif type(tbl) == "table" then
        for k, v in pairs(tbl) do
            if type(k) == "string" then set[k] = true end
            if type(v) == "string" then set[v] = true end
        end
    end
    return set
end

-- ---- kick engine: Resonance primitives ----
-- ownership claim: my position + 1.593 looking at the target (Resonance Grab)
local function grabClaim(root)
    if not root or not root.Parent or not S.hrp then return false end
    return fire(R.SetNetworkOwner, root, CFrame.new((S.hrp.CFrame * CFrame.new(0, 1.593, 0)).Position, root.Position))
end

local function release(root)
    return fire(R.DestroyGrabLine, root)
end

local function isNetworkOwner(root)
    if not root or not root:IsA("BasePart") then return false end
    local arp = root.AssemblyRootPart or root
    return (not arp.Anchored) and arp.ReceiveAge == 0
end

-- Resonance SNO, reduced: claim, wait for ReceiveAge 0, teleport near when 31+ studs away
local function acquire(root)
    if not root or not root.Parent then return false end
    if isNetworkOwner(root) then return true end
    local home = S.hrp and S.hrp.CFrame
    local far = home ~= nil and (home.Position - root.Position).Magnitude >= 31
    if far then
        tpNear(root)
        task.wait(0.1)
    end
    grabClaim(root)
    local t0 = os.clock()
    while os.clock() - t0 < 0.6 do
        if isNetworkOwner(root) then break end
        task.wait()
    end
    local owned = isNetworkOwner(root)
    if far then tpSelf(home) end
    return owned
end

local function createAlign(root, withOrientation)
    local att = Instance.new("Attachment")
    att.Name = "RSC"
    att.Parent = root
    local ap = Instance.new("AlignPosition")
    ap.Mode = Enum.PositionAlignmentMode.OneAttachment
    ap.Name = "RSC"
    ap.MaxForce = math.huge
    ap.Responsiveness = 200
    ap.Attachment0 = att
    ap.Parent = root
    ap.Destroying:Once(function() if att then att:Destroy() end end)
    if withOrientation then
        local ao = Instance.new("AlignOrientation")
        ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
        ao.Name = "RSC"
        ao.MaxTorque = math.huge
        ao.Responsiveness = 200
        ao.Attachment0 = att
        ao.Parent = root
        ao.Destroying:Once(function() if att then att:Destroy() end end)
        return ap, ao
    end
    return ap
end

local LIMB_OFFSETS = {
    Head = CFrame.new(0, 1.5, 0),
    ["Left Arm"] = CFrame.new(-1.5, 0, 0),
    ["Right Arm"] = CFrame.new(1.5, 0, 0),
    ["Left Leg"] = CFrame.new(-0.5, -2, 0),
    ["Right Leg"] = CFrame.new(0.5, -2, 0),
    Torso = CFrame.new(),
}

local function toggleMotor6D(c, enabled, ballSockets)
    if not c then return end
    local hum = c:FindFirstChildOfClass("Humanoid")
    local torso = c:FindFirstChild("Torso")
    local rag = hum and hum:FindFirstChild("Ragdolled")
    if not torso or not rag then return end
    if not rag.Value then
        for _, m in ipairs(torso:GetChildren()) do
            if m:IsA("Motor6D") then m.Enabled = enabled end
        end
    end
    if ballSockets and (not enabled or rag.Value) then
        for _, name in ipairs({ "Left Leg", "Right Leg", "Left Arm", "Right Arm", "Head" }) do
            local limb = c:FindFirstChild(name)
            local bsc = limb and limb:FindFirstChild("BallSocketConstraint")
            if bsc then bsc.Enabled = enabled end
        end
    end
end

local function repositionLimbs(c, resetVel)
    if not c then return end
    local root, torso = c:FindFirstChild("HumanoidRootPart"), c:FindFirstChild("Torso")
    if not root or not torso then return end
    local neck = torso:FindFirstChild("Neck")
    if neck and neck.Enabled then return end
    local look = root.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 0.001 then return end
    local base = CFrame.lookAt(root.Position, root.Position + flat.Unit)
    for name, off in pairs(LIMB_OFFSETS) do
        local limb = c:FindFirstChild(name)
        if limb and limb:IsA("BasePart") then
            limb.CFrame = base * off
            if resetVel then freeze(limb) end
        end
    end
end

local function toggleCollisions(c, canCollide)
    if not c then return end
    for _, child in ipairs(c:GetChildren()) do
        if child:IsA("BasePart") then
            if canCollide then
                if child.Name == "Torso" or child.Name == "Head" then child.CanCollide = true end
            else
                child.CanCollide = false
            end
        end
    end
end

local function findNicePart(model)
    if not model then return nil end
    if model:IsA("BasePart") then return model end
    return model.PrimaryPart or model:FindFirstChild("Main") or model:FindFirstChildWhichIsA("BasePart", true)
end

-- anti-kick shurikens: kill their TouchInterest, claim them, fling the rest of the inventory down
local function removeSticky(c)
    if not c or not c.Parent then return end
    local plotItems = Workspace:FindFirstChild("PlotItems")
    for _, part in ipairs(c:GetDescendants()) do
        if part:IsA("BasePart") and part.Parent then
            for _, connected in ipairs(part:GetConnectedParts()) do
                if connected.Name == "StickyPart" and connected.Parent then
                    for _, child in ipairs(connected:GetChildren()) do
                        if child:IsA("TouchInterest") then child:Destroy() end
                    end
                    local holder = connected.Parent
                    if holder and not holder:IsDescendantOf(plotItems or Workspace) then
                        local nice = findNicePart(holder)
                        if nice then grabClaim(nice) end
                    end
                end
            end
        end
    end
    local p = Players:GetPlayerFromCharacter(c)
    local inv = p and Workspace:FindFirstChild(p.Name .. "SpawnedInToys")
    local root = c:FindFirstChild("HumanoidRootPart")
    if not inv or not root then return end
    for _, m in ipairs(inv:GetChildren()) do
        if m:IsA("Model") and (m:GetPivot().Position - root.Position).Magnitude < 10 then
            local nice = findNicePart(m)
            if nice then
                toggleCollisions(m, false)
                grabClaim(nice)
                if not m:FindFirstChild("StickyPart") and not nice:FindFirstChild("RscBV") then
                    local bv = Instance.new("BodyVelocity")
                    bv.Velocity = Vector3.new(0, -50000, 0)
                    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                    bv.Name = "RscBV"
                    bv.Parent = nice
                    Debris:AddItem(bv, 2)
                end
            end
        end
    end
end

-- EKI: hidden PhysicsRepRootPart makes my position writes authoritative for that assembly
local function setPhysicsRoot(root, value)
    if not root or not sethiddenproperty then return false end
    return (pcall(sethiddenproperty, root, "PhysicsRepRootPart", value))
end

-- ragdoll the victim with a pallet (Resonance Ragdoll): SoundPart claimed, Main pinned at Y 100000
local ragdollBusy = false
local function ragdollVictim(c)
    if not c or not c.Parent or ragdollBusy then return false end
    local head, torso = c:FindFirstChild("Head"), c:FindFirstChild("Torso")
    local hum = c:FindFirstChildOfClass("Humanoid")
    local rag = hum and hum:FindFirstChild("Ragdolled")
    if not (head and torso and rag) or rag.Value then return false end
    ragdollBusy = true
    local inv = myToys()
    local pallet = inv and (inv:FindFirstChild("RagdollRSC") or inv:FindFirstChild("PalletLightBrown"))
    if not pallet and S.hrp then
        invoke(R.SpawnToy, "PalletLightBrown", S.hrp.CFrame, Vector3.zero)
        local t0 = os.clock()
        while os.clock() - t0 < 2 do
            inv = myToys()
            pallet = inv and inv:FindFirstChild("PalletLightBrown")
            if pallet then break end
            task.wait(0.1)
        end
    end
    local result = false
    if pallet then
        pallet.Name = "RagdollRSC"
        local sound, main = pallet:FindFirstChild("SoundPart"), pallet:FindFirstChild("Main")
        if sound and main and grabClaim(sound) then
            for _, child in ipairs(pallet:GetChildren()) do
                if child:IsA("BasePart") then child.CanCollide = false end
            end
            if not main:FindFirstChild("RagdollBP") then
                local bp = Instance.new("BodyPosition")
                bp.Name = "RagdollBP"
                bp.D = 1500
                bp.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                bp.Position = Vector3.new(0, 100000, 0)
                bp.Parent = main
            end
            local t0 = os.clock()
            while true do
                sound.Position = torso.Position
                sound.AssemblyLinearVelocity = Vector3.new(0, -10, 0)
                task.wait(0.1)
                if rag.Value or not main.Parent or not c.Parent or os.clock() - t0 > 0.5 then break end
            end
            result = rag.Value
        end
    end
    ragdollBusy = false
    return result
end

-- Resonance Void: Y 9e9 with upward velocity, release after 0.35 s
local function voidPlayer(p)
    local ok, c, root = isAlive(p)
    if not ok then return false end
    local spawnLoc = Workspace:FindFirstChild("SpawnLocation")
    if spawnLoc and (spawnLoc.Position - root.Position).Magnitude > 15000 then return false end
    if not grabClaim(root) then return false end
    pcall(function()
        c:PivotTo(CFrame.new(0, 9e9, 0) * root.CFrame:Inverse() * c:GetPivot())
        root.CFrame = CFrame.new(0, 9e9, 0)
        root.AssemblyLinearVelocity = Vector3.new(0, 9e9, 0)
    end)
    task.delay(0.35, release, root)
    return true
end

-- ---- NK: Target-tab kick (Resonance 34754-34968) ----
local nk = { pins = {}, token = 0 }

local function nkCleanup(p)
    nk.pins[p] = nil
    local c = p.Character
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if root then
        local ap, ao = root:FindFirstChild("KickAP"), root:FindFirstChild("KickAO")
        if ap then ap:Destroy() end
        if ao then ao:Destroy() end
        local weld = root:FindFirstChild("WeldHRP")
        local hum = c:FindFirstChildOfClass("Humanoid")
        local rag = hum and hum:FindFirstChild("Ragdolled")
        if weld and rag and rag.Value then weld.Enabled = true end
        if K.eki and isNetworkOwner(root) then setPhysicsRoot(root, nil) end
    end
    if c then
        toggleMotor6D(c, true, true)
        toggleCollisions(c, true)
    end
end

local function nkApply(p, i, n)
    local ok, c, root = isAlive(p)
    local torso = c and c:FindFirstChild("Torso")
    if not (ok and torso) or not S.hrp then
        nkCleanup(p)
        return
    end
    local a = (math.pi * 2 / n) * (i - 1)
    local pos = S.hrp.Position + Vector3.new(math.cos(a) * 10, K.height, math.sin(a) * 10)
    local ap, ao = root:FindFirstChild("KickAP"), root:FindFirstChild("KickAO")
    if not ap or not ao then
        if ap then ap:Destroy() end
        if ao then ao:Destroy() end
        ap = Instance.new("BodyPosition")
        ao = Instance.new("BodyGyro")
        ap.D = 200
        ap.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        ap.Position = pos
        ap.Parent = root
        ao.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        ao.D = 200
        ao.CFrame = CFrame.new()
        ao.Parent = root
        ap.Name = "KickAP"
        ao.Name = "KickAO"
    end
    local weld = root:FindFirstChild("WeldHRP")
    if weld then weld.Enabled = false end
    ap.Position = pos

    local function afterClaim()
        if K.delayMode == "Normal" then
            task.spawn(function()
                task.wait()
                release(root)
            end)
        else
            task.delay(0.2, release, root)
        end
        if K.ragdoll then task.spawn(ragdollVictim, c) end
        if K.removeAntiKick then task.spawn(removeSticky, c) end
        toggleCollisions(c, false)
        repositionLimbs(c, true)
        if K.eki then
            task.delay(0.6, function()
                if nk.pins[p] and isNetworkOwner(root) then setPhysicsRoot(root, root) end
            end)
        end
    end

    if (S.hrp.Position - root.Position).Magnitude <= 33 then
        grabClaim(root)
        afterClaim()
    elseif acquire(root) then
        pcall(function()
            root.CFrame = CFrame.new(pos)
            freeze(root)
        end)
        grabClaim(root)
        afterClaim()
    elseif K.eki then
        setPhysicsRoot(root, nil)
    end
end

local function nkLoop(serverMode)
    nk.token += 1
    local myToken = nk.token
    local toggleName = serverMode and "LoopApplyServer" or "LoopApplySelected"
    task.spawn(function()
        while flag(toggleName) and nk.token == myToken do
            local list = serverMode and otherPlayers(true) or targetPlayers(true)
            local n = #list
            local active = {}
            for _, p in ipairs(list) do active[p] = true end
            for p in pairs(nk.pins) do
                if not active[p] then nkCleanup(p) end
            end
            for i, p in ipairs(list) do
                if nk.token ~= myToken then return end
                nk.pins[p] = true
                nkApply(p, i, n)
            end
            task.wait(K.delayMode == "Normal" and 0.1 or 0)
        end
        for p in pairs(nk.pins) do nkCleanup(p) end
    end)
end

-- ---- Kick Server: Circle + Lag (Resonance 30024-30158) ----
local kickServerState = { running = false }

local function kickServer(force)
    if kickServerState.running then return false end
    local now = os.clock()
    local list = {}
    for _, p in ipairs(targetPlayers(true)) do
        local ok = isAlive(p)
        if ok and (force or now - (K.cooldowns[p] or -math.huge) >= 15) then table.insert(list, p) end
    end
    if #list == 0 then return false end
    kickServerState.running = true
    local pins, positions = {}, {}
    local conn = nil
    local ok, err = pcall(function()
        startLineLag()
        if not S.hrp then return end
        local origin = S.hrp.Position
        conn = RunService.Heartbeat:Connect(function()
            for root, cf in pairs(positions) do
                if root.Parent then
                    root.CFrame = cf
                    freeze(root)
                else
                    positions[root] = nil
                end
            end
        end)
        for i, p in ipairs(list) do
            local alive, c, root = isAlive(p)
            if alive then
                K.cooldowns[p] = os.clock()
                if acquire(root) then
                    local a = i / #list * math.pi * 2
                    positions[root] = CFrame.new(origin + Vector3.new(math.cos(a) * 15, 15, math.sin(a) * 15))
                    table.insert(pins, root)
                    pcall(function() root.CFrame = positions[root] end)
                end
            end
        end
        task.spawn(function()
            task.wait(3)
            if conn then conn:Disconnect() conn = nil end
        end)
        task.wait(0.15)
        for _, root in ipairs(pins) do
            if root.Parent then release(root) end
        end
        for _, root in ipairs(pins) do
            if root.Parent then task.spawn(removeSticky, root.Parent) end
        end
        task.wait(6)
        stopLineLag()
    end)
    if conn then conn:Disconnect() end
    kickServerState.running = false
    if not ok then warn("[CAKEHUB] kick server: " .. tostring(err)) end
    return #pins > 0
end

local function applyMethods(serverMode)
    local list = serverMode and otherPlayers(true) or targetPlayers(true)
    if serverMode and K.methods.Kick and K.serverMethod == "Circle + Lag" then
        kickServer(false)
        return
    end
    for _, p in ipairs(list) do
        if K.methods.Kick then
            if K.serverMethod == "Void" then
                voidPlayer(p)
            else
                nk.pins[p] = true
                nkApply(p, 1, 1)
                task.delay(1.5, nkCleanup, p)
            end
        end
        if K.methods.Void then voidPlayer(p) end
        if K.methods.Kill then voidKill(p) end
        if K.methods.Bring then bringPlayer(p) end
        if K.methods["Remove Anti-Kick"] then task.spawn(removeSticky, p.Character) end
        task.wait()
    end
end

-- ---- UI ----
TgL:AddDropdown("Targets", {
    Text = "Target",
    Values = playerLabels(),
    Default = nil,
    Multi = true,
    AllowNull = true,
    MaxVisibleDropdownItems = 15,
    Tooltip = "Loops and one-shot actions act on this list",
    Callback = function(v)
        S.targets = selectionToNames(v)
    end,
})
TgL:AddButton({
    Text = "Refresh Players",
    Func = refreshTargetLists,
})

TgA:AddToggle("LoopApplySelected", {
    Text = "Loop Apply Method Selected",
    Default = false,
    Tooltip = "Keeps applying selected methods to selected players",
    Callback = function(v)
        if v then nkLoop(false) end
    end,
})
TgA:AddToggle("LoopApplyServer", {
    Text = "Loop Apply Method Server",
    Default = false,
    Tooltip = "Keeps applying selected methods to all players",
    Callback = function(v)
        if v then nkLoop(true) end
    end,
})
TgA:AddButton({
    Text = "Apply Method Selected",
    Func = function() task.spawn(applyMethods, false) end,
})
TgA:AddButton({
    Text = "Apply Method Server",
    Func = function() task.spawn(applyMethods, true) end,
})

TgM:AddDropdown("Methods", {
    Values = { "Kick", "Void", "Kill", "Bring", "Remove Anti-Kick" },
    Multi = true,
    AllowNull = true,
    Text = "Methods",
    Callback = function(v)
        K.methods = selectionToSet(v)
    end,
})

local kickDep = TgM:AddDependencyBox()
kickDep:SetupDependencies({ { Options.Methods, "Kick" } })
kickDep:AddDivider("Kick Settings")
kickDep:AddDropdown("NKDelayConf", {
    Values = { "Normal", "Faster but worse" },
    Multi = false,
    Default = "Normal",
    Text = "Delay Mode",
    Callback = function(v)
        K.delayMode = v
    end,
})
kickDep:AddToggle("RagdollNK", {
    Text = "Loop Ragdoll",
    Default = true,
    Callback = function(v)
        K.ragdoll = v
    end,
})
kickDep:AddToggle("AntiKickRemoverNK", {
    Text = "Remove Anti-Kick",
    Default = true,
    Callback = function(v)
        K.removeAntiKick = v
    end,
})
kickDep:AddToggle("EKIToggle", {
    Text = "Experimental Kick Improvements [BETA]",
    Risky = true,
    Default = false,
    Tooltip = "Improves the kick, but can get very buggy! This also doesn't work on bad executors",
    DisabledTooltip = "Your executor does not support this feature!",
    Disabled = typeof(sethiddenproperty) ~= "function",
    Callback = function(v)
        K.eki = v
    end,
})
kickDep:AddSlider("HeightNK", {
    Text = "Kick Height",
    Default = 15,
    Min = 0,
    Max = 28,
    Compact = true,
    Rounding = 0,
    Callback = function(v)
        K.height = v
    end,
})
kickDep:AddDivider("Kick Server Settings")
kickDep:AddDropdown("KickServerMethod", {
    Values = { "Circle + Lag", "Void" },
    Multi = false,
    Default = "Circle + Lag",
    Text = "Kick Server Method",
    Callback = function(v)
        K.serverMethod = v
    end,
})

-- destroy server (Destroy Panel) lives on Misc
local DsR = Tabs.Misc:AddRightGroupbox("Destroy Server", "server")
local destroyBusy = false

DsR:AddDropdown("DestroyHeight", {
    Text = "Height",
    Values = { "Spawn (35)", "Heaven (1e9)" },
    Default = "Spawn (35)",
    Callback = function() end,
})
DsR:AddButton({
    Text = "Destroy Server",
    Tooltip = "Line lag, then every non-whitelisted player is claimed, lifted to height and pinned with BodyPosition",
    Func = function()
        if destroyBusy then return end
        destroyBusy = true
        task.spawn(function()
            local height = Options.DestroyHeight.Value == "Heaven (1e9)" and 1e9 or 35
            startLineLag()
            task.wait(1)
            if not S.hrp then
                stopLineLag()
                destroyBusy = false
                return
            end
            local victims = {}
            for _, p in ipairs(otherPlayers(true)) do
                local _, c, root = isAlive(p)
                table.insert(victims, { player = p, root = root })
            end
            if #victims == 0 then
                stopLineLag()
                destroyBusy = false
                notify("CAKEHUB", "no players to move")
                return
            end
            for _, v in ipairs(victims) do
                tpNear(v.root)
                task.wait(0.2)
                claim(v.root)
                task.wait()
            end
            local radius = 40
            local step = (math.pi * 2) / #victims
            for i, v in ipairs(victims) do
                local a = (i - 1) * step
                local x, z = math.cos(a) * radius, math.sin(a) * radius
                pcall(function()
                    v.root.CFrame = CFrame.new(x, height, z)
                    freeze(v.root)
                end)
                local bp = Instance.new("BodyPosition")
                bp.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                bp.P = 40000000
                bp.Position = Vector3.new(x, height, z)
                bp.Parent = v.root
                Debris:AddItem(bp, 2)
                task.wait()
            end
            for _ = 1, 8 do
                for _, v in ipairs(victims) do
                    fire(R.CreateGrabLine, v.root, CFrame.new(0, 1e9, 0))
                    task.wait()
                    fire(R.DestroyGrabLine, v.root)
                end
                task.wait(0.3)
            end
            notify("CAKEHUB", "destroy server: done, line lag still running")
            destroyBusy = false
        end)
    end,
})
DsR:AddButton({
    Text = "Stop Line Lag",
    Func = function()
        stopLineLag()
        notify("CAKEHUB", "line lag stopped")
    end,
})

-- ============================================================================
-- 13. BLOBMAN (Resonance layout: Target / Apply / Settings / Method Settings)
-- ============================================================================
S.blobTargets = {}

local function blobTargets(aliveOnly)
    local list = {}
    for name in pairs(S.blobTargets) do
        local p = Players:FindFirstChild(name)
        if p and not isWhitelisted(p) then
            local ok = isAlive(p)
            if not aliveOnly or ok then table.insert(list, p) end
        end
    end
    return list
end

local function blobComponents()
    local b = myBlob()
    if not b then return nil end
    local scr = b:FindFirstChild("BlobmanSeatAndOwnerScript", true)
    local rd, ld = b:FindFirstChild("RightDetector"), b:FindFirstChild("LeftDetector")
    return {
        model = b,
        grab = (scr and scr:FindFirstChild("CreatureGrab")) or R.CreatureGrab,
        drop = scr and scr:FindFirstChild("CreatureDrop"),
        rel = scr and scr:FindFirstChild("CreatureRelease"),
        rightWeld = rd and rd:FindFirstChild("RightWeld"),
        leftWeld = ld and ld:FindFirstChild("LeftWeld"),
        rightOri = rd and rd:FindFirstChildWhichIsA("AlignOrientation"),
    }
end

-- ---- Blobman KickTargets (Resonance 29906-30014): ring in front, align pin, grab, 2 s hold ----
local function blobKickTargets(list, serverMode)
    local comp = blobComponents()
    if not (comp and comp.grab and comp.drop and comp.rightWeld and S.hrp and S.hum and S.hum.Health > 0) then
        notify("CAKEHUB", "blobman: components missing")
        return false
    end
    if not sittingOn(comp.model) and not sitOn(comp.model) then
        notify("CAKEHUB", "blobman: could not sit")
        return false
    end
    local victims = {}
    fire(comp.drop, comp.rightWeld)
    for _, p in ipairs(list) do
        local skip = serverMode and (os.clock() - (K.cooldowns[p] or -math.huge) < 7)
        if not skip then
            local ok, c, root, hum = isAlive(p)
            local valid = ok and not isWhitelisted(p) and not hum.SeatPart and not (root.AssemblyRootPart or root).Massless
            if valid then
                release(root)
                table.insert(victims, { player = p, root = root })
                if serverMode then K.cooldowns[p] = os.clock() end
            end
        end
    end
    if #victims == 0 then return false end
    comp.rightWeld.Enabled = false
    local aligns = {}
    for i, v in ipairs(victims) do
        v.cf = S.hrp.CFrame * CFrame.Angles(0, i / #victims * math.pi * 2, 0) * CFrame.new(0, 5, -20)
        pcall(function()
            v.root.CFrame = v.cf
            freeze(v.root)
        end)
        local ap, ao = createAlign(v.root, true)
        ap.Position = v.cf.Position
        ao.CFrame = v.cf - v.cf.Position
        table.insert(aligns, ap)
        table.insert(aligns, ao)
    end
    task.wait(0.35)
    for _, v in ipairs(victims) do
        if v.root.Parent then
            grabClaim(v.root)
            release(v.root)
            fire(comp.grab, nil, v.root, comp.rightWeld)
            if K.blobRemoveSticky then task.spawn(removeSticky, v.player.Character) end
            task.wait()
        end
    end
    fire(comp.grab, nil, S.hrp, comp.rightWeld)
    local t0 = os.clock()
    while os.clock() - t0 < 2 do
        for _, v in ipairs(victims) do
            if v.root.Parent then
                v.root.CFrame = v.cf
                freeze(v.root)
            end
        end
        RunService.Heartbeat:Wait()
    end
    if comp.rightWeld.Parent then
        comp.rightWeld.Attachment0 = nil
        comp.rightWeld.Enabled = true
    end
    for _, a in ipairs(aligns) do
        if a.Parent then a:Destroy() end
    end
    K.kicked += #victims
    notify("CAKEHUB", ("blob kick: %d targets"):format(#victims))
    return true
end

-- ---- Blobman LoopKick (Resonance 30285-30388): per-target loop, Grab-Drop / Grab-Release ----
local blobBusy = {}

local function blobLoopKick(p, toggleName, serverMode)
    local b = myBlob()
    if not b or not S.hrp or not S.hum or not S.hum.SeatPart then return end
    local ok, c, root, hum = isAlive(p)
    local rootAtt = root and root:FindFirstChild("RootAttachment")
    if not ok or not rootAtt then return end
    if (root.AssemblyRootPart or root).Massless then return end
    local fpp = root:FindFirstChild("FirePlayerPart")
    local wc = fpp and fpp:FindFirstChild("WeldConstraint")
    if not (fpp and wc and wc.Enabled) then return end
    local comp = blobComponents()
    if not (comp and comp.grab and comp.drop and comp.rel and comp.rightWeld and comp.leftWeld) then return end
    comp.rightWeld.Enabled = false
    if comp.rightOri then comp.rightOri.Enabled = false end
    if acquire(root) or release(root) then
        hum.Sit = true
        task.delay(0.5, function() hum.Sit = false end)
        local cf = S.hrp.CFrame * CFrame.new(K.bx, K.by, K.bz)
        pcall(function()
            root.CFrame = cf
            freeze(root)
        end)
        local ap, ao = createAlign(root, true)
        ap.Position = cf.Position
        task.delay(0.2, function()
            grabClaim(root)
            release(root)
        end)
        fire(comp.drop, comp.rightWeld)
        fire(comp.drop, comp.leftWeld)
        task.wait(0.06)
        rootAtt.Parent = c
        while p.Parent and root.Parent and hum.Health > 0 and b.Parent
            and (serverMode or S.blobTargets[p.Name] == true) and flag(toggleName) and K.blobMethod == "Kick"
            and (S.hrp.Position - root.Position).Magnitude <= 41 and not hum.SeatPart and S.hum.Sit do
            task.spawn(toggleMotor6D, c, false, true)
            task.spawn(repositionLimbs, c)
            task.spawn(toggleCollisions, c, false)
            if comp.rightOri then
                comp.rightOri.Enabled = false
                comp.rightOri.Attachment0 = nil
            end
            comp.rightWeld.Enabled = false
            comp.rightWeld.Attachment0 = nil
            ap.Position = (S.hrp.CFrame * CFrame.new(K.bx, K.by, K.bz)).Position
            freeze(root)
            if K.blobRemoveSticky then task.spawn(removeSticky, c) end
            if K.blobKick == "Grab-Drop" then
                fire(comp.grab, nil, root, comp.rightWeld)
                task.wait()
                fire(comp.drop, comp.rightWeld)
                task.wait()
                if K.blobNetSpam then
                    grabClaim(root)
                    release(root)
                end
            else
                fire(comp.grab, nil, root, comp.rightWeld)
                task.wait()
                fire(comp.rel, comp.rightWeld)
                grabClaim(root)
                task.spawn(ragdollVictim, c)
                if wc.Enabled then release(root) end
                task.wait()
            end
        end
        rootAtt.Parent = root
        task.spawn(toggleMotor6D, c, true)
        task.spawn(toggleCollisions, c, true)
        if ao then ao:Destroy() end
        ap:Destroy()
    end
end

local function blobLoop(serverMode)
    local toggleName = serverMode and "LoopApplyBlobServer" or "LoopApplyBlobSelected"
    task.spawn(function()
        while flag(toggleName) do
            local list = serverMode and otherPlayers(true) or blobTargets(true)
            if K.blobMethod == "Kick" and serverMode then
                blobKickTargets(list, true)
                task.wait(1)
            else
                for _, p in ipairs(list) do
                    if not flag(toggleName) then return end
                    local alive = isAlive(p)
                    if alive and not blobBusy[p] then
                        if K.blobMethod == "Kick" then
                            task.spawn(function()
                                blobBusy[p] = true
                                local ok2, err = pcall(blobLoopKick, p, toggleName, serverMode)
                                blobBusy[p] = nil
                                if not ok2 then warn("[CAKEHUB] blob kick: " .. tostring(err)) end
                            end)
                        elseif K.blobMethod == "Kill" then
                            voidKill(p)
                        elseif K.blobMethod == "Bring" then
                            bringPlayer(p)
                        end
                    end
                end
                task.wait()
            end
        end
    end)
end

local function blobApply(serverMode)
    local list = serverMode and otherPlayers(true) or blobTargets(true)
    if K.blobMethod == "Kick" then
        task.spawn(blobKickTargets, list, serverMode)
        return
    end
    for _, p in ipairs(list) do
        if K.blobMethod == "Kill" then
            voidKill(p)
        elseif K.blobMethod == "Bring" then
            bringPlayer(p)
        end
    end
end

RunService.Heartbeat:Connect(function()
    if not K.freezeBlob then return end
    local b = myBlob()
    if b then
        for _, p in ipairs(b:GetDescendants()) do
            if p:IsA("BasePart") then freeze(p) end
        end
    end
end)

-- ---- UI ----
local BmT = Tabs.Blobman:AddLeftGroupbox("Target", "circle-user-round")
local BmA = Tabs.Blobman:AddLeftGroupbox("Apply", "dock")
local BmS = Tabs.Blobman:AddRightGroupbox("Settings", "settings")
local BmM = Tabs.Blobman:AddRightGroupbox("Method Settings", "apple")

BmT:AddDropdown("BlobTargets", {
    Text = "Blobman",
    Values = playerLabels(),
    Default = nil,
    Multi = true,
    AllowNull = true,
    MaxVisibleDropdownItems = 15,
    Tooltip = "Blobman loops and one-shot actions act on this list",
    Callback = function(v)
        S.blobTargets = selectionToNames(v)
    end,
})
BmT:AddButton({
    Text = "Refresh Players",
    Func = refreshTargetLists,
})

BmA:AddToggle("LoopApplyBlobSelected", {
    Text = "Loop Apply Method Selected",
    Default = false,
    Tooltip = "Keeps applying selected methods to selected players",
    Callback = function(v)
        if v then blobLoop(false) end
    end,
})
BmA:AddToggle("LoopApplyBlobServer", {
    Text = "Loop Apply Method Server",
    Default = false,
    Tooltip = "Keeps applying selected methods to all players",
    Callback = function(v)
        if v then blobLoop(true) end
    end,
})
BmA:AddButton({
    Text = "Apply Method Selected",
    Func = function() task.spawn(blobApply, false) end,
})
BmA:AddButton({
    Text = "Apply Method Server",
    Func = function() task.spawn(blobApply, true) end,
})

local autoSitToggle = BmS:AddToggle("AutoSitBlobman", {
    Text = "Auto Sit Blobman",
    Default = false,
    Tooltip = "Spawns a Blobman when missing and keeps you seated",
    Callback = function(v)
        if not v then return end
        task.spawn(function()
            while flag("AutoSitBlobman") do
                local b = myBlob() or spawnBlob()
                if b then sitOn(b) end
                task.wait(0.1)
            end
        end)
    end,
})
autoSitToggle:AddKeyPicker("ASBK", {
    Text = "Auto Sit Blobman",
    Default = nil,
    Mode = "Toggle",
    NoUI = false,
    SyncToggleState = true,
})
BmS:AddToggle("FreezeBlob", {
    Text = "Freeze Blobman",
    Default = false,
    Callback = function(v)
        K.freezeBlob = v
    end,
})
BmS:AddDivider()
BmS:AddButton({
    Text = "Spawn Blobman",
    Func = function()
        task.spawn(function()
            notify("CAKEHUB", spawnBlob() and "blobman spawned" or "blobman: spawn failed")
        end)
    end,
})
BmS:AddButton({
    Text = "Sit On Blobman",
    Func = function()
        task.spawn(function()
            local b = myBlob() or spawnBlob()
            notify("CAKEHUB", (b and sitOn(b)) and "seated" or "could not sit")
        end)
    end,
})
BmS:AddButton({
    Text = "Destroy Blobman",
    Func = function()
        destroyBlob()
        notify("CAKEHUB", "blobman destroyed")
    end,
})
BmS:AddDivider()
BmS:AddButton({
    Text = "Powerful Kick (PoopHub V2 + VIZER hold)",
    Tooltip = "Fresh Blobman, grab/release spam, ring at Y 90, 10x ownership, drop, re-grab burst, lift to Y 250 and pin. Acts on the Blobman target list, falls back to everyone.",
    Func = function()
        local list = blobTargets(true)
        if #list == 0 then list = otherPlayers(true) end
        task.spawn(function() powerfulKick(list) end)
    end,
})
BmS:AddSlider("KickSpam", {
    Text = "Grab/release spam",
    Default = 5,
    Min = 1,
    Max = 30,
    Rounding = 0,
    Compact = true,
    Callback = function(v) Kick.spam = v end,
})
BmS:AddSlider("KickHold", {
    Text = "Hold at Y 250 (s)",
    Default = 3,
    Min = 0,
    Max = 8,
    Rounding = 0,
    Compact = true,
    Callback = function(v) Kick.hold = v end,
})

BmM:AddDropdown("BlobMethod", {
    Values = { "Kick", "Kill", "Bring" },
    Default = "Kick",
    Multi = false,
    Text = "Blobman Method",
    Callback = function(v)
        K.blobMethod = v
    end,
})
BmM:AddDivider()
local blobDep = BmM:AddDependencyBox()
blobDep:SetupDependencies({ { Options.BlobMethod, "Kick" } })
blobDep:AddDropdown("KickSettingBlob", {
    Values = { "Grab-Drop", "Grab-Release" },
    Default = "Grab-Drop",
    Multi = false,
    Text = "Kick Method",
    Callback = function(v)
        K.blobKick = v
    end,
})
blobDep:AddToggle("ShurikenDeleteBlob", {
    Text = "Remove Anti-Kick [Sticky]",
    Default = true,
    Callback = function(v)
        K.blobRemoveSticky = v
    end,
})
local blobDep2 = blobDep:AddDependencyBox()
blobDep2:SetupDependencies({ { Options.KickSettingBlob, "Grab-Drop" } })
blobDep2:AddToggle("NetOwninKick", {
    Text = "Net Owner Spam",
    Default = false,
    Callback = function(v)
        K.blobNetSpam = v
    end,
})
blobDep:AddDivider()
blobDep:AddSlider("BlobKickX", { Text = "X Offset", Default = 0, Min = -5, Max = 5, Compact = true, Rounding = 1, Callback = function(v) K.bx = v end })
blobDep:AddSlider("BlobKickY", { Text = "Y Offset", Default = 25, Min = 10, Max = 40, Compact = true, Rounding = 1, Callback = function(v) K.by = v end })
blobDep:AddSlider("BlobKickZ", { Text = "Z Offset", Default = 0, Min = -5, Max = 5, Compact = true, Rounding = 1, Callback = function(v) K.bz = v end })

-- ============================================================================
-- 13b. KEYBINDS (Resonance layout)
-- ============================================================================
local KbL = Tabs.Keybinds:AddLeftGroupbox("LocalPlayer", "user")
local KbR = Tabs.Keybinds:AddRightGroupbox("Players", "users-round")

local function playerUnderMouse()
    local m = LocalPlayer:GetMouse()
    local t = m.Target
    local model = t and t:FindFirstAncestorOfClass("Model")
    local p = model and Players:GetPlayerFromCharacter(model)
    if p and p ~= LocalPlayer then return p end
    return targetPlayers(true)[1]
end

KbR:AddLabel("Blob Kick Player"):AddKeyPicker("bkickplr", {
    Default = "None",
    Mode = "Press",
    Callback = function()
        local p = playerUnderMouse()
        if p then task.spawn(blobKickTargets, { p }, false) end
    end,
})
KbR:AddLabel("Kick Player (NK)"):AddKeyPicker("nkickplr", {
    Default = "None",
    Mode = "Press",
    Callback = function()
        local p = playerUnderMouse()
        if p then
            nk.pins[p] = true
            nkApply(p, 1, 1)
            task.delay(1.5, nkCleanup, p)
        end
    end,
})
KbR:AddLabel("Void Player"):AddKeyPicker("voidplr", {
    Default = "None",
    Mode = "Press",
    Callback = function()
        local p = playerUnderMouse()
        if p then task.spawn(voidPlayer, p) end
    end,
})
KbL:AddLabel("Sit Blobman"):AddKeyPicker("sitblob", {
    Default = "None",
    Mode = "Press",
    Callback = function()
        task.spawn(function()
            local b = myBlob() or spawnBlob()
            if b then sitOn(b) end
        end)
    end,
})
KbL:AddLabel("Unragdoll"):AddKeyPicker("unrag", {
    Default = "None",
    Mode = "Press",
    Callback = unragdollSelf,
})
KbL:AddLabel("Toggle UI"):AddKeyPicker("toggleui", {
    Default = "None",
    Mode = "Press",
    Callback = function() Library:Toggle() end,
})
KbL:AddParagraph("Aimlock, toy aimlock, z-lock, pallet clutch and fly key pickers live on their toggles (Visual / Player). RightShift toggles the window.")

-- ============================================================================
-- 14. TELEPORT
-- ============================================================================
local TpL = Tabs.Misc:AddLeftGroupbox("Teleporting", "house")
local TpR = Tabs.Misc:AddRightGroupbox("Auto", "bot")

local MAP_POINTS = {
    { "Spawn", CFrame.new(0, -7.35, 0) },
    { "Spawn Cave", CFrame.new(-90, 14.6, -314.3) },
    { "Green House", CFrame.new(-538, -7, 74) },
    { "Pink House", CFrame.new(-478, -7, -147) },
    { "Barn", CFrame.new(-228, 82, -318) },
    { "Blue House", CFrame.new(496, 83, -350) },
    { "Chinese House", CFrame.new(542, 123, -93) },
    { "Purple House", CFrame.new(270, -7, 448) },
    { "Factory", CFrame.new(134, 347, 352) },
    { "Other Green House", CFrame.new(-359, 98, 357) },
    { "Big Cave", CFrame.new(-245, 80, 485) },
    { "Good Prison", CFrame.new(569.6, -7, 176.3) },
    { "RuHub Prison", CFrame.new(564, 82.5, 210) },
    { "Extremely Good Prison", CFrame.new(525, 76, 56) },
    { "Train Cave", CFrame.new(536.6, 87.5, -169.5) },
    { "Island Cave", CFrame.new(75.8, 323, 368.5) },
    { "Chinese Roof", CFrame.new(592, 153, -100) },
    { "UFO Cave", CFrame.new(29.6, 10.5, -225.8) },
    { "Prison", CFrame.new(195, -7, -561) },
    { "Blue House Slot", CFrame.new(562.2, 85.38, -212.56) },
    { "Spawn Slot", CFrame.new(51.75, -5.3, -121.64) },
    { "Haunted Slot", CFrame.new(164.57, -5.43, 530.97) },
    { "Random Slot", CFrame.new(-211.65, 85.7, 426.72) },
    { "Beach Slot", CFrame.new(-546.97, -5.3, -41.09) },
}
local MAP_NAMES = {}
for _, e in ipairs(MAP_POINTS) do table.insert(MAP_NAMES, e[1]) end

local FARM_ROUTE = {
    CFrame.new(-105.167564, 113.341957, 1368.97583),
    CFrame.new(-90.1123886, 113.342079, 2142.78418),
    CFrame.new(75.1767349, 113.342064, 2914.53857),
    CFrame.new(-110.502899, 115.149529, 3678.08765),
    CFrame.new(-113.162552, 115.149529, 4449.93994),
    CFrame.new(-115.828888, 115.149529, 5222.73584),
    CFrame.new(-118.45929, 115.149529, 5985.1167),
    CFrame.new(-121.168747, 115.149529, 6770.41064),
    CFrame.new(-126.530991, 75.1733704, 7531.75),
    CFrame.new(-90.3094559, 77.1855392, 8295.91406),
    CFrame.new(-56.0303154, -359.162079, 9487.84277),
}

TpL:AddDropdown("MapPoint", {
    Text = "Map point",
    Values = MAP_NAMES,
    Default = "Spawn",
    Callback = function() end,
})
TpL:AddButton({
    Text = "Teleport",
    Func = function()
        local want = Options.MapPoint.Value
        for _, e in ipairs(MAP_POINTS) do
            if e[1] == want then
                tpSelf(e[2])
                notify("CAKEHUB", "teleported: " .. e[1])
                return
            end
        end
        notify("CAKEHUB", "point not selected")
    end,
})

local farmRunId = 0
TpR:AddToggle("FarmRoute", {
    Text = "Auto Farm TP",
    Default = false,
    Tooltip = "11 points, respawn-safe: waits for a respawn before the next lap",
    Callback = function(v)
        farmRunId += 1
        local myId = farmRunId
        if not v then return end
        task.spawn(function()
            while flag("FarmRoute") and farmRunId == myId do
                local c = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
                local root = c:WaitForChild("HumanoidRootPart", 5)
                if root then
                    for _, cf in ipairs(FARM_ROUTE) do
                        if not (flag("FarmRoute") and farmRunId == myId) then return end
                        pcall(function()
                            root.CFrame = cf
                            freeze(root)
                        end)
                        task.wait(Options.FarmDelay and Options.FarmDelay.Value or 1)
                    end
                end
                if not (flag("FarmRoute") and farmRunId == myId) then return end
                LocalPlayer.CharacterAdded:Wait()
            end
        end)
    end,
})
TpR:AddSlider("FarmDelay", {
    Text = "Delay per teleport (s)",
    Default = 1,
    Min = 0.5,
    Max = 10,
    Rounding = 1,
    Compact = true,
    Callback = function() end,
})

-- ============================================================================
-- 15. VISUAL
-- ============================================================================
local VsL = Tabs.Visual:AddLeftGroupbox("ESP", "eye")
local VsR = Tabs.Visual:AddRightGroupbox("Aim & Lock", "crosshair")

local IGNORE_NAMES = { "ToyNumber", "Owner", "Decal", "Sound", "Attachment", "Highlight", "Tag" }

local function toyFolders()
    local list = {}
    for _, f in ipairs(Workspace:GetChildren()) do
        if f:IsA("Folder") and (f.Name:find("SpawnedToys") or f.Name:find("SpawnedInToys")) then
            table.insert(list, f)
        end
    end
    return list
end

local function isToyItem(item)
    if not (item:IsA("Model") or item:IsA("BasePart")) then return false end
    for _, n in ipairs(IGNORE_NAMES) do
        if item.Name == n then return false end
    end
    return true
end

local function toyAnchor(item)
    if item:IsA("Model") then
        return item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
    end
    return item
end

local esp = { players = {}, toys = {}, gui = nil }

local function espHost()
    if esp.gui and esp.gui.Parent then return esp.gui end
    local holder = nil
    if gethui then
        local ok, h = pcall(gethui)
        if ok then holder = h end
    end
    holder = holder or LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local sg = Instance.new("ScreenGui")
    sg.Name = "CAKEHUB_ESP"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 999999
    sg.IgnoreGuiInset = true
    sg.Parent = holder
    esp.gui = sg
    return sg
end

local function makePlayerEntry(p, c)
    local color = isWhitelisted(p) and Color3.fromRGB(80, 220, 120) or Color3.fromRGB(235, 60, 60)
    local host = espHost()
    local hl = Instance.new("Highlight")
    hl.Name = p.Name
    hl.Adornee = c
    hl.FillColor = color
    hl.FillTransparency = 0.7
    hl.OutlineColor = color
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = host
    local bb = Instance.new("BillboardGui")
    bb.Name = p.Name .. "_tag"
    bb.Adornee = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
    bb.Size = UDim2.new(0, 220, 0, 40)
    bb.StudsOffset = Vector3.new(0, 2.6, 0)
    bb.AlwaysOnTop = true
    bb.Parent = host
    local tl = Instance.new("TextLabel")
    tl.Size = UDim2.new(1, 0, 1, 0)
    tl.BackgroundTransparency = 1
    tl.Font = Enum.Font.GothamBold
    tl.TextSize = 14
    tl.TextColor3 = Color3.new(1, 1, 1)
    tl.TextStrokeTransparency = 0.4
    tl.Parent = bb
    return { highlight = hl, billboard = bb, label = tl, character = c, player = p }
end

local function destroyPlayerEntry(e)
    pcall(function() e.highlight:Destroy() end)
    pcall(function() e.billboard:Destroy() end)
end

local function clearPlayerEsp()
    for _, e in pairs(esp.players) do destroyPlayerEntry(e) end
    table.clear(esp.players)
end

local function clearToyEsp()
    for _, hl in pairs(esp.toys) do pcall(function() hl:Destroy() end) end
    table.clear(esp.toys)
end

task.spawn(function()
    while true do
        local cam = Workspace.CurrentCamera
        if flag("PlayerESP") then
            local seen = {}
            local myPos = S.hrp and S.hrp.Position or (cam and cam.CFrame.Position or Vector3.zero)
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                    seen[p] = true
                    local e = esp.players[p]
                    if not e or e.character ~= p.Character then
                        if e then destroyPlayerEntry(e) end
                        e = makePlayerEntry(p, p.Character)
                        esp.players[p] = e
                    end
                    local d = (p.Character.HumanoidRootPart.Position - myPos).Magnitude
                    e.label.Text = ("%s\n%d studs"):format(p.Name, math.floor(d))
                end
            end
            for p, e in pairs(esp.players) do
                if not seen[p] then
                    destroyPlayerEntry(e)
                    esp.players[p] = nil
                end
            end
        elseif next(esp.players) then
            clearPlayerEsp()
        end

        if flag("ToyESP") then
            local seen = {}
            for _, folder in ipairs(toyFolders()) do
                for _, item in ipairs(folder:GetChildren()) do
                    if isToyItem(item) and toyAnchor(item) then
                        seen[item] = true
                        local hl = esp.toys[item]
                        if not hl or not hl.Parent then
                            hl = Instance.new("Highlight")
                            hl.Name = "CAKEHUB_ToyESP"
                            hl.Adornee = item
                            hl.FillColor = Color3.fromRGB(255, 170, 40)
                            hl.FillTransparency = 0.8
                            hl.OutlineColor = Color3.fromRGB(255, 170, 40)
                            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            hl.Parent = espHost()
                            esp.toys[item] = hl
                        end
                    end
                end
            end
            for item, hl in pairs(esp.toys) do
                if not seen[item] or not item.Parent then
                    pcall(function() hl:Destroy() end)
                    esp.toys[item] = nil
                end
            end
        elseif next(esp.toys) then
            clearToyEsp()
        end

        task.wait(0.3)
    end
end)

onUnload(function()
    clearPlayerEsp()
    clearToyEsp()
    if esp.gui then
        esp.gui:Destroy()
        esp.gui = nil
    end
end)

VsL:AddToggle("PlayerESP", {
    Text = "Player ESP",
    Default = false,
    Tooltip = "Highlight + name/distance tag. Whitelisted players render green.",
    Callback = function() end,
})
VsL:AddToggle("ToyESP", {
    Text = "Toy ESP",
    Default = false,
    Tooltip = "Highlights every model in SpawnedToys / SpawnedInToys folders",
    Callback = function() end,
})

-- aim locks (CombinedLock)
local lock = { players = false, toys = false, fov = 360 }
local toyCache, lastToyScan = {}, 0
local palletCache, lastPalletScan, lastOwnerRefresh = {}, 0, 0

local function closestFrom(cache)
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local best, bd = nil, math.huge
    for _, e in ipairs(cache) do
        if e.model.Parent and e.part.Parent then
            local d = (e.part.Position - cam.CFrame.Position).Magnitude
            if d < bd then best, bd = e, d end
        end
    end
    return best
end

local function scanFolderItems(filter)
    local out = {}
    for _, folder in ipairs(toyFolders()) do
        for _, item in ipairs(folder:GetChildren()) do
            local match
            if filter == nil then
                match = item.Name ~= "PalletLightBrown" and isToyItem(item)
            else
                match = item.Name == filter
            end
            if match then
                local a = toyAnchor(item)
                if a then table.insert(out, { model = item, part = a }) end
            end
        end
    end
    -- map pallets live in Workspace.Pallets, not in the spawned-toy folders
    if filter ~= nil then
        local mapFolder = Workspace:FindFirstChild("Pallets")
        if mapFolder then
            for _, item in ipairs(mapFolder:GetChildren()) do
                if item.Name:match("^Pallet") then
                    local a = toyAnchor(item)
                    if a then table.insert(out, { model = item, part = a }) end
                end
            end
        end
    end
    return out
end

local function closestToy()
    local now = os.clock()
    if now - lastToyScan >= 0.25 then
        lastToyScan = now
        toyCache = scanFolderItems(nil)
    end
    return closestFrom(toyCache)
end

local function closestPallet()
    local now = os.clock()
    if now - lastPalletScan >= 0.25 then
        lastPalletScan = now
        palletCache = scanFolderItems("PalletLightBrown")
    end
    return closestFrom(palletCache)
end

local function inFov(pos, fovDeg)
    if fovDeg >= 360 then return true end
    local cam = Workspace.CurrentCamera
    local dir = pos - cam.CFrame.Position
    if dir.Magnitude < 0.1 then return false end
    return math.deg(math.acos(math.clamp(cam.CFrame.LookVector:Dot(dir.Unit), -1, 1))) <= fovDeg / 2
end

local function closestPlayerInFov()
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local best, bd = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not isWhitelisted(p)
            and not (p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team) then
            local c = p.Character
            local part = c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart"))
            if part and part.Parent and inFov(part.Position, lock.fov) then
                local d = (part.Position - cam.CFrame.Position).Magnitude
                if d < bd then best, bd = p, d end
            end
        end
    end
    return best
end

RunService:BindToRenderStep("CAKEHUB_Aimlock", Enum.RenderPriority.Camera.Value + 100, function()
    if not (lock.players or lock.toys) then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local pos = nil
    if lock.toys then
        local e = closestToy()
        if e then pos = e.part.Position end
    end
    if not pos and lock.players then
        local p = closestPlayerInFov()
        if p and p.Character then
            local part = p.Character:FindFirstChild("Head") or p.Character:FindFirstChild("HumanoidRootPart")
            if part then pos = part.Position end
        end
    end
    if pos then cam.CFrame = CFrame.new(cam.CFrame.Position, pos) end
end)
onUnload(function() pcall(function() RunService:UnbindFromRenderStep("CAKEHUB_Aimlock") end) end)

local aimToggle = VsR:AddToggle("PlayerAimlock", {
    Text = "Player Aimlock",
    Default = false,
    Tooltip = "Camera locks to the nearest non-teammate inside the FOV",
    Callback = function(v) lock.players = v end,
})
aimToggle:AddKeyPicker("PlayerAimlockKey", {
    Default = "E",
    Mode = "Toggle",
    SyncToggleState = false,
    Text = "Aimlock",
    Callback = function() Toggles.PlayerAimlock:SetValue(not Toggles.PlayerAimlock.Value) end,
})
VsR:AddSlider("AimFov", {
    Text = "Aim FOV",
    Default = 360,
    Min = 10,
    Max = 360,
    Rounding = 0,
    Compact = true,
    Callback = function(v) lock.fov = v end,
})
local toyAimToggle = VsR:AddToggle("ToyAimlock", {
    Text = "Toy Aimlock",
    Default = false,
    Tooltip = "Camera locks to the nearest toy (CombinedLock)",
    Callback = function(v) lock.toys = v end,
})
toyAimToggle:AddKeyPicker("ToyAimlockKey", {
    Default = "Q",
    Mode = "Toggle",
    SyncToggleState = false,
    Text = "Toy aim",
    Callback = function() Toggles.ToyAimlock:SetValue(not Toggles.ToyAimlock.Value) end,
})
VsR:AddDivider()

-- pallet clutch (CombinedLock)
local function movePalletUnder(e)
    if not S.hrp then return end
    local under = S.hrp.Position - Vector3.new(0, 3, 0)
    local t = e.model
    if t:IsA("Model") then
        local now = os.clock()
        if now - lastOwnerRefresh >= 0.3 then
            lastOwnerRefresh = now
            claim(e.part)
            for _, p in ipairs(t:GetDescendants()) do
                if p:IsA("BasePart") then pcall(function() p:SetNetworkOwner(LocalPlayer) end) end
            end
        end
        pcall(function() t:PivotTo(CFrame.new(under) * t:GetPivot().Rotation) end)
        for _, p in ipairs(t:GetDescendants()) do
            if p:IsA("BasePart") then freeze(p) end
        end
    else
        pcall(function() t:SetNetworkOwner(LocalPlayer) end)
        pcall(function() t.CFrame = CFrame.new(under) * t.CFrame.Rotation end)
        freeze(t)
    end
end

RunService.Heartbeat:Connect(function()
    if not flag("PalletClutch") then return end
    local e = closestPallet()
    if e then movePalletUnder(e) end
end)

local palletToggle = VsR:AddToggle("PalletClutch", {
    Text = "Pallet Clutch",
    Default = false,
    Tooltip = "Nearest PalletLightBrown is pulled under your feet with ownership claimed",
    Callback = function() end,
})
palletToggle:AddKeyPicker("PalletClutchKey", {
    Default = "One",
    Mode = "Toggle",
    SyncToggleState = false,
    Text = "Pallet",
    Callback = function() Toggles.PalletClutch:SetValue(not Toggles.PalletClutch.Value) end,
})

-- z-lock (Z-lock script)
local zPart = nil
local function zRaycast()
    if not S.hrp or not S.char then return nil end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { S.char }
    params.IgnoreWater = true
    local res = Workspace:Raycast(S.hrp.Position, Vector3.new(0, -20, 0), params)
    if res and res.Instance and res.Instance:IsA("BasePart") then return res.Instance end
    return nil
end

RunService.Heartbeat:Connect(function()
    if not flag("ZLock") then
        zPart = nil
        return
    end
    if not S.hrp then return end
    if not (zPart and zPart.Parent) then zPart = zRaycast() end
    if zPart then
        S.hrp.CFrame = (S.hrp.CFrame - S.hrp.CFrame.Position) + (zPart.Position + Vector3.new(0, 3.5, 0))
        freeze(S.hrp)
    end
end)

local zToggle = VsR:AddToggle("ZLock", {
    Text = "Z-Lock (freeze on part below)",
    Default = false,
    Callback = function() end,
})
zToggle:AddKeyPicker("ZLockKey", {
    Default = "Z",
    Mode = "Toggle",
    SyncToggleState = false,
    Text = "Z-Lock",
    Callback = function() Toggles.ZLock:SetValue(not Toggles.ZLock.Value) end,
})
VsR:AddDivider()
VsR:AddToggle("CamFov", {
    Text = "Camera FOV override",
    Default = false,
    Callback = function(v)
        if not v and Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = 70 end
    end,
})
VsR:AddSlider("CamFovValue", {
    Text = "FOV",
    Default = 120,
    Min = 70,
    Max = 120,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})

RunService.RenderStepped:Connect(function()
    if flag("CamFov") and Workspace.CurrentCamera then
        Workspace.CurrentCamera.FieldOfView = Options.CamFovValue and Options.CamFovValue.Value or 120
    end
end)

-- ============================================================================
-- 16. SERVER
-- ============================================================================
local LagBox = Tabs.Combat:AddRightTabbox("Server Lag")
local LinesTab = LagBox:AddTab("Lines", "spline")
local PacketsTab = LagBox:AddTab("Packets", "package")
local SvR = Tabs.Misc:AddRightGroupbox("Session", "server")

local lineLag = { running = false, interval = 0 }

startLineLag = function()
    if lineLag.running then return end
    lineLag.running = true
    task.spawn(function()
        while lineLag.running do
            local anchor = Workspace:FindFirstChild("SpawnLocation") or Workspace:FindFirstChild("Spawn") or S.hrp
            if anchor then
                local x = math.random(-1000000000, 1000000000)
                local z = math.random(-1000000000, 1000000000)
                fire(R.CreateGrabLine, anchor, CFrame.new(x, 0, z))
                fire(R.CreateGrabLine, anchor, CFrame.new(-x, 0, -z))
                fire(R.CreateGrabLine, anchor, CFrame.new(x, 0, -z))
                fire(R.CreateGrabLine, anchor, CFrame.new(-x, 0, z))
            end
            task.wait(lineLag.interval)
        end
    end)
end

stopLineLag = function() lineLag.running = false end

LinesTab:AddToggle("LineLag", {
    Text = "Line-Lag Server",
    Default = false,
    Tooltip = "Four CreateGrabLine calls at +/-1e9 per tick on SpawnLocation (Destroy Panel)",
    Callback = function(v)
        if v then startLineLag() else stopLineLag() end
    end,
})
LinesTab:AddSlider("LineLagInterval", {
    Text = "Tick interval (s)",
    Default = 0,
    Min = 0,
    Max = 0.5,
    Rounding = 2,
    Compact = true,
    Callback = function(v) lineLag.interval = v end,
})
PacketsTab:AddToggle("PacketLag", {
    Text = "Packet Lag",
    Default = false,
    Tooltip = "ExtendGrabLine with a padded string every frame (Matter)",
    Callback = function(v)
        if not v then return end
        task.spawn(function()
            while flag("PacketLag") do
                local packets = Options.Packets and Options.Packets.Value or 1000
                fire(R.ExtendGrabLine, string.rep("Balls Balls Balls Balls ", packets))
                RunService.Heartbeat:Wait()
            end
        end)
    end,
})
PacketsTab:AddSlider("Packets", {
    Text = "Packet size",
    Default = 1000,
    Min = 100,
    Max = 3000,
    Rounding = 0,
    Compact = true,
    Callback = function() end,
})

local function httpRequest(url)
    local fn = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
    if type(fn) ~= "function" then return nil end
    local ok, res = pcall(fn, { Url = url, Method = "GET", Headers = { ["Content-Type"] = "application/json" } })
    if ok and type(res) == "table" and (res.StatusCode == 200 or res.Success) then return res.Body end
    return nil
end

local function serverHop()
    local body = httpRequest(("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId))
    if not body then
        notify("CAKEHUB", "server hop: http request unavailable")
        return
    end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
    if not ok or type(data) ~= "table" or type(data.data) ~= "table" then
        notify("CAKEHUB", "server hop: bad response")
        return
    end
    local best, bestLoad = nil, math.huge
    for _, s in ipairs(data.data) do
        if type(s) == "table" and s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers then
            local load = s.playing / s.maxPlayers
            if load < bestLoad then best, bestLoad = s, load end
        end
    end
    if not best then
        notify("CAKEHUB", "server hop: no open server")
        return
    end
    notify("CAKEHUB", ("hopping: %d / %d players"):format(best.playing, best.maxPlayers))
    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LocalPlayer) end)
end

SvR:AddButton({
    Text = "Rejoin",
    Tooltip = "TeleportToPlaceInstance on the current JobId",
    Func = function()
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
    end,
})
SvR:AddButton({
    Text = "Server Hop (least loaded)",
    Func = function() task.spawn(serverHop) end,
})
SvR:AddDivider()
SvR:AddToggle("Reattach", {
    Text = "Re-attach after teleport",
    Default = false,
    Tooltip = "queue_on_teleport runs the Script URL again on the next server",
    Callback = function(v)
        if v and S.scriptUrl == "" then
            notify("CAKEHUB", "set the Script URL first")
            Toggles.Reattach:SetValue(false)
        end
    end,
})
SvR:AddInput("ScriptUrl", {
    Text = "Script URL",
    Default = "https://raw.githubusercontent.com/Mailshiwinh/cakehub/main/cakehub.lua",
    Placeholder = "https://raw.githubusercontent.com/.../cakehub.lua",
    ClearTextOnFocus = false,
    Callback = function(v) S.scriptUrl = v or "" end,
})

local queueOnTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport) or queueonteleport

LocalPlayer.OnTeleport:Connect(function()
    if not flag("Reattach") or S.scriptUrl == "" or not queueOnTeleport then return end
    pcall(queueOnTeleport, ('loadstring(game:HttpGet("%s"))()'):format(S.scriptUrl))
end)
SvR:AddDivider()

local GamepassHook = { installed = false }

installGamepassHook = function()
    if GamepassHook.installed then return true end
    if not (hookmetamethod and newcclosure and getnamecallmethod) then return false end
    local mt = getrawmetatable and getrawmetatable(game)
    local previous = mt and mt.__namecall
    local ok, res = pcall(hookmetamethod, game, "__namecall", newcclosure(function(self, ...)
        if flag("Gamepass") and getnamecallmethod() == "InvokeServer" and self.Name == "CheckForGamepass" then
            local first = ...
            if first == 20837132 then return true end
        end
        if previous then return previous(self, ...) end
        return self[getnamecallmethod()](self, ...)
    end))
    if not ok then
        warn("[CAKEHUB] gamepass hook: " .. tostring(res))
        return false
    end
    if not previous and type(res) == "function" then previous = res end
    GamepassHook.installed = true
    return true
end

SvR:AddToggle("Gamepass", {
    Text = "Gamepass Bypass",
    Default = false,
    Tooltip = "CheckForGamepass(20837132) -> true via __namecall hook. Needs hookmetamethod.",
    Callback = function(v)
        if v and not installGamepassHook() then
            notify("CAKEHUB", "hookmetamethod / newcclosure missing")
            Toggles.Gamepass:SetValue(false)
        end
    end,
})

onUnload(function() stopLineLag() end)

-- ============================================================================
-- 17. UI settings, unload, welcome
-- ============================================================================
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
ThemeManager:SetFolder("CAKEHUB")
SaveManager:SetFolder("CAKEHUB/FTAP")
SaveManager:BuildConfigSection(Tabs.Settings)
ThemeManager:ApplyToTab(Tabs.Settings)
SaveManager:LoadAutoloadConfig()

Library:OnUnload(function()
    for _, fn in ipairs(S.cleanup) do
        pcall(fn)
    end
    getgenv().CAKEHUB_LOADED = nil
end)

Library:Notify({
    Title = "CAKEHUB",
    Description = "loaded. RightControl toggles the window.",
    Time = 4,
})
