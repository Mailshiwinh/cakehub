--[[
    cakehub_dump.lua - collects what cakehub.lua still needs from the game.

    Paste into the executor, press F8, play normally for 2-3 minutes (grab, drop, spawn toys,
    eat food, throw a shuriken, bomb, buy a toy, plot buttons, slots, Blobman grab/drop), press F8 again.

    Output:
      cakehub_dump.txt       instance trees: Player, MenuGui, Map/SpawnLocation, Plots, PlotItems,
                             Waypoints, Slots, spawned CreatureBlobman / PalletLightBrown / NinjaShuriken / NinjaKunai
      cakehub_decomp/*.lua   decompiled PlayerScripts, ReplicatedStorage modules, GrabbingScript,
                             RagdollPlayerCharacter (needs decompile() + writefile + makefolder)
      cakehub_spy.txt        every FireServer / InvokeServer the game sends while the spy is on
      console (F9)          same lines, plus [SPY] lines
    Without writefile everything still goes to the console.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local out = {}

local function emit(line)
    out[#out + 1] = line
    print(line)
end

local function flushDump()
    if writefile then
        local ok, err = pcall(writefile, "cakehub_dump.txt", table.concat(out, "\n"))
        print(ok and "[dump] wrote cakehub_dump.txt (" .. #out .. " lines)" or ("[dump] writefile failed: " .. tostring(err)))
    else
        print("[dump] no writefile, dump is in the console only")
    end
end

local function dump(inst, depth, maxDepth, maxChildren)
    if not inst then return end
    emit(inst.ClassName .. "\t|\t" .. inst:GetFullName())
    if depth >= maxDepth then return end
    local children = inst:GetChildren()
    for i, child in ipairs(children) do
        if i > maxChildren then
            emit("...\t|\t" .. inst:GetFullName() .. " (+" .. (#children - maxChildren) .. " more)")
            break
        end
        dump(child, depth + 1, maxDepth, maxChildren)
    end
end

-- ============================================================================
-- 1. trees
-- ============================================================================
emit("===== CAKEHUB DUMP " .. os.date("%Y-%m-%d %H:%M") .. " =====")

emit("===== PLAYER =====")
dump(LocalPlayer, 1, 2, 80)

emit("===== MENUGUI =====")
local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
local menuGui = playerGui and playerGui:FindFirstChild("MenuGui")
if menuGui then
    dump(menuGui, 1, 6, 60)
else
    emit("MenuGui not found under PlayerGui")
end

emit("===== WORKSPACE TOP =====")
dump(Workspace, 1, 1, 80)

emit("===== MAP =====")
dump(Workspace:FindFirstChild("Map"), 1, 2, 120)

emit("===== SPAWN SEARCH =====")
for _, d in ipairs(Workspace:GetDescendants()) do
    if d.Name == "SpawnLocation" or d.Name == "Spawn" or d.Name == "VoidPlatform" then
        emit("SPAWN\t|\t" .. d.ClassName .. "\t" .. d:GetFullName())
    end
end

emit("===== PLOTS =====")
dump(Workspace:FindFirstChild("Plots"), 1, 4, 40)
local plotItems = Workspace:FindFirstChild("PlotItems")
if plotItems then
    dump(plotItems, 1, 1, 60)
    for i, plot in ipairs(plotItems:GetChildren()) do
        if i > 2 then break end
        dump(plot, 1, 3, 60)
    end
end

emit("===== WAYPOINTS / SLOTS =====")
dump(Workspace:FindFirstChild("Waypoints"), 1, 2, 60)
dump(Workspace:FindFirstChild("Slots"), 1, 2, 60)

emit("===== STARTERPLAYER SCRIPTS =====")
local sps = StarterPlayer:FindFirstChild("StarterPlayerScripts")
if sps then dump(sps, 1, 2, 80) end
local scs = StarterPlayer:FindFirstChild("StarterCharacterScripts")
if scs then dump(scs, 1, 2, 80) end

emit("===== PLAYERSCRIPTS =====")
local playerScripts = LocalPlayer:FindFirstChildOfClass("PlayerScripts")
if playerScripts then dump(playerScripts, 1, 1, 80) end

emit("===== REPLICATEDSTORAGE MODULES =====")
for _, m in ipairs(ReplicatedStorage:GetDescendants()) do
    if m:IsA("ModuleScript") then
        emit("ModuleScript\t|\t" .. m:GetFullName())
    end
end

-- ============================================================================
-- 2. spawned toys
-- ============================================================================
emit("===== SPAWNED TOYS =====")
local menuToys = ReplicatedStorage:FindFirstChild("MenuToys")
local spawnRF = menuToys and menuToys:FindFirstChild("SpawnToyRemoteFunction")
local destroyEv = menuToys and menuToys:FindFirstChild("DestroyToy")

local function myToys()
    return Workspace:FindFirstChild(LocalPlayer.Name .. "SpawnedInToys") or Workspace:FindFirstChild(LocalPlayer.Name .. "SpawnedToys")
end

local function waitForSpawnGate()
    local gate = LocalPlayer:FindFirstChild("CanSpawnToy")
    local t0 = os.clock()
    while gate and not gate.Value and os.clock() - t0 < 5 do task.wait(0.1) end
end

local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
if spawnRF and root then
    for _, toyName in ipairs({ "CreatureBlobman", "PalletLightBrown", "NinjaShuriken", "NinjaKunai" }) do
        waitForSpawnGate()
        local ok, err = pcall(function()
            spawnRF:InvokeServer(toyName, root.CFrame * CFrame.new(0, 0, -6), Vector3.zero)
        end)
        if not ok then
            emit("spawn " .. toyName .. " failed: " .. tostring(err))
        end
        local t0 = os.clock()
        local found = nil
        while os.clock() - t0 < 4 and not found do
            local inv = myToys()
            if inv then
                for _, m in ipairs(inv:GetChildren()) do
                    if m.Name == toyName then
                        found = m
                        break
                    end
                end
            end
            if not found then task.wait(0.2) end
        end
        if found then
            emit("--- " .. toyName .. " ---")
            dump(found, 1, 7, 80)
            if destroyEv then
                pcall(function() destroyEv:FireServer(found) end)
            end
        else
            emit(toyName .. " not found 4 s after spawn")
        end
        task.wait(0.5)
    end
else
    emit("SpawnToyRemoteFunction or HumanoidRootPart missing, toy dump skipped")
end

-- ============================================================================
-- 3. decompile
-- ============================================================================
emit("===== DECOMPILE =====")
if decompile and writefile then
    if makefolder then pcall(makefolder, "cakehub_decomp") end
    local function decomp(script, label)
        local ok, src = pcall(decompile, script)
        if ok and type(src) == "string" and #src > 0 then
            local name = label:gsub("[^%w_%-]", "_")
            local okW = pcall(writefile, "cakehub_decomp/" .. name .. ".lua", src)
            emit((okW and "decompiled" or "write failed") .. "\t|\t" .. label .. " (" .. #src .. " bytes)")
        else
            emit("decompile failed\t|\t" .. label .. " " .. tostring(src))
        end
    end
    if playerScripts then
        for _, s in ipairs(playerScripts:GetChildren()) do
            if (s:IsA("LocalScript") or s:IsA("ModuleScript")) and s.Name ~= "PlayerModule" and s.Name ~= "RbxCharacterSounds" then
                decomp(s, "PlayerScripts_" .. s.Name)
            end
        end
    end
    for _, m in ipairs(ReplicatedStorage:GetDescendants()) do
        if m:IsA("ModuleScript") then
            decomp(m, "RS_" .. (m:GetFullName():gsub("%.", "_")))
        end
    end
    if LocalPlayer.Character then
        local grab = LocalPlayer.Character:FindFirstChild("GrabbingScript")
        if grab then decomp(grab, "Character_GrabbingScript") end
        local rpc = LocalPlayer.Character:FindFirstChild("RagdollPlayerCharacter")
        if rpc then decomp(rpc, "Character_RagdollPlayerCharacter") end
        local stopV = LocalPlayer.Character:FindFirstChild("StopVelocity")
        if stopV then decomp(stopV, "Character_StopVelocity") end
    end
    if menuGui then
        for _, s in ipairs(menuGui:GetDescendants()) do
            if s:IsA("LocalScript") or s:IsA("ModuleScript") then
                decomp(s, "MenuGui_" .. (s:GetFullName():gsub("%.", "_")))
            end
        end
    end
else
    emit("decompile() or writefile missing: decompile step skipped, use the executor's own decompiler on PlayerScripts / MenuGui")
end

flushDump()

-- ============================================================================
-- 4. remote spy (F8 toggles)
-- ============================================================================
local spyLines = {}
local spying = false

local function describe(v, depth)
    local t = typeof(v)
    if t == "Instance" then
        return v.ClassName .. ":" .. v:GetFullName()
    elseif t == "Vector3" then
        return ("Vector3(%.1f,%.1f,%.1f)"):format(v.X, v.Y, v.Z)
    elseif t == "CFrame" then
        return ("CFrame(%.1f,%.1f,%.1f)"):format(v.X, v.Y, v.Z)
    elseif t == "table" then
        if depth > 1 then return "{...}" end
        local parts = {}
        local n = 0
        for k, val in pairs(v) do
            n += 1
            if n > 8 then
                parts[#parts + 1] = "..."
                break
            end
            parts[#parts + 1] = tostring(k) .. "=" .. describe(val, depth + 1)
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    elseif t == "string" then
        return (#v > 60 and ('"' .. v:sub(1, 60) .. '..."') or ('"' .. v .. '"'))
    end
    return tostring(v)
end

local function flushSpy()
    if writefile and #spyLines > 0 then
        pcall(writefile, "cakehub_spy.txt", table.concat(spyLines, "\n"))
    end
end

local function spyLine(method, remote, ...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[#parts + 1] = describe(select(i, ...), 1)
    end
    local line = ("%s\t%s\t(%s)"):format(method, remote:GetFullName(), table.concat(parts, ", "))
    spyLines[#spyLines + 1] = line
    print("[SPY] " .. line)
    if #spyLines % 25 == 0 then flushSpy() end
end

local function isGameRemote(inst)
    local full = inst:GetFullName()
    return not full:startswith("RobloxReplicatedStorage")
end

if hookmetamethod and getnamecallmethod then
    local oldNamecall
    local hookFn = function(self, ...)
        if spying
            and typeof(self) == "Instance"
            and (self:IsA("RemoteEvent") or self:IsA("RemoteFunction"))
            and isGameRemote(self) then
            local method = getnamecallmethod()
            if method == "FireServer" or method == "InvokeServer" then
                local ok, err = pcall(spyLine, method, self, ...)
                if not ok then warn("[SPY] " .. tostring(err)) end
            end
        end
        return oldNamecall(self, ...)
    end
    if newcclosure then hookFn = newcclosure(hookFn) end
    oldNamecall = hookmetamethod(game, "__namecall", hookFn)
    print("[SPY] ready. F8 toggles the log.")
else
    print("[SPY] hookmetamethod / getnamecallmethod missing: remote log disabled, trees and decompile still work")
end

UserInputService.InputBegan:Connect(function(input, processed)
    if processed or input.KeyCode ~= Enum.KeyCode.F8 then return end
    spying = not spying
    print("[SPY] " .. (spying and "ON - play normally, F8 to stop" or ("OFF - " .. #spyLines .. " lines")))
    if not spying then flushSpy() end
end)
