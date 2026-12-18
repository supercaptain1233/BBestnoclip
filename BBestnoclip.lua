--[[ Best Noclip - hold, drift guard, teleport return ]]
-- part 1 of 4: core, protection, math, panel
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local Physics = game:GetService("PhysicsService")
local WS = game:GetService("Workspace")

local VER = "1.0"
local TAG = "[bestnoclip]"
local ERRS = 0
local STEP = "init"

local function getEnv()
 local ok, env = pcall(function()
  if getgenv then return getgenv() end
  return nil
 end)
 if ok and type(env) == "table" then return env end
 return _G
end
local ENV = getEnv()

local function log(m)
 pcall(function() print(TAG .. " [" .. STEP .. "] " .. tostring(m)) end)
end
local function note(e)
 ERRS = ERRS + 1
 log("swallowed " .. tostring(e))
end
local function guard(fn)
 return function(...)
  local r = table.pack(pcall(fn, ...))
  if not r[1] then note(r[2]) end
  return table.unpack(r, 2, r.n)
 end
end

if ENV.BESTNOCLIP then
 pcall(function() ENV.BESTNOCLIP.destroy() end)
end

local REPAIR = {}
local function onRepair(name, fn)
 REPAIR[name] = fn
end
local function repairAll()
 for name, fn in pairs(REPAIR) do
  local ok = pcall(fn)
  if not ok then note("repair " .. name) end
 end
end

local CORE = nil
do
 local ok, res = pcall(function()
  if gethui then return gethui() end
  return nil
 end)
 if ok and res then CORE = res end
end
if not CORE then CORE = game:GetService("CoreGui") end

local LP = Players.LocalPlayer
local waited = 0
while not LP and waited < 80 do
 task.wait(0.1)
 LP = Players.LocalPlayer
 waited = waited + 1
end
if not LP then error("no LocalPlayer") end

local CAM = WS.CurrentCamera
local function cam()
 if WS.CurrentCamera then CAM = WS.CurrentCamera end
 return CAM
end

local V3 = Vector3.new
local C3 = Color3.fromRGB
local UD2 = UDim2.new
local UD = UDim.new

local function clamp(v, lo, hi)
 if v < lo then return lo end
 if v > hi then return hi end
 return v
end
local function lerp(a, b, t)
 return a + (b - a) * t
end
local function lerpV(a, b, t)
 return V3(lerp(a.X, b.X, t), lerp(a.Y, b.Y, t), lerp(a.Z, b.Z, t))
end
local function dist2(a, b)
 local dx = a.X - b.X
 local dz = a.Z - b.Z
 return math.sqrt(dx * dx + dz * dz)
end
local function dist3(a, b)
 local dx = a.X - b.X
 local dy = a.Y - b.Y
 local dz = a.Z - b.Z
 return math.sqrt(dx * dx + dy * dy + dz * dz)
end
local function flat(p)
 return V3(p.X, 0, p.Z)
end
local function nowT()
 return os.clock()
end
local function sign(v)
 if v < 0 then return -1 end
 return 1
end
local function approach(v, target, step)
 if v < target then
  return math.min(v + step, target)
 end
 return math.max(v - step, target)
end
local function easeInQuad(t)
 return t * t
end
local function easeOutQuad(t)
 return 1 - (1 - t) * (1 - t)
end
local function easeInOutQuad(t)
 if t < 0.5 then return 2 * t * t end
 return 1 - math.pow(-2 * t + 2, 2) / 2
end
local function easeOutCubic(t)
 return 1 - math.pow(1 - t, 3)
end
local function easeInOutSine(t)
 return -(math.cos(math.pi * t) - 1) / 2
end
local function easeOutExpo(t)
 if t >= 1 then return 1 end
 return 1 - math.pow(2, -10 * t)
end
local function smoothStep(t)
 return t * t * (3 - 2 * t)
end
local function yawOf(cf)
 local look = cf.LookVector
 return math.atan2(-look.X, -look.Z)
end
local function forwardOf(cf)
 local look = cf.LookVector
 return V3(look.X, 0, look.Z).Unit
end
local function makeCF(pos, look)
 local l = V3(look.X, pos.Y, look.Z)
 if (l - pos).Magnitude < 0.01 then
  return CFrame.new(pos)
 end
 return CFrame.lookAt(pos, l)
end

local CFG = {
 panelW = 190,
 panelH = 92,
 chipSize = 34,
 holdRate = 60,
 floorRay = 14,
 floorLift = 2.6,
 driftLimit = 6,
 adoptWindow = 0.35,
 returnTime = 0.14,
 returnMax = 3,
 stuckLimit = 5,
 stuckWindow = 1.2,
 errBudget = 20,
 guardTick = 0.45,
}

local ST = {
 alive = true,
 on = false,
 busy = false,
 beat = 0,
 onAt = 0,
 savedParts = {},
 groupOk = false,
 lastPos = nil,
 lastGood = nil,
 driftCount = 0,
 stuckCount = 0,
 stuckAt = 0,
 returning = false,
 floorY = nil,
 diag = "idle",
}

local COL = C3(214, 62, 62)
local ON = C3(58, 208, 108)
local BG = C3(14, 15, 20)
local FG = C3(232, 236, 242)
local MUT = C3(140, 146, 158)
local CHIP = C3(30, 33, 40)
local ACC = C3(120, 200, 255)

local GROUP = "BestNoclipGhost"

STEP = "gui"
local gui = Instance.new("ScreenGui")
gui.Name = "BESTNOCLIP"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 875
pcall(function() gui.Parent = CORE end)
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
pcall(function() if protectgui then protectgui(gui) end end)
onRepair("gui", function()
 if gui and gui.Parent ~= CORE then
  pcall(function() gui.Parent = CORE end)
 end
end)

local function corner(inst, r)
 local c = Instance.new("UICorner")
 c.CornerRadius = r
 c.Parent = inst
 return c
end
local function stroke(inst, col, th, tr)
 local s = Instance.new("UIStroke")
 s.Color = col
 s.Thickness = th
 s.Transparency = tr or 0
 s.Parent = inst
 return s
end

STEP = "panel"
local panel = Instance.new("Frame")
panel.Size = UD2(0, CFG.panelW, 0, CFG.panelH)
panel.Position = UD2(0, 16, 0, 110)
panel.BackgroundColor3 = BG
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = gui
corner(panel, UD(0, 13))
local pStroke = stroke(panel, C3(70, 78, 92), 1, 0.5)
onRepair("panel", function()
 if panel and panel.Parent ~= gui then panel.Parent = gui end
end)

local title = Instance.new("TextLabel")
title.Size = UD2(1, -34, 0, 20)
title.Position = UD2(0, 10, 0, 4)
title.BackgroundTransparency = 1
title.Text = "Best Noclip"
title.TextColor3 = FG
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Parent = panel

local xBtn = Instance.new("TextButton")
xBtn.Size = UD2(0, 22, 0, 20)
xBtn.Position = UD2(1, -28, 0, 5)
xBtn.BackgroundColor3 = CHIP
xBtn.BorderSizePixel = 0
xBtn.Text = "x"
xBtn.TextColor3 = C3(255, 160, 160)
xBtn.TextSize = 12
xBtn.Font = Enum.Font.GothamBold
xBtn.AutoButtonColor = false
xBtn.Parent = panel
corner(xBtn, UD(0, 6))

STEP = "button"
local mainBtn = Instance.new("TextButton")
mainBtn.Size = UD2(1, -20, 0, 36)
mainBtn.Position = UD2(0, 10, 0, 28)
mainBtn.BackgroundColor3 = COL
mainBtn.BorderSizePixel = 0
mainBtn.Text = "noclip"
mainBtn.TextColor3 = C3(255, 255, 255)
mainBtn.Font = Enum.Font.GothamBold
mainBtn.TextSize = 14
mainBtn.AutoButtonColor = false
mainBtn.Parent = panel
corner(mainBtn, UD(0, 10))

local status = Instance.new("TextLabel")
status.Size = UD2(1, -20, 0, 16)
status.Position = UD2(0, 10, 0, 70)
status.BackgroundTransparency = 1
status.Text = " off"
status.TextColor3 = MUT
status.TextXAlignment = Enum.TextXAlignment.Left
status.Font = Enum.Font.Code
status.TextSize = 10
status.Parent = panel

STEP = "chip"
local chip = Instance.new("TextButton")
chip.Size = UD2(0, CFG.chipSize, 0, CFG.chipSize)
chip.Position = UD2(0, 16, 0, 110)
chip.BackgroundColor3 = BG
chip.Text = "N"
chip.TextColor3 = ACC
chip.TextSize = 13
chip.Font = Enum.Font.GothamBold
chip.BorderSizePixel = 0
chip.AutoButtonColor = false
chip.Visible = false
chip.Parent = gui
corner(chip, UD(1, 0))
stroke(chip, C3(70, 78, 92), 1, 0.4)
onRepair("chip", function()
 if chip and chip.Parent ~= gui then chip.Parent = gui end
end)

STEP = "drag"
local function drag(frame)
 local held = false
 local sp = nil
 local si = nil
 frame.InputBegan:Connect(guard(function(i)
  if i.UserInputType == Enum.UserInputType.MouseButton1
   or i.UserInputType == Enum.UserInputType.Touch then
   held = true
   sp = frame.Position
   si = i.Position
  end
 end))
 UIS.InputChanged:Connect(guard(function(i)
  if not held then return end
  if i.UserInputType == Enum.UserInputType.MouseMovement
   or i.UserInputType == Enum.UserInputType.Touch then
   local d = i.Position - si
   frame.Position = UD2(0, sp.X.Offset + d.X, 0, sp.Y.Offset + d.Y)
  end
 end))
 UIS.InputEnded:Connect(guard(function(i)
  if i.UserInputType == Enum.UserInputType.MouseButton1
   or i.UserInputType == Enum.UserInputType.Touch then
   held = false
  end
 end))
end
drag(panel)
drag(chip)

local function say(t, col)
 pcall(function()
  status.Text = " " .. tostring(t)
  status.TextColor3 = col or MUT
 end)
end

xBtn.MouseButton1Click:Connect(guard(function()
 panel.Visible = false
 chip.Visible = true
 chip.Position = UD2(0, panel.Position.X.Offset, 0, panel.Position.Y.Offset)
end))
chip.MouseButton1Click:Connect(guard(function()
 chip.Visible = false
 panel.Visible = true
 panel.Position = UD2(0, chip.Position.X.Offset, 0, chip.Position.Y.Offset)
end))

STEP = "ready"
say("off", MUT)
log("part 1 loaded")
-- part 2 of 4: collision group, snapshot, restore, floor sampling

STEP = "group"
local function registerGroup()
 local ok = pcall(function()
  Physics:RegisterCollisionGroup(GROUP)
 end)
 if ok then
  ST.groupOk = true
  return true
 end
 local okList, list = pcall(function()
  return Physics:GetCollisionGroups()
 end)
 if okList and list then
  for _, g in ipairs(list) do
   local gname = g.name or g.Name
   if gname == GROUP then
    ST.groupOk = true
    return true
   end
  end
 end
 ST.groupOk = false
 return false
end
registerGroup()

STEP = "isolate"
local function isolateGroup()
 if not ST.groupOk then return false end
 local ok = pcall(function()
  Physics:CollisionGroupSetCollidable(GROUP, "Default", false)
 end)
 return ok
end
isolateGroup()

STEP = "snapshot"
local function snapshotCharacter()
 ST.savedParts = {}
 local char = LP.Character
 if not char then return 0 end
 local n = 0
 for _, d in ipairs(char:GetDescendants()) do
  if d:IsA("BasePart") then
   ST.savedParts[d] = {
    collide = d.CanCollide,
    query = d.CanQuery,
    touch = d.CanTouch,
    massless = d.Massless,
    group = d.CollisionGroup,
    anchored = d.Anchored,
   }
   n = n + 1
  end
 end
 return n
end

STEP = "ghostOn"
local function applyGhost()
 local char = LP.Character
 if not char then return 0 end
 local n = 0
 for _, d in ipairs(char:GetDescendants()) do
  if d:IsA("BasePart") then
   pcall(function()
    d.CanCollide = false
    if ST.groupOk then
     d.CollisionGroup = GROUP
    end
   end)
   n = n + 1
  end
 end
 return n
end

STEP = "ghostOff"
local function clearGhost()
 local restored = 0
 for part, data in pairs(ST.savedParts) do
  local ok = pcall(function()
   if part and part.Parent then
    part.CanCollide = data.collide
    part.CanQuery = data.query
    part.CanTouch = data.touch
    part.Massless = data.massless
    part.CollisionGroup = data.group
    restored = restored + 1
   end
  end)
  if not ok then note("restore part") end
 end
 ST.savedParts = {}
 return restored
end

STEP = "ray"
local function rayParams()
 local p = RaycastParams.new()
 p.FilterType = Enum.RaycastFilterType.Exclude
 local ex = {}
 if LP.Character then table.insert(ex, LP.Character) end
 p.FilterDescendantsInstances = ex
 p.IgnoreWater = true
 p.RespectCanCollide = false
 return p
end

local function rayDown(from, length)
 local ok, hit = pcall(function()
  return WS:Raycast(from, V3(0, -length, 0), rayParams())
 end)
 if not ok then return nil end
 if not hit then return nil end
 if not hit.Position then return nil end
 return hit.Position.Y
end

STEP = "floor"
local OFFSETS = {
 V3(0, 0, 0),
 V3(1.6, 0, 0),
 V3(-1.6, 0, 0),
 V3(0, 0, 1.6),
 V3(0, 0, -1.6),
 V3(1.2, 0, 1.2),
 V3(-1.2, 0, -1.2),
 V3(1.2, 0, -1.2),
 V3(-1.2, 0, 1.2),
}

local function floorYAt(pos)
 local best = nil
 for _, off in ipairs(OFFSETS) do
  local y = rayDown(pos + off + V3(0, 1.2, 0), CFG.floorRay)
  if y then
   if not best or y > best then
    best = y
   end
  end
 end
 return best
end

local function floorYBelow(pos)
 local best = nil
 for _, off in ipairs(OFFSETS) do
  local y = rayDown(pos + off + V3(0, 0.6, 0), CFG.floorRay * 2)
  if y then
   if not best or y > best then
    best = y
   end
  end
 end
 return best
end

STEP = "snap"
local function groundSnap(pos)
 local y = floorYAt(pos)
 if not y then
  y = floorYBelow(pos)
 end
 if not y then
  return pos
 end
 ST.floorY = y
 return V3(pos.X, y + CFG.floorLift, pos.Z)
end

local function keepHeight(pos)
 if ST.floorY then
  return V3(pos.X, ST.floorY + CFG.floorLift, pos.Z)
 end
 return pos
end

STEP = "write"
local function writeRoot(root, pos, look)
 if not root then return end
 local cf = makeCF(pos, look)
 pcall(function()
  root.CFrame = cf
 end)
 pcall(function()
  root.AssemblyLinearVelocity = V3(0, 0, 0)
 end)
end

local function rootOf()
 local char = LP.Character
 if not char then return nil end
 return char:FindFirstChild("HumanoidRootPart")
end

local function humOf()
 local char = LP.Character
 if not char then return nil end
 return char:FindFirstChildOfClass("Humanoid")
end

STEP = "state"
local function setOn()
 ST.on = true
 ST.onAt = nowT()
 ST.driftCount = 0
 ST.stuckCount = 0
 ST.returning = false
 local n = snapshotCharacter()
 applyGhost()
 local root = rootOf()
 if root then
  local p = groundSnap(root.Position)
  ST.lastGood = p
  ST.floorY = ST.floorY
  writeRoot(root, p, root.CFrame.LookVector)
 end
 pcall(function()
  mainBtn.BackgroundColor3 = ON
  mainBtn.Text = "noclip ON"
  pStroke.Color = ON
  pStroke.Thickness = 2
 end)
 say("ghost " .. n .. " parts", ON)
end

local function setOff()
 ST.on = false
 ST.returning = false
 ST.floorY = nil
 local n = clearGhost()
 pcall(function()
  mainBtn.BackgroundColor3 = COL
  mainBtn.Text = "noclip"
  pStroke.Color = C3(70, 78, 92)
  pStroke.Thickness = 1
 end)
 say("solid again, " .. n .. " parts", MUT)
end

local function toggle()
 if ST.busy then return end
 ST.busy = true
 local ok = pcall(function()
  if ST.on then
   setOff()
  else
   setOn()
  end
 end)
 if not ok then note("toggle") end
 task.wait(0.12)
 ST.busy = false
end

mainBtn.MouseButton1Click:Connect(guard(toggle))

STEP = "reapply"
local function reapplyOnRespawn()
 if not ST.on then return end
 task.wait(0.35)
 snapshotCharacter()
 applyGhost()
 local root = rootOf()
 if root then
  local p = groundSnap(root.Position)
  ST.lastGood = p
  writeRoot(root, p, root.CFrame.LookVector)
 end
 say("reapplied after respawn", ON)
end

LP.CharacterAdded:Connect(guard(reapplyOnRespawn))

STEP = "part2ready"
say("off", MUT)
log("part 2 loaded")
-- part 3 of 4: drift detection, fast tween return, anti-bounce hold

STEP = "hold"
local holdConn = nil

local function holdTick()
 if not ST.alive then return end
 if not ST.on then return end
 local root = rootOf()
 if not root then return end

 local pos = root.Position
 local look = root.CFrame.LookVector

 -- vertical guard: never sink below the floor we locked onto
 if ST.floorY then
  local lowest = ST.floorY + CFG.floorLift - 1.4
  if pos.Y < lowest then
   pos = V3(pos.X, lowest, pos.Z)
   ST.stuckCount = ST.stuckCount + 1
  end
 end

 pos = keepHeight(pos)
 writeRoot(root, pos, look)

 ST.lastPos = pos
 if not ST.returning then
  ST.lastGood = pos
 end
end

local function startHold()
 if holdConn then return end
 holdConn = RunService.Heartbeat:Connect(guard(holdTick))
end

local function stopHold()
 if not holdConn then return end
 pcall(function() holdConn:Disconnect() end)
 holdConn = nil
end

STEP = "drift"
local returnTo
local function checkDrift()
 if not ST.on then return end
 if ST.returning then return end
 local root = rootOf()
 if not root then return end
 local anchor = ST.lastGood
 if not anchor then return end
 local moved = dist3(root.Position, anchor)
 if moved <= CFG.driftLimit then return end
 ST.driftCount = ST.driftCount + 1
 if ST.driftCount >= CFG.returnMax then
  ST.stuckAt = nowT()
 end
 task.spawn(guard(function()
  returnTo(anchor)
 end))
end

STEP = "tween"
local function easeFor(t)
 return easeOutExpo(t)
end

returnTo = function(target)
 if not ST.on then return end
 if ST.returning then return end
 ST.returning = true
 local root = rootOf()
 if not root then
  ST.returning = false
  return
 end
 local from = root.Position
 local look = root.CFrame.LookVector
 local duration = CFG.returnTime
 if ST.driftCount > CFG.returnMax then
  duration = CFG.returnTime * 0.6
 end
 local start = nowT()
 say("pulled back, returning", C3(255, 210, 140))
 while ST.alive and ST.on do
  local t = clamp((nowT() - start) / duration, 0, 1)
  local eased = easeFor(t)
  local pos = lerpV(from, target, eased)
  local live = rootOf()
  if not live then break end
  writeRoot(live, pos, look)
  if t >= 1 then break end
  RunService.RenderStepped:Wait()
 end
 ST.returning = false
 ST.lastGood = target
 local fin = rootOf()
 if fin then
  writeRoot(fin, target, look)
 end
 say("back in place", ON)
end

STEP = "stuck"
local function stuckWatch()
 if not ST.on then return end
 if ST.returning then return end
 if ST.stuckCount < CFG.stuckLimit then return end
 if nowT() - (ST.stuckAt or 0) > CFG.stuckWindow then
  ST.stuckAt = nowT()
  return
 end
 ST.stuckCount = 0
 local root = rootOf()
 if not root then return end
 local target = ST.lastGood or groundSnap(root.Position)
 task.spawn(guard(function()
  returnTo(target)
 end))
 say("held harder", C3(255, 180, 120))
end

STEP = "pin"
local pinConn = nil
local function pinTick()
 if not ST.on then return end
 local root = rootOf()
 if not root then return end
 local anchor = ST.lastGood
 if not anchor then return end
 if dist3(root.Position, anchor) > 1.5 then return end
 pcall(function()
  root.AssemblyLinearVelocity = V3(0, 0, 0)
 end)
end

local function startPin()
 if pinConn then return end
 pinConn = RunService.Stepped:Connect(guard(pinTick))
end

local function stopPin()
 if not pinConn then return end
 pcall(function() pinConn:Disconnect() end)
 pinConn = nil
end

STEP = "ycheck"
local function yWatch()
 if not ST.on then return end
 local root = rootOf()
 if not root then return end
 if not ST.floorY then
  local y = floorYAt(root.Position)
  if y then ST.floorY = y end
  return
 end
 local drop = (ST.floorY + CFG.floorLift) - root.Position.Y
 if drop > 3.5 then
  local p = V3(root.Position.X, ST.floorY + CFG.floorLift, root.Position.Z)
  writeRoot(root, p, root.CFrame.LookVector)
  ST.lastGood = p
 end
end

STEP = "floorref"
local function floorRefresh()
 if not ST.on then return end
 local root = rootOf()
 if not root then return end
 local y = floorYAt(root.Position)
 if y then ST.floorY = y end
end

STEP = "engage"
local function engage()
 startHold()
 startPin()
 say("ghost on", ON)
end

local function disengage()
 stopHold()
 stopPin()
 ST.returning = false
 ST.lastGood = nil
 ST.floorY = nil
end

STEP = "hook"
local prevSetOn = setOn
setOn = guard(function()
 prevSetOn()
 engage()
end)

local prevSetOff = setOff
setOff = guard(function()
 disengage()
 prevSetOff()
end)

STEP = "part3ready"
  -- part 4 of 4: supervised loops, guardian, watchdog, cleanup

STEP = "loops"
local function supervise(name, body)
 task.spawn(function()
  while ST.alive do
   local ok = pcall(body)
   if not ok and ST.alive then
    note(name .. " loop died")
    task.wait(0.6)
   else
    task.wait(0.04)
   end
  end
 end)
end

supervise("drift", function()
 if not ST.on then return end
 checkDrift()
 task.wait(0.06)
end)

supervise("stuck", function()
 if not ST.on then return end
 stuckWatch()
 task.wait(0.25)
end)

supervise("vertical", function()
 if not ST.on then return end
 yWatch()
 task.wait(0.1)
end)

supervise("floorref", function()
 if not ST.on then return end
 floorRefresh()
 task.wait(0.4)
end)

supervise("reapply", function()
 if not ST.on then return end
 local char = LP.Character
 if not char then return end
 local root = char:FindFirstChild("HumanoidRootPart")
 if not root then return end
 for _, d in ipairs(char:GetDescendants()) do
  if d:IsA("BasePart") then
   if d.CanCollide then
    pcall(function()
     d.CanCollide = false
     if ST.groupOk then d.CollisionGroup = GROUP end
    end)
   end
  end
 end
 task.wait(0.5)
end)

STEP = "guardian"
supervise("guardian", function()
 ST.beat = ST.beat + 1
 if not gui.Parent then
  pcall(function() gui.Parent = CORE end)
 end
 if not panel.Visible and not chip.Visible then
  panel.Visible = true
 end
 if ST.beat % 7 == 0 then
  repairAll()
 end
 if ERRS > CFG.errBudget then
  ERRS = 0
  ST.busy = false
  say("recovered", ON)
 end
 if not ST.on and mainBtn.BackgroundColor3 ~= COL then
  mainBtn.BackgroundColor3 = COL
  mainBtn.Text = "noclip"
 end
 if ST.on and mainBtn.BackgroundColor3 ~= ON then
  mainBtn.BackgroundColor3 = ON
  mainBtn.Text = "noclip ON"
 end
 task.wait(CFG.guardTick)
end)

STEP = "watchdog"
supervise("watchdog", function()
 if ST.busy and nowT() - ST.onAt > 6 then
  ST.busy = false
 end
 if ST.on and not LP.Character then
  task.wait(0.4)
  if ST.on and not LP.Character then
   say("waiting for character", C3(255, 210, 140))
  end
 end
 if ST.on and ST.driftCount > 30 then
  ST.driftCount = 0
 end
 task.wait(0.8)
end)

STEP = "antiAfk"
pcall(function()
 LP.Idled:Connect(guard(function()
  pcall(function()
   local VU = game:GetService("VirtualUser")
   VU:CaptureController()
   VU:ClickButton2(Vector2.new())
  end)
 end))
end)

STEP = "character"
LP.CharacterRemoving:Connect(guard(function()
 stopHold()
 stopPin()
 ST.returning = false
 ST.lastGood = nil
end))

LP.CharacterAdded:Connect(guard(function()
 if ST.on then
  task.wait(0.4)
  snapshotCharacter()
  applyGhost()
  local root = rootOf()
  if root then
   local p = groundSnap(root.Position)
   ST.lastGood = p
   writeRoot(root, p, root.CFrame.LookVector)
  end
  engage()
 end
end))

STEP = "teardown"
local function destroy()
 ST.alive = false
 ST.on = false
 pcall(stopHold)
 pcall(stopPin)
 pcall(clearGhost)
 pcall(function() gui:Destroy() end)
 ENV.BESTNOCLIP = nil
 log("unloaded")
end
ENV.BESTNOCLIP = { destroy = destroy, version = VER }

STEP = "boot"
say("off", MUT)
log("loaded v" .. VER)
  -- part 5 of 5: compatibility hardening

STEP = "compat"
ST.r6 = false
ST.noGroup = false
ST.velOnly = false
ST.seatedOk = true

local function detectRig()
 local char = LP.Character
 if not char then return end
 local hum = char:FindFirstChildOfClass("Humanoid")
 if not hum then return end
 local ok, rig = pcall(function() return hum.RigType end)
 if ok and rig == Enum.HumanoidRigType.R6 then
  ST.r6 = true
  say("r6 rig", MUT)
 else
  ST.r6 = false
 end
end

local function detectGroups()
 if not ST.groupOk then
  ST.noGroup = true
  return
 end
 local ok = pcall(function()
  Physics:CollisionGroupSetCollidable(GROUP, "Default", false)
 end)
 ST.noGroup = not ok
end

detectRig()
detectGroups()

STEP = "root"
local function resolveRoot()
 local char = LP.Character
 if not char then return nil end
 local hrp = char:FindFirstChild("HumanoidRootPart")
 if hrp then return hrp end
 local torso = char:FindFirstChild("Torso")
 if torso then return torso end
 local upper = char:FindFirstChild("UpperTorso")
 if upper then return upper end
 local lower = char:FindFirstChild("LowerTorso")
 if lower then return lower end
 for _, d in ipairs(char:GetChildren()) do
  if d:IsA("BasePart") then return d end
 end
 return nil
end

local function resolveHum()
 local char = LP.Character
 if not char then return nil end
 return char:FindFirstChildOfClass("Humanoid")
end

rootOf = guard(resolveRoot)
humOf = guard(resolveHum)

STEP = "writefallback"
local function writeSafe(root, pos, look)
 if not root then return false end
 local cf = makeCF(pos, look)
 local ok = pcall(function()
  root.CFrame = cf
 end)
 if ok then
  pcall(function()
   root.AssemblyLinearVelocity = V3(0, 0, 0)
  end)
  return true
 end
 ST.velOnly = true
 local okv = pcall(function()
  root.AssemblyLinearVelocity = V3(0, 0, 0)
  root.CFrame = cf
 end)
 return okv
end

writeRoot = guard(function(root, pos, look)
 writeSafe(root, pos, look)
end)

STEP = "seat"
local function seated()
 local hum = humOf()
 if not hum then return false end
 local ok, state = pcall(function() return hum:GetState() end)
 if not ok then return false end
 return state == Enum.HumanoidStateType.Seated
end

local function keepSeated()
 if not ST.on then return end
 if not seated() then return end
 ST.seatedOk = true
end

STEP = "streaming"
local function awaitChild(parent, name, limit)
 if not parent then return nil end
 local found = parent:FindFirstChild(name)
 if found then return found end
 local waited = 0
 while waited < (limit or 3) do
  task.wait(0.1)
  found = parent:FindFirstChild(name)
  if found then return found end
  waited = waited + 0.1
 end
 return nil
end

STEP = "platform"
local function platformUnder(pos)
 local ok, hit = pcall(function()
  return WS:Raycast(pos + V3(0, 0.8, 0), V3(0, -8, 0), rayParams())
 end)
 if not ok or not hit then return nil end
 local inst = hit.Instance
 if not inst then return nil end
 local model = inst:FindFirstAncestorOfClass("Model")
 if model then return model end
 return inst
end

local function platformMoving(model)
 if not model then return false end
 if model:IsA("Model") then
  local ok, pivot = pcall(function() return model:GetPivot().Position end)
  if not ok then return false end
  if model.PrimaryPart and not model.PrimaryPart.Anchored then return true end
  return false
 end
 if model:IsA("BasePart") then
  return not model.Anchored
 end
 return false
end

STEP = "selftest"
local function selfTest()
 local issues = {}
 local char = LP.Character
 if not char then table.insert(issues, "no character") end
 if not rootOf() then table.insert(issues, "no root part") end
 if not humOf() then table.insert(issues, "no humanoid") end
 if ST.noGroup then table.insert(issues, "no collision groups") end
 if ST.velOnly then table.insert(issues, "cframe fallback") end
 if #issues == 0 then
  return true, "ok"
 end
 return false, table.concat(issues, ", ")
end

STEP = "recover"
local function recoverCharacter()
 local ok, why = selfTest()
 if ok then return true end
 say("fixing: " .. why, C3(255, 190, 130))
 local hum = humOf()
 if hum then
  pcall(function()
   hum.PlatformStand = false
   hum.Sit = false
  end)
 end
 if not rootOf() then
  local waited = 0
  while waited < 4 and not rootOf() do
   task.wait(0.15)
   waited = waited + 0.15
  end
 end
 if ST.noGroup then
  local char = LP.Character
  if char then
   for _, d in ipairs(char:GetDescendants()) do
    if d:IsA("BasePart") then
     pcall(function() d.CanCollide = false end)
    end
   end
  end
 end
 return selfTest()
end

STEP = "loopfix"
local prevEngage = engage
engage = guard(function()
 local ok = recoverCharacter()
 if not ok then
  say("character not ready", C3(255, 170, 120))
 end
 prevEngage()
end)

local prevSetOnSafe = setOn
setOn = guard(function()
 prevSetOnSafe()
 detectRig()
 detectGroups()
end)

STEP = "unloadsafe"
local prevDestroy = destroy
destroy = guard(function()
 ST.on = false
 pcall(function()
  local char = LP.Character
  if char then
   for _, d in ipairs(char:GetDescendants()) do
    if d:IsA("BasePart") then
     pcall(function()
      d.CanCollide = true
      d.CollisionGroup = "Default"
     end)
    end
   end
  end
 end)
 prevDestroy()
end)
ENV.BESTNOCLIP.destroy = destroy

STEP = "compatready"
local okTest, whyTest = selfTest()
if okTest then
 say("all checks ok", ON)
else
 say("checks: " .. whyTest, C3(255, 190, 130))
end
log("part 5 loaded")
