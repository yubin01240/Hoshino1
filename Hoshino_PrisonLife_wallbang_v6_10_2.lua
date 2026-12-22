local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local API = { Remotes = {}, State = { AutoShootRaycastInProgress = false } }

local CONFIG_DIR = "Hoshino"
local function ensureConfigDir() if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end end
local function configPath(n) return CONFIG_DIR .. "/" .. n .. ".json" end

local function listConfigs()
    ensureConfigDir()
    local out = {}
    local ok, files = pcall(listfiles, CONFIG_DIR)
    if ok and files then
        for _, p in ipairs(files) do
            local n = p:match("([^/\\]+)%.json$")
            if n then out[#out + 1] = n end
        end
    end
    table.sort(out)
    return out
end

local function readConfig(n)
    local p = configPath(n)
    if not isfile(p) then return nil, "파일을 찾을 수 없음" end
    local ok, raw = pcall(readfile, p)
    if not ok then return nil, tostring(raw) end
    local ok2, obj = pcall(HttpService.JSONDecode, HttpService, raw)
    if not ok2 then return nil, "잘못된 JSON" end
    return obj
end

local function writeConfig(n, o)
    ensureConfigDir()
    return pcall(writefile, configPath(n), HttpService:JSONEncode(o))
end

local function deleteConfig(n)
    local p = configPath(n)
    if not isfile(p) then return false, "파일을 찾을 수 없음" end
    return pcall(delfile, p)
end

local LiquidGlass = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/fischgesichtert/LiquidGlass/main/dist/LiquidGlass.lua"))()

local function notify(title, content, typ, duration)
    typ = typ or "Success"
    LiquidGlass:Notify({
        Title = title, Content = content, Type = typ,
        Duration = duration or (typ == "Error" and 6 or 4),
    })
end

local Settings = {
    Enabled = true,
    ForceFieldCheck = true,
    TargetPart = "HumanoidRootPart",
    Method = "Raycast",
    VisibleCheck = true,
    TeamCheck = true,
    Smoothing = 0,
    HitChance = 100,
    AimSpread = 0,
    AimPrediction = 0,
    TargetGrace = 0.25,
    FOVEnabled = true,
    FOVRadius = 100,
    FOVColor = Color3.fromRGB(255, 255, 255),
    FOVColorSet = false,
    BulletRainbow = false,
    FOVThickness = 1,
    FOVModel = "Basic",
    FriendCheck = true,
    SpinbotSpeed = 0,
    ESPEnabled = false,
    ESPNamesEnabled = true,
    ESPTargetColor = Color3.fromRGB(255, 182, 255),
    TargetTeams = { Inmates = true, Guards = true, Criminals = true },
    HostileCheck = false,
    TrespassCheck = false,
    ArrestMode = "all",
    ArrestInmates = false,
    ArrestCriminals = false,
    ArrestSingle = false,
    TracerColor = Color3.fromRGB(255, 182, 255),
    TracerThickness = 0.1,
    TracerESPEnabled = false,
    TracerTargetOnly = false,
    Autoshoot = false,
    WallbangEnabled = false,
    WallbangDebug = false,
    SilentAimRange = 500,
    CameraFOVEnabled = false,
    CameraFOV = 70,
    NoclipEnabled = false,
    InfiniteJumpEnabled = false,
    InvisibleEnabled = false,
    AntiInvisibleEnabled = false,
    TargetOnPlayer = {},
    IgnoreTargets = {},
    AimMode = "FOV",
    GunModEnabled = false,
    AutoFire = false,
    FastFirerateEnabled = false,
    FireRateValue = 0.01,
    AutoReloadEnabled = false,
    KillEffectEnabled = false,
    KillEffectColor = Color3.fromRGB(255, 255, 255),
    KillEffectFadeDuration = 0.25,
    KillLogsEnabled = false,
    HitLogsEnabled = false,
    HitboxExpanderEnabled = false,
    HitboxTeamCheck = true,
    GetWeaponsList = {},
    AutoGetWeapons = false,
    GrabDepth = 3,
    InfiniteStamina = false,
    HitboxSize = 1,
    HitboxTransparency = 0.5,
    HitboxShape = "Box",
    GunSwitchList = {},
    GunSwitchDelay = 0.01,
    GunSwitchEnabled = false,
    GunSwitchCycleAll = false,
    AntiSitEnabled = false,
    ESPTextColor = Color3.fromRGB(255, 255, 255),
    ESPTargetTextColor = Color3.fromRGB(255, 182, 255),
    ESPTargetNameEnabled = false,
    TargetCustomText = "대상",
    ESPNameTextSize = 12,
    ESPTargetNameTextSize = 12,
    HeadlessEnabled = false,
    KorbloxEnabled = false,
    FlyEnabled = false,
    FlySpeed = 1,
    FlyVerticalSpeed = 30,
    FlyStep = 5,
    VehicleFlyEnabled = false,
    VehicleFlyHeight = 0,
    VehicleMaxSpeedEnabled = false,
    VehicleMaxSpeed = 110,
    FOVGlassBackend = "Auto",
    ArrestStick = true,
    ArrestDebug = false,
    BodyLeadScale = 1,
    MeleeAuraEnabled = false,
    MeleeAuraRange = 12,
    MeleeInterval = 0.12,
    MeleeShowRange = true,
    MeleePreview = false,
    MeleeStickSingle = false,
}

task.spawn(function()
    local gunRemotes = ReplicatedStorage:WaitForChild("GunRemotes", 10)
    if not gunRemotes then return end
    API.Remotes.Shoot = gunRemotes:WaitForChild("ShootEvent", 5)
    API.Remotes.Reload = gunRemotes:WaitForChild("FuncReload", 5)
    API.Remotes.Tased = gunRemotes:WaitForChild("PlayerTased", 5)
end)

task.spawn(function()
    local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
    if not remotes then return end
    local interact = remotes:WaitForChild("InteractWithItem", 5)
    local arrest = remotes:WaitForChild("ArrestPlayer", 5)
    if interact and interact:IsA("RemoteFunction") then API.Remotes.InteractWithItem = interact end
    if arrest and arrest:IsA("RemoteFunction") then API.Remotes.ArrestPlayer = arrest end
end)

function API.PassesInmateStateFilter(plr)
    if not plr then return false end
    if not (Settings.HostileCheck or Settings.TrespassCheck) then return true end

    local localTeam = player.Team and player.Team.Name
    local targetTeam = plr.Team and plr.Team.Name
    local isGuardOrCriminal = localTeam == "Guards" or localTeam == "Criminals"
    if not (isGuardOrCriminal and targetTeam == "Inmates") then return true end

    local char = plr.Character
    if not char then return false end
    local hostile = char:GetAttribute("Hostile")
    local trespass = char:GetAttribute("Trespassing")

    if Settings.HostileCheck and Settings.TrespassCheck then
        return (hostile or trespass) and true or false
    elseif Settings.HostileCheck then
        return hostile and true or false
    end
    return trespass and true or false
end

do
    local Players = game:GetService("Players")
    local Workspace = game:GetService("Workspace")
    local player = Players.LocalPlayer
    local env = (getgenv and getgenv()) or _G

    local hadEarlierRun = env.NoSeatLinks ~= nil
    if env.NoSeatLinks then
        for _, link in ipairs(env.NoSeatLinks) do
            link:Disconnect()
        end
    end

    local links = {}
    env.NoSeatLinks = links

    local function allowSitting()
        local char = player.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
        end
    end

    local function isSeatWeld(inst)
        local className = inst.ClassName
        if className ~= "Weld" and className ~= "WeldConstraint" then
            return false
        end
        if inst.Name == "SeatWeld" then
            return true
        end
        local parent = inst.Parent
        return parent ~= nil and (parent:IsA("Seat") or parent:IsA("VehicleSeat"))
    end

    local function touchesMe(inst)
        local char = player.Character
        if not char then
            return false
        end
        local p0, p1 = inst.Part0, inst.Part1
        return (p0 ~= nil and p0:IsDescendantOf(char)) or (p1 ~= nil and p1:IsDescendantOf(char))
    end

    local function purge(inst)
        if inst.Parent and isSeatWeld(inst) and touchesMe(inst) then
            inst:Destroy()
            return true
        end
        return false
    end

    local function lock(char)
        local humanoid = char:WaitForChild("Humanoid", 10)
        if not humanoid or not Settings.AntiSitEnabled then
            return
        end
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
        local seat = humanoid.SeatPart
        if seat then
            for _, child in ipairs(seat:GetChildren()) do
                purge(child)
            end
        end
    end

    local function enable()
        links[#links + 1] = Workspace.DescendantAdded:Connect(function(inst)
            local className = inst.ClassName
            if className ~= "Weld" and className ~= "WeldConstraint" then
                return
            end
            if not purge(inst) and inst.Name == "SeatWeld" then
                task.defer(function()
                    if Settings.AntiSitEnabled then purge(inst) end
                end)
            end
        end)

        links[#links + 1] = player.CharacterAdded:Connect(lock)

        if player.Character then
            task.spawn(lock, player.Character)
        end
    end

    local function disable()
        for _, link in ipairs(links) do
            link:Disconnect()
        end
        table.clear(links)
        allowSitting()
    end

    API.SetAntiSitEnabled = function(v)
        local on = v == true
        if on == Settings.AntiSitEnabled then return end
        Settings.AntiSitEnabled = on
        if on then enable() else disable() end
    end

    if hadEarlierRun then allowSitting() end
end

do
    local C_PRIMARY = Color3.fromRGB(255, 78, 169)
    local C_STARS   = Color3.fromRGB(213, 85, 255)
    local C_WING    = Color3.fromRGB(215, 53, 255)

    local R6_MAP = {
        UpperTorso="Torso", LowerTorso="Torso",
        LeftUpperArm="Left Arm", LeftLowerArm="Left Arm", LeftHand="Left Arm",
        RightUpperArm="Right Arm", RightLowerArm="Right Arm", RightHand="Right Arm",
        LeftUpperLeg="Left Leg", LeftLowerLeg="Left Leg", LeftFoot="Left Leg",
        RightUpperLeg="Right Leg", RightLowerLeg="Right Leg", RightFoot="Right Leg",
    }

    local function mulSeq(seq, m)
        local k = {}
        for i, kp in ipairs(seq.Keypoints) do
            k[i] = NumberSequenceKeypoint.new(kp.Time, kp.Value * m, (kp.Envelope or 0) * m)
        end
        return NumberSequence.new(k)
    end

    local AuraController = {}
    AuraController.__index = AuraController

    function AuraController.new(char, origColor, buildFn)
        local self = setmetatable({}, AuraController)
        self.character, self.originalColor = char, origColor
        self.topLevel, self.parts = {}, {}
        self.rainbowHue, self.gradientPhase = 0, 0
        self.state = {
            enabled=true, size=1, speed=1, glow=1,
            colorMode="Original Color", primary=origColor, secondary=origColor, transition=1,
        }
        buildFn(self)
        return self
    end

    function AuraController:track(obj) table.insert(self.topLevel, obj); return obj end

    function AuraController:register(obj, baseColor)
        table.insert(self.parts, {
            obj=obj, baseColor=baseColor,
            baseSize=obj:IsA("ParticleEmitter") and obj.Size or nil,
            baseRate=obj:IsA("ParticleEmitter") and obj.Rate or nil,
            baseRotSpeed=obj:IsA("ParticleEmitter") and obj.RotSpeed or nil,
            baseBrightness=obj.Brightness or 0,
            baseWidth0=obj:IsA("Beam") and obj.Width0 or nil,
            baseWidth1=obj:IsA("Beam") and obj.Width1 or nil,
            baseTextureSpeed=obj:IsA("Beam") and obj.TextureSpeed or nil,
        })
        return obj
    end

    function AuraController:destroy()
        for _, o in ipairs(self.topLevel) do if o and o.Parent then o:Destroy() end end
        self.topLevel, self.parts = {}, {}
    end

    function AuraController:applyOriginalColors()
        for _, p in ipairs(self.parts) do p.obj.Color = p.baseColor end
    end

    function AuraController:applyColor(c1, c2)
        local seq = (c2 and c1 ~= c2)
            and ColorSequence.new({ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(1, c2)})
            or ColorSequence.new(c1)
        for _, p in ipairs(self.parts) do p.obj.Color = seq end
    end

    function AuraController:applySize(s)
        for _, p in ipairs(self.parts) do
            if p.obj:IsA("ParticleEmitter") then
                p.obj.Size = mulSeq(p.baseSize, s)
            else
                p.obj.Width0 = p.baseWidth0 * s
                p.obj.Width1 = p.baseWidth1 * s
            end
        end
    end

    function AuraController:applySpeed(m)
        for _, p in ipairs(self.parts) do
            if p.obj:IsA("ParticleEmitter") then
                p.obj.Rate = p.baseRate * m
                p.obj.RotSpeed = NumberRange.new(p.baseRotSpeed.Min * m, p.baseRotSpeed.Max * m)
            else
                p.obj.TextureSpeed = p.baseTextureSpeed * m
            end
        end
    end

    function AuraController:applyGlow(m)
        for _, p in ipairs(self.parts) do p.obj.Brightness = p.baseBrightness * m end
    end

    function AuraController:applyEnabled(b)
        for _, p in ipairs(self.parts) do p.obj.Enabled = b end
    end

    function AuraController:setColorMode(mode)
        self.state.colorMode = mode
        if mode == "Original Color" then self:applyOriginalColors()
        elseif mode == "Custom Color" then self:applyColor(self.state.primary)
        elseif mode == "Gradient" then self:applyColor(self.state.primary, self.state.secondary)
        end
    end

    function AuraController:setColors(c1, c2)
        self.state.primary = c1
        if c2 then self.state.secondary = c2 end
        if self.state.colorMode == "Custom Color" then self:applyColor(c1)
        elseif self.state.colorMode == "Gradient" then self:applyColor(c1, self.state.secondary) end
    end

    function AuraController:tick(dt)
        if not self.state.enabled then return end
        if self.state.colorMode == "Rainbow" then
            self.rainbowHue = (self.rainbowHue + dt * self.state.transition * 0.2) % 1
            self:applyColor(Color3.fromHSV(self.rainbowHue, 1, 1))
        elseif self.state.colorMode == "Gradient" then
            self.gradientPhase = (self.gradientPhase + dt * self.state.transition * 0.15) % 1
            local ph = math.sin(self.gradientPhase * math.pi * 2) * 0.5 + 0.5
            local pr, sr = self.state.primary, self.state.secondary
            local mid = Color3.new(
                pr.R*(1-ph) + sr.R*ph,
                pr.G*(1-ph) + sr.G*ph,
                pr.B*(1-ph) + sr.B*ph)
            local seq = ColorSequence.new({
                ColorSequenceKeypoint.new(0, pr),
                ColorSequenceKeypoint.new(0.5, mid),
                ColorSequenceKeypoint.new(1, sr),
            })
            for _, p in ipairs(self.parts) do p.obj.Color = seq end
        end
    end

    local PARTICLE_DEFAULTS = {
        Lifetime = NumberRange.new(1, 1),
        Speed = NumberRange.new(0, 0),
        Rotation = NumberRange.new(0, 360),
        RotSpeed = NumberRange.new(0, 0),
        SpreadAngle = Vector2.new(5, 5),
        LightEmission = 1,
        LightInfluence = 0,
        Brightness = 2,
        ZOffset = 0,
        LockedToPart = true,
        EmissionDirection = Enum.NormalId.Top,
        Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
        Shape = Enum.ParticleEmitterShape.Box,
        ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
        ShapePartial = 1,
        ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
        Enabled = true,
    }

    local OUTLINE_SIZE = NumberSequence.new({
        NumberSequenceKeypoint.new(0,   0,    0),
        NumberSequenceKeypoint.new(0.2, 0.3,  0),
        NumberSequenceKeypoint.new(0.5, 0.25, 0),
        NumberSequenceKeypoint.new(0.8, 0.15, 0),
        NumberSequenceKeypoint.new(1,   0,    0),
    })
    local OUTLINE_TRANS = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0, 0),
        NumberSequenceKeypoint.new(1, 0, 0),
    })

    local function buildAuraModel1(ctrl)
        local char = ctrl.character
        local function getPart(name)
            local p = char:FindFirstChild(name)
            if p then return p end
            local r6 = R6_MAP[name]
            if r6 then p = char:FindFirstChild(r6) end
            return p or char:FindFirstChild("HumanoidRootPart")
        end

        local function attach(parent, name, cf)
            local a = Instance.new("Attachment")
            a.Name, a.CFrame, a.Parent = name, cf, parent
            ctrl:track(a)
            return a
        end

        local function makeParticle(parent, cfg, trackTop)
            local p = Instance.new("ParticleEmitter")
            for k, v in pairs(PARTICLE_DEFAULTS) do p[k] = v end
            p.Name, p.Texture = cfg.name or "Particle", cfg.texture
            p.Color        = ColorSequence.new(cfg.color)
            p.Size         = cfg.size
            p.Transparency = cfg.transparency
            p.Rate         = cfg.rate
            if cfg.lifetime          then p.Lifetime          = cfg.lifetime          end
            if cfg.speed             then p.Speed             = cfg.speed             end
            if cfg.rotation          then p.Rotation          = cfg.rotation          end
            if cfg.rotSpeed          then p.RotSpeed          = cfg.rotSpeed          end
            if cfg.spreadAngle       then p.SpreadAngle       = cfg.spreadAngle       end
            if cfg.zOffset           then p.ZOffset           = cfg.zOffset           end
            if cfg.emissionDirection then p.EmissionDirection = cfg.emissionDirection end
            if cfg.orientation       then p.Orientation       = cfg.orientation       end
            if cfg.shape             then p.Shape             = cfg.shape             end
            if cfg.squash then pcall(function() p.Squash = cfg.squash end) end
            if cfg.flipbook then
                pcall(function()
                    p.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
                    p.FlipbookFramerate = NumberRange.new(1, 1)
                    p.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
                    p.FlipbookStartRandom = false
                end)
            end
            p.Parent = parent
            if trackTop then ctrl:track(p) end
            ctrl:register(p, p.Color)
            return p
        end

        local function makeBeam(a0, a1, baseColor)
            local b = Instance.new("Beam")
            b.Texture = "http://www.roblox.com/asset/?id=5059527230"
            b.Color = ColorSequence.new(baseColor)
            b.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1, 0),
                NumberSequenceKeypoint.new(0.5, 0.9, 0),
                NumberSequenceKeypoint.new(1, 1, 0),
            })
            b.Width0, b.Width1 = 2, 2
            b.TextureSpeed, b.TextureLength = 1, 0.1
            b.TextureMode = Enum.TextureMode.Stretch
            b.LightEmission, b.LightInfluence = 1, 0
            b.Brightness, b.Segments, b.ZOffset, b.Enabled = 10, 10, 0.1, true
            b.Attachment0, b.Attachment1, b.Parent = a0, a1, a0
            ctrl:register(b, b.Color)
            return b
        end

        local function makeOutline(parent, rate, shape, trackTop)
            return makeParticle(parent, {
                name="Outline", texture="rbxassetid://5561954395", color=C_PRIMARY,
                size=OUTLINE_SIZE, transparency=OUTLINE_TRANS, rate=rate,
                rotSpeed=NumberRange.new(-30, 30), spreadAngle=Vector2.new(0, 0),
                zOffset=-0.5, orientation=Enum.ParticleOrientation.FacingCamera,
                shape=shape or Enum.ParticleEmitterShape.Box,
            }, trackTop)
        end

        local head = getPart("Head")
        local halo = attach(head, "Halo", CFrame.new(
            -0.25, 0.933013, 0.25882,
            0.965932, -0.249973, 0.0670034,
            0.258797, 0.933026, -0.249973,
            -2.93739e-05, 0.258797, 0.965932))
        for _, r in ipairs({{"Ring1", 2.5, 3}, {"Ring2", 2.0, 3}}) do
            makeParticle(halo, {
                name=r[1], texture="rbxassetid://8819682608", color=C_PRIMARY,
                size=NumberSequence.new({
                    NumberSequenceKeypoint.new(0, r[2], 0),
                    NumberSequenceKeypoint.new(1, r[3], 0),
                }),
                transparency=NumberSequence.new({
                    NumberSequenceKeypoint.new(0,   1, 0),
                    NumberSequenceKeypoint.new(0.2, 0, 0),
                    NumberSequenceKeypoint.new(0.8, 0, 0),
                    NumberSequenceKeypoint.new(1,   1, 0),
                }),
                rate=7, speed=NumberRange.new(0.001, 0.001),
                rotSpeed=NumberRange.new(-400, 400),
            })
        end
        makeOutline(head, 20, Enum.ParticleEmitterShape.Sphere, true)

        local hrp   = getPart("HumanoidRootPart")
        local floor = attach(hrp, "Floor", CFrame.new(0, -3, 0))
        local floorSize = NumberSequence.new({
            NumberSequenceKeypoint.new(0,   0,   0),
            NumberSequenceKeypoint.new(0.3, 1,   0),
            NumberSequenceKeypoint.new(0.6, 2.5, 0),
            NumberSequenceKeypoint.new(0.8, 4,   0),
            NumberSequenceKeypoint.new(1,   6,   0),
        })
        local squash1 = NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0.2)})

        makeParticle(floor, {
            name="Ambient1", texture="rbxassetid://7216855136", color=C_PRIMARY,
            size=NumberSequence.new({
                NumberSequenceKeypoint.new(0,   0, 0),
                NumberSequenceKeypoint.new(0.3, 2, 0),
                NumberSequenceKeypoint.new(0.6, 5, 0),
                NumberSequenceKeypoint.new(0.8, 8, 0),
                NumberSequenceKeypoint.new(1,  12, 0),
            }),
            transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0,   1,   0),
                NumberSequenceKeypoint.new(0.2, 0.3, 0),
                NumberSequenceKeypoint.new(1,   1,   0),
            }),
            lifetime=NumberRange.new(2, 2), rate=20,
            speed=NumberRange.new(0.001, 0.001), rotSpeed=NumberRange.new(-40, 40),
            spreadAngle=Vector2.new(0.001, 0.001), squash=squash1,
        })
        makeParticle(floor, {
            name="Ambient2", texture="https://assetgame.roblox.com/asset/?id=12713358087&assetName=crescent",
            color=C_PRIMARY, size=floorSize,
            transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0, 0),
                NumberSequenceKeypoint.new(1, 1, 0),
            }),
            lifetime=NumberRange.new(2, 2), rate=20,
            speed=NumberRange.new(0.001, 0.001), rotSpeed=NumberRange.new(-600, 600),
            spreadAngle=Vector2.new(0.001, 0.001), squash=squash1,
        })
        makeParticle(floor, {
            name="Stars", texture="rbxassetid://7216849325", color=C_STARS, size=floorSize,
            transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0,   0,   0),
                NumberSequenceKeypoint.new(0.6, 0.2, 0),
                NumberSequenceKeypoint.new(1,   1,   0),
            }),
            lifetime=NumberRange.new(2, 2), rate=20,
            speed=NumberRange.new(0.001, 0.001), rotSpeed=NumberRange.new(-30, 30),
            spreadAngle=Vector2.new(0.001, 0.001),
            squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 2, 0)}),
        })

        local BEAM_CFG = {
            {"Beam4", CFrame.new( 0,   -1,  0.5,  0, 1, 0, 0, 0, 1,  1, 0, 0)},
            {"Beam1", CFrame.new( 0.5, -1,  0,    1, 0, -0, 0, 0, 1, 0, -1, 0)},
            {"Beam2", CFrame.new(-0.5, -1,  0,   -1, 0, 0, 0, 0, 1, 0,  1, -0)},
            {"Beam3", CFrame.new( 0,   -1, -0.5,  0, -1, 0, 0, 0, 1, -1, 0, 0)},
        }
        local function buildArm(part)
            for _, b in ipairs(BEAM_CFG) do
                local a0 = attach(part, b[1], b[2])
                local a1 = Instance.new("Attachment")
                a1.Name, a1.CFrame, a1.Parent = "Attachment", CFrame.new(0, 0, 2), a0
                makeBeam(a0, a1, C_PRIMARY)
            end
            makeOutline(part, 20, nil, true)
        end
        buildArm(getPart("LeftUpperArm"))
        buildArm(getPart("RightUpperArm"))

        makeOutline(getPart("LeftUpperLeg"),  20, nil, true)
        makeOutline(getPart("RightUpperLeg"), 20, nil, true)

        local torso  = getPart("UpperTorso")
        local center = attach(torso, "Center", CFrame.new(0, 0, 0))
        makeParticle(center, {
            name="Ambient", texture="rbxassetid://11402221943", color=C_PRIMARY,
            size=NumberSequence.new({
                NumberSequenceKeypoint.new(0, 3, 0),
                NumberSequenceKeypoint.new(1, 4, 0),
            }),
            transparency=NumberSequence.new({
                NumberSequenceKeypoint.new(0,   1,   0),
                NumberSequenceKeypoint.new(0.5, 0.3, 0),
                NumberSequenceKeypoint.new(1,   1,   0),
            }),
            lifetime=NumberRange.new(2, 2), rate=5,
            speed=NumberRange.new(0.5, 0.5), rotSpeed=NumberRange.new(0, 0),
            spreadAngle=Vector2.new(180, 180),
            orientation=Enum.ParticleOrientation.FacingCamera,
            flipbook=true,
        })
        makeOutline(torso, 35, nil, true)

        local function buildWing(name, cf, dir)
            local w = attach(torso, name, cf)
            makeParticle(w, {
                name="Wing", texture="http://www.roblox.com/asset/?id=13267054240", color=C_WING,
                size=NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 2.75, 0),
                    NumberSequenceKeypoint.new(1, 3.5,  0),
                }),
                transparency=NumberSequence.new({
                    NumberSequenceKeypoint.new(0,   0.944444, 0),
                    NumberSequenceKeypoint.new(0.2, 0,        0),
                    NumberSequenceKeypoint.new(0.8, 0,        0),
                    NumberSequenceKeypoint.new(1,   1,        0),
                }),
                rate=4, speed=NumberRange.new(0.05, 0.05),
                rotation=NumberRange.new(-15, -15), rotSpeed=NumberRange.new(0, 0),
                spreadAngle=Vector2.new(0, 0), zOffset=0,
                emissionDirection=dir,
                orientation=Enum.ParticleOrientation.VelocityPerpendicular,
            })
        end
        buildWing("RightWing", CFrame.new( 2, 0.5, 1,  0.96593, 0, -0.258805, 0, 1, 0,  0.258805, 0, 0.96593), Enum.NormalId.Front)
        buildWing("LeftWing",  CFrame.new(-2, 0.5, 1,  0.96593, 0,  0.258805, 0, 1, -0, -0.258805, 0, 0.96593), Enum.NormalId.Back)
    end

    local function ns(points)
        local k = {}
        for i = 1, #points, 2 do
            k[#k + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
        end
        return NumberSequence.new(k)
    end

    local A2_COLOR = {
        a    = Color3.new(1, 0.705882, 0.415686),
        b    = Color3.new(1, 0.768627, 0.564706),
        c    = Color3.new(1, 0.690196, 0.439216),
        d    = Color3.new(1, 0.901961, 0.545098),
        wing = Color3.new(0.231373, 0.223529, 0.129412),
        beam = Color3.new(0.290196, 0.266667, 0.137255),
    }

    local A2_SEQ = {
        zero      = ns({0, 0, 1, 0}),
        sq2       = ns({0, 2, 1, 2}),
        sqHalf    = ns({0, 0.5, 1, 0.5}),
        sqRamp    = ns({0, 0, 0.1, 0.02, 0.2, 0.04, 0.3, 0.06, 0.4, 0.08, 0.5, 0.1, 0.6, 0.12, 0.7, 0.14, 0.8, 0.16, 0.9, 0.18, 1, 0.2}),
        sqFlame   = ns({0, 0, 0.1, 0.1, 0.2, 0.2, 0.3, 0.3, 0.4, 0.4, 0.5, 0.5, 0.6, 0.6, 0.7, 0.7, 0.8, 0.8, 0.9, 0.9, 1, 1}),
        fadeBlast = ns({0, 1, 0.505038, 0.89375, 1, 1}),
        fadeRing  = ns({0, 1, 0.5, 0.53125, 1, 1}),
        fadeWind  = ns({0, 1, 0.501259, 0.89375, 1, 1}),
        fadeStar  = ns({0, 1, 0.502519, 0, 1, 1}),
        fadeBody  = ns({0, 1, 0.501259, 0, 1, 1}),
        fadeFlame = ns({0, 1, 0.198992, 0, 1, 1}),
        fadeWing  = ns({0, 0.944444, 0.2, 0, 0.8, 0, 1, 1}),
        fadeTwo   = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1, 0),
            NumberSequenceKeypoint.new(0.0846154, 0.7375, 0.083156),
            NumberSequenceKeypoint.new(1, 1, 0),
        }),
        sizeStar   = ns({0, 7.22697, 0.1, 6.50427, 0.2, 5.78157, 0.3, 5.05888, 0.4, 4.33618, 0.5, 3.61348, 0.6, 2.89079, 0.7, 2.16809, 0.8, 1.44539, 0.9, 0.722697, 1, 0}),
        sizeBlast  = ns({0, 0, 0.1, 2.02947, 0.2, 4.05893, 0.3, 6.0884, 0.4, 8.11786, 0.5, 10.1473, 0.6, 12.1768, 0.7, 14.2063, 0.8, 16.2357, 0.9, 18.2652, 1, 20.2947}),
        sizeRing   = ns({0, 0, 0.1, 1.60944, 0.2, 3.12836, 0.3, 4.54628, 0.4, 5.85037, 0.5, 7.02454, 0.6, 8.04827, 0.7, 8.89471, 0.8, 9.52834, 0.9, 9.90427, 1, 10}),
        sizeErica  = ns({0, 0, 0.1, 2.40852, 0.2, 4.81704, 0.3, 7.22556, 0.4, 9.63409, 0.5, 12.0426, 0.6, 14.4511, 0.7, 16.8596, 0.8, 19.2682, 0.9, 21.6767, 1, 24.0852}),
        sizeWind   = ns({0, 0, 0.1, 1.8857, 0.2, 3.66533, 0.3, 5.32664, 0.4, 6.85457, 0.5, 8.23029, 0.6, 9.42974, 0.7, 10.4215, 0.8, 11.1639, 0.9, 11.6043, 1, 11.7165}),
        sizeDebris = ns({0, 0, 0.1, 1.62377, 0.2, 3.15621, 0.3, 4.58676, 0.4, 5.90245, 0.5, 7.08708, 0.6, 8.11992, 0.7, 8.9739, 0.8, 9.61316, 0.9, 9.99244, 1, 10.089}),
        sizeSmack  = ns({0, 0, 0.1, 2.93426, 0.2, 5.86852, 0.3, 8.80278, 0.4, 11.737, 0.5, 14.6713, 0.6, 17.6056, 0.7, 20.5398, 0.8, 23.4741, 0.9, 26.4083, 1, 29.3426}),
        sizeSpec   = ns({0, 0.775798, 0.1, 0.698218, 0.2, 0.620638, 0.3, 0.543059, 0.4, 0.465479, 0.5, 0.387899, 0.6, 0.310319, 0.7, 0.232739, 0.8, 0.15516, 0.9, 0.0775798, 1, 0}),
        sizeSmoke  = ns({0, 0, 0.1, 0.377261, 0.2, 0.733302, 0.3, 1.06567, 0.4, 1.37136, 0.5, 1.64659, 0.6, 1.88655, 0.7, 2.08496, 0.8, 2.23349, 0.9, 2.32161, 1, 2.34405}),
        sizeFlat   = ns({0, 2.81286, 1, 2.81286}),
        sizeFlame  = ns({0, 1.41871, 1, 1.41871}),
        sizeWing   = ns({0, 2.75, 1, 3}),
        sizeTwo    = ns({0, 3.4375, 0.0885287, 3.9375, 1, 4.9375}),
    }

    local ORIENT_PARALLEL = Enum.ParticleOrientation.VelocityParallel
    local ORIENT_CAMERA   = Enum.ParticleOrientation.FacingCamera

    local A2_ROOT = {
        {"Wavy Glowing Star Shine8x8", {tex="139843022964858", tint=A2_COLOR.a, size=A2_SEQ.sizeStar, trans=A2_SEQ.fadeStar, life={0.1, 0.5}, rate=15, speed={0.00443026, 0.00443026}, rot={50, 50}, rotSpeed={0, 0}, spread={0, 0}, emission=0, bright=5, squash=A2_SEQ.sq2, time=0.2, flip="Grid8x8"}},
        {"Transparenct Blast 1", {tex="15846370432", tint=A2_COLOR.a, size=A2_SEQ.sizeBlast, trans=A2_SEQ.fadeBlast, life={1, 1}, rate=12, speed={0.0138699, 0.0138699}, rot={-360, 360}, rotSpeed={25, 25}, spread={-5, 5}, emission=1, bright=12, time=1}},
        {"Peculiar overlay", {tex="117427578305415", tint=A2_COLOR.a, size=A2_SEQ.sizeRing, trans=A2_SEQ.fadeRing, life={1, 1}, rate=2, speed={0.0145826, 0.0145826}, rot={0, 0}, rotSpeed={0, 0}, spread={-5, 5}, emission=0, bright=12, time=0.5, flip="Grid4x4"}},
        {"Erica Water Wave Blur 8x8", {tex="123266658426840", tint=A2_COLOR.a, size=A2_SEQ.sizeErica, trans=A2_SEQ.fadeBlast, life={1, 1}, rate=12, speed={0.0164605, 0.0164605}, rot={-360, 360}, rotSpeed={25, 25}, spread={-5, 5}, emission=1, bright=5, time=0.2, flip="Grid8x8"}},
        {"Wavy Glowing Star Shine8x8", {tex="139843022964858", tint=A2_COLOR.a, size=A2_SEQ.sizeStar, trans=A2_SEQ.fadeStar, life={0.1, 0.5}, rate=15, speed={0.00443026, 0.00443026}, rot={-50, -50}, rotSpeed={0, 0}, spread={0, 0}, emission=0, bright=5, squash=A2_SEQ.sq2, time=0.2, flip="Grid8x8"}},
        {"Circle2", {tex="16877839414", tint=A2_COLOR.a, size=A2_SEQ.sizeBlast, trans=A2_SEQ.fadeBlast, life={1, 1}, rate=12, speed={0.0138699, 0.0138699}, rot={-360, 360}, rotSpeed={25, 25}, spread={-5, 5}, emission=1, bright=12, time=0.5, flip="Grid4x4"}},
        {"Faint Flash Step 8x8", {tex="85206115924515", tint=A2_COLOR.a, size=A2_SEQ.sizeErica, trans=A2_SEQ.fadeBlast, life={1, 1}, rate=12, speed={0.0164605, 0.0164605}, rot={-5, 5}, rotSpeed={0, 0}, spread={-5, 5}, emission=1, bright=12, orient=Enum.ParticleOrientation.FacingCameraWorldUp, squash=A2_SEQ.sqHalf, time=0.2, flip="Grid8x8"}},
        {"Rotating Wind Circle", {tex="18281460865", tint=A2_COLOR.a, size=A2_SEQ.sizeRing, trans=A2_SEQ.fadeRing, life={1, 1}, rate=3, speed={0.0145826, 0.0145826}, rot={-360, 360}, rotSpeed={0, 0}, spread={-5, 5}, emission=0, bright=12, time=0.5, flip="Grid4x4"}},
        {"WindOne", {tex="14621031119", tint=A2_COLOR.a, size=A2_SEQ.sizeWind, trans=A2_SEQ.fadeWind, life={1, 1}, rate=5, speed={0.0170857, 0.0170857}, rot={-360, 360}, rotSpeed={-250, 250}, spread={-12, 12}, emission=0, bright=5, time=0.5, flip="Grid4x4"}},
        {"New149", {tex="13367229656", tint=A2_COLOR.a, size=A2_SEQ.sizeWind, trans=A2_SEQ.fadeWind, life={1, 1}, rate=12, speed={0.0170857, 0.0170857}, rot={-360, 360}, rotSpeed={-500, 500}, spread={-25, 25}, emission=1, bright=5, time=0.3}},
        {"glowing debris spec", {tex="112386621322440", tint=A2_COLOR.a, size=A2_SEQ.sizeDebris, trans=A2_SEQ.fadeStar, life={1, 1}, rate=6, speed={0.0147124, 0.0147124}, rot={0, 0}, rotSpeed={0, 0}, spread={-5, 5}, emission=0, bright=45, time=0.5, flip="Grid4x4"}},
        {"Circular Smack", {tex="18140248952", tint=A2_COLOR.a, size=A2_SEQ.sizeSmack, trans=A2_SEQ.fadeBlast, life={1, 1}, rate=12, speed={0.0200535, 0.0200535}, rot={-360, 360}, rotSpeed={25, 25}, spread={-5, 5}, emission=1, bright=12, time=0.2, flip="Grid4x4"}},
    }

    local A2_BODY_PARTS = {"UpperTorso", "LeftUpperLeg", "Head", "RightUpperArm", "RightUpperLeg", "LeftUpperArm"}

    local A2_BODY = {
        {"OffCentered Spec 37", {tex="15394194008", tint=A2_COLOR.b, size=A2_SEQ.sizeSpec, trans=A2_SEQ.fadeBody, life={0.4, 1.2}, rate=12, speed={4.12512, 8.25025}, rot={-360, 360}, rotSpeed={-250, 250}, spread={-360, 360}, emission=0, bright=12, z=-2, orient=ORIENT_PARALLEL, drag=5, accel=Vector3.new(0, 10.2028, 0), time=0.6}},
        {"Faint Flash Step 8x8", {tex="85206115924515", tint=A2_COLOR.b, size=A2_SEQ.sizeFlat, trans=A2_SEQ.fadeBody, life={0.1, 0.1}, rate=5, speed={0.00046881, 0.00046881}, rot={0, 0}, rotSpeed={0, 0}, spread={0, 0}, emission=0, bright=15, orient=ORIENT_CAMERA, squash=A2_SEQ.sqRamp, time=0.5, flip="Grid8x8"}},
        {"Purple Lightning", {tex="13013256540", tint=A2_COLOR.b, size=A2_SEQ.sizeFlat, trans=A2_SEQ.fadeBody, life={0.1, 0.1}, rate=15, speed={0.00046881, 0.00046881}, rot={-360, 360}, rotSpeed={0, 0}, spread={-360, 360}, emission=0, bright=1, orient=ORIENT_PARALLEL, time=0.15, flip="Grid4x4"}},
        {"Firm Smoke", {tex="14727016281", tint=A2_COLOR.c, size=A2_SEQ.sizeSmoke, trans=A2_SEQ.fadeBody, life={0.4, 0.7}, rate=25, speed={0.00241184, 0.00241184}, rot={-360, 360}, rotSpeed={0, 0}, spread={0, 0}, emission=0, bright=15, orient=ORIENT_CAMERA, squash=A2_SEQ.sqRamp, time=0.15, flip="Grid8x8"}},
        {"Cut Smoke", {tex="11799607237", tint=A2_COLOR.b, size=A2_SEQ.sizeSmoke, trans=A2_SEQ.fadeBody, life={1, 1}, rate=12, speed={0.00241184, 0.00241184}, rot={-15, 15}, rotSpeed={0, 0}, spread={0, 0}, emission=0, bright=15, orient=ORIENT_CAMERA, squash=A2_SEQ.sqRamp, time=0.5, flip="Grid8x8"}},
        {"Realistic flame dissolve", {tex="135579750139927", tint=A2_COLOR.b, size=A2_SEQ.sizeFlame, trans=A2_SEQ.fadeFlame, life={0.4, 1.2}, rate=2, speed={8.51224, 17.0245}, rot={90, 90}, rotSpeed={-5, 5}, spread={-360, 360}, emission=0, bright=3, z=-4, locked=false, orient=ORIENT_PARALLEL, drag=12, accel=Vector3.new(0, 22.3445, 0), squash=A2_SEQ.sqFlame, time=0.8, flip="Grid4x4"}},
    }

    local A2_WING = {tex="13326678344", tint=A2_COLOR.wing, size=A2_SEQ.sizeWing, trans=A2_SEQ.fadeWing, life={1, 1}, rate=5, speed={0.05, 0.05}, rot={-15, -15}, rotSpeed={0, 0}, spread={0, 0}, emission=1, bright=0.46, dir=Enum.NormalId.Front, time=1}

    local A2_TWO = {tex="8904012224", tint=A2_COLOR.d, size=A2_SEQ.sizeTwo, trans=A2_SEQ.fadeTwo, life={1, 2}, rate=13, speed={0.1, 0.1}, rot={-180, -180}, rotSpeed={-100, 100}, spread={8, 8}, emission=1, influence=0.15, bright=5, time=0.9}

    local A2_HEAD_CF_A = CFrame.new(-0.410828, 0.928989, 3.78369, 0.989699, -0.12969, -0.0606259, 0.12969, 0.991547, -0.00395166, 0.0606258, -0.00395163, 0.998153)
    local A2_HEAD_CF_B = CFrame.new(-0.252136, 2.84339, -2.90198, 0.989699, -0.143161, 1.11759e-08, 0.12969, 0.896574, -0.42348, 0.0606258, 0.419118, 0.905905)
    local A2_HEAD_CF_C = CFrame.new(-0.329773, 1.87999, 0.426636, 0.989699, -0.141391, -0.0224414, 0.12969, 0.951873, -0.277701, 0.0606258, 0.27193, 0.960405)
    local A2_WING_CF_L = CFrame.new(-2.67218, 0.5, 1.43991, -0.96593, 0, -0.258805, 0, 1, 0, 0.258805, 0, -0.96593)
    local A2_WING_CF_R = CFrame.new(2.74165, 0.5, 1.53741, 0.96593, 0, -0.258805, 0, 1, 0, 0.258805, 0, 0.96593)

    local function createA2Emitter(parent, name, c)
        local p = Instance.new("ParticleEmitter")
        p.Name = name
        local function set(prop, value)
            pcall(function() p[prop] = value end)
        end
        set("Texture", "rbxassetid://" .. c.tex)
        set("Color", ColorSequence.new(c.tint))
        set("Size", c.size)
        set("Transparency", c.trans)
        set("Lifetime", NumberRange.new(c.life[1], c.life[2]))
        set("Rate", c.rate)
        set("Speed", NumberRange.new(c.speed[1], c.speed[2]))
        set("Rotation", NumberRange.new(c.rot[1], c.rot[2]))
        set("RotSpeed", NumberRange.new(c.rotSpeed[1], c.rotSpeed[2]))
        set("SpreadAngle", Vector2.new(c.spread[1], c.spread[2]))
        set("LightEmission", c.emission)
        set("LightInfluence", c.influence or 0)
        set("Brightness", c.bright)
        set("ZOffset", c.z or 0)
        set("LockedToPart", c.locked ~= false)
        set("EmissionDirection", c.dir or Enum.NormalId.Top)
        set("Orientation", c.orient or Enum.ParticleOrientation.VelocityPerpendicular)
        set("Drag", c.drag or 0)
        set("Acceleration", c.accel or Vector3.new(0, 0, 0))
        set("Squash", c.squash or A2_SEQ.zero)
        set("TimeScale", c.time)
        set("VelocityInheritance", 0)
        set("Shape", Enum.ParticleEmitterShape.Box)
        set("ShapeInOut", Enum.ParticleEmitterShapeInOut.Outward)
        set("ShapePartial", 1)
        set("ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume)
        set("FlipbookLayout", Enum.ParticleFlipbookLayout[c.flip or "None"])
        if c.flip then
            set("FlipbookFramerate", NumberRange.new(1, 1))
            set("FlipbookMode", Enum.ParticleFlipbookMode.OneShot)
            set("FlipbookStartRandom", false)
        end
        set("Enabled", true)
        p.Parent = parent
        return p
    end

    local function buildAuraModel2(ctrl)
        local char = ctrl.character
        local function getPart(name)
            local p = char:FindFirstChild(name)
            if p then return p end
            local r6 = R6_MAP[name]
            if r6 then p = char:FindFirstChild(r6) end
            return p or char:FindFirstChild("HumanoidRootPart")
        end

        local function attach(parent, name, cf)
            local a = Instance.new("Attachment")
            a.Name, a.CFrame, a.Parent = name, cf, parent
            ctrl:track(a)
            return a
        end

        local function put(parent, name, cfg, trackTop)
            local p = createA2Emitter(parent, name, cfg)
            if trackTop then ctrl:track(p) end
            ctrl:register(p, p.Color)
            return p
        end

        local function beam(parent, a0, a1, tex, transparency, curve0, curve1, emission)
            local b = Instance.new("Beam")
            local function set(prop, value)
                pcall(function() b[prop] = value end)
            end
            set("Name", "Beam")
            set("Texture", tex)
            set("Color", ColorSequence.new(A2_COLOR.beam))
            set("Transparency", ns({0, transparency, 1, transparency}))
            set("Width0", 1)
            set("Width1", 1)
            set("CurveSize0", curve0)
            set("CurveSize1", curve1)
            set("TextureSpeed", 1)
            set("TextureLength", 1)
            set("TextureMode", Enum.TextureMode.Stretch)
            set("LightEmission", emission)
            set("LightInfluence", 1)
            set("Brightness", 1)
            set("FaceCamera", false)
            set("Segments", 10)
            set("ZOffset", 0)
            set("Enabled", true)
            b.Attachment0, b.Attachment1 = a0, a1
            b.Parent = parent
            ctrl:register(b, b.Color)
            return b
        end

        local rootAttach = attach(getPart("HumanoidRootPart"), "Attachment", CFrame.new(0, -2.70016, 0))
        for _, e in ipairs(A2_ROOT) do
            put(rootAttach, e[1], e[2], false)
        end

        for _, partName in ipairs(A2_BODY_PARTS) do
            local part = getPart(partName)
            for _, e in ipairs(A2_BODY) do
                put(part, e[1], e[2], true)
            end
        end

        local torso = getPart("UpperTorso")
        put(attach(torso, "LeftWing", A2_WING_CF_L), "Wing", A2_WING, false)
        put(attach(torso, "RightWing", A2_WING_CF_R), "Wing", A2_WING, false)

        local head = getPart("Head")
        local ha1 = attach(head, "Attachment2", A2_HEAD_CF_A)
        local ha2 = attach(head, "Attachment2", A2_HEAD_CF_A)
        local hb1 = attach(head, "Attachment1", A2_HEAD_CF_B)
        local hb2 = attach(head, "Attachment1", A2_HEAD_CF_B)
        local hc  = attach(head, "Attachment", A2_HEAD_CF_C)

        local TEX_A = "http://www.roblox.com/asset/?id=5309396094"
        local TEX_B = "rbxassetid://5830549480"
        beam(ha1, ha2, hb2, TEX_A, 0.3, -5, 5, 1)
        beam(ha2, hb1, ha2, TEX_B, 0.5, -5, 5, 0)
        beam(hb1, ha2, hb1, TEX_B, 0.5, 5, -5, 0)
        beam(hb2, hb2, ha1, TEX_A, 0.3, 5, -5, 1)
        put(hc, "2", A2_TWO, false)
    end

    local AURA_MODELS = {
        { id="aura1", name="천사 아우라 2", originalColor=C_PRIMARY,    buildFn=buildAuraModel1 },
        { id="aura2", name="천사 아우라 1",   originalColor=A2_COLOR.a,    buildFn=buildAuraModel2 },
    }

    local function findModel(id)
        for _, m in ipairs(AURA_MODELS) do if m.id == id then return m end end
    end

    local S = {
        modelId    = AURA_MODELS[1].id,
        enabled    = true,
        size       = 1.0,
        speed      = 1.0,
        glow       = 1.0,
        colorMode  = "Original Color",
        primary    = C_PRIMARY,
        secondary  = C_PRIMARY,
        transition = 1.0,
    }
    local controller = nil

    local function rebuildController()
        if controller then controller:destroy() end
        controller = nil
        local char = player.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") then return end
        local model = findModel(S.modelId)
        if not model then return end
        controller = AuraController.new(char, model.originalColor, model.buildFn)
        local cs = controller.state
        cs.enabled, cs.size, cs.speed, cs.glow       = S.enabled, S.size, S.speed, S.glow
        cs.colorMode, cs.primary, cs.secondary       = S.colorMode, S.primary, S.secondary
        cs.transition                                = S.transition
        controller:applyEnabled(S.enabled)
        controller:applySize(S.size)
        controller:applySpeed(S.speed)
        controller:applyGlow(S.glow)
        if S.colorMode == "Original Color" then controller:applyOriginalColors()
        elseif S.colorMode == "Custom Color" then controller:applyColor(S.primary)
        elseif S.colorMode == "Gradient" then controller:applyColor(S.primary, S.secondary) end
    end

    RunService.RenderStepped:Connect(function(dt)
        if controller then controller:tick(dt) end
    end)

    player.CharacterAdded:Connect(function()
        task.wait(0.5)
        rebuildController()
    end)

    API.Aura = {
        S = S,
        models = AURA_MODELS,
        rebuild = rebuildController,
        getController = function() return controller end,
    }
end

do
    local HitSoundList = {
        {"TF2 타격음", 137392628136734},
        {"쇠 방망이 타격음", 114303603199822},
        {"네버루즈", 82938206376993},
        {"마인크래프트 타격음 1", 135478009117226},
        {"마인크래프트 타격음 2", 4018616850},
        {"MLG 타격음", 109817519733426},
        {"파아아 타격음", 139259088251978},
        {"엑스박스 라이브 알림음", 117934611310434},
        {"러스트", 1255040462},
        {"페이탈리티", 6534947869},
        {"스키트", 5633695679},
        {"픽", 1347140027},
        {"으스스한 종소리", 98025615996882},
    }

    local KillSoundList = {
        {"파아아", 93458245768554},
        {"에픽 킬 1", 87039942244697},
        {"에픽 킬 2", 75248488088600},
        {"웃음소리", 87825295777427},
        {"고양이 웃음 밈", 133312610824902},
        {"구피 웃음", 128132519337195},
        {"PVZ 웃음", 137716148492089},
        {"콜오브듀티 쾅", 7358219350},
        {"넌 바보야", 3200130016},
        {"으스스한 종소리", 98025615996882},
        {"바인 붐", 140367458608473},
        {"RDR2 낮은 명예", 126973996863873},
        {"나가", 138093000712523},
        {"설사 소리", 130990339683290},
        {"손오공 프라울러", 131169447699141},
        {"아이폰 딩동", 120612883125769},
        {"짖는 방귀", 124264573696620},
        {"엔리케", 129084748747846},
        {"페이탈리티 2", 97439296876895},
    }

    local customHit, customKill = false, false
    local currentHit, currentKill = nil, nil

    local function playId(id)
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://" .. id
        s.Volume = 1
        s.Parent = workspace.CurrentCamera
        s:Play()
        Debris:AddItem(s, 5)
    end

    API.HitSoundList = HitSoundList
    API.KillSoundList = KillSoundList
    API.playHitSound = function()
        if customHit and currentHit then playId(currentHit) end
    end
    API.playKillSound = function()
        if customKill and currentKill then playId(currentKill) end
    end
    API.SetCustomHitSoundEnabled = function(v) customHit = v == true end
    API.SetCustomKillSoundEnabled = function(v) customKill = v == true end
    API.SetHitSound = function(v) currentHit = type(v) == "number" and v or nil end
    API.SetKillSound = function(v) currentKill = type(v) == "number" and v or nil end
end

do
    local currentTarget = nil
    local smoothedTargetPosition = nil

    local lastDbg = 0
    local function dbg(...)
        if not Settings.WallbangDebug then return end
        local now = os.clock()
        if now - lastDbg < 0.25 then return end
        lastDbg = now
        warn("[Hoshino 월뱅]", ...)
    end

    local friendCache, friendPending = {}, {}
    local function isFriend(plr)
        if not Settings.FriendCheck then return false end
        local cached = friendCache[plr.UserId]
        if cached ~= nil then return cached end
        if not friendPending[plr.UserId] then
            friendPending[plr.UserId] = true
            task.spawn(function()
                local ok, result = pcall(player.IsFriendsWith, player, plr.UserId)
                if ok then friendCache[plr.UserId] = (result == true) end
                friendPending[plr.UserId] = nil
            end)
        end
        return true
    end
    local MaxSmoothTime = 1.5

    local function fovBasicVisible()
        if not (Settings.Enabled and Settings.FOVEnabled) then return false end
        return Settings.FOVModel ~= "Glass" or API.FovGlassFailed == true
    end

    local fovGui = Instance.new("ScreenGui")
    fovGui.Name = "FOVGui"
    fovGui.ResetOnSpawn = false
    fovGui.IgnoreGuiInset = true
    fovGui.Parent = playerGui

    local fovCircle = Instance.new("Frame", fovGui)
    fovCircle.Size = UDim2.fromOffset(Settings.FOVRadius * 2, Settings.FOVRadius * 2)
    fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
    fovCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
    fovCircle.BackgroundTransparency = 1
    fovCircle.BorderSizePixel = 0
    Instance.new("UICorner", fovCircle).CornerRadius = UDim.new(1, 0)
    local fovStroke = Instance.new("UIStroke", fovCircle)
    fovStroke.Color = Settings.FOVColor
    fovStroke.Thickness = Settings.FOVThickness
    fovCircle.Visible = fovBasicVisible()

    local function getFovCenter()
        local cam = workspace.CurrentCamera
        local viewport = cam and cam.ViewportSize or Vector2.zero
        if UserInputService:GetLastInputType() == Enum.UserInputType.Touch
            or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) then
            return viewport / 2
        end
        return UserInputService:GetMouseLocation()
    end
    API.GetFovCenter = getFovCenter

    local function updateFOVPosition()
        local p = getFovCenter()
        fovCircle.Position = UDim2.fromOffset(p.X, p.Y)
    end

    local function isVisible(targetCharacter)
        if not targetCharacter then return false end
        local targetHRP = targetCharacter:FindFirstChild("HumanoidRootPart")
        if not targetHRP then return false end
        local localChar = player.Character
        local localHRP = localChar and localChar:FindFirstChild("HumanoidRootPart")
        if not localHRP then return false end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { localChar, targetCharacter }
        return workspace:Raycast(targetHRP.Position, localHRP.Position - targetHRP.Position, params) == nil
    end

    local function isValidTarget(plr, skipVisible)
        if not plr or plr == player then return false end
        if not plr.Character then return false end

        for _, name in ipairs(Settings.IgnoreTargets) do
            if plr.Name == name then return false end
        end

        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
        local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
        if not hum or hum.Health <= 0 or not hrp then return false end

        if isFriend(plr) then return false end

        if Settings.TeamCheck and player.Team and plr.Team == player.Team then return false end

        if plr.Team and not Settings.TargetTeams[plr.Team.Name] then return false end

        if Settings.SilentAimRange then
            local localRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            if localRoot and (hrp.Position - localRoot.Position).Magnitude > Settings.SilentAimRange then
                return false
            end
        end

        if Settings.ForceFieldCheck and plr.Character:FindFirstChildOfClass("ForceField") then return false end

        if not API.PassesInmateStateFilter(plr) then return false end

        if Settings.VisibleCheck and not skipVisible and not Settings.WallbangEnabled and not isVisible(plr.Character) then return false end

        return true
    end

    local RandomPartNames = {"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart"}
    local CurrentRandomPart = "HumanoidRootPart"

    task.spawn(function()
        while true do
            if Settings.TargetPart == "Random" then
                CurrentRandomPart = RandomPartNames[math.random(1, #RandomPartNames)]
            end
            task.wait(0.5)
        end
    end)

    local function findTargetPart(plr)
        local name = Settings.TargetPart == "Random" and CurrentRandomPart or Settings.TargetPart
        return plr.Character:FindFirstChild(name) or plr.Character:FindFirstChild("HumanoidRootPart")
    end

    local function screenDistance(part)
        local cam = workspace.CurrentCamera
        if not cam then return nil end
        local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
        if not onScreen then return nil end
        return (Vector2.new(screenPos.X, screenPos.Y) - getFovCenter()).Magnitude
    end

    local function getClosestTarget()
        if #Settings.TargetOnPlayer > 0 then
            local best, bestDist = nil, math.huge
            for _, name in ipairs(Settings.TargetOnPlayer) do
                local plr = Players:FindFirstChild(name)
                if plr and isValidTarget(plr) then
                    local part = findTargetPart(plr)
                    if part then
                        local d = screenDistance(part)
                        if d and d < bestDist then best, bestDist = part, d end
                    end
                end
            end
            return best
        end

        local localRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if not localRoot then return nil end

        local closest, shortest = nil, math.huge
        for _, plr in ipairs(Players:GetPlayers()) do
            if isValidTarget(plr) then
                local part = findTargetPart(plr)
                if part then
                    local worldDist = (part.Position - localRoot.Position).Magnitude
                    if Settings.AimMode == "Distance" then
                        if worldDist < shortest then closest, shortest = part, worldDist end
                    else
                        local d = screenDistance(part)
                        if d and d <= Settings.FOVRadius and d < shortest then
                            closest, shortest = part, d
                        end
                    end
                end
            end
        end
        return closest
    end

    local ExpectedArguments = {
        FindPartOnRayWithIgnoreList = { ArgCountRequired = 3, Args = { "Instance", "Ray", "table", "boolean", "boolean" } },
        FindPartOnRayWithWhitelist = { ArgCountRequired = 3, Args = { "Instance", "Ray", "table", "boolean" } },
        FindPartOnRay = { ArgCountRequired = 2, Args = { "Instance", "Ray", "Instance", "boolean", "boolean" } },
        Raycast = { ArgCountRequired = 3, Args = { "Instance", "Vector3", "Vector3", "RaycastParams" } },
    }

    local function CalculateChance(percentage)
        if percentage >= 100 then return true end
        if percentage <= 0 then return false end
        return math.random() * 100 < percentage
    end

    local function ValidateArguments(args, rayMethod)
        if #args < rayMethod.ArgCountRequired then return false end
        local matches = 0
        for pos, argument in next, args do
            if typeof(argument) == rayMethod.Args[pos] then matches = matches + 1 end
        end
        return matches >= rayMethod.ArgCountRequired
    end

    local function getSpreadDirection(origin, originalDirection, hitPart)
        if typeof(hitPart) ~= "Instance" or not hitPart.Parent then return originalDirection end

        local originalDistance = originalDirection.Magnitude
        if originalDistance == 0 then originalDistance = 1000 end

        local spread = Settings.AimSpread
        local offset = Vector3.zero
        if spread > 0 then
            local size = hitPart.Size
            offset = Vector3.new(
                (math.random() - 0.5) * size.X * spread,
                (math.random() - 0.5) * size.Y * spread,
                (math.random() - 0.5) * size.Z * spread)
        end

        local basePosition = (Settings.Smoothing > 0 and smoothedTargetPosition) or hitPart.Position
        if Settings.AimPrediction > 0 then
            basePosition = basePosition + hitPart.AssemblyLinearVelocity * Settings.AimPrediction
        end
        local newDirection = (basePosition + offset) - origin
        local newDistance = newDirection.Magnitude
        if newDistance == 0 then return originalDirection end

        return newDirection.Unit * math.max(originalDistance, newDistance + 25)
    end

    local function getRedirectedDirection(origin, originalDirection)
        if currentTarget and currentTarget.Parent then
            return getSpreadDirection(origin, originalDirection, currentTarget)
        end
        return nil
    end

    local function registerHit(result)
        if not result then return end
        local hitPart
        if typeof(result) == "Instance" then
            hitPart = result
        elseif typeof(result) == "table" and result.Instance then
            hitPart = result.Instance
        end
        if not hitPart or not hitPart:IsA("BasePart") then return end

        local char = hitPart:FindFirstAncestorOfClass("Model")
        if not char then return end

        local hitPlayer = Players:GetPlayerFromCharacter(char)
        if not hitPlayer or hitPlayer == player then return end

        if Settings.HitLogsEnabled then
            notify("타격 로그", hitPlayer.Name .. " 님을 맞혔습니다", "Success")
        end

        API.playHitSound()
    end

    local function looksLikeShot(arguments, method, origin, originalDirection)
        local localChar = player.Character
        if not localChar then return false end

        local rayLength = originalDirection and originalDirection.Magnitude or 0

        if origin and (origin - camera.CFrame.Position).Magnitude <= 2 and rayLength < 30 then
            return false
        end

        local ignoreList = nil
        if method == "Raycast" then
            local params = arguments[4]
            if typeof(params) == "RaycastParams" then ignoreList = params.FilterDescendantsInstances end
        elseif method == "FindPartOnRayWithIgnoreList" then
            if typeof(arguments[3]) == "table" then ignoreList = arguments[3] end
        elseif method == "FindPartOnRay" or method == "findPartOnRay" then
            if typeof(arguments[3]) == "table" then
                ignoreList = arguments[3]
            elseif typeof(arguments[4]) == "table" then
                ignoreList = arguments[4]
            end
        end

        if ignoreList then
            for _, inst in next, ignoreList do
                if inst == localChar then return true end
            end
        end

        if origin and (origin - camera.CFrame.Position).Magnitude <= 2 then return true end

        return false
    end

    local function isCameraCaller()
        if getcallingscript then
            local ok, scr = pcall(getcallingscript)
            if ok and typeof(scr) == "Instance" then
                if scr.Name == "PlayerModule" or scr:FindFirstAncestor("PlayerModule") or scr:FindFirstAncestor("PlayerScripts") then
                    return true
                end
            end
        end
        local ok, tb = pcall(debug.traceback)
        if ok and type(tb) == "string" and (tb:find("PlayerModule", 1, true) or tb:find("CameraModule", 1, true)) then
            return true
        end
        return false
    end

    local function isLocalPlayerShooting(arguments, method, origin, originalDirection)
        local localChar = player.Character
        if not localChar then return false end

        local tool = localChar:FindFirstChildOfClass("Tool")
        if not tool or not tool:FindFirstChild("Muzzle") then return false end
        if not looksLikeShot(arguments, method, origin, originalDirection) then return false end
        if isCameraCaller() then return false end
        return true
    end

    local function tryGetOriginDirection(method, arguments)
        if method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist"
            or method == "FindPartOnRay" or method == "findPartOnRay" then
            local ray = arguments[2]
            if typeof(ray) == "Ray" then return ray.Origin, ray.Direction end
        elseif method == "Raycast" then
            local o, d = arguments[2], arguments[3]
            if typeof(o) == "Vector3" and typeof(d) == "Vector3" then return o, d end
        end
        return nil, nil
    end

    local function getWallbangModels()
        local models = {}
        local only = Settings.TargetOnPlayer
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and (#only == 0 or table.find(only, plr.Name)) and isValidTarget(plr, true) then
                models[#models + 1] = plr.Character
            end
        end
        return models
    end
    API.getWallbangModels = getWallbangModels

    local function castThroughWalls(method, arguments)
        local models = getWallbangModels()
        if #models == 0 then return nil end

        if method == "Raycast" then
            local origin, direction, params = arguments[2], arguments[3], arguments[4]
            if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(params) ~= "RaycastParams" then
                return nil
            end
            local filter = RaycastParams.new()
            filter.FilterType = Enum.RaycastFilterType.Include
            filter.FilterDescendantsInstances = models
            filter.CollisionGroup = params.CollisionGroup
            filter.IgnoreWater = params.IgnoreWater
            filter.RespectCanCollide = params.RespectCanCollide
            local ok, result = pcall(workspace.Raycast, workspace, origin, direction, filter)
            if ok and result then return table.pack(result) end
            return nil
        end

        local ray = arguments[2]
        if typeof(ray) ~= "Ray" then return nil end
        local ignoreWater = (method == "FindPartOnRayWithWhitelist") and arguments[4] or arguments[5]
        local ok, part, position, normal, material = pcall(
            workspace.FindPartOnRayWithWhitelist, workspace, ray, models, ignoreWater == true)
        if ok and part then return table.pack(part, position, normal, material) end
        return nil
    end

    local function castInclude(origin, direction, models)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = models
        for _, group in ipairs({ "ClientBullet", "Default" }) do
            if pcall(function() params.CollisionGroup = group end) then
                local ok, result = pcall(workspace.Raycast, workspace, origin, direction, params)
                if ok and result then return result end
            end
        end
        return nil
    end

    local function isEnemyHit(inst, models)
        if typeof(inst) ~= "Instance" then return false end
        for _, m in ipairs(models) do
            if inst:IsDescendantOf(m) then return true end
        end
        return false
    end

    local function wallbangBulletData(bulletData)
        if type(bulletData) ~= "table" then return nil end
        local models = getWallbangModels()
        if #models == 0 then return nil end
        local target = (Settings.Enabled and currentTarget and currentTarget.Parent) and currentTarget or nil
        local out, changed = table.clone(bulletData), false
        for i, pellet in next, bulletData do
            if type(pellet) == "table" then
                local origin, hitPos, hitInst = pellet[1], pellet[2], pellet[3]
                if typeof(origin) == "Vector3" and typeof(hitPos) == "Vector3" and not isEnemyHit(hitInst, models) then
                    local direction
                    if target then
                        local toTarget = target.Position - origin
                        if toTarget.Magnitude > 0 then direction = toTarget.Unit * (toTarget.Magnitude + 5) end
                    else
                        local line = hitPos - origin
                        if line.Magnitude > 0 then
                            direction = line.Unit * math.max(line.Magnitude, Settings.SilentAimRange or 500)
                        end
                    end
                    local result = direction and castInclude(origin, direction, models)
                    if result then
                        local np = table.clone(pellet)
                        np[2], np[3] = result.Position, result.Instance
                        out[i] = np
                        changed = true
                        dbg("탄 교정:", tostring(hitInst), "->", result.Instance:GetFullName())
                    else
                        dbg("교정 실패(선 위에 적 없음/충돌그룹 불일치?)", tostring(hitInst))
                    end
                end
            end
        end
        return changed and out or nil
    end

    local watchedMethods = {
        Play = true,
        FireServer = true,
        Raycast = true,
        FindPartOnRay = true,
        findPartOnRay = true,
        FindPartOnRayWithIgnoreList = true,
        FindPartOnRayWithWhitelist = true,
    }

    local oldNamecall

    local function passthrough(method, ...)
        setnamecallmethod(method)
        return oldNamecall(...)
    end

    local function handleSoundPlay(method, ...)
        local self = ...
        if typeof(self) == "Instance" and self.ClassName == "Sound" and not checkcaller() then
            local tool = self.Parent and self.Parent.Parent
            local localChar = player.Character
            if localChar and tool and tool.Parent == localChar and tool.ClassName == "Tool" and tool:GetAttribute("ToolType") == "Gun" then
                local soundClone = self:Clone()
                soundClone.Parent = workspace.CurrentCamera
                soundClone.Playing = true
                task.delay(5, soundClone.Destroy, soundClone)
                return
            end
        end
        return passthrough(method, ...)
    end

    local function analyzeShoot(...)
        local count = select("#", ...)
        local arguments = { ... }
        local patched = false

        if Settings.WallbangEnabled and not checkcaller() and not API.State.AutoShootRaycastInProgress then
            local corrected = wallbangBulletData(arguments[2])
            if corrected then
                arguments[2] = corrected
                patched = true
            end
        end

        local bulletData = arguments[2]
        local firstPellet = type(bulletData) == "table" and bulletData[1] or nil
        local hitInstance = firstPellet and firstPellet[3] or nil
        task.defer(function()
            local ok, valid = pcall(function()
                return hitInstance and typeof(hitInstance) == "Instance" and hitInstance.Parent and hitInstance.Name ~= "" and hitInstance
            end)
            if ok and valid then registerHit(valid) end
        end)

        if patched then return arguments, count end
        return nil, count
    end

    local function handleShoot(method, ...)
        local self = ...
        local shootRemote = API.Remotes.Shoot
        if not (shootRemote and self == shootRemote) then return passthrough(method, ...) end
        local ok, arguments, count = pcall(analyzeShoot, ...)
        if ok and arguments then return passthrough(method, table.unpack(arguments, 1, count)) end
        return passthrough(method, ...)
    end

    local function analyzeRaycast(method, ...)
        local self = ...
        if self ~= workspace or checkcaller() then return nil end

        local count = select("#", ...)
        local arguments = { ... }
        local origin, direction = tryGetOriginDirection(method, arguments)
        if not (origin and direction and isLocalPlayerShooting(arguments, method, origin, direction)) then
            return nil
        end

        if Settings.Enabled and (Settings.WallbangEnabled or Settings.Method:lower() == method:lower())
            and not API.State.AutoShootRaycastInProgress and CalculateChance(Settings.HitChance) then
            if method == "FindPartOnRayWithIgnoreList" and ValidateArguments(arguments, ExpectedArguments.FindPartOnRayWithIgnoreList) then
                local d = getRedirectedDirection(origin, direction)
                if d then arguments[2] = Ray.new(origin, d) end
            elseif method == "FindPartOnRayWithWhitelist" and ValidateArguments(arguments, ExpectedArguments.FindPartOnRayWithWhitelist) then
                local d = getRedirectedDirection(origin, direction)
                if d then arguments[2] = Ray.new(origin, d) end
            elseif (method == "FindPartOnRay" or method == "findPartOnRay") and ValidateArguments(arguments, ExpectedArguments.FindPartOnRay) then
                local d = getRedirectedDirection(origin, direction)
                if d then arguments[2] = Ray.new(origin, d) end
            elseif method == "Raycast" and ValidateArguments(arguments, ExpectedArguments.Raycast) then
                local d = getRedirectedDirection(origin, direction)
                if d then arguments[3] = d end
            end
        end

        if Settings.WallbangEnabled and not API.State.AutoShootRaycastInProgress then
            local wall = castThroughWalls(method, arguments)
            if wall then
                dbg("레이 교정:", method, typeof(wall[1]) == "Instance" and wall[1]:GetFullName() or (wall[1] and wall[1].Instance and wall[1].Instance:GetFullName()) or "?")
                return "result", wall
            end
            dbg("레이 통과 못함(선 위에 적 없음):", method)
        end

        return "args", arguments, count
    end

    local function handleRaycast(method, ...)
        local ok, mode, payload, count = pcall(analyzeRaycast, method, ...)
        if ok then
            if mode == "result" then return table.unpack(payload, 1, payload.n) end
            if mode == "args" then return passthrough(method, table.unpack(payload, 1, count)) end
        end
        return passthrough(method, ...)
    end

    oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(...)
        local method = getnamecallmethod()
        if not watchedMethods[method] then return oldNamecall(...) end
        if method == "Play" then return handleSoundPlay(method, ...) end
        if method == "FireServer" then return handleShoot(method, ...) end
        return handleRaycast(method, ...)
    end))

    local lastTargetPart, lastTargetSeen = nil, 0
    task.spawn(function()
        while task.wait(0.03) do
            if Settings.Enabled then
                local found = getClosestTarget()
                if found then
                    lastTargetPart, lastTargetSeen = found, os.clock()
                    currentTarget = found
                elseif lastTargetPart and lastTargetPart.Parent and os.clock() - lastTargetSeen <= Settings.TargetGrace then
                    local hum = lastTargetPart.Parent:FindFirstChildOfClass("Humanoid")
                    currentTarget = (hum and hum.Health > 0) and lastTargetPart or nil
                else
                    currentTarget = nil
                    lastTargetPart = nil
                end
            else
                currentTarget = nil
                lastTargetPart = nil
            end
        end
    end)

    local defaultCameraFOV = camera.FieldOfView
    local cameraFOVApplied = false

    local lastDiameter, lastThickness
    RunService.RenderStepped:Connect(function(deltaTime)
        local cam = workspace.CurrentCamera
        if cam then
            if Settings.CameraFOVEnabled then
                cam.FieldOfView = Settings.CameraFOV
                cameraFOVApplied = true
            elseif cameraFOVApplied then
                cam.FieldOfView = defaultCameraFOV
                cameraFOVApplied = false
            end
        end

        updateFOVPosition()
        local visible = fovBasicVisible()
        if fovCircle.Visible ~= visible then fovCircle.Visible = visible end
        local diameter = Settings.FOVRadius * 2
        if lastDiameter ~= diameter then
            lastDiameter = diameter
            fovCircle.Size = UDim2.fromOffset(diameter, diameter)
        end
        if lastThickness ~= Settings.FOVThickness then
            lastThickness = Settings.FOVThickness
            fovStroke.Thickness = lastThickness
        end

        if Settings.Enabled and currentTarget and currentTarget.Parent then
            if not smoothedTargetPosition then
                smoothedTargetPosition = currentTarget.Position
            else
                local tau = Settings.Smoothing * MaxSmoothTime
                local alpha = 1
                if tau > 0.0001 then alpha = 1 - math.exp(-deltaTime / tau) end
                smoothedTargetPosition = smoothedTargetPosition:Lerp(currentTarget.Position, alpha)
            end
        else
            smoothedTargetPosition = nil
        end
    end)

    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.LeftControl then
            Settings.Enabled = not Settings.Enabled
            fovCircle.Visible = fovBasicVisible()
            if not Settings.Enabled then
                currentTarget = nil
                smoothedTargetPosition = nil
            end
        end
    end)

    local function splitNames(text)
        local out = {}
        for name in tostring(text):gmatch("[^,]+") do
            name = name:match("^%s*(.-)%s*$")
            if name ~= "" then out[#out + 1] = name end
        end
        return out
    end

    API.getCurrentTarget = function() return currentTarget end
    API.getRedirectedDirection = getRedirectedDirection
    API.SetFOVColor = function(c)
        Settings.FOVColor = c
        Settings.FOVColorSet = true
        fovStroke.Color = c
    end
    API.SetTargetPlayers = function(text) Settings.TargetOnPlayer = splitNames(text) end
    API.SetIgnorePlayers = function(text) Settings.IgnoreTargets = splitNames(text) end
end

do
    local tracerBeams = {}

    local function removeTracerBeam(plr)
        local data = tracerBeams[plr]
        if data then
            if data.Beam then data.Beam:Destroy() end
            if data.Start then data.Start:Destroy() end
            if data.End then data.End:Destroy() end
            tracerBeams[plr] = nil
        end
    end

    local function removeAllTracerBeams()
        for plr in pairs(tracerBeams) do removeTracerBeam(plr) end
    end

    local function teamColorOf(plr, fallback)
        if plr.TeamColor then return plr.TeamColor.Color end
        if plr.Team and plr.Team.TeamColor then return plr.Team.TeamColor.Color end
        return fallback
    end

    local function getCurrentTargetPlayer()
        local target = API.getCurrentTarget()
        if Settings.Enabled and target and target.Parent and target.Parent:IsA("Model") then
            return Players:GetPlayerFromCharacter(target.Parent)
        end
        return nil
    end

    local function updateTracerBeam(plr)
        local char = plr.Character
        local localChar = player.Character
        local localHRP = localChar and localChar:FindFirstChild("HumanoidRootPart")
        local targetHRP = char and char:FindFirstChild("HumanoidRootPart")

        if not char or not localHRP or not targetHRP then
            removeTracerBeam(plr)
            return
        end

        local data = tracerBeams[plr]
        if data and (data.Start.Parent ~= localHRP or data.End.Parent ~= targetHRP) then
            removeTracerBeam(plr)
            data = nil
        end

        if not data then
            local a0 = Instance.new("Attachment")
            a0.Parent = localHRP
            local a1 = Instance.new("Attachment")
            a1.Parent = targetHRP
            local beam = Instance.new("Beam")
            beam.Name = "TracerBeam"
            beam.Attachment0 = a0
            beam.Attachment1 = a1
            beam.FaceCamera = true
            beam.Parent = targetHRP
            data = { Beam = beam, Start = a0, End = a1 }
            tracerBeams[plr] = data
        end

        local color = Settings.TracerColor
        local target = API.getCurrentTarget()
        if not (target and target.Parent and target.Parent == char) then
            color = teamColorOf(plr, Settings.TracerColor)
        end
        data.Beam.Color = ColorSequence.new(color)
        data.Beam.Width0 = Settings.TracerThickness
        data.Beam.Width1 = Settings.TracerThickness
        data.Beam.Enabled = true
    end

    local function isAlive(plr)
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        return char and hum and hum.Health > 0
    end

    local function updateAllTracerBeams()
        if not Settings.ESPEnabled or not Settings.TracerESPEnabled then
            removeAllTracerBeams()
            return
        end

        local targetPlayer = Settings.TracerTargetOnly and getCurrentTargetPlayer() or nil

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                if Settings.TracerTargetOnly and plr ~= targetPlayer then
                    removeTracerBeam(plr)
                elseif isAlive(plr) then
                    updateTracerBeam(plr)
                else
                    removeTracerBeam(plr)
                end
            end
        end

        for plr in pairs(tracerBeams) do
            if not plr.Parent or plr == player then removeTracerBeam(plr) end
        end
    end

    local lastTargetPlayer = nil

    local function applyESP(plr)
        if plr == player then return end
        local char = plr.Character
        if not char then return end
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then return end

        local teamColor = teamColorOf(plr, Color3.fromRGB(255, 0, 0))

        local highlight = char:FindFirstChild("ESPHighlight")
        if not highlight then
            highlight = Instance.new("Highlight", char)
            highlight.Name = "ESPHighlight"
        end
        highlight.FillColor = teamColor
        highlight.FillTransparency = 0.85
        highlight.OutlineColor = teamColor
        highlight.OutlineTransparency = 0

        local head = char:FindFirstChild("Head")
        if head then
            local billboard = head:FindFirstChild("ESPNameTag")
            if not Settings.ESPNamesEnabled then
                if billboard then billboard:Destroy() end
            elseif not billboard then
                billboard = Instance.new("BillboardGui", head)
                billboard.Name = "ESPNameTag"
                billboard.Size = UDim2.new(0, 200, 0, 30)
                billboard.StudsOffset = Vector3.new(0, 2.5, 0)
                billboard.AlwaysOnTop = true
                local label = Instance.new("TextLabel", billboard)
                label.Name = "NameLabel"
                label.BackgroundTransparency = 1
                label.Size = UDim2.new(1, 0, 1, 0)
                label.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
                label.TextColor3 = Settings.ESPTextColor
                label.Font = Enum.Font.GothamBold
                label.TextSize = Settings.ESPNameTextSize
                label.TextStrokeTransparency = 0
                label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            end
        end
    end

    local function removeESP(plr)
        if plr.Character then
            local highlight = plr.Character:FindFirstChild("ESPHighlight")
            if highlight then highlight:Destroy() end
            local head = plr.Character:FindFirstChild("Head")
            if head then
                local a = head:FindFirstChild("ESPNameTag")
                if a then a:Destroy() end
                local b = head:FindFirstChild("ESPTargetNameTag")
                if b then b:Destroy() end
            end
        end
    end

    local function updateESP()
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                if Settings.ESPEnabled then applyESP(plr) else removeESP(plr) end
            end
        end
    end

    local function resetAllHighlights()
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character then
                local highlight = plr.Character:FindFirstChild("ESPHighlight")
                if highlight and highlight:IsA("Highlight") then
                    local c = teamColorOf(plr, Color3.fromRGB(255, 0, 0))
                    highlight.FillColor = c
                    highlight.OutlineColor = c
                    highlight.FillTransparency = 0.85
                    highlight.OutlineTransparency = 0
                end

                local head = plr.Character:FindFirstChild("Head")
                local billboard = head and head:FindFirstChild("ESPNameTag")
                if billboard then
                    local label = billboard:FindFirstChild("NameLabel") or billboard:FindFirstChildOfClass("TextLabel")
                    if label then
                        label.TextColor3 = Settings.ESPTextColor
                        label.TextSize = Settings.ESPNameTextSize
                        label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                    end
                end
            end
        end
    end

    local function highlightTarget(targetPlayer)
        if not targetPlayer or not targetPlayer.Character then return end
        local highlight = targetPlayer.Character:FindFirstChild("ESPHighlight")
        if highlight and highlight:IsA("Highlight") then
            highlight.FillColor = Settings.ESPTargetColor
            highlight.OutlineColor = Settings.ESPTargetColor
            highlight.FillTransparency = 0.65
            highlight.OutlineTransparency = 0
        end
    end

    local function updateTargetNameTag(targetPlayer)
        if lastTargetPlayer and lastTargetPlayer ~= targetPlayer and lastTargetPlayer.Character then
            local oldHead = lastTargetPlayer.Character:FindFirstChild("Head")
            local old = oldHead and oldHead:FindFirstChild("ESPTargetNameTag")
            if old then old:Destroy() end
        end

        if not targetPlayer or not targetPlayer.Character then return end
        local head = targetPlayer.Character:FindFirstChild("Head")
        if not head then return end

        local billboard = head:FindFirstChild("ESPTargetNameTag")
        if not Settings.ESPTargetNameEnabled then
            if billboard then billboard:Destroy() end
            return
        end

        if not billboard then
            billboard = Instance.new("BillboardGui")
            billboard.Name = "ESPTargetNameTag"
            billboard.Size = UDim2.new(0, 200, 0, 30)
            billboard.StudsOffset = Vector3.new(0, 1.5, 0)
            billboard.AlwaysOnTop = true
            billboard.Parent = head
            local label = Instance.new("TextLabel")
            label.Name = "TargetLabel"
            label.BackgroundTransparency = 1
            label.Size = UDim2.new(1, 0, 1, 0)
            label.Font = Enum.Font.GothamBold
            label.TextStrokeTransparency = 0
            label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            label.Parent = billboard
        end
        local label = billboard:FindFirstChild("TargetLabel")
        if label then
            label.TextColor3 = Settings.ESPTargetTextColor
            label.TextSize = Settings.ESPTargetNameTextSize
            label.Text = Settings.TargetCustomText
        end
    end

    RunService.RenderStepped:Connect(function()
        updateAllTracerBeams()
        if Settings.ESPEnabled then
            resetAllHighlights()
            local targetPlayer = getCurrentTargetPlayer()
            if targetPlayer and targetPlayer.Character then highlightTarget(targetPlayer) end
            updateTargetNameTag(targetPlayer)
            lastTargetPlayer = targetPlayer
        end
    end)

    task.spawn(function()
        while task.wait(0.5) do
            if Settings.ESPEnabled then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= player and plr.Character then
                        if isAlive(plr) then applyESP(plr) else removeESP(plr) end
                    end
                end
            end
        end
    end)

    local function watchPlayer(plr)
        plr.CharacterAdded:Connect(function()
            if Settings.ESPEnabled then
                task.wait(0.5)
                applyESP(plr)
            end
        end)
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then watchPlayer(plr) end
    end
    Players.PlayerAdded:Connect(watchPlayer)

    Players.PlayerRemoving:Connect(function(plr)
        removeESP(plr)
        removeTracerBeam(plr)
    end)

    player.CharacterAdded:Connect(function()
        camera.CameraType = Enum.CameraType.Custom
        if Settings.ESPEnabled then
            task.wait(0.5)
            updateESP()
        end
    end)

    API.SetESPEnabled = function(v)
        Settings.ESPEnabled = v == true
        updateESP()
    end
    API.SetTargetCustomText = function(text)
        if not text or text == "" then text = "대상" end
        Settings.TargetCustomText = text
    end
    API.RefreshESPNames = function()
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character then
                local head = plr.Character:FindFirstChild("Head")
                local billboard = head and head:FindFirstChild("ESPNameTag")
                if billboard then billboard:Destroy() end
            end
        end
        if Settings.ESPEnabled then updateESP() end
    end
end

do
    local function getEquippedWeapon()
        local char = player.Character
        if not char then return nil end
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") then return child end
        end
        return nil
    end

    local function updateAmmoLabel(weapon, currentAmmo)
        local ok, gunFrame = pcall(function()
            return player.PlayerGui:WaitForChild("Home", 3)
                :WaitForChild("hud", 3)
                :WaitForChild("BottomRightFrame", 3)
                :WaitForChild("GunFrame", 3)
        end)
        if not ok or not gunFrame then return end

        local bulletsLabel = gunFrame:FindFirstChild("BulletsLabel")
        if not bulletsLabel then return end

        if weapon:GetAttribute("Behavior") == "Sniper" then
            bulletsLabel.Text = currentAmmo .. " | " .. (weapon:GetAttribute("StoredAmmo") or 0)
        else
            bulletsLabel.Text = currentAmmo .. "/" .. (weapon:GetAttribute("MaxAmmo") or currentAmmo)
        end
    end

    API.getEquippedWeapon = getEquippedWeapon
    API.updateAmmoLabel = updateAmmoLabel

    local GunTracers = nil
    task.spawn(function()
        local sharedModules = ReplicatedStorage:WaitForChild("SharedModules", 10)
        local module = sharedModules and sharedModules:WaitForChild("GunTracers", 5)
        if module then
            local ok, result = pcall(require, module)
            if ok then GunTracers = result end
        end
    end)

    local autoShootParams = RaycastParams.new()
    autoShootParams.FilterType = Enum.RaycastFilterType.Exclude
    autoShootParams.CollisionGroup = "ClientBullet"

    local wallbangParams = RaycastParams.new()
    wallbangParams.FilterType = Enum.RaycastFilterType.Include
    wallbangParams.CollisionGroup = "ClientBullet"

    local lastAutoShotByWeapon = {}

    local function castPelletRay(weapon, origin, aimPoint, spreadRadius, forcedPart)
        local roll = math.random()
        local behavior = weapon:GetAttribute("Behavior")
        if behavior == "Sniper" or behavior == "Shotgun" then roll = math.sqrt(roll) end

        local range = weapon:GetAttribute("Range") or 1000
        local lookCFrame = CFrame.new(origin, aimPoint)
        local rollAngle = 360 - 720 * math.random()
        local direction = (lookCFrame * CFrame.Angles(0, 0, math.rad(rollAngle)) * CFrame.Angles(0, roll * spreadRadius, 0)).LookVector * range

        local forcedChar = forcedPart and forcedPart.Parent
        API.State.AutoShootRaycastInProgress = true
        local result
        if forcedChar then
            wallbangParams.FilterDescendantsInstances = { forcedChar }
            result = workspace:Raycast(origin, direction, wallbangParams)
        elseif Settings.WallbangEnabled then
            local models = API.getWallbangModels()
            if #models > 0 then
                wallbangParams.FilterDescendantsInstances = models
                result = workspace:Raycast(origin, direction, wallbangParams)
            end
        end
        if not result and not forcedChar then result = workspace:Raycast(origin, direction, autoShootParams) end
        API.State.AutoShootRaycastInProgress = false

        if forcedChar and not (result and result.Instance:IsDescendantOf(forcedChar)) then
            return forcedPart, aimPoint
        end

        local hitInstance = result and result.Instance or nil
        local hitPosition = result and result.Position or (origin + direction)
        return hitInstance, hitPosition
    end

    local function performAutoShot(weapon, forcedPart, aimOverride)
        local shootRemote = API.Remotes.Shoot
        local target = forcedPart or API.getCurrentTarget()
        if not weapon or not shootRemote then return end
        if not target or not target.Parent then return end

        local behavior = weapon:GetAttribute("Behavior")
        local reloadSession = weapon:GetAttribute("Local_ReloadSession") or 0
        local currentAmmo = weapon:GetAttribute("Local_CurrentAmmo") or 0
        if reloadSession ~= 0 or currentAmmo <= 0 then return end

        local char = player.Character
        local head = char and char:FindFirstChild("Head")
        if not head then return end

        local origin = head.Position
        autoShootParams.FilterDescendantsInstances = { char }

        local aimPoint = aimOverride or target.Position
        if aimPoint.X ~= aimPoint.X or aimPoint.Y ~= aimPoint.Y or aimPoint.Z ~= aimPoint.Z then return end
        local redirected = (not forcedPart) and API.getRedirectedDirection(origin, aimPoint - origin)
        if redirected then aimPoint = origin + redirected end

        local projectileCount = weapon:GetAttribute("ProjectileCount") or 1
        local spreadRadius = forcedPart and 0 or (weapon:GetAttribute("SpreadRadius") or 0)

        local muzzle = weapon:FindFirstChild("Muzzle")
        local muzzlePos = muzzle and muzzle.Position or origin

        local bulletData = {}
        for _ = 1, projectileCount do
            local hitInstance, hitPosition = castPelletRay(weapon, origin, aimPoint, spreadRadius, forcedPart)
            table.insert(bulletData, { origin, hitPosition, hitInstance })

            if GunTracers then
                pcall(function()
                    if behavior == "Sniper" then
                        GunTracers.createSniper(muzzlePos, hitPosition)
                    elseif behavior == "Taser" then
                        GunTracers.createTaser(muzzlePos, hitPosition)
                    else
                        GunTracers.createBullet(muzzlePos, hitPosition)
                    end
                end)
            end
        end

        shootRemote:FireServer(bulletData)

        local newAmmo = currentAmmo - 1
        weapon:SetAttribute("Local_CurrentAmmo", newAmmo)
        updateAmmoLabel(weapon, newAmmo)

        pcall(function()
            local handle = weapon:FindFirstChild("Handle")
            if handle then
                local shootSound = handle:FindFirstChild("ShootSound")
                if shootSound then
                    local cloned = shootSound:Clone()
                    cloned.Parent = handle
                    cloned:Play()
                    Debris:AddItem(cloned, 5)
                end
                local flare = handle:FindFirstChild("Flare")
                if flare then
                    flare.Enabled = true
                    task.delay(0.05, function()
                        if flare then flare.Enabled = false end
                    end)
                end
            end
        end)
        return true
    end

    RunService.Heartbeat:Connect(function()
        if not API.Remotes.Shoot then return end
        if not Settings.Enabled or not Settings.Autoshoot then return end
        local target = API.getCurrentTarget()
        if not target or not target.Parent then return end

        local char = player.Character
        local myHumanoid = char and char:FindFirstChildOfClass("Humanoid")
        if not myHumanoid or myHumanoid.Health <= 0 then return end

        local weapon = getEquippedWeapon()
        if not weapon then return end

        local fireRate = weapon:GetAttribute("FireRate") or 0.1
        if not weapon:GetAttribute("AutoFire") then fireRate = fireRate * 1.5 end
        if weapon.Name == "Remington 870" then fireRate = 0.45 end

        local lastShotTime = lastAutoShotByWeapon[weapon.Name] or 0
        if (tick() - lastShotTime) < fireRate then return end
        lastAutoShotByWeapon[weapon.Name] = tick()

        performAutoShot(weapon)
    end)

    API.TryShootAt = function(weapon, targetPart, aimPoint)
        if not (weapon and targetPart and targetPart.Parent) then return false end
        local fireRate = weapon:GetAttribute("FireRate") or 0.1
        if not weapon:GetAttribute("AutoFire") then fireRate = fireRate * 1.5 end
        if weapon.Name == "Remington 870" then fireRate = 0.45 end
        local lastShotTime = lastAutoShotByWeapon[weapon.Name] or 0
        if (tick() - lastShotTime) < fireRate then return false end
        lastAutoShotByWeapon[weapon.Name] = tick()
        return performAutoShot(weapon, targetPart, aimPoint) == true
    end
end

do
    RunService.RenderStepped:Connect(function()
        if Settings.SpinbotSpeed > 0 then
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(Settings.SpinbotSpeed), 0)
            end
        end
    end)

    pcall(function()
        local hook = newcclosure(function() end)
        for _, obj in next, getgc(false) do
            if typeof(obj) == "function" then
                local ok, source = pcall(debug.info, obj, "s")
                if ok and source and source:find("CharacterCollision") then
                    pcall(hookfunction, obj, hook)
                end
            end
        end
    end)

    local noclipConnection = nil

    API.SetNoclipEnabled = function(v)
        Settings.NoclipEnabled = v == true
        if Settings.NoclipEnabled then
            if noclipConnection then return end
            noclipConnection = RunService.Stepped:Connect(function()
                local char = player.Character
                if not char then return end
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
                end
            end)
        elseif noclipConnection then
            noclipConnection:Disconnect()
            noclipConnection = nil
        end
    end

    UserInputService.JumpRequest:Connect(function()
        if Settings.InfiniteJumpEnabled then
            local char = player.Character
            local humanoid = char and char:FindFirstChildOfClass("Humanoid")
            if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
        end
    end)

    API.SetInfiniteJumpEnabled = function(v) Settings.InfiniteJumpEnabled = v == true end

    RunService.Heartbeat:Connect(function()
        local char = player.Character
        local antiJump = char and char:FindFirstChild("AntiJump")
        if antiJump then antiJump.Disabled = Settings.InfiniteStamina end
    end)

    API.SetInfiniteStamina = function(v) Settings.InfiniteStamina = v == true end
end

do
    local InvisibleRealCFrame = nil
    local InvisibleAnimationTrack = nil
    local InvisibleRenderKey = "AuraInvisibleRender"
    local InvisibleOriginalTransparency = {}
    local InvisibleOriginalCanCollide = {}

    local function loadInvisibleAnimation(character)
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid then return nil end
        local animator = humanoid:FindFirstChildOfClass("Animator")
        if not animator then return nil end
        local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
        local animation = Instance.new("Animation")
        animation.AnimationId = isR15 and "rbxassetid://18665825805" or "rbxassetid://215384594"
        local track = animator:LoadAnimation(animation)
        track.Priority = Enum.AnimationPriority.Action4
        track:Play(0, 0.001, 0)
        animation:Destroy()
        task.delay(0, function()
            track.TimePosition = isR15 and 1.95 or 0.4
        end)
        return track
    end

    local function stopInvisible()
        pcall(function() RunService:UnbindFromRenderStep(InvisibleRenderKey) end)
        if InvisibleAnimationTrack then
            InvisibleAnimationTrack:Stop()
            InvisibleAnimationTrack:Destroy()
            InvisibleAnimationTrack = nil
        end
        local character = player.Character
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        if rootPart and InvisibleRealCFrame then
            rootPart.CFrame = InvisibleRealCFrame
            local v = rootPart.AssemblyLinearVelocity
            rootPart.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
        end
        InvisibleRealCFrame = nil

        if character then
            for _, part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") and part ~= rootPart then
                    if InvisibleOriginalTransparency[part] ~= nil then
                        part.Transparency = InvisibleOriginalTransparency[part]
                    end
                    if InvisibleOriginalCanCollide[part] ~= nil then
                        part.CanCollide = InvisibleOriginalCanCollide[part]
                    end
                end
            end
            if rootPart then rootPart.Transparency = 1 end
        end
        table.clear(InvisibleOriginalTransparency)
        table.clear(InvisibleOriginalCanCollide)
    end

    local function startInvisible()
        local character = player.Character
        if not character then return end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local rootPart = character:FindFirstChild("HumanoidRootPart")
        if not humanoid or not rootPart then return end

        InvisibleAnimationTrack = loadInvisibleAnimation(character)
        InvisibleRealCFrame = nil

        table.clear(InvisibleOriginalTransparency)
        table.clear(InvisibleOriginalCanCollide)
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") and part ~= rootPart then
                InvisibleOriginalTransparency[part] = part.Transparency
                InvisibleOriginalCanCollide[part] = part.CanCollide
                part.Transparency = 0.5
                part.CanCollide = false
            end
        end
        rootPart.Transparency = 1

        pcall(function() RunService:UnbindFromRenderStep(InvisibleRenderKey) end)

        RunService:BindToRenderStep(InvisibleRenderKey, Enum.RenderPriority.Camera.Value - 1, function()
            if Settings.InvisibleEnabled and InvisibleRealCFrame and rootPart.Parent then
                rootPart.CFrame = InvisibleRealCFrame
                if InvisibleAnimationTrack then InvisibleAnimationTrack:AdjustWeight(0.001) end
            end
        end)
    end

    RunService.Heartbeat:Connect(function()
        if not Settings.InvisibleEnabled then return end
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        if not humanoid or not rootPart then return end

        local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
        local dropOffset = humanoid.HipHeight + (rootPart.Size.Y / 2) - 1
        InvisibleRealCFrame = rootPart.CFrame
        rootPart.CFrame = (rootPart.CFrame - Vector3.new(0, dropOffset, 0)) * CFrame.Angles(math.rad(isR15 and 180 or 90), 0, 0)
        local v = rootPart.AssemblyLinearVelocity
        rootPart.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
        if InvisibleAnimationTrack then InvisibleAnimationTrack:AdjustWeight(100) end
    end)

    player.CharacterAdded:Connect(function()
        if Settings.InvisibleEnabled then
            task.wait(0.5)
            startInvisible()
        end
    end)

    API.SetInvisibleEnabled = function(v)
        Settings.InvisibleEnabled = v == true
        if Settings.InvisibleEnabled then startInvisible() else stopInvisible() end
    end
end

do
    local AntiInvisibleThreads = {}
    local AntiInvisibleWhitelist = {
        ["http://www.roblox.com/asset/?id=125750702"] = true,
        ["http://www.roblox.com/asset/?id=128777973"] = true,
        ["http://www.roblox.com/asset/?id=128853357"] = true,
        ["http://www.roblox.com/asset/?id=129423030"] = true,
        ["http://www.roblox.com/asset/?id=129423131"] = true,
        ["http://www.roblox.com/asset/?id=129967390"] = true,
        ["http://www.roblox.com/asset/?id=129967478"] = true,
        ["http://www.roblox.com/asset/?id=178130996"] = true,
        ["http://www.roblox.com/asset/?id=180426354"] = true,
        ["http://www.roblox.com/asset/?id=180435571"] = true,
        ["http://www.roblox.com/asset/?id=180435792"] = true,
        ["http://www.roblox.com/asset/?id=180436148"] = true,
        ["http://www.roblox.com/asset/?id=180436334"] = true,
        ["http://www.roblox.com/asset/?id=182393478"] = true,
        ["http://www.roblox.com/asset/?id=182435998"] = true,
        ["http://www.roblox.com/asset/?id=182436842"] = true,
        ["http://www.roblox.com/asset/?id=182436935"] = true,
        ["http://www.roblox.com/asset/?id=182491037"] = true,
        ["http://www.roblox.com/asset/?id=182491065"] = true,
        ["http://www.roblox.com/asset/?id=182491248"] = true,
        ["http://www.roblox.com/asset/?id=182491277"] = true,
        ["http://www.roblox.com/asset/?id=182491368"] = true,
        ["http://www.roblox.com/asset/?id=182491423"] = true,
        ["rbxassetid://279227693"] = true,
        ["rbxassetid://279229192"] = true,
        ["rbxassetid://287112271"] = true,
        ["rbxassetid://388723916"] = true,
        ["rbxassetid://388726667"] = true,
        ["rbxassetid://389472570"] = true,
        ["rbxassetid://405194080"] = true,
        ["rbxassetid://405212265"] = true,
        ["rbxassetid://481088553"] = true,
        ["rbxassetid://481089053"] = true,
        ["rbxassetid://484200742"] = true,
        ["rbxassetid://484926359"] = true,
        ["rbxassetid://83690472549256"] = true,
        ["rbxassetid://107176344504758"] = true,
        ["rbxassetid://111090572475133"] = true,
        ["rbxassetid://113267949064300"] = true,
        ["rbxassetid://131326339350805"] = true,
        ["rbxassetid://18665825805"] = true,
        ["rbxassetid://215384594"] = true,
    }

    pcall(function()
        for _, animation in ipairs(ReplicatedStorage:GetDescendants()) do
            if animation:IsA("Animation") then
                AntiInvisibleWhitelist[animation.AnimationId] = true
            end
        end
    end)

    local function watchAnimationTrack(track)
        local animationId = track.Animation and track.Animation.AnimationId
        if not animationId or AntiInvisibleWhitelist[animationId] then return end
        if AntiInvisibleThreads[track] then task.cancel(AntiInvisibleThreads[track]) end
        AntiInvisibleThreads[track] = task.spawn(function()
            repeat
                track:AdjustWeight(0, 0)
                task.wait()
            until not (track.IsPlaying and Settings.AntiInvisibleEnabled)
            AntiInvisibleThreads[track] = nil
        end)
    end

    local function hookCharacterAnimations(character)
        local humanoid = character:WaitForChild("Humanoid", 5)
        if not humanoid then return end
        local animator = humanoid:WaitForChild("Animator", 5)
        if not animator then return end

        animator.AnimationPlayed:Connect(function(track)
            if Settings.AntiInvisibleEnabled then watchAnimationTrack(track) end
        end)

        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            if Settings.AntiInvisibleEnabled then watchAnimationTrack(track) end
        end
    end

    local function hookPlayerAnimations(plr)
        if plr == player then return end
        if plr.Character then task.spawn(hookCharacterAnimations, plr.Character) end
        plr.CharacterAdded:Connect(function(character)
            task.spawn(hookCharacterAnimations, character)
        end)
    end

    for _, plr in ipairs(Players:GetPlayers()) do hookPlayerAnimations(plr) end
    Players.PlayerAdded:Connect(hookPlayerAnimations)

    API.SetAntiInvisibleEnabled = function(v) Settings.AntiInvisibleEnabled = v == true end
end

do
    local MESH_TAG = "HoshinoKorbloxMesh"
    local headBackup = setmetatable({}, { __mode = "k" })
    local legBackup = setmetatable({}, { __mode = "k" })

    local function restoreHeadless(character)
        local backup = character and headBackup[character]
        if not backup then return end
        headBackup[character] = nil
        local head = backup.head
        if head and head.Parent then
            head.Transparency = backup.transparency
            head.CanCollide = backup.canCollide
        end
        for _, entry in ipairs(backup.decals) do
            if entry.decal.Parent then entry.decal.Transparency = entry.transparency end
        end
    end

    local function applyHeadless(character)
        if headBackup[character] then return end
        local head = character:FindFirstChild("Head")
        if not head then return end
        local backup = { head = head, transparency = head.Transparency, canCollide = head.CanCollide, decals = {} }
        headBackup[character] = backup
        for _, child in ipairs(head:GetChildren()) do
            if child:IsA("Decal") then
                backup.decals[#backup.decals + 1] = { decal = child, transparency = child.Transparency }
                child.Transparency = 1
            end
        end
        head.Transparency = 1
        head.CanCollide = false
    end

    local function restoreKorblox(character)
        local backup = character and legBackup[character]
        if not backup then return end
        legBackup[character] = nil
        if backup.leg then
            local mesh = backup.leg:FindFirstChild(MESH_TAG)
            if mesh then mesh:Destroy() end
        end
        for _, entry in ipairs(backup.meshes) do
            if entry.instance and entry.parent and entry.parent.Parent then
                entry.instance.Parent = entry.parent
            end
        end
    end

    local function applyKorblox(character)
        if legBackup[character] then return end
        local rightLeg = character:FindFirstChild("Right Leg")
        if not rightLeg then return end
        local backup = { leg = rightLeg, meshes = {} }
        legBackup[character] = backup
        for _, child in ipairs(rightLeg:GetChildren()) do
            if child:IsA("SpecialMesh") or child:IsA("CharacterMesh") then
                backup.meshes[#backup.meshes + 1] = { instance = child, parent = rightLeg }
                child.Parent = nil
            end
        end
        local mesh = Instance.new("SpecialMesh")
        mesh.Name = MESH_TAG
        mesh.MeshType = Enum.MeshType.FileMesh
        mesh.MeshId = "rbxassetid://101851696"
        mesh.TextureId = "rbxassetid://101851254"
        mesh.Scale = Vector3.one
        mesh.Parent = rightLeg
    end

    API.SetHeadlessEnabled = function(v)
        Settings.HeadlessEnabled = v == true
        local character = player.Character
        if not character then return end
        if Settings.HeadlessEnabled then applyHeadless(character) else restoreHeadless(character) end
    end

    API.SetKorbloxEnabled = function(v)
        Settings.KorbloxEnabled = v == true
        local character = player.Character
        if not character then return end
        if Settings.KorbloxEnabled then applyKorblox(character) else restoreKorblox(character) end
    end

    player.CharacterAdded:Connect(function(character)
        task.wait(1)
        if player.Character ~= character then return end
        if Settings.HeadlessEnabled then applyHeadless(character) end
        if Settings.KorbloxEnabled then applyKorblox(character) end
    end)

    local antiTaseEnabled = false
    local antiTaseThread = nil

    local function setTaseConnections(disable)
        local remote = API.Remotes.Tased
        if not remote then return end
        local ok, connections = pcall(getconnections, remote.OnClientEvent)
        if not ok then return end
        for _, conn in ipairs(connections) do
            if disable then conn:Disable() else conn:Enable() end
        end
    end

    API.SetAntiTaseEnabled = function(v)
        antiTaseEnabled = v == true
        if antiTaseThread then
            task.cancel(antiTaseThread)
            antiTaseThread = nil
        end
        if antiTaseEnabled then
            antiTaseThread = task.spawn(function()
                while antiTaseEnabled do
                    setTaseConnections(true)
                    task.wait(0.5)
                end
            end)
        else
            setTaseConnections(false)
        end
    end
end

API.WeaponNames = {
    {"M9", "M9 권총"},
    {"Revolver", "리볼버"},
    {"MP5", "MP5 기관단총"},
    {"AK-47", "AK-47 소총"},
    {"M4A1", "M4A1 소총"},
    {"FAL", "FAL 소총"},
    {"Remington 870", "레밍턴 870 산탄총"},
    {"M700", "M700 저격총"},
}

do
    local function isGunName(name)
        for _, e in ipairs(API.WeaponNames) do
            if e[1] == name then return true end
        end
        return false
    end

    local gunSwitchThread = nil
    local cycleAllWeaponList = {}
    local cycleAllConnections = {}

    local function refreshCycleAllList()
        local newList = {}
        local backpack = player:FindFirstChild("Backpack")
        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do
                if tool:IsA("Tool") and isGunName(tool.Name) then table.insert(newList, tool.Name) end
            end
        end
        local char = player.Character
        local equipped = char and char:FindFirstChildOfClass("Tool")
        if equipped and isGunName(equipped.Name) and not table.find(newList, equipped.Name) then
            table.insert(newList, equipped.Name)
        end
        cycleAllWeaponList = newList
    end

    local function hookCycleAllContainers(char)
        for _, c in ipairs(cycleAllConnections) do c:Disconnect() end
        cycleAllConnections = {}

        local function watch(container)
            if not container then return end
            table.insert(cycleAllConnections, container.ChildAdded:Connect(function(child)
                if child:IsA("Tool") then refreshCycleAllList() end
            end))
            table.insert(cycleAllConnections, container.ChildRemoved:Connect(function(child)
                if child:IsA("Tool") then refreshCycleAllList() end
            end))
        end
        watch(player:FindFirstChild("Backpack"))
        watch(char)
        refreshCycleAllList()
    end

    hookCycleAllContainers(player.Character)
    player.CharacterAdded:Connect(function(char)
        task.wait(0.1)
        hookCycleAllContainers(char)
    end)

    local function startGunSwitch()
        if gunSwitchThread then
            pcall(task.cancel, gunSwitchThread)
            gunSwitchThread = nil
        end

        gunSwitchThread = task.spawn(function()
            while Settings.GunSwitchEnabled do
                local char = player.Character
                local humanoid = char and char:FindFirstChildOfClass("Humanoid")
                if not humanoid or humanoid.Health <= 0 then
                    task.wait()
                    continue
                end

                local weaponList = Settings.GunSwitchCycleAll and cycleAllWeaponList or Settings.GunSwitchList
                if #weaponList == 0 then
                    task.wait()
                    continue
                end

                for _, weaponName in ipairs(weaponList) do
                    if not Settings.GunSwitchEnabled then break end
                    local weapon = player.Backpack:FindFirstChild(weaponName)
                    if weapon then pcall(function() humanoid:EquipTool(weapon) end) end
                    task.wait(Settings.GunSwitchDelay)
                end
            end
        end)
    end

    API.ToggleGunSwitch = function(enabled)
        Settings.GunSwitchEnabled = enabled == true
        if Settings.GunSwitchEnabled then
            startGunSwitch()
        else
            if gunSwitchThread then
                pcall(task.cancel, gunSwitchThread)
                gunSwitchThread = nil
            end
            local char = player.Character
            local humanoid = char and char:FindFirstChildOfClass("Humanoid")
            if humanoid then humanoid:UnequipTools() end
        end
    end

    player.CharacterAdded:Connect(function()
        if Settings.GunSwitchEnabled then
            task.wait(0.1)
            startGunSwitch()
        end
    end)

    local ToolPropertiesFolder = nil
    task.spawn(function()
        local sharedModules = ReplicatedStorage:WaitForChild("SharedModules", 10)
        ToolPropertiesFolder = sharedModules and sharedModules:WaitForChild("ToolProperties", 5)
    end)

    local function applyGunMod(tool)
        if not tool or not tool:IsA("Tool") then return end
        if not isGunName(tool.Name) then return end
        if not Settings.GunModEnabled then return end

        tool:SetAttribute("AutoFire", Settings.AutoFire == true)

        if Settings.FastFirerateEnabled then
            local rate = Settings.FireRateValue or 0.01
            tool:SetAttribute("FireRate", rate)

            if ToolPropertiesFolder then
                pcall(function()
                    local moduleScript = ToolPropertiesFolder:FindFirstChild(tool.Name)
                    if moduleScript then
                        local props = require(moduleScript)
                        props.FireRate = rate
                        props.AutoFire = Settings.AutoFire == true
                    end
                end)
            end
        end
    end

    local function forEachTool(fn)
        local char = player.Character
        if char then
            for _, tool in ipairs(char:GetChildren()) do fn(tool) end
        end
        local backpack = player:FindFirstChild("Backpack")
        if backpack then
            for _, tool in ipairs(backpack:GetChildren()) do fn(tool) end
        end
    end

    local function hookContainer(container, fn, delay)
        if not container then return end
        container.ChildAdded:Connect(function(child)
            task.wait(delay)
            fn(child)
        end)
    end

    local function applyGunModToAllTools() forEachTool(applyGunMod) end

    hookContainer(player:FindFirstChild("Backpack"), applyGunMod, 0.05)
    hookContainer(player.Character, applyGunMod, 0.05)
    player.CharacterAdded:Connect(function(char)
        hookContainer(char, applyGunMod, 0.05)
        task.wait(0.3)
        applyGunModToAllTools()
    end)

    API.SetGunModEnabled = function(v)
        Settings.GunModEnabled = v == true
        applyGunModToAllTools()
    end
    API.SetGunModAutoFire = function(v)
        Settings.AutoFire = v == true
        applyGunModToAllTools()
    end
    API.SetGunModFastFirerate = function(v)
        Settings.FastFirerateEnabled = v == true
        applyGunModToAllTools()
    end
    API.SetGunModFireRate = function(v)
        Settings.FireRateValue = v
        if Settings.FastFirerateEnabled then applyGunModToAllTools() end
    end

    local autoReloadInProgress = {}

    local function performAutoReload(weapon)
        local reloadRemote = API.Remotes.Reload
        if not weapon or not reloadRemote then return end
        if autoReloadInProgress[weapon] then return end
        if (weapon:GetAttribute("Local_ReloadSession") or 0) ~= 0 then return end

        local behavior = weapon:GetAttribute("Behavior")
        local storedAmmo = weapon:GetAttribute("StoredAmmo")
        if behavior == "Sniper" and storedAmmo and storedAmmo <= 0 then return end

        autoReloadInProgress[weapon] = true

        local reloadTime = weapon:GetAttribute("ReloadTime") or 1
        local session = tick()
        weapon:SetAttribute("Local_ReloadSession", session)

        task.spawn(function() reloadRemote:InvokeServer() end)

        task.delay(reloadTime, function()
            if weapon:GetAttribute("Local_ReloadSession") == session then
                if behavior == "Sniper" then
                    local currentAmmo = weapon:GetAttribute("Local_CurrentAmmo") or 0
                    local maxAmmo = weapon:GetAttribute("MaxAmmo") or 1
                    if currentAmmo < maxAmmo then
                        weapon:SetAttribute("Local_CurrentAmmo", 1)
                        API.updateAmmoLabel(weapon, 1)
                    end
                else
                    local maxAmmo = weapon:GetAttribute("MaxAmmo") or 0
                    weapon:SetAttribute("Local_CurrentAmmo", maxAmmo)
                    API.updateAmmoLabel(weapon, maxAmmo)
                end
                weapon:SetAttribute("Local_ReloadSession", 0)
            end
            autoReloadInProgress[weapon] = nil
        end)
    end

    RunService.Heartbeat:Connect(function()
        if not Settings.AutoReloadEnabled then return end
        local weapon = API.getEquippedWeapon()
        if not weapon or not isGunName(weapon.Name) then return end
        local currentAmmo = weapon:GetAttribute("Local_CurrentAmmo") or 0
        local reloadSession = weapon:GetAttribute("Local_ReloadSession") or 0
        if currentAmmo > 0 or reloadSession ~= 0 then return end
        performAutoReload(weapon)
    end)

    API.SetAutoReloadEnabled = function(v) Settings.AutoReloadEnabled = v == true end
    API.ReloadWeapon = performAutoReload

    local SkinSettings = {
        Enabled = false,
        Color = Color3.fromRGB(255, 255, 255),
        Transparency = 0,
        Material = Enum.Material.SmoothPlastic,
        TextureEnabled = false,
        TextureId = "",
    }

    local originalPartProps = {}
    local excludedPartNames = {"Handle", "Muzzle"}

    local materialMap = {
        ForceField = Enum.Material.ForceField,
        SmoothPlastic = Enum.Material.SmoothPlastic,
        DiamondPlate = Enum.Material.DiamondPlate,
        Metal = Enum.Material.Metal,
        Marble = Enum.Material.Marble,
        Neon = Enum.Material.Neon,
    }

    local TextureMap = {
        Matrix = "rbxassetid://108962544192848",
        BlueVoid = "rbxassetid://127882926538331",
        ClassicBlueWhite = "rbxassetid://80810460581216",
        GreenBlack = "rbxassetid://124882447520456",
        White = "rbxassetid://121082905685777",
        BlueSkyWhiteGuns = "rbxassetid://84745365197133",
        Water = "rbxassetid://119639132290940",
        Aurora = "rbxassetid://124100490232201",
        EpicWhite = "rbxassetid://100880863815885",
        PinkWhite = "rbxassetid://95856803518597",
        BlueStars = "rbxassetid://118405531972534",
    }

    local function storeOriginalProps(tool)
        for _, part in ipairs(tool:GetDescendants()) do
            if part:IsA("BasePart") and not table.find(excludedPartNames, part.Name) and not originalPartProps[part] then
                originalPartProps[part] = {
                    Color = part.Color,
                    Material = part.Material,
                    Transparency = part.Transparency,
                    TextureID = part:IsA("MeshPart") and part.TextureID or nil,
                }
            end
        end
    end

    local function applyWeaponSkin(tool)
        if not tool or not tool:IsA("Tool") then return end
        if not isGunName(tool.Name) then return end

        storeOriginalProps(tool)

        for _, part in ipairs(tool:GetDescendants()) do
            if part:IsA("BasePart") and not table.find(excludedPartNames, part.Name) then
                local orig = originalPartProps[part]
                if SkinSettings.Enabled then
                    part.Color = SkinSettings.Color
                    part.Material = SkinSettings.Material
                    part.Transparency = SkinSettings.Transparency
                elseif orig then
                    part.Color = orig.Color
                    part.Material = orig.Material
                    part.Transparency = orig.Transparency
                end

                if part:IsA("MeshPart") then
                    if SkinSettings.TextureEnabled and SkinSettings.TextureId ~= "" then
                        part.TextureID = SkinSettings.TextureId
                    elseif orig and orig.TextureID then
                        part.TextureID = orig.TextureID
                    end
                end
            end
        end
    end

    local function applyWeaponSkinToAllTools() forEachTool(applyWeaponSkin) end

    hookContainer(player:FindFirstChild("Backpack"), applyWeaponSkin, 0.05)
    hookContainer(player.Character, applyWeaponSkin, 0.05)
    player.CharacterAdded:Connect(function(char)
        hookContainer(char, applyWeaponSkin, 0.05)
        task.wait(0.3)
        applyWeaponSkinToAllTools()
    end)

    API.SetWeaponColorEnabled = function(v)
        SkinSettings.Enabled = v == true
        applyWeaponSkinToAllTools()
    end
    API.SetWeaponColorRGB = function(v)
        SkinSettings.Color = v
        if SkinSettings.Enabled then applyWeaponSkinToAllTools() end
    end
    API.SetWeaponTransparency = function(v)
        SkinSettings.Transparency = v
        if SkinSettings.Enabled then applyWeaponSkinToAllTools() end
    end
    API.SetWeaponMaterial = function(v)
        SkinSettings.Material = materialMap[v] or Enum.Material.SmoothPlastic
        if SkinSettings.Enabled then applyWeaponSkinToAllTools() end
    end
    API.SetWeaponTextureEnabled = function(v)
        SkinSettings.TextureEnabled = v == true
        applyWeaponSkinToAllTools()
    end
    API.SetWeaponTexture = function(v)
        SkinSettings.TextureId = TextureMap[v] or ""
        if SkinSettings.TextureEnabled then applyWeaponSkinToAllTools() end
    end

    local SoundPacks = {
        SilencedShot = 9341262362,
        BubbleShot = 109244508089412,
        LaserShot = 109075387966089,
        DartGun = 5924183835,
        EnergyShot = 113363294416214,
        Neverlose = 82938206376993,
    }
    local CurrentSoundPack = nil

    local function applySoundPackToTool(tool)
        if not tool or not tool:IsA("Tool") then return end
        if not isGunName(tool.Name) then return end
        local handle = tool:FindFirstChild("Handle")
        local shootSound = handle and handle:FindFirstChild("ShootSound")
        local id = CurrentSoundPack and SoundPacks[CurrentSoundPack]
        if shootSound and id then shootSound.SoundId = "rbxassetid://" .. id end
    end

    local function applySoundPackToAllTools() forEachTool(applySoundPackToTool) end

    local function soundHook(child)
        if child:IsA("Tool") then applySoundPackToTool(child) end
    end
    hookContainer(player:FindFirstChild("Backpack"), soundHook, 0)
    hookContainer(player.Character, soundHook, 0)
    player.CharacterAdded:Connect(function(char)
        hookContainer(char, soundHook, 0)
        task.wait(0.5)
        applySoundPackToAllTools()
    end)

    API.SetWeaponSoundPack = function(v)
        if v == "None" or not v then CurrentSoundPack = nil else CurrentSoundPack = v end
        applySoundPackToAllTools()
    end

    local CustomBulletColorEnabled = false
    local CustomBulletColor = Color3.fromRGB(255, 255, 0)

    local BulletRainbow = false
    local RAINBOW_HZ = 0.5

    API.SetCustomBulletColorEnabled = function(v) CustomBulletColorEnabled = v == true end
    API.SetBulletColorRGB = function(c) CustomBulletColor = c end
    API.SetBulletRainbow = function(v) BulletRainbow = v == true end

    -- nil when no override is active; rainbow wins over the picked color and needs no other toggle
    local function bulletOverride()
        if BulletRainbow then return Color3.fromHSV((os.clock() * RAINBOW_HZ) % 1, 1, 1) end
        if CustomBulletColorEnabled then return CustomBulletColor end
        return nil
    end

    local TaserFadeTween = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    local SniperFadeTween = TweenInfo.new(2.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

    task.spawn(function()
        local sharedModules = ReplicatedStorage:WaitForChild("SharedModules", 10)
        local tracersModule = sharedModules and sharedModules:WaitForChild("GunTracers", 5)
        if not tracersModule then return end
        local ok, GunTracers = pcall(require, tracersModule)
        if not ok then return end

        local function makeRay(p1, p2, thickness)
            local dist = (p1 - p2).Magnitude
            local part = Instance.new("Part")
            part.Name = "RayPart"
            part.Material = Enum.Material.Neon
            part.Anchored = true
            part.Transparency = 0.5
            part.formFactor = Enum.FormFactor.Custom
            part.Size = Vector3.new(thickness, thickness, dist)
            part.CFrame = CFrame.new((p1 + p2) / 2, p2)
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            return part
        end

        function GunTracers.createTaser(p8, p9)
            local part = makeRay(p8, p9, 0.2)
            local override = bulletOverride()
            if override then
                part.Color = override
            else
                part.BrickColor = BrickColor.new("Cyan")
            end
            Debris:AddItem(part, 2)

            local light = Instance.new("SurfaceLight", part)
            light.Color = override or Color3.fromRGB(0, 234, 255)
            light.Range = 7
            light.Face = Enum.NormalId.Bottom
            light.Brightness = 5
            light.Angle = 180

            TweenService:Create(part, TaserFadeTween, { Transparency = 1 }):Play()
            TweenService:Create(light, TaserFadeTween, { Brightness = 0 }):Play()
            part.Parent = workspace.CurrentCamera
        end

        function GunTracers.createSniper(p16, p17)
            local part = makeRay(p16, p17, 0.17)
            local override = bulletOverride()
            if override then
                part.Color = override
            else
                part.BrickColor = BrickColor.new("Medium stone grey")
            end
            Debris:AddItem(part, 4)
            TweenService:Create(part, SniperFadeTween, { Transparency = 1 }):Play()
            part.Parent = workspace.CurrentCamera
        end

        function GunTracers.createBullet(p21, p22)
            local part = makeRay(p21, p22, 0.1)
            local override = bulletOverride()
            if override then
                part.Color = override
            else
                part.BrickColor = BrickColor.Yellow()
            end
            Debris:AddItem(part, 0.05)
            part.Parent = workspace.CurrentCamera
        end
    end)
end

do
    local hitboxModified = {}

    local function resetHitbox(hrp)
        if not hrp or not hrp.Parent then return end
        hrp.Size = Vector3.new(2, 2, 1)
        hrp.Transparency = 1
        hrp.CanCollide = false
        hrp.Material = Enum.Material.Plastic
        hrp.Shape = Enum.PartType.Block
    end

    local function applyHitbox(plr)
        if plr == player then return end
        local char = plr.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        local humanoid = char:FindFirstChildOfClass("Humanoid")
        local isSeated = humanoid and (humanoid.Sit or humanoid.SeatPart ~= nil)

        if isSeated or (Settings.HitboxTeamCheck and player.Team and plr.Team == player.Team) then
            if hitboxModified[hrp] then
                resetHitbox(hrp)
                hitboxModified[hrp] = nil
            end
            return
        end

        local size = Settings.HitboxSize
        hrp.Size = Vector3.new(size, size, size)
        hrp.Transparency = Settings.HitboxTransparency
        hrp.CanCollide = false
        hrp.Material = Enum.Material.ForceField
        hrp.Shape = (Settings.HitboxShape == "Ball") and Enum.PartType.Ball or Enum.PartType.Block

        hitboxModified[hrp] = true
    end

    RunService.Heartbeat:Connect(function()
        if not Settings.HitboxExpanderEnabled then
            for hrp in pairs(hitboxModified) do resetHitbox(hrp) end
            table.clear(hitboxModified)
            return
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character then applyHitbox(plr) end
        end
    end)

    Players.PlayerRemoving:Connect(function(plr)
        local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if hrp then hitboxModified[hrp] = nil end
    end)

    local PICKUP = {
        GiverName = "TouchGiver",
        ToolAttribute = "ToolName",
        RemoteNames = { "ItemHandler" },
        Order = { "Prompt", "Remote", "WalkOn" },
        ReadyTimeout = 10,
        RespawnSettle = 0.5,
        FindRetries = 4,
        FindRetryDelay = 0.5,
        StrategyWait = 1.5,
        HoldSeconds = 1,
        Passes = 2,
        Provenance = {
            GiverName = "verified: taken from the original getWeapon in this file",
            ToolAttribute = "verified: taken from the original getWeapon in this file",
            RemoteNames = "UNVERIFIED: recalled from older Prison Life builds, not from this file; if absent the strategy is skipped",
            Timings = "UNCALIBRATED: first guesses, tune on the live build",
        },
    }

    local gettingWeapon = false
    local cachedRemote = nil
    local remoteSearched = false

    local function weaponLabel(toolName)
        for _, e in ipairs(API.WeaponNames) do
            if e[1] == toolName then return e[2] end
        end
        return toolName
    end

    local function hasTool(toolName)
        local backpack = player:FindFirstChild("Backpack")
        if backpack and backpack:FindFirstChild(toolName) then return true end
        local char = player.Character
        return char ~= nil and char:FindFirstChild(toolName) ~= nil
    end

    local function waitForTool(toolName, seconds)
        local deadline = os.clock() + seconds
        repeat
            if hasTool(toolName) then return true end
            task.wait(0.05)
        until os.clock() >= deadline
        return hasTool(toolName)
    end

    local function hasForceField(char)
        return char:FindFirstChildOfClass("ForceField") ~= nil or char:FindFirstChild("ForceField") ~= nil
    end

    local function waitReady(timeout)
        local deadline = os.clock() + timeout
        while os.clock() < deadline do
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if root and hum and hum.Health > 0 and not hasForceField(char) then
                return char, root
            end
            task.wait(0.1)
        end
        return nil
    end

    local function findGiver(toolName)
        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst.Name == PICKUP.GiverName and inst:GetAttribute(PICKUP.ToolAttribute) == toolName then
                local part = inst:IsA("BasePart") and inst or inst:FindFirstChildWhichIsA("BasePart", true)
                if part then return inst, part end
            end
        end
        return nil
    end

    local function awaitGiver(toolName)
        for _ = 1, PICKUP.FindRetries do
            local holder, part = findGiver(toolName)
            if holder then return holder, part end
            task.wait(PICKUP.FindRetryDelay)
        end
        return nil
    end

    local function findPickupRemote()
        if remoteSearched then return cachedRemote end
        remoteSearched = true
        for _, name in ipairs(PICKUP.RemoteNames) do
            for _, container in ipairs({ workspace, ReplicatedStorage }) do
                local r = container:FindFirstChild(name, true)
                if r and (r:IsA("RemoteFunction") or r:IsA("RemoteEvent")) then
                    cachedRemote = r
                    return r
                end
            end
        end
        return nil
    end

    local function holdOn(root, part)
        local active = { on = true }
        task.spawn(function()
            while active.on and root.Parent and part.Parent do
                root.CFrame = part.CFrame
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                RunService.Heartbeat:Wait()
            end
        end)
        return active
    end

    local function collectParts(holder, part)
        local parts = { part }
        for _, d in ipairs(holder:GetDescendants()) do
            if d:IsA("BasePart") and d ~= part then parts[#parts + 1] = d end
        end
        return parts
    end

    local strategies = {}

    strategies.Prompt = function(toolName, holder, part, root)
        if not (fireproximityprompt or fireclickdetector) then return false end
        local triggers = {}
        for _, d in ipairs(holder:GetDescendants()) do
            if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then triggers[#triggers + 1] = d end
        end
        if #triggers == 0 then return false end
        local hold = holdOn(root, part)
        task.wait(0.15)
        for _, d in ipairs(triggers) do
            if d:IsA("ProximityPrompt") and fireproximityprompt then
                pcall(fireproximityprompt, d)
            elseif d:IsA("ClickDetector") and fireclickdetector then
                pcall(fireclickdetector, d)
            end
        end
        local got = waitForTool(toolName, PICKUP.StrategyWait)
        hold.on = false
        return got
    end

    strategies.Remote = function(toolName, holder, part)
        local remote = findPickupRemote()
        if not remote then return false end
        for _, arg in ipairs({ part, holder }) do
            task.spawn(function()
                if remote:IsA("RemoteFunction") then
                    pcall(remote.InvokeServer, remote, arg)
                else
                    pcall(remote.FireServer, remote, arg)
                end
            end)
            if waitForTool(toolName, PICKUP.StrategyWait) then return true end
        end
        return false
    end

    strategies.WalkOn = function(toolName, holder, part, root)
        local hold = holdOn(root, part)
        task.wait(0.2)
        if firetouchinterest then
            local parts = collectParts(holder, part)
            for _, p in ipairs(parts) do pcall(firetouchinterest, root, p, 0) end
            task.wait(0.15)
            for _, p in ipairs(parts) do pcall(firetouchinterest, root, p, 1) end
        end
        local got = waitForTool(toolName, PICKUP.HoldSeconds + PICKUP.StrategyWait)
        hold.on = false
        return got
    end

    -- Giver path taken from the user's remote paste:
    --   workspace.Prison_ITEMS.giver.<Weapon>.<Mesh>  ->  ReplicatedStorage.Remotes.InteractWithItem:InvokeServer(<Mesh>)
    local GIVER = {
        Path = { "Prison_ITEMS", "giver" },
        RemoteFolder = "Remotes",
        RemoteName = "InteractWithItem",
        -- A weapon missing from this table is UNSET (not 0, not a guess): its mesh is discovered at runtime.
        MeshNames = {
            ["MP5"] = "Meshes/MP5 (2)",
            ["M4A1"] = "Mesh",
        },
        SnapWait = 1.5,
        SnapPadSeconds = 0.05,
        SnapMinSeconds = 0.1,
        SnapMaxSeconds = 0.4,
        Provenance = {
            Path = "user paste: Prison_ITEMS > giver > <Weapon> > <Mesh>",
            Remote = "user paste: ReplicatedStorage.Remotes.InteractWithItem (RemoteFunction, InvokeServer)",
            MeshNames = "user paste for MP5 and M4A1 only; every other weapon is discovered at runtime (UNVERIFIED)",
            Timings = "UNCALIBRATED: first guesses, tune on the live build",
            ServerDistanceCheck = "UNKNOWN: the grab always goes through the snap teleport now, because you reported it only works up close",
        },
    }

    local lastGiverReply = nil
    local legacyMoved = false

    local function giverFolder()
        local node = workspace
        for _, name in ipairs(GIVER.Path) do
            node = node and node:FindFirstChild(name)
        end
        return node
    end

    local function findByName(parent, name)
        local exact = parent:FindFirstChild(name)
        if exact then return exact end
        if name:find("/", 1, true) then
            local node = parent
            for segment in name:gmatch("[^/]+") do
                node = node and node:FindFirstChild(segment)
            end
            return node
        end
        return nil
    end

    local function positionPartOf(inst)
        if inst:IsA("BasePart") then return inst end
        return inst:FindFirstAncestorWhichIsA("BasePart") or inst:FindFirstChildWhichIsA("BasePart", true)
    end

    -- Returns argInstance, positionPart, source ("known" or "discovered"), or nil, reason.
    local function resolveGiverTarget(toolName)
        local folder = giverFolder()
        if not folder then return nil, "giver folder missing" end
        local holder = folder:FindFirstChild(toolName)
        if not holder then return nil, "no giver for " .. toolName end

        local known = GIVER.MeshNames[toolName]
        if known then
            local inst = findByName(holder, known)
            if inst then return inst, positionPartOf(inst), "known" end
        end
        if holder:IsA("BasePart") then return holder, holder, "discovered" end
        for _, d in ipairs(holder:GetDescendants()) do
            if d:IsA("BasePart") then return d, d, "discovered" end
        end
        return nil, "no part under giver " .. toolName
    end

    local function giverRemote()
        local cached = API.Remotes.InteractWithItem
        if cached and cached.Parent then return cached end
        local folder = ReplicatedStorage:FindFirstChild(GIVER.RemoteFolder)
        local found = folder and folder:FindFirstChild(GIVER.RemoteName)
        if found and found:IsA("RemoteFunction") then
            API.Remotes.InteractWithItem = found
            return found
        end
        return nil
    end

    local function invokeGiver(remote, arg)
        task.spawn(function()
            local ok, reply = pcall(remote.InvokeServer, remote, arg)
            if ok then
                lastGiverReply = tostring(reply)
            else
                lastGiverReply = "error: " .. tostring(reply)
            end
        end)
    end

    local function setLocalHidden(char, hidden)
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then d.LocalTransparencyModifier = hidden and 1 or 0 end
        end
    end

    -- Moves the root below the giver for a fraction of a second, camera frozen and character hidden locally,
    -- invokes the remote, then puts the root back with its old velocity.
    local function grabSnap(toolName, remote, arg, posPart, char, root)
        local cam = workspace.CurrentCamera
        local homeCF = root.CFrame
        local homeVelocity = root.AssemblyLinearVelocity
        local prevCameraType, prevCameraCF = cam.CameraType, cam.CFrame
        local target = CFrame.new(posPart.Position - Vector3.new(0, Settings.GrabDepth, 0))
        local holding = true
        local got = false

        cam.CameraType = Enum.CameraType.Scriptable
        cam.CFrame = prevCameraCF
        setLocalHidden(char, true)

        local hold = RunService.Heartbeat:Connect(function()
            if holding and root.Parent then
                root.CFrame = target
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end)
        root.CFrame = target

        local ok, err = pcall(function()
            local settle = math.clamp(player:GetNetworkPing() * 2 + GIVER.SnapPadSeconds, GIVER.SnapMinSeconds, GIVER.SnapMaxSeconds)
            task.wait(settle)
            if player.Character ~= char or not root.Parent then return end
            invokeGiver(remote, arg)
            got = waitForTool(toolName, GIVER.SnapWait)
        end)

        holding = false
        hold:Disconnect()
        if player.Character == char and root.Parent then
            root.CFrame = homeCF
            root.AssemblyLinearVelocity = homeVelocity
            root.AssemblyAngularVelocity = Vector3.zero
            setLocalHidden(char, false)
        end
        cam.CameraType = prevCameraType

        if not ok then lastGiverReply = "snap error: " .. tostring(err) end
        return got
    end

    -- Returns "ok", detail | "failed", detail | "unavailable", detail.
    -- "unavailable" means the Prison_ITEMS giver layout is not present, so the old path may still apply.
    local function grabFromGiver(toolName, char, root)
        local remote = giverRemote()
        if not remote then return "unavailable", "remote missing" end
        local arg, posPart, source = resolveGiverTarget(toolName)
        if not arg then return "unavailable", tostring(posPart) end

        local tag = arg.Name .. (source == "discovered" and " (mesh name guessed)" or "")
        lastGiverReply = nil
        if not posPart then return "failed", "no position part for snap [" .. tag .. "]" end

        if grabSnap(toolName, remote, arg, posPart, char, root) then return "ok", "snap, " .. tag end
        return "failed", "snap failed, server reply: " .. tostring(lastGiverReply) .. " [" .. tag .. "]"
    end

    local function acquire(toolName)
        local label = weaponLabel(toolName)
        if hasTool(toolName) then return true end

        local char, root = waitReady(PICKUP.ReadyTimeout)
        if not char then
            notify("무기 획득", label .. ": 캐릭터가 준비되지 않았습니다 (무적 상태이거나 사망).", "Error")
            return false
        end
        if hasTool(toolName) then return true end

        local status, detail = grabFromGiver(toolName, char, root)
        if status == "ok" then
            notify("무기 획득", label .. " 획득 성공 (" .. detail .. ")", "Success")
            return true
        elseif status == "failed" then
            notify("무기 획득", label .. ": " .. detail, "Error")
            return false
        end
        legacyMoved = true

        local holder, part = awaitGiver(toolName)
        if not holder then
            notify("무기 획득", label .. ": 획득 지점을 찾지 못했습니다 (아직 로드되지 않았을 수 있음).", "Error")
            return false
        end

        for _, name in ipairs(PICKUP.Order) do
            local run = strategies[name]
            if run then
                local ok, got = pcall(run, toolName, holder, part, root)
                if ok and got then
                    notify("무기 획득", label .. " 획득 성공 (" .. name .. ")", "Success")
                    return true
                end
            end
            char = player.Character
            root = char and char:FindFirstChild("HumanoidRootPart")
            if not root or not part.Parent then break end
        end

        notify("무기 획득", label .. " 획득에 실패했습니다.", "Error")
        return false
    end

    API.GetWeapons = function(settleDelay)
        if gettingWeapon then return end

        local wanted = {}
        for _, n in ipairs(Settings.GetWeaponsList) do wanted[#wanted + 1] = n end
        if #wanted == 0 then
            notify("무기 획득", "획득할 무기를 하나 이상 선택하세요.", "Error")
            return
        end

        gettingWeapon = true
        task.spawn(function()
            local ok, err = pcall(function()
                local char, root = waitReady(PICKUP.ReadyTimeout)
                if not char then
                    notify("무기 획득", "캐릭터가 준비되지 않았습니다 (무적 상태이거나 사망).", "Error")
                    return
                end
                if settleDelay and settleDelay > 0 then
                    task.wait(settleDelay)
                    if player.Character ~= char or not char.Parent then return end
                end

                local origin = root.CFrame
                legacyMoved = false
                for _ = 1, PICKUP.Passes do
                    local missing = {}
                    for _, toolName in ipairs(wanted) do
                        if not hasTool(toolName) and not acquire(toolName) then
                            missing[#missing + 1] = toolName
                        end
                    end
                    if #missing == 0 then break end
                    wanted = missing
                end

                local c = player.Character
                local r = c and c:FindFirstChild("HumanoidRootPart")
                if r and legacyMoved then
                    c:PivotTo(origin)
                    r.AssemblyLinearVelocity = Vector3.zero
                    r.AssemblyAngularVelocity = Vector3.zero
                end
            end)
            gettingWeapon = false
            if not ok then notify("무기 획득", "오류: " .. tostring(err), "Error") end
        end)
    end

    API.IsAcquiringWeapon = function() return gettingWeapon end

    API.AcquireWeapon = function(toolName)
        if gettingWeapon then return false end
        gettingWeapon = true
        local ok, result = pcall(acquire, toolName)
        gettingWeapon = false
        if not ok then
            notify("무기 획득", weaponLabel(toolName) .. ": 오류 - " .. tostring(result), "Error")
            return false
        end
        return result
    end

    player.CharacterAdded:Connect(function(character)
        if not Settings.AutoGetWeapons then return end
        task.spawn(function()
            character:WaitForChild("HumanoidRootPart", 10)
            if player.Character == character then API.GetWeapons(PICKUP.RespawnSettle) end
        end)
    end)
end

do
    local carContainer = workspace:WaitForChild("CarContainer", 10)
    local listcars = {}
    local carNameLookup = {}
    local currentCar = nil
    local seatConnection = nil

    local function refreshCarList()
        listcars = {}
        carNameLookup = {}
        if not carContainer then return end
        for _, car in ipairs(carContainer:GetChildren()) do
            local seat = car:FindFirstChild("VehicleSeat", true)
            if seat and car:FindFirstChild("Wheels") and not seat.Occupant then
                table.insert(listcars, car.Name)
                carNameLookup[car.Name] = car
            end
        end
    end

    local function getCarFromSeat(seat)
        if not carContainer then return nil end
        local model = seat
        local iterations = 0
        while model and model.Parent and model.Parent ~= carContainer do
            model = model.Parent
            iterations += 1
            if iterations > 20 then return nil end
        end
        if model and model.Parent == carContainer then return model end
        return nil
    end

    local function hookCharacterSeat(char)
        task.spawn(function()
            local humanoid = char:WaitForChild("Humanoid", 5)
            if not humanoid or not char.Parent then return end
            if seatConnection then
                seatConnection:Disconnect()
                seatConnection = nil
            end
            currentCar = nil
            seatConnection = humanoid.Seated:Connect(function(_, seatPart)
                if seatPart and seatPart:IsA("VehicleSeat") then
                    currentCar = getCarFromSeat(seatPart)
                else
                    currentCar = nil
                end
            end)
        end)
    end

    if player.Character then hookCharacterSeat(player.Character) end
    player.CharacterAdded:Connect(hookCharacterSeat)

    local function flipCarVertical()
        local car = currentCar
        if not car then return end
        local main = car:FindFirstChild("Body") and car.Body:FindFirstChild("Main")
        if not main then return end
        car.PrimaryPart = main
        local curCF = main.CFrame
        local x, y, z = curCF:ToEulerAnglesYXZ()
        car:PivotTo(CFrame.new(curCF.Position) * CFrame.Angles(x + math.pi, y, z))
    end

    local function teleportCarToMe(carName)
        local car = carNameLookup[carName]
        if not car or not car:IsA("Model") then return false end

        local character = player.Character
        local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
        if not humanoidRootPart then return false end

        local body = car:FindFirstChild("Body")
        local main = body and body:FindFirstChild("Main")
        if not main then return false end

        local vehicleSeat = car:FindFirstChild("VehicleSeat", true)
        if not vehicleSeat then return false end

        local targetPos = humanoidRootPart.Position + Vector3.new(0, 3, 0)
        local curCF = main.CFrame
        local x, y, z = curCF:ToEulerAnglesYXZ()
        local targetCFrame = CFrame.new(targetPos) * CFrame.Angles(x, y, z)

        local partData = {}
        for _, v in ipairs(car:GetDescendants()) do
            if v:IsA("BasePart") then
                table.insert(partData, { part = v, wasAnchored = v.Anchored, wasCanCollide = v.CanCollide })
                v.Anchored = true
                v.CanCollide = false
            end
        end

        car.PrimaryPart = main

        local characterParts = {}
        for _, v in ipairs(character:GetDescendants()) do
            if v:IsA("BasePart") then
                table.insert(characterParts, { part = v, wasCanCollide = v.CanCollide })
                v.CanCollide = false
            end
        end

        local success = false
        for attempt = 1, 20 do
            pcall(function() car:PivotTo(targetCFrame) end)
            task.wait()
            if (main.Position - targetPos).Magnitude < 5 then
                success = true
                break
            end
            if attempt % 5 == 0 then
                targetCFrame = CFrame.new(targetPos + Vector3.new(math.random(-2, 2), 0, math.random(-2, 2))) * CFrame.Angles(x, y, z)
            end
        end

        task.spawn(function()
            for _ = 1, 20 do
                if not character or not character:FindFirstChild("HumanoidRootPart") then break end
                pcall(function() character:PivotTo(vehicleSeat.CFrame + Vector3.new(0, 1, 0)) end)
                task.wait()
                local hrp = character:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - vehicleSeat.Position).Magnitude < 3 then break end
            end
        end)

        task.wait(0.2)

        local restoreConnection
        restoreConnection = RunService.RenderStepped:Connect(function()
            restoreConnection:Disconnect()
            for _, data in ipairs(characterParts) do
                if data.part and data.part.Parent then data.part.CanCollide = data.wasCanCollide end
            end
            for _, data in ipairs(partData) do
                if data.part and data.part.Parent then
                    data.part.Anchored = data.wasAnchored
                    data.part.CanCollide = data.wasCanCollide
                end
            end
        end)

        return success
    end

    API.FlipVehicle = flipCarVertical
    API.RefreshCarList = function()
        refreshCarList()
        return listcars
    end
    API.BringCar = function(carName)
        if carName then task.spawn(teleportCarToMe, carName) end
    end
    API.TeleportToCar = function(carName)
        local car = carNameLookup[carName]
        if car then
            local seat = car:FindFirstChild("VehicleSeat", true)
            if seat and player.Character then player.Character:MoveTo(seat.Position) end
        end
    end

    task.spawn(function()
        local MOVE_STEP = 1
        local TOL = 0.1
        local baseY, targetY, lastSlider = nil, nil, nil

        local function removeCarPart()
            local p = workspace:FindFirstChild("CarPart")
            if p then p:Destroy() end
        end

        while true do
            task.wait()
            if not Settings.VehicleFlyEnabled then
                baseY, targetY, lastSlider = nil, nil, nil
                removeCarPart()
                continue
            end

            local car = currentCar
            if not car then
                removeCarPart()
                baseY, targetY, lastSlider = nil, nil, nil
                continue
            end

            local main = car:FindFirstChild("Body") and car.Body:FindFirstChild("Main")
            if not main then continue end
            car.PrimaryPart = main
            local curCF = main.CFrame
            local curPos = curCF.Position
            local sliderVal = Settings.VehicleFlyHeight

            if not workspace:FindFirstChild("CarPart") then
                local p = Instance.new("Part")
                p.Size = Vector3.new(100, 1, 100)
                p.Name = "CarPart"
                p.Anchored = true
                p.CanCollide = true
                p.Material = Enum.Material.SmoothPlastic
                p.Color = Color3.fromRGB(100, 100, 100)
                p.Transparency = 1
                p.Parent = workspace
            end

            if not baseY then
                baseY = curPos.Y
                targetY = baseY + sliderVal
                lastSlider = sliderVal
            elseif sliderVal ~= lastSlider then
                targetY = baseY + sliderVal
                lastSlider = sliderVal
            end

            if curPos.Y < targetY - TOL then
                local x, y, z = curCF:ToEulerAnglesYXZ()
                car:PivotTo(CFrame.new(Vector3.new(curPos.X, math.min(curPos.Y + MOVE_STEP, targetY), curPos.Z)) * CFrame.Angles(x, y, z))
            elseif curPos.Y > targetY + TOL then
                local x, y, z = curCF:ToEulerAnglesYXZ()
                car:PivotTo(CFrame.new(Vector3.new(curPos.X, math.max(curPos.Y - MOVE_STEP, targetY), curPos.Z)) * CFrame.Angles(x, y, z))
            end
        end
    end)

    RunService.Heartbeat:Connect(function()
        pcall(function()
            local carPart = workspace:FindFirstChild("CarPart")
            if not carPart then return end
            local car = currentCar
            if not car or not car:FindFirstChild("Wheels") then return end
            local wheel = car.Wheels:FindFirstChildWhichIsA("BasePart")
            if not wheel then return end
            carPart.Position = Vector3.new(wheel.Position.X, wheel.Position.Y - 1.3, wheel.Position.Z)
        end)
    end)

    local VehicleTorqueDefault = 5
    local VehicleTurnSpeedDefault = 5
    local vehicleSpeedApplied = false

    RunService.RenderStepped:Connect(function()
        local car = currentCar
        if not car then return end
        local rwd = car:FindFirstChild("RWD")
        local lw = car:FindFirstChild("LW") and car.LW:FindFirstChild("VS")
        local rw = car:FindFirstChild("RW") and car.RW:FindFirstChild("VS")
        local vehicleseat = car:FindFirstChild("Body") and car.Body:FindFirstChild("VehicleSeat")
        if not (rwd and lw and rw and vehicleseat) then return end

        if Settings.VehicleMaxSpeedEnabled then
            vehicleSpeedApplied = true
            for _, obj in ipairs({ rwd, lw, rw, vehicleseat }) do
                obj.MaxSpeed = Settings.VehicleMaxSpeed
                obj.Torque = VehicleTorqueDefault
                obj.TurnSpeed = VehicleTurnSpeedDefault
            end
        elseif vehicleSpeedApplied then
            vehicleSpeedApplied = false
            for _, obj in ipairs({ rwd, lw, rw, vehicleseat }) do obj.TurnSpeed = 1 end
        end
    end)
end

do
    local KillEffectGui = Instance.new("ScreenGui")
    KillEffectGui.Name = "KillEffectGui"
    KillEffectGui.ResetOnSpawn = false
    KillEffectGui.IgnoreGuiInset = true
    KillEffectGui.DisplayOrder = 999
    KillEffectGui.Parent = playerGui

    local KillEffectFrame = Instance.new("Frame")
    KillEffectFrame.Name = "KillEffectFrame"
    KillEffectFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    KillEffectFrame.Position = UDim2.fromScale(0.5, 0.5)
    KillEffectFrame.Size = UDim2.fromScale(1, 1)
    KillEffectFrame.BackgroundColor3 = Settings.KillEffectColor
    KillEffectFrame.BackgroundTransparency = 1
    KillEffectFrame.BorderSizePixel = 0
    KillEffectFrame.ZIndex = 999
    KillEffectFrame.Parent = KillEffectGui

    local killEffectPlaying = false

    local function playKillEffect()
        if not Settings.KillEffectEnabled or killEffectPlaying then return end
        killEffectPlaying = true

        KillEffectFrame.BackgroundColor3 = Settings.KillEffectColor
        KillEffectFrame.BackgroundTransparency = 1

        local fadeDuration = Settings.KillEffectFadeDuration

        local fadeIn = TweenService:Create(KillEffectFrame,
            TweenInfo.new(fadeDuration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
            { BackgroundTransparency = 0.4 })
        local fadeOut = TweenService:Create(KillEffectFrame,
            TweenInfo.new(fadeDuration / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
            { BackgroundTransparency = 1 })

        fadeIn:Play()
        fadeIn.Completed:Wait()
        fadeOut:Play()
        fadeOut.Completed:Wait()

        killEffectPlaying = false
    end

    local function onKillFeedEntry(entry)
        if not entry:IsA("IntValue") then return end

        local killerDisplay, killerUser, victimDisplay, weapon =
            entry.Name:match("^(.-)%s*%(@(.-)%)%s*killed%s+(.-)%s+with%s+(.+)$")
        if not killerDisplay then return end

        if Settings.KillLogsEnabled then
            local weaponLabel = weapon
            for _, e in ipairs(API.WeaponNames) do
                if e[1] == weapon then
                    weaponLabel = e[2]
                    break
                end
            end
            notify("킬 로그", killerDisplay .. " 님이 " .. victimDisplay .. " 님을 " .. weaponLabel .. "(으)로 처치했습니다", "Info")
        end

        if killerUser == player.Name then
            task.spawn(playKillEffect)
            API.playKillSound()
        end
    end

    task.spawn(function()
        local folder = ReplicatedStorage:WaitForChild("Killfeed", 10)
        if folder then folder.ChildAdded:Connect(onKillFeedEntry) end
    end)

    API.SetKillEffectColor = function(c) Settings.KillEffectColor = c end
end

do
    local skyboxes = {
        GraySkybox = { SkyboxBk = "rbxassetid://154987705", SkyboxDn = "rbxassetid://154987705", SkyboxFt = "rbxassetid://154987705", SkyboxLf = "rbxassetid://154987705", SkyboxRt = "rbxassetid://154987705", SkyboxUp = "rbxassetid://154987705" },
        Donk666 = { SkyboxBk = "rbxassetid://121222457209872", SkyboxDn = "rbxassetid://121222457209872", SkyboxFt = "rbxassetid://121222457209872", SkyboxLf = "rbxassetid://121222457209872", SkyboxRt = "rbxassetid://121222457209872", SkyboxUp = "rbxassetid://121222457209872" },
        Snow = { SkyboxBk = "rbxassetid://155657655", SkyboxDn = "rbxassetid://155674246", SkyboxFt = "rbxassetid://155657609", SkyboxLf = "rbxassetid://155657671", SkyboxRt = "rbxassetid://155657619", SkyboxUp = "rbxassetid://155674931" },
        Cartoon = { SkyboxBk = "rbxassetid://15114954171", SkyboxDn = "rbxassetid://15114958869", SkyboxFt = "rbxassetid://15114963740", SkyboxLf = "rbxassetid://15114957947", SkyboxRt = "rbxassetid://15114955238", SkyboxUp = "rbxassetid://15114948718" },
        Lince = { SkyboxBk = "rbxassetid://102112718813044", SkyboxDn = "rbxassetid://102112718813044", SkyboxFt = "rbxassetid://102112718813044", SkyboxLf = "rbxassetid://102112718813044", SkyboxRt = "rbxassetid://102112718813044", SkyboxUp = "rbxassetid://102112718813044" },
        Red = { SkyboxBk = "rbxassetid://401664839", SkyboxDn = "rbxassetid://401664862", SkyboxFt = "rbxassetid://401664960", SkyboxLf = "rbxassetid://401664881", SkyboxRt = "rbxassetid://401664901", SkyboxUp = "rbxassetid://401664936" },
        Slam = { SkyboxBk = "rbxassetid://111576755001670", SkyboxDn = "rbxassetid://111576755001670", SkyboxFt = "rbxassetid://111576755001670", SkyboxLf = "rbxassetid://111576755001670", SkyboxRt = "rbxassetid://111576755001670", SkyboxUp = "rbxassetid://111576755001670" },
        GreenEyeball = { SkyboxBk = "rbxassetid://113857258921684", SkyboxDn = "rbxassetid://131099902234134", SkyboxFt = "rbxassetid://98342317659302", SkyboxLf = "rbxassetid://130914716725043", SkyboxRt = "rbxassetid://93970360759256", SkyboxUp = "rbxassetid://135000456639127" },
        Morioh = { SkyboxBk = "rbxassetid://414118015", SkyboxDn = "rbxassetid://414117901", SkyboxFt = "rbxassetid://414117817", SkyboxLf = "rbxassetid://414118150", SkyboxRt = "rbxassetid://414118255", SkyboxUp = "rbxassetid://414118438" },
        Rainy = { SkyboxBk = "rbxassetid://4498828382", SkyboxDn = "rbxassetid://4498828812", SkyboxFt = "rbxassetid://4498829917", SkyboxLf = "rbxassetid://4498830911", SkyboxRt = "rbxassetid://4498830417", SkyboxUp = "rbxassetid://4498831746" },
        Rusk1ddski = { SkyboxBk = "rbxassetid://139878758241374", SkyboxDn = "rbxassetid://139878758241374", SkyboxFt = "rbxassetid://139878758241374", SkyboxLf = "rbxassetid://139878758241374", SkyboxRt = "rbxassetid://139878758241374", SkyboxUp = "rbxassetid://139878758241374" },
    }

    local currentSky = nil

    API.SetSkybox = function(key)
        if currentSky then
            currentSky:Destroy()
            currentSky = nil
        end
        local data = skyboxes[key]
        if not data then return end
        local sky = Instance.new("Sky")
        sky.Name = "AuraSky"
        for prop, value in pairs(data) do sky[prop] = value end
        sky.Parent = Lighting
        currentSky = sky
    end

    API.SetFogColor = function(c) Lighting.FogColor = c end
end

do
    local state = { cleanup = nil, objects = nil, shown = nil, backend = nil }

    -- GUI-backed stand-in for a Drawing circle. Drawing coordinates are scaled differently on
    -- some mobile executors, which made the glass render small there while the Frame-based
    -- basic circle was correct; Frames share the basic circle's coordinate space.
    local function newGuiCircle(parent)
        local frame = Instance.new("Frame")
        frame.AnchorPoint = Vector2.new(0.5, 0.5)
        frame.BorderSizePixel = 0
        frame.BackgroundTransparency = 1
        frame.Active = false
        Instance.new("UICorner", frame).CornerRadius = UDim.new(1, 0)
        local stroke = Instance.new("UIStroke")
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Enabled = false
        stroke.Parent = frame
        frame.Parent = parent

        local d = {
            Filled = true, Radius = 1, Thickness = 1, Transparency = 1, Color = Color3.new(1, 1, 1),
            Visible = true, ZIndex = 1, Position = Vector2.zero, NumSides = 0,
        }
        local function resize()
            local diameter = d.Filled and d.Radius * 2 or (d.Radius * 2 - d.Thickness)
            diameter = math.max(diameter, 1)
            frame.Size = UDim2.fromOffset(diameter, diameter)
        end
        local apply = {
            Filled = function()
                stroke.Enabled = not d.Filled
                frame.BackgroundTransparency = d.Filled and (1 - d.Transparency) or 1
                resize()
            end,
            Radius = resize,
            Thickness = function()
                stroke.Thickness = d.Thickness
                resize()
            end,
            Transparency = function()
                if d.Filled then
                    frame.BackgroundTransparency = 1 - d.Transparency
                else
                    stroke.Transparency = 1 - d.Transparency
                end
            end,
            Color = function()
                frame.BackgroundColor3 = d.Color
                stroke.Color = d.Color
            end,
            Visible = function() frame.Visible = d.Visible end,
            ZIndex = function() frame.ZIndex = d.ZIndex end,
            Position = function() frame.Position = UDim2.fromOffset(d.Position.X, d.Position.Y) end,
        }
        return setmetatable({}, {
            __index = function(_, k)
                if k == "Remove" then return function() frame:Destroy() end end
                return d[k]
            end,
            __newindex = function(_, k, v)
                if d[k] == v then return end
                d[k] = v
                local fn = apply[k]
                if fn then fn() end
            end,
        })
    end

    local function glassBackend()
        local choice = Settings.FOVGlassBackend
        if choice == "Gui" then return "Gui" end
        if choice == "Drawing" then return Drawing and "Drawing" or "Gui" end
        local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
        if touchOnly or not Drawing then return "Gui" end
        return "Drawing"
    end

    local function build(objects, useGui)
        local glassGui
        if useGui then
            glassGui = Instance.new("ScreenGui")
            glassGui.Name = "FOVGlassGui"
            glassGui.ResetOnSpawn = false
            glassGui.IgnoreGuiInset = true
            glassGui.DisplayOrder = 2
            glassGui.Parent = playerGui
            objects[#objects + 1] = { Remove = function() glassGui:Destroy() end }
        end

        local Config = {
            CenterOffset = Vector2.new(0, 0),
            LightAngle = -math.pi * 0.75,
            RingSides = 160,
            BlobsA = useGui and 5 or 8,
            BlobsB = useGui and 4 or 6,
            BlobSteps = useGui and 3 or 5,
            BlobAlphaA = 0.026,
            BlobAlphaB = 0.022,
            SpinHzA = 0.07,
            SpinHzB = -0.05,
            HueHz = 0.03,
            Saturation = 0.55,
            TintTransparency = 0.03,
            BloomLayers = 4,
            BloomAlpha = 0.02,
            MinRadius = 10,
        }

        local TAU = math.pi * 2
        local GlassColor = Color3.fromRGB(232, 240, 255)
        local CyanColor = Color3.fromRGB(110, 205, 255)
        local PinkColor = Color3.fromRGB(255, 150, 205)
        local White = Color3.new(1, 1, 1)

        local R, Scale, OrbitA, OrbitB = 0, 1, 1, 1
        local cx, cy = 0, 0
        local centered = {}

        local function newCircle(z, sides, filled)
            local c = useGui and newGuiCircle(glassGui) or Drawing.new("Circle")
            objects[#objects + 1] = c
            c.Filled = filled
            c.NumSides = sides
            c.ZIndex = z
            c.Visible = true
            c.Radius = 1
            return c
        end

        local tint = newCircle(0, 96, true)
        tint.Color = GlassColor
        tint.Transparency = Config.TintTransparency
        centered[#centered + 1] = tint

        local function newBlobs(count, z, alpha)
            local blobs = {}
            for i = 1, count do
                local circles = {}
                for s = 1, Config.BlobSteps do
                    local c = newCircle(z, 64, true)
                    c.Transparency = alpha
                    circles[s] = c
                end
                blobs[i] = circles
            end
            return blobs
        end

        local blobsA = newBlobs(Config.BlobsA, 1, Config.BlobAlphaA)
        local blobsB = newBlobs(Config.BlobsB, 2, Config.BlobAlphaB)

        local bloom = {}
        for j = 1, Config.BloomLayers do
            local c = newCircle(3, 64, true)
            c.Color = White
            c.Transparency = Config.BloomAlpha
            bloom[j] = c
            centered[#centered + 1] = c
        end

        local ringSpecs = {
            { z = 4, outer = 0, thickness = 12, color = GlassColor, opacity = 0.09 },
            { z = 5, outer = -2, thickness = 10, color = GlassColor, opacity = 0.08 },
            { z = 6, outer = 0, thickness = 7, color = GlassColor, opacity = 0.22 },
            { z = 7, outer = -1, thickness = 1.2, color = CyanColor, opacity = 0.40 },
            { z = 7, outer = -4, thickness = 1.2, color = PinkColor, opacity = 0.40 },
            { z = 7, outer = -9.5, thickness = 1, color = White, opacity = 0.16 },
            { z = 8, outer = 0, thickness = 1.5, color = White, opacity = 0.35 },
        }
        local rings = {}
        for _, spec in ipairs(ringSpecs) do
            local c = newCircle(spec.z, Config.RingSides, false)
            c.Color = spec.color
            c.Transparency = spec.opacity
            centered[#centered + 1] = c
            rings[#rings + 1] = { circle = c, spec = spec }
        end

        local function newGlint(sizes, opacities)
            local glint = {}
            for s = 1, #sizes do
                local c = newCircle(9, 32, true)
                c.Color = White
                c.Transparency = opacities[s]
                glint[s] = c
            end
            return glint
        end

        local glintMainSizes = { 15, 10, 6, 3 }
        local glintRimSizes = { 12, 8, 4 }
        local glintMain = newGlint(glintMainSizes, { 0.05, 0.07, 0.12, 0.25 })
        local glintRim = newGlint(glintRimSizes, { 0.04, 0.06, 0.10 })

        local function setBlobRadius(blobs, base)
            for _, circles in ipairs(blobs) do
                for s, c in ipairs(circles) do
                    c.Radius = base * (1 - 0.18 * (s - 1))
                end
            end
        end

        local function applyRadius(r)
            R = r
            Scale = R / 180
            OrbitA = R * 0.38
            OrbitB = R * 0.2
            tint.Radius = R - 4
            setBlobRadius(blobsA, R - 4 - OrbitA)
            setBlobRadius(blobsB, R * 0.5)
            for j, c in ipairs(bloom) do
                c.Radius = R * (0.96 - 0.2 * (j - 1))
            end
            for _, ring in ipairs(rings) do
                local t = math.min(ring.spec.thickness, R * 0.4)
                ring.circle.Thickness = t
                ring.circle.Radius = math.max(R + ring.spec.outer - t / 2, 1)
            end
            for s, c in ipairs(glintMain) do c.Radius = glintMainSizes[s] * Scale end
            for s, c in ipairs(glintRim) do c.Radius = glintRimSizes[s] * Scale end
        end

        local function place(group, angle, distance, center)
            local pos = Vector2.new(center.X + math.cos(angle) * distance, center.Y + math.sin(angle) * distance)
            for _, c in ipairs(group) do
                c.Position = pos
            end
        end

        local function layout(center)
            cx, cy = center.X, center.Y
            for _, c in ipairs(centered) do
                c.Position = center
            end
            place(glintMain, Config.LightAngle, R - glintMainSizes[1] * Scale, center)
            place(glintRim, Config.LightAngle + math.pi, R - glintRimSizes[1] * Scale, center)
        end

        local function updateBlobs(blobs, orbit, spinTurns, hueShift, alpha)
            local count = #blobs
            for i, circles in ipairs(blobs) do
                local a = ((i - 1) / count + spinTurns) * TAU
                local pos = Vector2.new(cx + math.cos(a) * orbit, cy + math.sin(a) * orbit)
                local color = Color3.fromHSV((((i - 1) / count) + hueShift) % 1, Config.Saturation, 1)
                for s = 1, #circles do
                    local c = circles[s]
                    c.Position = pos
                    c.Color = color
                    c.Transparency = alpha
                end
            end
        end

        applyRadius(math.max(Settings.FOVRadius, Config.MinRadius))

        local lastCenter
        local lastBase
        local start = os.clock()
        return RunService.RenderStepped:Connect(function()
            local cam = workspace.CurrentCamera
            if not cam then
                return
            end

            local target = math.max(Settings.FOVRadius, Config.MinRadius)
            if target ~= R then
                applyRadius(target)
                lastCenter = nil
            end

            local center = API.GetFovCenter() + Config.CenterOffset
            if center ~= lastCenter then
                layout(center)
                lastCenter = center
            end

            local t = os.clock() - start
            local pulse = 0.9 + 0.1 * math.sin(t * 0.9)
            local hue = t * Config.HueHz

            updateBlobs(blobsA, OrbitA, t * Config.SpinHzA, hue, Config.BlobAlphaA * pulse)
            updateBlobs(blobsB, OrbitB, t * Config.SpinHzB, 0.5 / Config.BlobsB - hue, Config.BlobAlphaB * pulse)

            for _, c in ipairs(bloom) do
                c.Transparency = Config.BloomAlpha * pulse
            end

            local base = Settings.FOVColorSet and Settings.FOVColor or GlassColor
            if base ~= lastBase then
                lastBase = base
                tint.Color = base
                for _, ring in ipairs(rings) do
                    if ring.spec.color == GlassColor then ring.circle.Color = base end
                end
            end
        end)
    end

    local function stop()
        if state.cleanup then
            pcall(state.cleanup)
            state.cleanup = nil
        end
        state.objects = nil
        state.shown = nil
        state.backend = nil
    end

    local FovRing = {}

    function FovRing.Set(enabled)
        stop()
        if not enabled then return true end
        local backend = glassBackend()
        if backend == "Drawing" and not Drawing then return false end
        local objects = {}
        local ok, connection = pcall(build, objects, backend == "Gui")
        if not ok then
            for _, object in ipairs(objects) do
                pcall(function() object:Remove() end)
            end
            return false
        end
        state.objects = objects
        state.backend = backend
        state.cleanup = function()
            connection:Disconnect()
            for _, object in ipairs(objects) do
                object:Remove()
            end
        end
        return true
    end

    local function setShown(visible)
        if state.shown == visible then return end
        state.shown = visible
        for _, object in ipairs(state.objects or {}) do
            object.Visible = visible
        end
    end

    RunService.Heartbeat:Connect(function()
        local want = Settings.FOVEnabled and Settings.FOVModel == "Glass" and not API.FovGlassFailed
        if not want then
            if state.cleanup then stop() end
            return
        end
        if state.cleanup and state.backend ~= glassBackend() then stop() end
        if not state.cleanup and not FovRing.Set(true) then
            API.FovGlassFailed = true
            notify("시야각 링 실패", "유리 원을 만들지 못해 기본 모델로 전환합니다.", "Error")
            return
        end
        setShown(Settings.Enabled)
    end)

    API.FovRing = FovRing
end

do
    local state = { cleanup = nil, density = 1 }

    local function build()
        local Workspace = workspace

        local Config = {
            AreaSize = 150,
            TierHeights = { 3, 12, 24, 38 },
            WindX = 0.6,
            WindZ = 0.25,
            Spread = 4,
            FlakeTransparency = 0.08,
            LightInfluence = 0.5,
            LightEmission = 0.25,
            Texture = "",
            FallThrough = 12,
            FallbackDrop = 6,
            CheckInterval = 0.2,
            MaxLeadFraction = 0.45,
            VelocitySmoothing = 6,
            MaxTrackedSpeed = 200,
            Layers = {
                { Rate = 500, Size = 0.2, Jitter = 0.08, Speed = 9 },
                { Rate = 300, Size = 0.34, Jitter = 0.1, Speed = 6.5 },
            },
        }

        local keypoint = NumberSequenceKeypoint.new
        local tierCount = #Config.TierHeights

        local meanSpeed = 0
        for _, spec in ipairs(Config.Layers) do meanSpeed += spec.Speed end
        meanSpeed /= #Config.Layers

        local tiers = {}
        for t, height in ipairs(Config.TierHeights) do
            local anchor = Instance.new("Part")
            anchor.Name = "SnowEmitter"
            anchor.Anchored = true
            anchor.CanCollide = false
            anchor.CanQuery = false
            anchor.CanTouch = false
            anchor.CastShadow = false
            anchor.Transparency = 1
            anchor.Size = Vector3.new(Config.AreaSize, 1, Config.AreaSize)

            local emitters = {}
            for i, spec in ipairs(Config.Layers) do
                local emitter = Instance.new("ParticleEmitter")
                emitter.EmissionDirection = Enum.NormalId.Bottom
                emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
                emitter.Size = NumberSequence.new({
                    keypoint(0, spec.Size, spec.Jitter),
                    keypoint(1, spec.Size, spec.Jitter),
                })
                emitter.Transparency = NumberSequence.new({
                    keypoint(0, 1),
                    keypoint(0.08, Config.FlakeTransparency),
                    keypoint(0.85, Config.FlakeTransparency),
                    keypoint(1, 1),
                })
                emitter.LightEmission = Config.LightEmission
                emitter.LightInfluence = Config.LightInfluence
                emitter.Speed = NumberRange.new(spec.Speed * 0.85, spec.Speed * 1.15)
                emitter.SpreadAngle = Vector2.new(Config.Spread, Config.Spread)
                emitter.Acceleration = Vector3.new(Config.WindX, 0, Config.WindZ)
                emitter.Rotation = NumberRange.new(0, 360)
                emitter.RotSpeed = NumberRange.new(-40, 40)
                emitter.Drag = 0
                emitter.LockedToPart = false
                emitter.Rate = spec.Rate * state.density / tierCount
                emitter.Lifetime = NumberRange.new(4, 5)
                if Config.Texture ~= "" then
                    emitter.Texture = Config.Texture
                end
                emitter.Parent = anchor
                emitters[i] = emitter
            end

            tiers[t] = { anchor = anchor, height = height, emitters = emitters }
        end

        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude

        local velocity = Vector3.zero
        local nextCheck = 0
        local connection = RunService.RenderStepped:Connect(function(dt)
            local cam = Workspace.CurrentCamera
            if not cam then
                return
            end

            local pos = cam.CFrame.Position

            local character = player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local raw = root and root.AssemblyLinearVelocity or Vector3.zero
            raw = Vector3.new(raw.X, 0, raw.Z)
            if raw.Magnitude > Config.MaxTrackedSpeed then
                raw = raw.Unit * Config.MaxTrackedSpeed
            end
            velocity = velocity:Lerp(raw, 1 - math.exp(-dt * Config.VelocitySmoothing))

            local maxLead = Config.AreaSize * Config.MaxLeadFraction
            for _, tier in ipairs(tiers) do
                if tier.anchor.Parent ~= cam then
                    tier.anchor.Parent = cam
                end
                local lead = velocity * (tier.height / meanSpeed)
                if lead.Magnitude > maxLead then
                    lead = lead.Unit * maxLead
                end
                tier.anchor.CFrame = CFrame.new(pos.X + lead.X, pos.Y + tier.height, pos.Z + lead.Z)
            end

            local now = os.clock()
            if now < nextCheck then
                return
            end
            nextCheck = now + Config.CheckInterval

            local ignore = {}
            if character then ignore[#ignore + 1] = character end
            local cars = Workspace:FindFirstChild("CarContainer")
            if cars then ignore[#ignore + 1] = cars end
            local carPart = Workspace:FindFirstChild("CarPart")
            if carPart then ignore[#ignore + 1] = carPart end
            params.FilterDescendantsInstances = ignore

            local ground = Workspace:Raycast(pos, Vector3.new(0, -300, 0), params)
            local groundY = ground and ground.Position.Y or (pos.Y - Config.FallbackDrop)

            for _, tier in ipairs(tiers) do
                local drop = pos.Y + tier.height - groundY + Config.FallThrough
                for i, emitter in ipairs(tier.emitters) do
                    local spec = Config.Layers[i]
                    emitter.Rate = spec.Rate * state.density / tierCount
                    local life = math.max(drop / spec.Speed, 0.5)
                    emitter.Lifetime = NumberRange.new(life * 0.9, life * 1.1)
                end
            end
        end)

        return function()
            connection:Disconnect()
            for _, tier in ipairs(tiers) do
                tier.anchor:Destroy()
            end
        end
    end

    local Snow = {}

    function Snow.Set(enabled)
        if state.cleanup then
            pcall(state.cleanup)
            state.cleanup = nil
        end
        if not enabled then return true end
        local ok, cleanup = pcall(build)
        if not ok then return false end
        state.cleanup = cleanup
        return true
    end

    function Snow.SetDensity(multiplier)
        state.density = multiplier
    end

    API.Snow = Snow
end

do
    -- Shared target tracking. Every constant is a tuning bound of this script, not game
    -- data, and none of them has been calibrated in-game.
    local SAMPLE_WINDOW = 0.25
    local MIN_SAMPLE_SPAN = 0.04
    local MAX_SPEED = 400
    local MAX_LEAD_DISTANCE = 80
    local MAX_COORD = 1e5
    local PING_CAP = 0.6

    local Track = { samples = setmetatable({}, { __mode = "k" }) }
    local pingItem = nil

    function Track.isSane(v)
        return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < MAX_COORD
    end

    function Track.velocity(samples)
        local count = #samples
        if count < 2 then return Vector3.zero end
        local first, last = samples[1], samples[count]
        local span = last.t - first.t
        if span < MIN_SAMPLE_SPAN then return Vector3.zero end
        local v = (last.p - first.p) / span
        if not Track.isSane(v) or v.Magnitude > MAX_SPEED then return Vector3.zero end
        return v
    end

    function Track.lead(position, velocity, seconds)
        local d = velocity * seconds
        local m = d.Magnitude
        if m ~= m then return position end
        if m > MAX_LEAD_DISTANCE then d = d.Unit * MAX_LEAD_DISTANCE end
        return position + d
    end

    function Track.pingSeconds()
        if pingItem == nil then
            local ok, item = pcall(function()
                return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]
            end)
            pingItem = ok and item or false
        end
        if not pingItem then return nil end
        local ok, ms = pcall(pingItem.GetValue, pingItem)
        if not ok or type(ms) ~= "number" or ms ~= ms or ms < 0 then return nil end
        return math.min(ms / 1000, PING_CAP)
    end

    function Track.leadSeconds(scale)
        local ping = Track.pingSeconds()
        if not ping or scale <= 0 then return 0 end
        return ping * scale
    end

    function Track.update(part, now)
        local list = Track.samples[part]
        if not list then
            list = {}
            Track.samples[part] = list
        end
        local p = part.Position
        if not Track.isSane(p) then return Vector3.zero end
        list[#list + 1] = { t = now, p = p }
        while #list > 1 and now - list[1].t > SAMPLE_WINDOW do table.remove(list, 1) end
        return Track.velocity(list)
    end

    API.Track = Track
end

do
    local Track = API.Track

    local LK = {
        Scope = { Kind = "all" },
        Weapon = API.WeaponNames[1][1],
        Height = 6,
        Radius = 8,
        OrbitSpeed = 0,
        LeadScale = 1,
        Mode = nil,
        Home = nil,
    }

    local STALL_SECONDS = 8
    local ONCE_TIMEOUT_SECONDS = 15
    local ONCE_WAIT_SECONDS = 20
    local ACQUIRE_COOLDOWN = 4
    local SHOTS_PER_STRATEGY = 4
    local LOG_INTERVAL = 1
    local PART_ORDER = { "Head", "HumanoidRootPart", "UpperTorso", "Torso" }

    local session = 0
    local acquiring = false
    local lastAcquire = 0

    local function inScope(plr, scope)
        if plr == player then return false end
        if scope.Kind == "player" then return plr.Name == scope.Name end
        if scope.Kind == "team" then return plr.Team ~= nil and plr.Team.Name == scope.Team end
        return true
    end

    local function candidates(scope)
        local out = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if inScope(plr, scope) then out[#out + 1] = plr.Name end
        end
        table.sort(out)
        return out
    end

    local function myParts()
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return char, hum, root end
        return nil
    end

    local function targetInfo(name)
        local plr = Players:FindFirstChild(name)
        if not plr or plr == player then return nil end
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp) then return nil end
        return {
            char = char,
            hum = hum,
            hrp = hrp,
            alive = hum.Health > 0,
            shielded = char:FindFirstChildOfClass("ForceField") ~= nil,
        }
    end

    -- Aim strategies for one target: each body part that exists, first with latency lead,
    -- then at the last replicated position. The loop advances when shots deal no damage.
    local function strategiesFor(char)
        local parts = {}
        for _, name in ipairs(PART_ORDER) do
            local part = char:FindFirstChild(name)
            if part and part:IsA("BasePart") then parts[#parts + 1] = part end
        end
        local out = {}
        for _, useLead in ipairs({ true, false }) do
            for _, part in ipairs(parts) do out[#out + 1] = { part = part, lead = useLead } end
        end
        return out
    end

    local function pickTarget(previousName, skip, scope)
        local names = candidates(scope)
        local count = #names
        if count == 0 then return nil end
        local start = table.find(names, previousName) or 0
        local fallbackName, fallbackInfo
        for step = 1, count do
            local name = names[(start + step - 1) % count + 1]
            if not (skip and skip[name]) then
                local info = targetInfo(name)
                if info and info.alive then
                    if not info.shielded then return name, info end
                    if not fallbackName then fallbackName, fallbackInfo = name, info end
                end
            end
        end
        return fallbackName, fallbackInfo
    end

    local function ensureWeapon(char, hum, root)
        local name = LK.Weapon
        local held = char:FindFirstChild(name)
        if held and held:IsA("Tool") then return held end

        local backpack = player:FindFirstChild("Backpack")
        local stored = backpack and backpack:FindFirstChild(name)
        if stored and stored:IsA("Tool") then
            pcall(function() hum:EquipTool(stored) end)
            return nil
        end

        local now = os.clock()
        if now - lastAcquire < ACQUIRE_COOLDOWN or char:FindFirstChildOfClass("ForceField") then return nil end
        lastAcquire = now
        acquiring = true
        task.spawn(function()
            local home = root.CFrame
            pcall(API.AcquireWeapon, name)
            local c = player.Character
            if c and c.Parent and c:FindFirstChild("HumanoidRootPart") then
                local dest = (not LK.Mode and LK.Home) or home
                pcall(function() c:PivotTo(dest) end)
            end
            acquiring = false
        end)
        return nil
    end

    local function stopSession()
        if not LK.Mode then return end
        LK.Mode = nil
        session += 1
        local char, _, root = myParts()
        if char and root and LK.Home then
            pcall(function() char:PivotTo(LK.Home) end)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end

    local function runSession(token, mode, scope)
        local current, lastName
        local engagedSince, lastProgress, lastHealth = 0, 0, 0
        local handled = {}
        local waitingSince = nil
        local angle = 0
        local strategy, missedShots, lastLog = 1, 0, 0

        while session == token do
            local dt = RunService.Heartbeat:Wait()
            if session ~= token then break end

            local char, hum, root = myParts()
            if not char or acquiring or API.IsAcquiringWeapon() then continue end

            local now = os.clock()
            local info = nil

            if current then
                local fresh = targetInfo(current)
                if fresh and fresh.alive then
                    info = fresh
                else
                    if mode == "once" then handled[current] = true end
                    lastName, current = current, nil
                end
            end

            if current and mode == "once" and now - engagedSince > ONCE_TIMEOUT_SECONDS then
                handled[current] = true
                lastName, current, info = current, nil, nil
            end

            if current and info then
                local health = info.hum.Health
                if health < lastHealth then
                    lastProgress = now
                    missedShots = 0
                end
                lastHealth = health
                if now - lastProgress > STALL_SECONDS then
                    local other = pickTarget(current, mode == "once" and handled or nil, scope)
                    if other and other ~= current then
                        if mode == "once" then handled[current] = true end
                        lastName, current, info = current, nil, nil
                    else
                        lastProgress = now
                    end
                end
            end

            if not current then
                local name, picked = pickTarget(lastName, mode == "once" and handled or nil, scope)
                if not name then
                    if mode == "once" then
                        local pending = false
                        for _, n in ipairs(candidates(scope)) do
                            if not handled[n] then pending = true break end
                        end
                        waitingSince = waitingSince or now
                        if not pending or now - waitingSince > ONCE_WAIT_SECONDS then
                            if next(handled) ~= nil then
                                notify("킬", "한 번 처치를 마쳤습니다.", "Success")
                            else
                                notify("킬", "처치할 수 있는 대상을 찾지 못했습니다.", "Error")
                            end
                            stopSession()
                            break
                        end
                    end
                    continue
                end
                waitingSince = nil
                current, info = name, picked
                engagedSince, lastProgress, lastHealth = now, now, picked.hum.Health
                strategy, missedShots = 1, 0
            end

            local center = info.hrp.Position
            if not Track.isSane(center) then continue end
            local velocity = Track.update(info.hrp, now)
            local leadSeconds = Track.leadSeconds(LK.LeadScale)
            local ledCenter = Track.lead(center, velocity, leadSeconds)

            if LK.OrbitSpeed > 0 then angle = (angle + LK.OrbitSpeed * dt) % (math.pi * 2) end
            local pos = ledCenter + Vector3.new(math.cos(angle) * LK.Radius, LK.Height, math.sin(angle) * LK.Radius)
            root.CFrame = CFrame.lookAt(pos, Vector3.new(ledCenter.X, pos.Y, ledCenter.Z))
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero

            local tool = ensureWeapon(char, hum, root)
            if tool and not info.shielded then
                if (tool:GetAttribute("Local_CurrentAmmo") or 0) <= 0 then
                    API.ReloadWeapon(tool)
                else
                    local options = strategiesFor(info.char)
                    if #options > 0 then
                        strategy = (strategy - 1) % #options + 1
                        local pick = options[strategy]
                        local aim = pick.part.Position
                        if pick.lead then aim = Track.lead(aim, velocity, leadSeconds) end
                        if Track.isSane(aim) and API.TryShootAt(tool, pick.part, aim) then
                            missedShots += 1
                            if missedShots >= SHOTS_PER_STRATEGY then
                                missedShots = 0
                                strategy += 1
                                if now - lastLog >= LOG_INTERVAL then
                                    lastLog = now
                                    local nextPick = options[(strategy - 1) % #options + 1]
                                    warn("[Hoshino 킬] 피해 없음, 다음 방식:", current,
                                        nextPick.part.Name, nextPick.lead and "예측" or "현재 위치")
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local function startSession(mode, scope)
        scope = scope or { Kind = "all" }
        if mode == "once" and #candidates(scope) == 0 then
            notify("킬", "대상이 서버에 없습니다.", "Error")
            return false
        end
        if not API.Remotes.Shoot then
            notify("킬", "발사 리모트(ShootEvent)를 찾지 못했습니다.", "Error")
            return false
        end
        if LK.Mode then stopSession() end
        local _, _, root = myParts()
        LK.Home = root and root.CFrame or LK.Home
        LK.Mode = mode
        LK.Scope = scope
        session += 1
        task.spawn(runSession, session, mode, scope)
        return true
    end

    API.LoopKill = {
        State = LK,
        Start = startSession,
        Stop = stopSession,
        Candidates = candidates,
    }
end

do
    -- Body attach: keeps the local HumanoidRootPart inside another player's root every
    -- physics step and again after it. All distances and thresholds here are tuning bounds
    -- of this script, none of them calibrated in-game.
    local Track = API.Track

    local TELEPORT_STUDS = 40
    local GHOST_RESCAN = 1

    local Body = { Owner = nil, Target = nil, Jumps = 0 }
    local links = {}
    local original = setmetatable({}, { __mode = "k" })
    local ghostParts, ghostChar, ghostScan = {}, nil, 0
    local velocity, lastPos = Vector3.zero, nil

    local function mine()
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if char and hum and root and hum.Health > 0 then return char, hum, root end
        return nil
    end

    local function ghost(char, now)
        if ghostChar ~= char or now - ghostScan > GHOST_RESCAN then
            table.clear(ghostParts)
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("BasePart") then
                    if original[d] == nil then original[d] = d.CanCollide end
                    ghostParts[#ghostParts + 1] = d
                end
            end
            ghostChar, ghostScan = char, now
        end
        for _, part in ipairs(ghostParts) do
            if part.CanCollide then part.CanCollide = false end
        end
    end

    local function unghost()
        for part, was in pairs(original) do
            if part.Parent then part.CanCollide = was end
            original[part] = nil
        end
        table.clear(ghostParts)
        ghostChar = nil
    end

    local function step(post)
        local target = Body.Target
        if not target then return end
        local char, _, root = mine()
        if not char then return end
        local tchar = target.Character
        local thrp = tchar and tchar:FindFirstChild("HumanoidRootPart")
        if not thrp then return end
        local p = thrp.Position
        if not Track.isSane(p) then return end
        local now = os.clock()
        if post then
            if lastPos and (p - lastPos).Magnitude > TELEPORT_STUDS then
                Body.Jumps += 1
            end
            lastPos = p
            velocity = Track.update(thrp, now)
        end
        ghost(char, now)
        local at = Track.lead(p, velocity, Track.leadSeconds(Settings.BodyLeadScale))
        root.CFrame = CFrame.new(at) * thrp.CFrame.Rotation
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end

    function Body.Start(plr, owner)
        if not (plr and plr.Parent == Players) then return false end
        if plr ~= Body.Target then
            lastPos = nil
            velocity = Vector3.zero
        end
        Body.Target, Body.Owner = plr, owner
        if #links == 0 then
            links[1] = RunService.Stepped:Connect(function() step(false) end)
            links[2] = RunService.Heartbeat:Connect(function() step(true) end)
        end
        return true
    end

    -- owner == nil releases whoever holds it; otherwise only the matching owner may release.
    function Body.Stop(owner)
        if owner ~= nil and Body.Owner ~= owner then return end
        for i = #links, 1, -1 do
            links[i]:Disconnect()
            links[i] = nil
        end
        Body.Target, Body.Owner = nil, nil
        local _, _, root = mine()
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        unghost()
        lastPos = nil
    end

    API.Body = Body
end

do
    -- Melee aura, range display and stick-kill on the meleeEvent remote. The remote call
    -- shape is the one captured by the user: FireServer(Player, 1, 1). What the two numbers
    -- mean is not known, so they are passed unchanged.
    local Body = API.Body

    local ARG_A, ARG_B = 1, 1
    local MAX_HITS_PER_TICK = 8
    local STALL_SECONDS = 5
    local SKIP_SECONDS = 10
    local HIT_WINDOW = 0.5
    local LABEL_MAX = 6
    local LABEL_REACH = 150
    local RING_SEGMENTS = 48
    local FOOT_REFRESH = 0.5
    local COLOR_IDLE = Color3.fromRGB(90, 255, 160)
    local COLOR_HOT = Color3.fromRGB(255, 90, 90)

    local M = {
        Remote = nil, Target = nil, Mode = nil, Home = nil,
        StickTarget = nil, List = {}, MaxHit = 0, LastHit = 0,
    }

    task.spawn(function()
        local remote = ReplicatedStorage:WaitForChild("meleeEvent", 10)
        if remote and remote:IsA("RemoteEvent") then M.Remote = remote end
    end)

    local function myParts()
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if char and hum and root and hum.Health > 0 then return char, hum, root end
        return nil
    end

    local friendCache, friendPending = {}, {}
    local function isFriend(plr)
        if not Settings.FriendCheck then return false end
        local cached = friendCache[plr.UserId]
        if cached ~= nil then return cached end
        if not friendPending[plr.UserId] then
            friendPending[plr.UserId] = true
            task.spawn(function()
                local ok, result = pcall(player.IsFriendsWith, player, plr.UserId)
                if ok then friendCache[plr.UserId] = (result == true) end
                friendPending[plr.UserId] = nil
            end)
        end
        return true
    end

    -- explicit = the person was picked by hand, so team/friend/state filters do not apply.
    local function eligible(plr, explicit)
        if not plr or plr == player or plr.Parent ~= Players then return false end
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp) or hum.Health <= 0 then return false end
        if Settings.ForceFieldCheck and char:FindFirstChildOfClass("ForceField") then return false end
        if explicit then return true, hum, hrp end
        for _, name in ipairs(Settings.IgnoreTargets) do
            if plr.Name == name then return false end
        end
        if isFriend(plr) then return false end
        if Settings.TeamCheck and player.Team and plr.Team == player.Team then return false end
        if plr.Team and not Settings.TargetTeams[plr.Team.Name] then return false end
        if not API.PassesInmateStateFilter(plr) then return false end
        return true, hum, hrp
    end

    -- Nearest first. Distance is root part to root part.
    local function scan()
        local out = {}
        local _, _, root = myParts()
        if not root then return out end
        local origin = root.Position
        for _, plr in ipairs(Players:GetPlayers()) do
            local ok, hum, hrp = eligible(plr, false)
            if ok then
                local d = (hrp.Position - origin).Magnitude
                if d == d then out[#out + 1] = { plr = plr, hum = hum, hrp = hrp, dist = d } end
            end
        end
        table.sort(out, function(a, b) return a.dist < b.dist end)
        return out
    end

    -- A drop in the victim's health shortly after our swing is logged with the distance of
    -- that swing. Damage from other sources can be mistaken for ours, so it is an estimate.
    local fired = setmetatable({}, { __mode = "k" })

    local function noteHit(plr, hum, now)
        local rec = fired[plr]
        if rec and now - rec.t <= HIT_WINDOW and hum.Health < rec.health then
            M.LastHit = rec.dist
            if rec.dist > M.MaxHit then M.MaxHit = rec.dist end
            fired[plr] = nil
        end
    end

    local function swing(plr, hum, dist, now)
        noteHit(plr, hum, now)
        local remote = M.Remote
        if not remote then return false end
        if not pcall(remote.FireServer, remote, plr, ARG_A, ARG_B) then return false end
        fired[plr] = { t = now, dist = dist, health = hum.Health }
        return true
    end

    local function swingTick(list, now)
        local shots = 0
        local stick = M.StickTarget
        local stuckDone = false
        if Settings.MeleeAuraEnabled then
            local range = Settings.MeleeAuraRange
            for _, e in ipairs(list) do
                if e.dist > range or shots >= MAX_HITS_PER_TICK then break end
                if swing(e.plr, e.hum, e.dist, now) then shots += 1 end
                if e.plr == stick then stuckDone = true end
            end
        end
        if stick and not stuckDone then
            local ok, hum, hrp = eligible(stick, Settings.MeleeStickSingle)
            local _, _, root = myParts()
            if ok and root then swing(stick, hum, (hrp.Position - root.Position).Magnitude, now) end
        end
    end

    -- Visuals: a flat ring on the ground at the aura range (local parts under the camera),
    -- a distance tag over the nearest enemies, and a summary line at the top of the screen.
    local Vis = {
        segs = {}, cos = {}, sin = {}, cfs = {}, radius = nil, hot = nil,
        hud = nil, hudText = nil, hudLast = nil, labels = {},
        foot = 3, footAt = 0, bulk = true, shown = false,
    }
    for i = 1, RING_SEGMENTS do
        local a = (i - 1) / RING_SEGMENTS * math.pi * 2
        Vis.cos[i], Vis.sin[i] = math.cos(a), math.sin(a)
    end

    local function clearVisuals()
        for _, p in ipairs(Vis.segs) do pcall(p.Destroy, p) end
        table.clear(Vis.segs)
        Vis.radius, Vis.hot = nil, nil
        if Vis.hud then pcall(Vis.hud.Destroy, Vis.hud) end
        Vis.hud, Vis.hudText, Vis.hudLast = nil, nil, nil
        for plr, l in pairs(Vis.labels) do
            pcall(l.gui.Destroy, l.gui)
            Vis.labels[plr] = nil
        end
        Vis.shown = false
    end

    local function ensureRing(radius, hot)
        local cam = workspace.CurrentCamera
        if not cam then return false end
        local first = Vis.segs[1]
        if not first or first.Parent ~= cam then
            for _, p in ipairs(Vis.segs) do pcall(p.Destroy, p) end
            table.clear(Vis.segs)
            Vis.radius, Vis.hot = nil, nil
            for i = 1, RING_SEGMENTS do
                local p = Instance.new("Part")
                p.Anchored = true
                p.CanCollide = false
                p.CanQuery = false
                p.CanTouch = false
                p.CastShadow = false
                p.Material = Enum.Material.Neon
                p.Transparency = 0.2
                p.Parent = cam
                Vis.segs[i] = p
            end
        end
        if Vis.radius ~= radius then
            local chord = 2 * radius * math.sin(math.pi / RING_SEGMENTS) + 0.15
            for _, p in ipairs(Vis.segs) do p.Size = Vector3.new(0.35, 0.12, chord) end
            Vis.radius = radius
        end
        if Vis.hot ~= hot then
            local c = hot and COLOR_HOT or COLOR_IDLE
            for _, p in ipairs(Vis.segs) do p.Color = c end
            Vis.hot = hot
        end
        return true
    end

    local function placeRing(center)
        local R = Vis.radius
        local cfs = Vis.cfs
        for i = 1, RING_SEGMENTS do
            local c, s = Vis.cos[i], Vis.sin[i]
            local pos = center + Vector3.new(c * R, 0, s * R)
            cfs[i] = CFrame.lookAt(pos, pos + Vector3.new(-s, 0, c))
        end
        if Vis.bulk then
            if pcall(workspace.BulkMoveTo, workspace, Vis.segs, cfs, Enum.BulkMoveMode.FireCFrameChanged) then
                return
            end
            Vis.bulk = false
        end
        for i, p in ipairs(Vis.segs) do p.CFrame = cfs[i] end
    end

    local function ensureHud()
        if Vis.hud and Vis.hud.Parent then return end
        local gui = Instance.new("ScreenGui")
        gui.Name = "MeleeHud"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 5
        local label = Instance.new("TextLabel")
        label.AnchorPoint = Vector2.new(0.5, 0)
        label.Position = UDim2.new(0.5, 0, 0, 58)
        label.Size = UDim2.fromOffset(340, 62)
        label.BackgroundColor3 = Color3.new(0, 0, 0)
        label.BackgroundTransparency = 0.45
        label.BorderSizePixel = 0
        label.TextColor3 = Color3.new(1, 1, 1)
        label.TextSize = 14
        label.Font = Enum.Font.GothamMedium
        label.TextWrapped = true
        label.Active = false
        Instance.new("UICorner", label).CornerRadius = UDim.new(0, 8)
        label.Parent = gui
        gui.Parent = playerGui
        Vis.hud, Vis.hudText, Vis.hudLast = gui, label, nil
    end

    local function updateLabels(list, range)
        local used = {}
        local shown = 0
        for _, e in ipairs(list) do
            if shown >= LABEL_MAX or e.dist > LABEL_REACH then break end
            shown += 1
            used[e.plr] = true
            local l = Vis.labels[e.plr]
            if not (l and l.gui.Parent) then
                local bb = Instance.new("BillboardGui")
                bb.Name = "MeleeDist"
                bb.AlwaysOnTop = true
                bb.LightInfluence = 0
                bb.Size = UDim2.fromOffset(96, 22)
                bb.StudsOffset = Vector3.new(0, 3.6, 0)
                local t = Instance.new("TextLabel")
                t.Size = UDim2.fromScale(1, 1)
                t.BackgroundTransparency = 1
                t.Font = Enum.Font.GothamBold
                t.TextSize = 14
                t.TextStrokeTransparency = 0.3
                t.Parent = bb
                bb.Adornee = e.hrp
                bb.Parent = playerGui
                l = { gui = bb, text = t }
                Vis.labels[e.plr] = l
            end
            if l.gui.Adornee ~= e.hrp then l.gui.Adornee = e.hrp end
            l.text.Text = string.format("%.1f st", e.dist)
            l.text.TextColor3 = e.dist <= range and COLOR_IDLE or Color3.new(1, 1, 1)
        end
        for plr, l in pairs(Vis.labels) do
            if not used[plr] then
                pcall(l.gui.Destroy, l.gui)
                Vis.labels[plr] = nil
            end
        end
    end

    local function render(list, now)
        local char, _, root = myParts()
        if not root then
            if Vis.shown then clearVisuals() end
            return
        end
        local range = Settings.MeleeAuraRange
        local inRange = 0
        for _, e in ipairs(list) do
            if e.dist > range then break end
            inRange += 1
        end

        if now - Vis.footAt > FOOT_REFRESH then
            Vis.footAt = now
            local ok, cf, size = pcall(char.GetBoundingBox, char)
            if ok and cf then
                Vis.foot = math.clamp(root.Position.Y - (cf.Position.Y - size.Y / 2), 0, 8)
            end
        end
        if ensureRing(range, inRange > 0) then
            placeRing(root.Position - Vector3.new(0, Vis.foot - 0.15, 0))
        end

        ensureHud()
        local nearest = list[1]
        local lines = {
            string.format("근접 오라 %s · 범위 %.1f · 범위 안 %d명",
                Settings.MeleeAuraEnabled and "켜짐" or "꺼짐", range, inRange),
            nearest and string.format("가장 가까운 적: %s %.1f (%s)",
                nearest.plr.DisplayName, nearest.dist, nearest.dist <= range and "범위 안" or "범위 밖")
                or "가장 가까운 적: 없음",
            M.MaxHit > 0 and string.format("확인된 최대 타격 거리 %.1f · 마지막 %.1f", M.MaxHit, M.LastHit)
                or "타격 거리: 아직 확인 전",
        }
        if M.StickTarget then lines[#lines + 1] = "붙는 중: " .. M.StickTarget.DisplayName end
        local text = table.concat(lines, "\n")
        if text ~= Vis.hudLast then
            Vis.hudLast = text
            Vis.hudText.Text = text
            Vis.hudText.Size = UDim2.fromOffset(340, 18 * #lines + 8)
        end

        updateLabels(list, range)
        Vis.shown = true
    end

    local acc = 0
    RunService.Heartbeat:Connect(function(dt)
        local aura = Settings.MeleeAuraEnabled
        local active = aura or M.StickTarget ~= nil
        local show = Settings.MeleeShowRange and (aura or Settings.MeleePreview or M.Mode == "stick")
        if not (active or show) then
            if Vis.shown then clearVisuals() end
            M.List = {}
            return
        end
        local list = scan()
        M.List = list
        local now = os.clock()
        acc += dt
        if active and acc >= math.max(Settings.MeleeInterval, 0.02) then
            acc = 0
            swingTick(list, now)
        end
        if show then
            render(list, now)
        elseif Vis.shown then
            clearVisuals()
        end
    end)

    -- Stick-kill: attach inside the nearest eligible enemy (or the picked one), swing until
    -- it dies, then move on. A target whose health does not drop for STALL_SECONDS is skipped.
    local session = 0
    local skip = setmetatable({}, { __mode = "k" })

    local function pickStick()
        if Settings.MeleeStickSingle then
            local plr = M.Target and Players:FindFirstChild(M.Target)
            if plr and plr:IsA("Player") and eligible(plr, true) then return plr end
            return nil
        end
        local now = os.clock()
        for _, e in ipairs(scan()) do
            local until_ = skip[e.plr]
            if not (until_ and until_ > now) then return e.plr end
        end
        return nil
    end

    local function releaseStick()
        M.StickTarget = nil
        Body.Stop("melee")
    end

    local function runStick(token)
        while session == token do
            local plr = myParts() and pickStick() or nil
            if not plr then
                releaseStick()
                task.wait(0.4)
                continue
            end

            Body.Start(plr, "melee")
            M.StickTarget = plr
            local _, firstHum = eligible(plr, Settings.MeleeStickSingle)
            local lastHealth = firstHum and firstHum.Health or 0
            local lastProgress = os.clock()

            while session == token do
                RunService.Heartbeat:Wait()
                if session ~= token then break end
                if not myParts() then break end
                local ok, hum = eligible(plr, Settings.MeleeStickSingle)
                if not ok then break end
                local now = os.clock()
                if hum.Health < lastHealth then lastProgress = now end
                lastHealth = hum.Health
                if now - lastProgress > STALL_SECONDS then
                    skip[plr] = now + SKIP_SECONDS
                    break
                end
            end
            releaseStick()
        end
    end

    function M.StartStick()
        if not M.Remote then
            notify("근접", "meleeEvent 리모트를 찾지 못했습니다.", "Error")
            return false
        end
        if Settings.MeleeStickSingle and not M.Target then
            notify("근접", "처치할 플레이어를 먼저 선택하세요.", "Error")
            return false
        end
        if API.Arrest and API.Arrest.State.Mode then
            notify("근접", "체포 루프가 켜져 있습니다. 먼저 끄세요.", "Error")
            return false
        end
        if M.Mode then M.StopStick() end
        local _, _, root = myParts()
        M.Home = root and root.CFrame or nil
        M.Mode = "stick"
        session += 1
        task.spawn(runStick, session)
        return true
    end

    function M.StopStick()
        if not M.Mode then return end
        M.Mode = nil
        session += 1
        releaseStick()
        local char, _, root = myParts()
        if char and root and M.Home then
            pcall(function() char:PivotTo(M.Home) end)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        M.Home = nil
    end

    function M.ResetHits()
        M.MaxHit, M.LastHit = 0, 0
    end

    API.Melee = {
        State = M,
        StartStick = M.StartStick,
        StopStick = M.StopStick,
        ResetHits = M.ResetHits,
        ClearVisuals = clearVisuals,
    }
end

do
    local Track = API.Track
    local Body = API.Body
    local AR = { Mode = nil, Target = nil, OnStop = nil }

    local REARREST_SECONDS = 30
    local FAIL_RETRY_SECONDS = 5
    local FAIL_LIMIT = 3
    local STEP_DELAY = 0.35
    local SCAN_DELAY = 0.5
    local TARGET_REARREST_SECONDS = 1
    local TARGET_FAIL_RETRY_SECONDS = 0.75
    local SETTLE_MIN, SETTLE_MAX, SETTLE_PAD = 0.08, 0.4, 0.05
    local STAND_OFFSET = Vector3.new(0, 0, 2.5)
    local ATTEMPTS = 8
    local ATTEMPT_GAP = 0.2

    -- How "arrested" is recognised is NOT known for this game build. These are guesses that
    -- fire only on a change measured during our own attempts; ArrestDebug prints which one.
    local TRACKED_ATTRS = { "Hostile", "Trespassing" }
    local CUFF_WORDS = { "arrest", "cuff" }

    local function currentMode()
        return Settings.ArrestSingle and "player" or "teams"
    end

    local session = 0
    local holdUntil = {}
    local failCount = {}
    local home = nil

    Players.PlayerRemoving:Connect(function(plr)
        holdUntil[plr.UserId] = nil
        failCount[plr.UserId] = nil
    end)

    -- An inmate is only worth a trip while carrying Hostile and/or Trespassing. The two
    -- filter toggles narrow that; with both off, either state qualifies.
    local function inmateHasState(plr)
        local char = plr.Character
        if not char then return false end
        local hostile = char:GetAttribute("Hostile") and true or false
        local trespass = char:GetAttribute("Trespassing") and true or false
        if Settings.HostileCheck and Settings.TrespassCheck then return hostile or trespass end
        if Settings.HostileCheck then return hostile end
        if Settings.TrespassCheck then return trespass end
        return hostile or trespass
    end

    local function matchesMode(plr, mode)
        if mode == "player" then return AR.Target ~= nil and plr.Name == AR.Target end
        local team = plr.Team and plr.Team.Name
        if team == "Inmates" then return Settings.ArrestInmates == true and inmateHasState(plr) end
        if team == "Criminals" then return Settings.ArrestCriminals == true end
        return false
    end

    local function arrestable(plr, mode, now)
        if plr == player or plr.Parent ~= Players then return false end
        local hold = holdUntil[plr.UserId]
        if hold and now < hold then return false end
        if not matchesMode(plr, mode) then return false end
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local arm = char and char:FindFirstChild("Left Arm")
        return hum ~= nil and hum.Health > 0 and arm ~= nil and arm:IsA("BasePart")
    end

    local function pickTarget(mode)
        local now = os.clock()
        if mode == "player" then
            local plr = AR.Target and Players:FindFirstChild(AR.Target)
            if plr and plr:IsA("Player") and arrestable(plr, mode, now) then return plr end
            return nil
        end
        local best
        for _, plr in ipairs(Players:GetPlayers()) do
            if arrestable(plr, mode, now) and (not best or plr.UserId < best.UserId) then
                best = plr
            end
        end
        return best
    end

    local function hasCuffMark(char)
        for _, child in ipairs(char:GetChildren()) do
            local n = child.Name:lower()
            for _, w in ipairs(CUFF_WORDS) do
                if n:find(w, 1, true) then return true end
            end
        end
        for name in pairs(char:GetAttributes()) do
            local n = name:lower()
            for _, w in ipairs(CUFF_WORDS) do
                if n:find(w, 1, true) then return true end
            end
        end
        return false
    end

    local function snapshot(plr)
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (char and hum) then return nil end
        local attrs = {}
        for _, name in ipairs(TRACKED_ATTRS) do attrs[name] = char:GetAttribute(name) and true or false end
        return { char = char, hum = hum, team = plr.Team, attrs = attrs, cuffed = hasCuffMark(char), jumps = Body.Jumps }
    end

    -- Returns the name of the first change that looks like "this player just got arrested".
    local function arrestSignal(plr, snap)
        if plr.Team ~= snap.team then return "team" end
        local char = plr.Character
        if char ~= snap.char then return "respawn" end
        if char then
            if not snap.cuffed and hasCuffMark(char) then return "cuff" end
            for _, name in ipairs(TRACKED_ATTRS) do
                if snap.attrs[name] and not char:GetAttribute(name) then return "state:" .. name end
            end
        end
        if Body.Jumps > snap.jumps then return "teleport" end
        return nil
    end

    local function stillThere(plr)
        if plr.Parent ~= Players then return false end
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local arm = char and char:FindFirstChild("Left Arm")
        return hum ~= nil and hum.Health > 0 and arm ~= nil and arm:IsA("BasePart")
    end

    local function teleportBeside(plr)
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if not (myRoot and hrp) then return false end
        local velocity = Track.update(hrp, os.clock())
        local spot = Track.lead(hrp.Position, velocity, Track.leadSeconds(1))
        if not Track.isSane(spot) then return false end
        myChar:PivotTo(CFrame.new(spot + STAND_OFFSET))
        myRoot.AssemblyLinearVelocity = Vector3.zero
        myRoot.AssemblyAngularVelocity = Vector3.zero
        return true
    end

    -- Sticks inside the target (or, with ArrestStick off, teleports beside it every attempt),
    -- repeats the two remote calls until an arrest signal shows up or the attempts run out.
    -- Returns "arrested" + signal, "done" (calls went through, no signal seen), "stale",
    -- "stopped" or "failed".
    local function arrestOne(token, plr)
        local interact = API.Remotes.InteractWithItem
        local arrest = API.Remotes.ArrestPlayer
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
        if not (interact and arrest and myRoot and hrp) then return "failed" end
        local snap = snapshot(plr)
        if not snap then return "failed" end

        local stick = Settings.ArrestStick
        if stick then
            if not Body.Start(plr, "arrest") then return "failed" end
        elseif not teleportBeside(plr) then
            return "failed"
        end

        task.wait(math.clamp((Track.pingSeconds() or 0.1) + SETTLE_PAD, SETTLE_MIN, SETTLE_MAX))

        local anyOk = false
        for attempt = 1, ATTEMPTS do
            if session ~= token then return "stopped" end
            local signal = arrestSignal(plr, snap)
            if signal then return "arrested", signal end
            if snap.hum.Health <= 0 or not stillThere(plr) then return "stale" end
            if not stick and attempt > 1 and not teleportBeside(plr) then return "failed" end

            local arm = plr.Character:FindFirstChild("Left Arm")
            local okInteract = pcall(interact.InvokeServer, interact, arm)
            if session ~= token then return "stopped" end
            local okArrest, returned = pcall(arrest.InvokeServer, arrest, plr, 1)
            if session ~= token then return "stopped" end
            if Settings.ArrestDebug then
                warn("[Hoshino 체포]", plr.Name, "시도", attempt, "interact:", okInteract,
                    "arrest:", okArrest, typeof(returned), tostring(returned))
            end
            if okInteract and okArrest then anyOk = true end

            task.wait(ATTEMPT_GAP)
            signal = arrestSignal(plr, snap)
            if signal then return "arrested", signal end
        end
        return anyOk and "done" or "failed"
    end

    local function stopSession()
        if not AR.Mode then return end
        AR.Mode = nil
        session += 1
        Body.Stop("arrest")
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root and home then
            pcall(function() char:PivotTo(home) end)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        home = nil
    end

    local function runSession(token)
        while session == token do
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local plr = hum and hum.Health > 0 and pickTarget(currentMode()) or nil
            if not plr then
                task.wait(SCAN_DELAY)
                continue
            end

            local result, signal = arrestOne(token, plr)
            if session ~= token then break end
            Body.Stop("arrest")

            local id = plr.UserId
            local single = currentMode() == "player"
            if result == "arrested" then
                failCount[id] = nil
                holdUntil[id] = os.clock() + REARREST_SECONDS
                if Settings.ArrestDebug then warn("[Hoshino 체포] 체포 확인:", plr.Name, "신호:", signal) end
                notify("체포", plr.DisplayName .. " 체포 확인.", "Success")
            elseif result == "done" then
                failCount[id] = nil
                holdUntil[id] = os.clock() + (single and TARGET_REARREST_SECONDS or REARREST_SECONDS)
            elseif result == "failed" then
                if single then
                    holdUntil[id] = os.clock() + TARGET_FAIL_RETRY_SECONDS
                else
                    local fails = (failCount[id] or 0) + 1
                    if fails >= FAIL_LIMIT then
                        failCount[id] = nil
                        holdUntil[id] = os.clock() + REARREST_SECONDS
                    else
                        failCount[id] = fails
                        holdUntil[id] = os.clock() + FAIL_RETRY_SECONDS
                    end
                end
            end
            task.wait(STEP_DELAY)
        end
    end

    local function startSession()
        if not (API.Remotes.InteractWithItem and API.Remotes.ArrestPlayer) then
            notify("체포", "체포 리모트(InteractWithItem, ArrestPlayer)를 찾지 못했습니다.", "Error")
            return false
        end
        if not (Settings.ArrestInmates or Settings.ArrestCriminals or Settings.ArrestSingle) then
            notify("체포", "죄수 전체, 탈옥수 전체, 선택한 한 명 중 하나를 먼저 켜세요.", "Error")
            return false
        end
        if currentMode() == "player" and not AR.Target then
            notify("체포", "체포할 플레이어를 먼저 선택하세요.", "Error")
            return false
        end
        if API.Melee and API.Melee.State.Mode then
            notify("체포", "붙어서 처치가 켜져 있습니다. 먼저 끄세요.", "Error")
            return false
        end
        if AR.Mode then stopSession() end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        home = root and root.CFrame or nil
        AR.Mode = "loop"
        session += 1
        task.spawn(runSession, session)
        return true
    end

    -- One-shot arrest of the picked player. Team rules: Inmates only while carrying the
    -- Hostile / Trespassing state (same filter as the loop), Criminals with no condition,
    -- any other team is refused. Returns true when an attempt was started.
    local function runOnce(token, plr)
        local result, signal = arrestOne(token, plr)
        if session ~= token then return end
        Body.Stop("arrest")
        if result == "arrested" then
            if Settings.ArrestDebug then warn("[Hoshino 체포] 체포 확인:", plr.Name, "신호:", signal) end
            notify("체포", plr.DisplayName .. " 체포 확인.", "Success")
        elseif result == "done" then
            notify("체포", plr.DisplayName .. ": 호출은 성공했지만 체포 신호는 보지 못했습니다.", "Warning")
        elseif result == "stale" then
            notify("체포", plr.DisplayName .. ": 대상이 사라졌거나 죽었습니다.", "Error")
        else
            notify("체포", plr.DisplayName .. ": 체포에 실패했습니다.", "Error")
        end
        stopSession()
        if AR.OnStop then pcall(AR.OnStop) end
    end

    local function arrestOnce()
        if not (API.Remotes.InteractWithItem and API.Remotes.ArrestPlayer) then
            notify("체포", "체포 리모트(InteractWithItem, ArrestPlayer)를 찾지 못했습니다.", "Error")
            return false
        end
        if AR.Mode == "loop" then
            notify("체포", "루프 체포가 켜져 있습니다. 먼저 끄세요.", "Error")
            return false
        end
        if AR.Mode == "once" then
            notify("체포", "이미 한 번 체포 진행 중입니다.", "Error")
            return false
        end
        if not AR.Target then
            notify("체포", "체포할 플레이어를 먼저 선택하세요.", "Error")
            return false
        end
        if API.Melee and API.Melee.State.Mode then
            notify("체포", "붙어서 처치가 켜져 있습니다. 먼저 끄세요.", "Error")
            return false
        end
        local plr = Players:FindFirstChild(AR.Target)
        if not (plr and plr:IsA("Player") and plr ~= player) then
            notify("체포", "선택한 플레이어가 서버에 없습니다.", "Error")
            return false
        end
        if not stillThere(plr) then
            notify("체포", plr.DisplayName .. ": 캐릭터가 없거나 죽었습니다.", "Error")
            return false
        end
        local team = plr.Team and plr.Team.Name
        if team == "Inmates" then
            if not inmateHasState(plr) then
                notify("체포", plr.DisplayName .. ": 적대·무단 침입 상태가 없어서 가지 않습니다.", "Warning")
                return false
            end
        elseif team ~= "Criminals" then
            notify("체포", plr.DisplayName .. ": 죄수·탈옥수 팀이 아니라 체포하지 않습니다.", "Error")
            return false
        end

        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        home = root and root.CFrame or nil
        AR.Mode = "once"
        session += 1
        task.spawn(runOnce, session, plr)
        return true
    end

    API.Arrest = {
        State = AR,
        Start = startSession,
        Stop = stopSession,
        Once = arrestOnce,
    }
end

do
    local DS = {
        Enabled = false,
        OnlyWeapon = true,
        Saved = nil,
        Pending = false,
        DiedAt = 0,
        WeaponAt = 0,
    }

    local WEAPON_WINDOW_SECONDS = 5
    local HOLD_SECONDS = 1.5
    local SNAP_DISTANCE = 3
    local MAX_COORD = 1e5

    local function savedPositionIsUsable(cf)
        local p = cf.Position
        if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z or p.Magnitude > MAX_COORD then return false end
        return p.Y > workspace.FallenPartsDestroyHeight + 10
    end

    local function onKillFeedEntry(entry)
        if not entry:IsA("IntValue") then return end
        local _, _, victim, weapon = entry.Name:match("^(.-)%s*%(@(.-)%)%s*killed%s+(.-)%s+with%s+(.+)$")
        if not victim or not weapon then return end
        if victim == player.DisplayName or victim == player.Name then
            DS.WeaponAt = os.clock()
        end
    end

    task.spawn(function()
        local folder = ReplicatedStorage:WaitForChild("Killfeed", 10)
        if folder then folder.ChildAdded:Connect(onKillFeedEntry) end
    end)

    local function watchCharacter(char)
        local hum = char:WaitForChild("Humanoid", 10)
        local root = char:WaitForChild("HumanoidRootPart", 10)
        if not hum or not root then return end

        local lastCF = root.CFrame
        local dead = false
        local beat = RunService.Heartbeat:Connect(function()
            if root.Parent and hum.Health > 0 then lastCF = root.CFrame end
        end)

        local function onDeath()
            if dead then return end
            dead = true
            beat:Disconnect()
            local cf = root.Parent and root.CFrame or lastCF
            if savedPositionIsUsable(cf) then
                DS.Saved = cf
                DS.DiedAt = os.clock()
                DS.Pending = true
            else
                DS.Pending = false
            end
        end

        hum.HealthChanged:Connect(function(health)
            if health <= 0 then onDeath() end
        end)
        hum.Died:Connect(onDeath)
        char.AncestryChanged:Connect(function()
            if not char.Parent then beat:Disconnect() end
        end)
    end

    if player.Character then task.spawn(watchCharacter, player.Character) end
    player.CharacterAdded:Connect(watchCharacter)

    player.CharacterAdded:Connect(function(char)
        if not DS.Enabled or not DS.Pending then return end
        DS.Pending = false
        local target = DS.Saved
        if not target then return end
        if DS.OnlyWeapon and math.abs(DS.WeaponAt - DS.DiedAt) > WEAPON_WINDOW_SECONDS then return end

        local root = char:WaitForChild("HumanoidRootPart", 5)
        if not root then return end

        char:PivotTo(target)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero

        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < HOLD_SECONDS and char.Parent and player.Character == char do
                RunService.Heartbeat:Wait()
                if not API.IsAcquiringWeapon() and (root.Position - target.Position).Magnitude > SNAP_DISTANCE then
                    char:PivotTo(target)
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end)
    end)

    API.DeathSpawn = {
        State = DS,
        SetEnabled = function(v) DS.Enabled = v == true end,
        SetOnlyWeapon = function(v) DS.OnlyWeapon = v == true end,
    }
end

local S = API.Aura.S

local EMPTY_LABEL = "— 없음 —"

-- 홈 탭에 표시할 내용. 비워 둔 항목은 빈 영역으로 표시되고, 채우면 그대로 나타납니다.
-- Changelog / Notes 형식: { { Title = "", Content = "" }, ... }
local HomeInfo = {
    Description = [==[『 SYSTEM DIRECTORY 』

01 › 사일런트 에임
02 › 자동 쏘기
03 › 자동 체포
04 › 자동 킬
05 › 자동 주먹질
06 › 자동 무기 획득
07 › 총기 모드
08 › 총기 빠른 교체
09 › 히트박스 확장
10 › 비행
11 › 이동 속도
12 › 벽 통과
13 › 무한 점프
14 › 무한 스태미나
15 › 앉기 방지
16 › 테이저 무효화
17 › 회전
18 › 투명화
19 › 외형 변경
20 › 죽은 자리 스폰
21 › 차량 호출
22 › 차량 개조
23 › 플레이어 표시
24 › 카메라 시야각
25 › 환경 효과
26 › 아우라
27 › 무기 색상 · 재질 · 텍스처
28 › 탄 색상
29 › 효과음
30 › 킬 화면 효과
31 › 킬 · 타격 로그

『 END OF DIRECTORY 』]==],
    Version = "6.8",
    Changelog = {},
    Notes = {},
}

API.Speed = { State = { Enabled = false, Value = 16 }, Limit = { Min = 0, Max = 500 } }

do
    local SP = API.Speed
    local current, original, conn

    local function humanoid()
        local char = player.Character
        return char and char:FindFirstChildOfClass("Humanoid") or nil
    end

    function SP.Sanitize(v)
        v = tonumber(v)
        if v == nil or v ~= v or v == math.huge or v == -math.huge then return nil end
        return math.clamp(v, SP.Limit.Min, SP.Limit.Max)
    end

    function SP.SetValue(v)
        local clean = SP.Sanitize(v)
        if clean == nil then return false end
        SP.State.Value = clean
        return true, clean
    end

    function SP.GetDefault()
        if original ~= nil then return original end
        local hum = humanoid()
        if hum and not SP.State.Enabled then return hum.WalkSpeed end
        return 16
    end

    local function release()
        if current and current.Parent and original ~= nil then current.WalkSpeed = original end
        current, original = nil, nil
    end

    local function step()
        local hum = humanoid()
        if not hum or hum.Health <= 0 then return end
        if hum ~= current then current, original = hum, hum.WalkSpeed end
        if hum.WalkSpeed ~= SP.State.Value then hum.WalkSpeed = SP.State.Value end
    end

    function SP.SetEnabled(on)
        on = on == true
        SP.State.Enabled = on
        if on then
            if not conn then conn = RunService.Stepped:Connect(step) end
            step()
        else
            if conn then conn:Disconnect(); conn = nil end
            release()
        end
    end
end

local Icon = { failed = {}, swapped = {}, tabs = {}, missingTabs = {}, registryFound = nil }

Icon.alt = {
    sparkle = { "sparkles", "star" },
    home    = { "house" },
    target  = { "crosshair" },
    sword   = { "swords", "crosshair" },
    skull   = { "ghost" },
    shield  = { "shield-check", "lock" },
    car     = { "truck" },
    user    = { "person" },
}

-- 마지막 후보들(bolt, users, eye, info 등)은 이 스크립트가 이미 예외 없이 쓰던 이름입니다.
Icon.roles = {
    home   = { "home", "house", "info" },
    visual = { "sparkle", "sparkles", "eye", "star" },
    aim    = { "target", "crosshair", "eye" },
    player = { "user", "users" },
    catalog = { "grid", "star" },
    weapon = { "sword", "swords", "crosshair", "bolt" },
    car    = { "car", "truck", "bolt" },
    effect = { "star", "bell", "bolt" },
    kill   = { "skull", "ghost", "bolt" },
    arrest = { "shield", "shield-check", "lock", "users" },
}

function Icon.probe(name)
    for _, field in ipairs({ "Icons", "IconSet", "IconList", "IconMap" }) do
        local ok, reg = pcall(function() return LiquidGlass[field] end)
        if ok and type(reg) == "table" then
            Icon.registryFound = true
            if reg[name] ~= nil then return true end
            for _, v in pairs(reg) do if v == name then return true end end
            return false
        end
    end
    for _, method in ipairs({ "HasIcon", "IconExists", "IsIcon" }) do
        local ok, fn = pcall(function() return LiquidGlass[method] end)
        if ok and type(fn) == "function" then
            local ok2, res = pcall(fn, LiquidGlass, name)
            if ok2 and type(res) == "boolean" then
                Icon.registryFound = true
                return res
            end
        end
    end
    return nil
end

function Icon.chain(spec)
    local out, seen = {}, {}
    local function add(n) if n and not seen[n] then seen[n] = true; out[#out + 1] = n end end
    if type(spec) == "table" then
        for _, n in ipairs(spec) do add(n) end
    else
        add(spec)
        for _, n in ipairs(Icon.alt[spec] or {}) do add(n) end
    end
    for i, n in ipairs(out) do
        if Icon.probe(n) == true then
            table.remove(out, i)
            table.insert(out, 1, n)
            break
        end
    end
    return out
end

function Icon.pick(name)
    if name == nil then return nil end
    return Icon.chain(name)[1]
end

function Icon.try(spec, make)
    if spec == nil then return make(nil) end
    local first = type(spec) == "table" and spec[1] or spec
    for _, candidate in ipairs(Icon.chain(spec)) do
        local ok, result = pcall(make, candidate)
        if ok then
            if candidate ~= first then Icon.swapped[#Icon.swapped + 1] = first .. " -> " .. candidate end
            return result, candidate
        end
        Icon.failed[#Icon.failed + 1] = string.format("%s (%s): %s", tostring(first), candidate, tostring(result))
    end
    return make(nil), nil
end

function Icon.report()
    local function line(s) print("[Hoshino][아이콘] " .. s) end
    for _, s in ipairs(Icon.tabs) do line("탭 " .. s) end
    for _, s in ipairs(Icon.swapped) do line("대체됨 " .. s) end
    for _, s in ipairs(Icon.failed) do warn("[Hoshino][아이콘] 거부됨 " .. s) end
    if Icon.registryFound ~= true then
        local keys = {}
        pcall(function()
            for k in pairs(LiquidGlass) do
                if tostring(k):lower():find("icon") then keys[#keys + 1] = tostring(k) end
            end
        end)
        line("라이브러리에서 아이콘 목록 API를 찾지 못했습니다. 'icon'이 들어간 필드: "
            .. (#keys > 0 and table.concat(keys, ", ") or "없음"))
    end
    if #Icon.missingTabs > 0 then
        notify("아이콘", "아이콘 없이 만들어진 탭: " .. table.concat(Icon.missingTabs, ", "), "Error", 8)
    end
end

local Window = LiquidGlass:CreateWindow({ Title="호시노", Subtitle="프리미엄", Icon="bolt" })

local function addTab(title, role)
    local tab, used = Icon.try(Icon.roles[role] or role, function(icon)
        return Window:AddTab({ Title = title, Icon = icon })
    end)
    Icon.tabs[#Icon.tabs + 1] = string.format("%s = %s", title, used or "(없음)")
    if not used then Icon.missingTabs[#Icon.missingTabs + 1] = title end
    return tab
end


local Ui = {}
local Registry = { off = {} }
local flagSeq = 0

local function newFlag(prefix, key)
    flagSeq += 1
    return prefix .. (key and tostring(key) or "") .. "_" .. flagSeq
end

function Ui.set(option, value)
    if not option then return end
    if type(option.Set) == "function" and pcall(option.Set, option, value, true) then return end
    for _, method in ipairs({ "SetValue", "SetState", "Select" }) do
        local fn = option[method]
        if type(fn) == "function" and pcall(fn, option, value) then return end
    end
end

function Ui.setOptions(dd, labels)
    if not dd then return end
    if type(dd.SetOptions) == "function" and pcall(dd.SetOptions, dd, labels, true) then return end
    for _, method in ipairs({ "SetValues", "UpdateValues" }) do
        local fn = dd[method]
        if type(fn) == "function" and pcall(fn, dd, labels) then return end
    end
end

local function toggle(section, title, opts)
    opts = opts or {}
    local default = opts.default
    if default == nil and opts.key then default = Settings[opts.key] end
    default = default == true
    local flag = newFlag("t", opts.key)
    local handle = Icon.try(opts.icon, function(icon)
        return section:AddToggle({
            Title=title, Description=opts.desc, Icon=icon, IconColor=opts.iconColor,
            Default=default, Flag=flag,
            Callback=function(on)
                if opts.key then Settings[opts.key] = on end
                if opts.apply then opts.apply(on) end
            end,
        })
    end)
    if not default and (opts.key or opts.apply) then Registry.off[#Registry.off + 1] = opts end
    return handle
end

local function slider(section, title, min, max, opts)
    opts = opts or {}
    local default = opts.default
    if default == nil and opts.key then default = Settings[opts.key] end
    return section:AddSlider({
        Title=title, Description=opts.desc, Min=min, Max=max, Step=opts.step, Suffix=opts.suffix,
        Default=default, Flag=newFlag("s", opts.key),
        Callback=function(v)
            if opts.key then Settings[opts.key] = v end
            if opts.apply then opts.apply(v) end
        end,
    })
end

local function stepper(section, title, min, max, opts)
    opts = opts or {}
    local default = opts.default
    if default == nil and opts.key then default = Settings[opts.key] end
    default = math.clamp(math.floor((default or min) + 0.5), min, max)
    return section:AddStepper({
        Title=title, Min=min, Max=max, Default=default, Flag=newFlag("n", opts.key),
        Callback=function(v)
            if opts.key then Settings[opts.key] = v end
            if opts.apply then opts.apply(v) end
        end,
    })
end

local function color(section, title, opts)
    opts = opts or {}
    local default = opts.default
    if default == nil and opts.key then default = Settings[opts.key] end
    return section:AddColorPicker({
        Title=title, Description=opts.desc, Default=default, Flag=newFlag("c", opts.key),
        Callback=function(c)
            if opts.key then Settings[opts.key] = c end
            if opts.apply then opts.apply(c) end
        end,
    })
end

local function text(section, title, placeholder, apply, opts)
    opts = opts or {}
    return section:AddInput({
        Title=title, Description=opts.desc, Placeholder=placeholder, Flag=newFlag("i"), Callback=apply,
    })
end

local function button(section, title, apply, opts)
    opts = opts or {}
    return (Icon.try(opts.icon, function(icon)
        return section:AddButton({
            Title=title, Description=opts.desc, Icon=icon, Style=opts.style, Tooltip=opts.tip, Callback=apply,
        })
    end))
end

local function statRow(section, title, icon, accessory)
    return (Icon.try(icon, function(ic)
        return section:AddButton({ Title = title, Icon = ic, Accessory = accessory })
    end))
end

local function buttons(section, list)
    local function build(strip)
        local out = {}
        for i, entry in ipairs(list) do
            local copy = table.clone(entry)
            copy.Icon = (not strip) and Icon.pick(entry.Icon) or nil
            out[i] = copy
        end
        return out
    end
    local ok, result = pcall(section.AddButtons, section, build(false))
    if ok then return result end
    Icon.failed[#Icon.failed + 1] = "AddButtons: " .. tostring(result)
    return section:AddButtons(build(true))
end

Ui.checks = { HostileCheck = {}, TrespassCheck = {}, syncing = false }

function Ui.setCheck(key, on, except)
    Settings[key] = on
    local handles = Ui.checks[key]
    if not handles then return end
    Ui.checks.syncing = true
    for _, handle in ipairs(handles) do
        if handle ~= except then Ui.set(handle, on) end
    end
    Ui.checks.syncing = false
end

function Ui.checkToggle(section, title, key, desc)
    local handle
    handle = toggle(section, title, {
        key = key, desc = desc,
        apply = function(on)
            if Ui.checks.syncing then return end
            Ui.setCheck(key, on, handle)
        end,
    })
    local handles = Ui.checks[key]
    handles[#handles + 1] = handle
    return handle
end

local Picker = {}
Picker.__index = Picker

local function buildMaps(list)
    local labels, byLabel, byValue = {}, {}, {}
    for _, e in ipairs(list) do
        labels[#labels + 1] = e[1]
        byLabel[e[1]] = e[2]
        byValue[e[2]] = e[1]
    end
    if #labels == 0 then labels[1] = EMPTY_LABEL end
    return labels, byLabel, byValue
end

function Picker.single(section, title, list, default, onChange, opts)
    opts = opts or {}
    local self = setmetatable({
        multi = false, title = title, list = list, silent = false,
        onChange = onChange or function() end,
    }, Picker)
    local labels, byLabel, byValue = buildMaps(list)
    self.byLabel, self.byValue = byLabel, byValue
    if default ~= nil and byValue[default] ~= nil then
        self.value = default
    elseif list[1] then
        self.value = list[1][2]
    end
    local defaultLabel = (self.value ~= nil and byValue[self.value]) or labels[1]
    local function callback(label)
        if self.silent then return end
        local v = self.byLabel[label]
        if v == nil then return end
        self.value = v
        self.onChange(v)
    end
    if opts.segmented then
        self.dropdown = section:AddSegmented({
            Title=title, Options=labels, Default=defaultLabel, Flag=newFlag("g"), Callback=callback,
        })
    else
        local flag = newFlag("d")
        self.dropdown = (Icon.try(opts.icon, function(icon)
            return section:AddDropdown({
                Title=title, Description=opts.desc, Icon=icon, IconColor=opts.iconColor,
                Options=labels, Values=labels, Default=defaultLabel,
                Searchable=opts.searchable, Placeholder=opts.placeholder,
                Flag=flag, Callback=callback,
            })
        end))
    end
    return self
end

function Picker.multi(section, title, list, defaults, onChange, opts)
    opts = opts or {}
    local self = setmetatable({
        multi = true, title = title, list = list, silent = false, set = {},
        onChange = onChange or function() end,
    }, Picker)
    local labels, byLabel, byValue = buildMaps(list)
    self.byLabel, self.byValue = byLabel, byValue
    local defaultLabels = {}
    for _, v in ipairs(defaults or {}) do
        if byValue[v] ~= nil then
            self.set[v] = true
            defaultLabels[#defaultLabels + 1] = byValue[v]
        end
    end
    local flag = newFlag("m")
    local function build(icon, withDefault)
        return section:AddDropdown({
            Title=title, Description=opts.desc, Icon=icon, IconColor=opts.iconColor,
            Options=labels, Values=labels, Multi=true, Default=withDefault and defaultLabels or nil,
            Searchable=opts.searchable, Placeholder=opts.placeholder,
            Flag=flag, Callback=function(arg) self:receive(arg) end,
        })
    end
    self.dropdown = (Icon.try(opts.icon, function(icon)
        local ok, dd = pcall(build, icon, true)
        if ok then return dd end
        return build(icon, false)
    end))
    return self
end

function Picker:values()
    local out, seen = {}, {}
    for _, e in ipairs(self.list) do
        if self.set[e[2]] then
            out[#out + 1] = e[2]
            seen[e[2]] = true
        end
    end
    local stale = {}
    for v in pairs(self.set) do
        if not seen[v] then stale[#stale + 1] = v end
    end
    table.sort(stale, function(a, b) return tostring(a) < tostring(b) end)
    for _, v in ipairs(stale) do out[#out + 1] = v end
    return out
end

function Picker:summary()
    local names = {}
    for _, e in ipairs(self.list) do
        if self.set[e[2]] then names[#names + 1] = e[1] end
    end
    if #names == 0 then return "선택 없음" end
    return table.concat(names, ", ")
end

function Picker:receive(arg)
    if self.silent then return end
    if type(arg) == "table" then
        local set = {}
        for k, v in pairs(arg) do
            local label
            if type(k) == "number" then label = v elseif v then label = k end
            local value = label ~= nil and self.byLabel[label] or nil
            if value ~= nil then set[value] = true end
        end
        self.set = set
    else
        local value = self.byLabel[arg]
        if value == nil then return end
        if self.set[value] then self.set[value] = nil else self.set[value] = true end
        notify(self.title, "선택: " .. self:summary(), "Info")
    end
    self.onChange(self:values())
end

function Picker:setList(list, preferred)
    local labels, byLabel, byValue = buildMaps(list)
    self.list, self.byLabel, self.byValue = list, byLabel, byValue
    if self.multi then
        Ui.setOptions(self.dropdown, labels)
        return
    end
    local nextValue
    if preferred ~= nil and byValue[preferred] ~= nil then
        nextValue = preferred
    elseif self.value ~= nil and byValue[self.value] ~= nil then
        nextValue = self.value
    elseif list[1] then
        nextValue = list[1][2]
    end
    local changed = nextValue ~= self.value
    self.value = nextValue
    self.silent = true
    Ui.setOptions(self.dropdown, labels)
    Ui.set(self.dropdown, (nextValue ~= nil and byValue[nextValue]) or EMPTY_LABEL)
    self.silent = false
    if changed then self.onChange(nextValue) end
end

local function choice(section, title, list, key, apply, opts)
    return Picker.single(section, title, list, Settings[key], function(v)
        Settings[key] = v
        if apply then apply(v) end
    end, opts)
end

local function assetOf(section, spec)
    local state = { on = false, value = nil }
    toggle(section, spec.toggle, {
        default = false, desc = spec.desc, icon = spec.icon,
        apply = function(on)
            state.on = on
            spec.apply(on, state.value, "toggle")
        end,
    })
    local picker = Picker.single(section, spec.pick, spec.list, spec.default, function(v)
        state.value = v
        spec.apply(state.on, v, "value")
    end, { searchable = #spec.list > 8, placeholder = spec.pick })
    state.value = picker.value
    return picker
end

local function replaceContents(target, values)
    table.clear(target)
    for i, v in ipairs(values) do target[i] = v end
end

local function weaponList()
    local out = {}
    for _, w in ipairs(API.WeaponNames) do out[#out + 1] = { w[2], w[1] } end
    return out
end

local function rosterList()
    local out = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then
            out[#out + 1] = { plr.DisplayName .. " (@" .. plr.Name .. ")", plr.Name }
        end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

local Roster = { pickers = {} }

function Roster.bind(picker)
    Roster.pickers[#Roster.pickers + 1] = picker
    return picker
end

function Roster.refresh()
    local list = rosterList()
    for _, picker in ipairs(Roster.pickers) do picker:setList(list) end
end

function Roster.refreshButton(section, scope)
    return button(section, "서버 플레이어 목록 새로고침", function()
        Roster.refresh()
        notify(scope, "플레이어 목록을 새로고침했습니다.")
    end, { icon = "refresh" })
end

Players.PlayerAdded:Connect(function() task.delay(0.3, Roster.refresh) end)
Players.PlayerRemoving:Connect(function() task.delay(0.3, Roster.refresh) end)

local function nameListControls(section, label, placeholder, setter)
    local typed, picked = "", {}
    local function push()
        local parts = {}
        for _, n in ipairs(picked) do parts[#parts + 1] = n end
        if typed ~= "" then parts[#parts + 1] = typed end
        setter(table.concat(parts, ","))
    end
    Roster.bind(Picker.multi(section, label .. " 선택", rosterList(), {}, function(values)
        picked = values
        push()
    end, { searchable = true, placeholder = "플레이어 검색", icon = "users" }))
    text(section, label .. " 직접 입력", placeholder, function(t)
        typed = tostring(t or "")
        push()
    end, { desc = "서버에 없는 이름도 쉼표로 구분해 입력" })
end

local Tabs = {}
Tabs.Home   = addTab("홈", "home")
Tabs.Aim    = addTab("조준", "aim")
Tabs.Weapon = addTab("무기", "weapon")
Tabs.Kill   = addTab("킬", "kill")
Tabs.Arrest = addTab("체포", "arrest")
Tabs.Player = addTab("플레이어", "player")
Tabs.Catalog = addTab("카탈로그", "catalog")
Tabs.Car    = addTab("차량", "car")
Tabs.Visual = addTab("시각 · 아우라", "visual")
Tabs.Effect = addTab("효과", "effect")

local dashboard = {}

do
    local DashTab = Tabs.Home

    local Welcome = DashTab:AddSection("호시노")
    pcall(function()
        Welcome:AddImage({
            Image = "rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=512&h=512",
            Height = 120, Caption = "Prison Life",
        })
    end)
    Welcome:AddParagraph({
        Title = "안녕하세요, " .. player.DisplayName,
        Content = "모든 기능은 같은 규칙으로 배치되어 있습니다. 켜고 끄는 기능은 토글, 고르는 항목은 드롭다운(여러 개는 다중 선택), 한 번 실행은 버튼입니다.",
    })
    buttons(Welcome, {
        { Title = "UI 규칙", Style = "Primary", Icon = "info", Callback = function()
            Window:Dialog({
                Title = "UI 규칙",
                Content = "마스터 토글은 '… 사용', 드롭다운은 '… 선택'. 항목이 4개 이하면 분할 버튼, 많으면 검색 가능한 드롭다운. 여러 개 고르는 항목은 다중 선택 드롭다운 하나로 통일했습니다.",
                Icon = "info",
                Buttons = { { Title = "닫기", Style = "Primary" } },
            })
        end },
        { Title = "알림 예시", Icon = "bell", Callback = function()
            notify("호시노", "알림은 이런 모양입니다. 오른쪽으로 밀면 닫혀요.", "Info", 5)
        end },
    })

    local function infoParagraph(section, title, content)
        local cfg = { Content = (content ~= nil and content ~= "") and content or " " }
        if title ~= nil and title ~= "" then cfg.Title = title end
        if pcall(section.AddParagraph, section, cfg) then return end
        cfg.Title = cfg.Title or " "
        pcall(section.AddParagraph, section, cfg)
    end

    local function infoList(section, list)
        if type(list) ~= "table" or #list == 0 then return infoParagraph(section, nil, nil) end
        for _, entry in ipairs(list) do infoParagraph(section, entry.Title, entry.Content) end
    end

    local InfoSec = DashTab:AddSection("스크립트 정보")
    infoParagraph(InfoSec, nil, HomeInfo.Description)
    dashboard.version = statRow(InfoSec, "버전", "info", HomeInfo.Version ~= "" and HomeInfo.Version or nil)

    local LogSec = DashTab:AddSection("업데이트 정보")
    infoList(LogSec, HomeInfo.Changelog)

    local Stats = DashTab:AddSection("상태")
    dashboard.players = statRow(Stats, "서버 플레이어 수", "users", tostring(#Players:GetPlayers()))
    dashboard.time = statRow(Stats, "접속 시간", "clock", "0:00")
    dashboard.kill = statRow(Stats, "킬 상태", "bolt", "꺼짐")
    dashboard.arrest = statRow(Stats, "체포 상태", "shield", "꺼짐")
    dashboard.target = statRow(Stats, "현재 조준 대상", "eye", "없음")
    dashboard.fps = Stats:AddProgress({ Title = "프레임", Max = 120, Suffix = " fps", Default = 60 })

    local NotesSec = DashTab:AddSection("기타 정보")
    infoList(NotesSec, HomeInfo.Notes)

    local WindowSec = DashTab:AddSection("창")
    WindowSec:AddKeybind({
        Title = "UI 표시/숨김 키", Description = "모든 LiquidGlass 창을 숨기거나 다시 표시합니다.",
        Default = LiquidGlass.ToggleKey or Enum.KeyCode.RightControl,
        ChangedCallback = function(k) LiquidGlass.ToggleKey = k end,
    })
    pcall(function()
        WindowSec:AddImage({
            Image = LiquidGlass:Avatar(player.UserId, "AvatarBust"), Height = 140, ScaleType = "Fit",
            Caption = player.DisplayName .. "  ·  @" .. player.Name,
        })
    end)

    task.spawn(function()
        local started = os.clock()
        local frames, last = 0, os.clock()
        local conn = RunService.RenderStepped:Connect(function() frames += 1 end)
        while not LiquidGlass:IsUnloaded() do
            task.wait(1)
            local now = os.clock()
            pcall(function()
                dashboard.fps:Set(math.floor(frames / math.max(now - last, 0.001) + 0.5))
                frames, last = 0, now
                local t = math.floor(now - started)
                dashboard.time:SetAccessory(string.format("%d:%02d", t // 60, t % 60))
                dashboard.players:SetAccessory(tostring(#Players:GetPlayers()))
                local mode = API.LoopKill.State.Mode
                dashboard.kill:SetAccessory(mode == "loop" and "루프" or mode == "once" and "한 번" or "꺼짐")
                dashboard.arrest:SetAccessory(API.Arrest.State.Mode == "loop" and "루프" or "꺼짐")
                local part = API.getCurrentTarget()
                local label = "없음"
                if typeof(part) == "Instance" and part.Parent then
                    local model = part:FindFirstAncestorOfClass("Model")
                    local owner = model and Players:GetPlayerFromCharacter(model)
                    label = owner and owner.DisplayName or part.Parent.Name
                end
                dashboard.target:SetAccessory(label)
            end)
        end
        conn:Disconnect()
    end)
end

do
    local AuraTab = Tabs.Visual

    local function withController(fn)
        local c = API.Aura.getController()
        if c then fn(c) end
    end

    local modelList = {}
    for _, m in ipairs(API.Aura.models) do modelList[#modelList + 1] = { m.name, m.id } end

    local AuraSec = AuraTab:AddSection("아우라")
    toggle(AuraSec, "아우라 사용", {
        default = S.enabled, icon = "sparkle",
        apply = function(on)
            S.enabled = on
            withController(function(c) c:applyEnabled(on) end)
        end,
    })
    Picker.single(AuraSec, "아우라 모델 선택", modelList, S.modelId, function(id)
        S.modelId = id
        API.Aura.rebuild()
    end, { searchable = #modelList > 8, placeholder = "모델 선택" })
    slider(AuraSec, "아우라 크기", 0.1, 3, {
        default = S.size, desc = "기본값 1",
        apply = function(v) S.size = v; withController(function(c) c:applySize(v) end) end,
    })
    slider(AuraSec, "애니메이션 속도", 0, 5, {
        default = S.speed, desc = "기본값 1",
        apply = function(v) S.speed = v; withController(function(c) c:applySpeed(v) end) end,
    })
    slider(AuraSec, "발광 강도", 0, 5, {
        default = S.glow, desc = "기본값 1",
        apply = function(v) S.glow = v; withController(function(c) c:applyGlow(v) end) end,
    })

    local ColorSec = AuraTab:AddSection("아우라 색상")
    Picker.single(ColorSec, "색상 모드 선택", {
        {"원래 색상", "Original Color"},
        {"무지개", "Rainbow"},
        {"사용자 지정", "Custom Color"},
        {"그라디언트", "Gradient"},
    }, S.colorMode, function(mode)
        S.colorMode = mode
        withController(function(c) c:setColorMode(mode) end)
    end, { segmented = true })
    slider(ColorSec, "색상 전환 속도", 0, 5, {
        default = S.transition, desc = "기본값 1",
        apply = function(v) S.transition = v; withController(function(c) c.state.transition = v end) end,
    })
    color(ColorSec, "주 색상", {
        default = S.primary,
        apply = function(col) S.primary = col; withController(function(c) c:setColors(col, S.secondary) end) end,
    })
    color(ColorSec, "보조 색상", {
        default = S.secondary,
        apply = function(col) S.secondary = col; withController(function(c) c:setColors(S.primary, col) end) end,
    })
    text(ColorSec, "HEX 코드 입력", "#FF4EA9", function(raw)
        local hex = tostring(raw):gsub("#", ""):upper()
        if #hex ~= 6 then return end
        local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
        if not (r and g and b) then return end
        local col = Color3.fromRGB(r, g, b)
        S.primary = col
        withController(function(c) c:setColors(col, S.secondary) end)
    end, { desc = "주 색상에 적용됩니다" })

    local ConfigSec = AuraTab:AddSection("아우라 설정 파일")
    local pendingName = ""

    local function configEntries()
        local out = {}
        for _, n in ipairs(listConfigs()) do out[#out + 1] = { n, n } end
        return out
    end

    local configPicker = Picker.single(ConfigSec, "설정 파일 선택", configEntries(), nil, nil, {
        searchable = true, placeholder = "설정 파일", icon = "grid",
    })

    local function refreshConfigs(preferred)
        configPicker:setList(configEntries(), preferred)
    end

    text(ConfigSec, "설정 이름 입력", "내_아우라", function(t) pendingName = t end, {
        desc = "비워 두면 선택한 설정에 저장합니다",
    })

    local function serialize()
        return {
            modelId=S.modelId, enabled=S.enabled, size=S.size, speed=S.speed, glow=S.glow,
            colorMode=S.colorMode,
            primary   = { S.primary.R*255,   S.primary.G*255,   S.primary.B*255 },
            secondary = { S.secondary.R*255, S.secondary.G*255, S.secondary.B*255 },
            transition = S.transition,
        }
    end

    local function applyLoaded(d)
        S.modelId    = d.modelId or S.modelId
        S.enabled    = d.enabled ~= false
        S.size       = d.size  or 1
        S.speed      = d.speed or 1
        S.glow       = d.glow  or 1
        S.colorMode  = d.colorMode or "Original Color"
        if d.primary   then S.primary   = Color3.fromRGB(d.primary[1],   d.primary[2],   d.primary[3])   end
        if d.secondary then S.secondary = Color3.fromRGB(d.secondary[1], d.secondary[2], d.secondary[3]) end
        S.transition = d.transition or 1
        API.Aura.rebuild()
    end

    local function confirm(title, content, icon, yesTitle, yesStyle, onYes)
        local ok = pcall(function()
            Window:Dialog({
                Title = title, Content = content, Icon = icon,
                Buttons = {
                    { Title = "취소", Style = "Cancel" },
                    { Title = yesTitle, Style = yesStyle, Callback = onYes },
                },
            })
        end)
        if not ok then onYes() end
    end

    buttons(ConfigSec, {
        { Title = "불러오기", Style = "Primary", Icon = "refresh", Callback = function()
            local selected = configPicker.value
            if not selected then return notify("불러오기 실패", "선택된 설정이 없습니다.", "Error") end
            local data, err = readConfig(selected)
            if not data then return notify("불러오기 실패", tostring(err), "Error") end
            applyLoaded(data)
            notify("불러오기 완료", '설정 "' .. selected .. '"을(를) 적용했습니다.')
        end },
        { Title = "저장", Style = "Success", Icon = "check", Callback = function()
            local name = (pendingName ~= "" and pendingName) or configPicker.value
            if not name then return notify("저장 실패", "설정 이름을 입력하세요.", "Error") end
            local function doSave()
                local ok, err = writeConfig(name, serialize())
                if ok then
                    refreshConfigs(name)
                    notify("저장 완료", '설정 "' .. name .. '"을(를) 저장했습니다.')
                else
                    notify("저장 실패", tostring(err), "Error")
                end
            end
            if isfile(configPath(name)) then
                confirm("덮어쓰기 확인", '설정 "' .. name .. '"이(가) 이미 존재합니다. 덮어쓸까요?', "info", "덮어쓰기", "Primary", doSave)
            else
                doSave()
            end
        end },
        { Title = "삭제", Style = "Destructive", Icon = "trash", Callback = function()
            local target = configPicker.value
            if not target then return notify("삭제 실패", "선택된 설정이 없습니다.", "Error") end
            confirm("삭제 확인", '설정 "' .. target .. '"을(를) 정말 삭제하시겠습니까?', "trash", "삭제", "Destructive", function()
                local ok, err = deleteConfig(target)
                if ok then
                    refreshConfigs()
                    notify("삭제 완료", '설정 "' .. target .. '"을(를) 삭제했습니다.')
                else
                    notify("삭제 실패", tostring(err), "Error")
                end
            end)
        end },
    })
    button(ConfigSec, "설정 파일 새로고침", function()
        refreshConfigs()
        notify("설정 파일", "목록을 새로고침했습니다.")
    end, { icon = "refresh" })
end

do
    local AimTab = Tabs.Aim

    local AimMain = AimTab:AddSection("사일런트 에임")
    toggle(AimMain, "사일런트 에임 사용", { key="Enabled", icon="bolt", desc="E 또는 왼쪽 Ctrl로도 켜기/끄기" })
    toggle(AimMain, "자동 사격", { key="Autoshoot" })
    toggle(AimMain, "벽 관통 사격 (월뱅)", { key="WallbangEnabled" })
    toggle(AimMain, "월뱅 디버그 로그", { key="WallbangDebug", desc="콘솔에 출력합니다" })
    choice(AimMain, "조준 부위 선택", {
        {"머리", "Head"}, {"몸통", "Torso"}, {"루트 파트", "HumanoidRootPart"}, {"무작위", "Random"},
    }, "TargetPart", nil, { segmented = true })
    choice(AimMain, "대상 선정 기준 선택", {
        {"시야각 기준", "FOV"}, {"거리 기준", "Distance"},
    }, "AimMode", nil, { segmented = true })
    choice(AimMain, "후킹 방식 선택", {
        {"Raycast", "Raycast"},
        {"FindPartOnRay", "FindPartOnRay"},
        {"FindPartOnRayWithIgnoreList", "FindPartOnRayWithIgnoreList"},
        {"FindPartOnRayWithWhitelist", "FindPartOnRayWithWhitelist"},
    }, "Method")
    slider(AimMain, "명중 확률", 0, 100, { key="HitChance", step=1, suffix="%" })
    slider(AimMain, "탄 분산", 0, 1, { key="AimSpread", desc="0이면 정중앙" })
    slider(AimMain, "이동 예측 보정", 0, 0.3, { key="AimPrediction", suffix=" 초", desc="보정 전 값, 직접 조절" })
    slider(AimMain, "대상 유지 시간", 0, 1, { key="TargetGrace", suffix=" 초" })
    slider(AimMain, "부드럽게 보정", 0, 1, { key="Smoothing", desc="0이면 즉시" })
    slider(AimMain, "최대 조준 거리", 50, 2000, { key="SilentAimRange", step=10, suffix=" 스터드" })

    local AimCheck = AimTab:AddSection("대상 조건")
    toggle(AimCheck, "벽 뒤 대상 제외", { key="VisibleCheck" })
    toggle(AimCheck, "같은 팀 제외", { key="TeamCheck" })
    toggle(AimCheck, "친구 제외", { key="FriendCheck" })
    toggle(AimCheck, "보호막 대상 제외", { key="ForceFieldCheck" })
    Ui.checkToggle(AimCheck, "적대 상태 수감자만", "HostileCheck", "경찰·범죄자일 때 (체포 탭과 공유)")
    Ui.checkToggle(AimCheck, "무단 침입 수감자만", "TrespassCheck", "경찰·범죄자일 때 (체포 탭과 공유)")
    local teamList = { {"수감자", "Inmates"}, {"경찰", "Guards"}, {"범죄자", "Criminals"} }
    local teamDefaults = {}
    for _, e in ipairs(teamList) do
        if Settings.TargetTeams[e[2]] then teamDefaults[#teamDefaults + 1] = e[2] end
    end
    Picker.multi(AimCheck, "조준할 팀 선택", teamList, teamDefaults, function(values)
        local picked = {}
        for _, v in ipairs(values) do picked[v] = true end
        for _, e in ipairs(teamList) do Settings.TargetTeams[e[2]] = picked[e[2]] == true end
    end, { icon = "users" })

    local AimFov = AimTab:AddSection("시야각 원")
    toggle(AimFov, "시야각 원 사용", { key="FOVEnabled" })
    choice(AimFov, "시야각 모델 선택", {
        {"기본 원", "Basic"}, {"액체 유리", "Glass"},
    }, "FOVModel", function(v)
        if v == "Glass" then API.FovGlassFailed = false end
    end, { segmented = true })
    choice(AimFov, "유리 원 그리기 방식 선택", {
        {"자동", "Auto"}, {"화면(GUI)", "Gui"}, {"Drawing", "Drawing"},
    }, "FOVGlassBackend", nil, { segmented = true })
    AimFov:AddLabel("자동: 모바일은 화면(GUI), PC는 Drawing. 모바일에서 유리가 작게 나오면 화면(GUI)")
    slider(AimFov, "시야각 원 반지름", 10, 500, { key="FOVRadius", step=1 })
    slider(AimFov, "시야각 원 두께", 1, 10, { key="FOVThickness", step=1, desc="기본 모델에만 적용" })
    color(AimFov, "시야각 원 색상", { default=Settings.FOVColor, desc="기본 원은 선 색, 유리 원은 바탕과 테두리 색", apply=function(c) API.SetFOVColor(c) end })

    local AimList = AimTab:AddSection("대상 지정")
    nameListControls(AimList, "지정 대상", "이름1, 이름2", function(t) API.SetTargetPlayers(t) end)
    nameListControls(AimList, "제외 대상", "이름1, 이름2", function(t) API.SetIgnorePlayers(t) end)
end

do
    local VisualTab = Tabs.Visual

    local EspSec = VisualTab:AddSection("플레이어 표시 (ESP)")
    toggle(EspSec, "ESP 사용", { default=Settings.ESPEnabled, icon="eye", apply=function(on) API.SetESPEnabled(on) end })
    color(EspSec, "대상 강조 색상", { key="ESPTargetColor" })

    local NameSec = VisualTab:AddSection("이름표")
    toggle(NameSec, "이름표 사용", { key="ESPNamesEnabled", apply=function() API.RefreshESPNames() end })
    stepper(NameSec, "이름표 글자 크기", 8, 30, { key="ESPNameTextSize" })
    color(NameSec, "이름표 글자 색상", { key="ESPTextColor" })

    local TargetTextSec = VisualTab:AddSection("대상 문구")
    toggle(TargetTextSec, "대상 문구 사용", { key="ESPTargetNameEnabled" })
    text(TargetTextSec, "대상 문구 입력", "대상", function(t) API.SetTargetCustomText(t) end)
    stepper(TargetTextSec, "대상 문구 글자 크기", 8, 30, { key="ESPTargetNameTextSize" })
    color(TargetTextSec, "대상 문구 색상", { key="ESPTargetTextColor" })

    local TracerSec = VisualTab:AddSection("추적선")
    toggle(TracerSec, "추적선 사용", { key="TracerESPEnabled", desc="ESP가 켜져 있어야 합니다" })
    toggle(TracerSec, "현재 대상만 표시", { key="TracerTargetOnly" })
    slider(TracerSec, "추적선 두께", 0.05, 1, { key="TracerThickness" })
    color(TracerSec, "대상 추적선 색상", { key="TracerColor" })

    local CameraSec = VisualTab:AddSection("카메라")
    toggle(CameraSec, "카메라 시야각 사용", { key="CameraFOVEnabled" })
    slider(CameraSec, "카메라 시야각", 30, 120, { key="CameraFOV", step=1, suffix="°" })

    local WorldSec = VisualTab:AddSection("환경")
    assetOf(WorldSec, {
        toggle = "하늘 배경 사용", pick = "하늘 배경 선택", icon = "cloud",
        list = {
            {"회색 하늘", "GraySkybox"},
            {"2knw·Donk666 하늘", "Donk666"},
            {"눈 내리는 하늘", "Snow"},
            {"만화 하늘", "Cartoon"},
            {"린스 하늘", "Lince"},
            {"빨간 하늘", "Red"},
            {"슬램 하늘", "Slam"},
            {"초록 눈알 하늘", "GreenEyeball"},
            {"모리오 하늘", "Morioh"},
            {"비 오는 하늘", "Rainy"},
            {"러스크 하늘", "Rusk1ddski"},
        },
        apply = function(on, v) API.SetSkybox(on and v or "None") end,
    })

    local fog = { original = Lighting.FogColor, color = Lighting.FogColor, on = false }
    local function applyFog()
        API.SetFogColor(fog.on and fog.color or fog.original)
    end
    toggle(WorldSec, "안개 색상 사용", { default=false, desc="끄면 원래 안개 색으로 복원", apply=function(on) fog.on = on; applyFog() end })
    color(WorldSec, "안개 색상", { default=fog.color, apply=function(c) fog.color = c; applyFog() end })

    toggle(WorldSec, "월드 눈 내리기 사용", {
        default = false,
        apply = function(on)
            if not API.Snow.Set(on) then
                notify("눈 효과 실패", "눈 파티클을 만들지 못했습니다.", "Error")
            end
        end,
    })
    slider(WorldSec, "눈 양", 0.2, 3, { default=1, suffix="배", apply=function(v) API.Snow.SetDensity(v) end })
end

do

    local CatalogItems = {
        { name = "반짝이는 천사 날개", id = 192557913, kind = "등 액세서리", info = "192557913 | Sparkling Angel Wings | 등 액세서리",
            mesh = { MeshId = "rbxassetid://192551369", TextureId = "rbxassetid://192551430", Attachment = "BodyBackAttachment",
            Offset = CFrame.new(0, -1.60000014, -0.600272417), Scale = Vector3.new(1, 1, 1) } },
        { name = "고스디리", id = 183468963, kind = "모자", info = "183468963 | Ghosdeeri | 모자",
            mesh = { MeshId = "rbxassetid://1474596", TextureId = "rbxassetid://178262783", Attachment = "HatAttachment",
            Offset = CFrame.new(0, 0.199999809, -0.000272244215), Scale = Vector3.new(0.5, 0.5, 0.5) } },
        { name = "둠세카", id = 132809431, kind = "모자", info = "132809431 | Doomsekkar | 모자",
            mesh = { MeshId = "rbxassetid://1474596", TextureId = "rbxassetid://132806413", Attachment = "HatAttachment",
            Offset = CFrame.new(0, 0.199999809, -0.000272244215), Scale = Vector3.new(0.5, 0.5, 0.5) } },
        { name = "더 두세카", id = 1474657, kind = "모자", info = "1474657 | The Dusekkar | 모자",
            mesh = { MeshId = "rbxassetid://1474596", TextureId = "rbxassetid://1474595", Attachment = "HatAttachment",
            Offset = CFrame.new(0, 0.199999809, -0.000272244215), Scale = Vector3.new(0.5, 0.5, 0.5) } },
        { name = "폭풍 하늘의 폭풍가르기 뿔", id = 76479271580913 },
        { name = "독성 황무지의 중독된 뿔", id = 1744060292, kind = "모자", info = "1744060292 | Poisoned Horns of the Toxic Wasteland | 모자",
            mesh = { MeshId = "rbxassetid://215680403", TextureId = "rbxassetid://1744057070", Attachment = "HatAttachment",
            Offset = CFrame.new(0, -0.700000286, -0.000272244215), Scale = Vector3.new(1, 1, 1) } },
        { name = "혹한 평원의 얼어붙은 뿔", id = 74891470, kind = "모자", info = "74891470 | Frozen Horns of the Frigid Planes | 모자",
            mesh = { MeshId = "rbxassetid://215680403", TextureId = "rbxassetid://658646189", Attachment = "HatAttachment",
            Offset = CFrame.new(0, -0.700000286, -0.000272244215), Scale = Vector3.new(1, 1, 1) } },
        { name = "지하세계의 불타는 뿔", id = 215718515, kind = "모자", info = "215718515 | Fiery Horns of the Netherworld | 모자",
            mesh = { MeshId = "rbxassetid://215680403", TextureId = "rbxassetid://215676264", Attachment = "HatAttachment",
            Offset = CFrame.new(0, -0.700000286, -0.000272244215), Scale = Vector3.new(1, 1, 1) } },
        { name = "8비트 왕관", id = 10159600649, kind = "모자", info = "10159600649 | 8-Bit Royal Crown | 모자",
            mesh = { MeshId = "rbxassetid://10138606900", TextureId = "rbxassetid://10138606949", Attachment = "HatAttachment",
            Offset = CFrame.new(0.0303218365, -0.138028622, 0.0524950027), Scale = Vector3.new(2.5, 2.5, 2.5) } },
        { name = "8비트 추가 목숨", id = 10159606132, kind = "모자", info = "10159606132 | 8-Bit Extra Life | 모자",
            mesh = { MeshId = "rbxassetid://10146991265", TextureId = "rbxassetid://10146991288", Attachment = "HatAttachment",
            Offset = CFrame.new(-0.0225315094, -1.05213594, -0.0898780823), Scale = Vector3.new(1.75, 1.75, 1.75) } },
        { name = "8비트 체력 바", id = 10159610478, kind = "모자", info = "10159610478 | 8-Bit HP Bar | 모자",
            mesh = { MeshId = "rbxassetid://10138542374", TextureId = "rbxassetid://10138542409", Attachment = "HatAttachment",
            Offset = CFrame.new(-0.0177948475, -1.44727468, -0.00599384308), Scale = Vector3.new(2.3, 2.3, 2.3) } },
        { name = "8비트 얼룩 고양이", id = 10159617728, kind = "어깨 액세서리", info = "10159617728 | 8-Bit Tabby Cat | 어깨 액세서리",
            mesh = { MeshId = "rbxassetid://10138267681", TextureId = "rbxassetid://10138267708", Attachment = "LeftCollarAttachment",
            Offset = CFrame.new(-0.0333800316, -0.415177345, 0.371409416), Scale = Vector3.new(1.5, 1.5, 1.5) } },
        { name = "8비트 로블록스 코인", id = 10159622004, kind = "모자", info = "10159622004 | 8-Bit Roblox Coin | 모자",
            mesh = { MeshId = "rbxassetid://10137325131", TextureId = "rbxassetid://10137325168", Attachment = "HatAttachment",
            Offset = CFrame.new(-0.0246090889, -1.69265938, 0.0369081497), Scale = Vector3.new(2, 2, 2) } },
        { name = "엑스트라 도미노 실크햇", id = 17266399676,
            mesh = { MeshId = "rbxassetid://17255027182", TextureId = "rbxassetid://17255027387", Attachment = "HatAttachment",
            Offset = CFrame.new(0, -0.579997063, 0), Scale = Vector3.new(1, 1, 1) } },
        { name = "황금빛 반짝이는 날개", id = 417456127, kind = "등 액세서리", info = "417456127 | Golden Sparkling Wings | 등 액세서리",
            mesh = { MeshId = "rbxassetid://192551369", TextureId = "rbxassetid://417201568", Attachment = "BodyBackAttachment",
            Offset = CFrame.new(0, -1.60000014, -0.600272417), Scale = Vector3.new(1, 1, 1) } },
        { name = "눈의 여왕 목걸이", id = 187998056, kind = "목 액세서리", info = "187998056 | Snow Queen's Necklace | 목 액세서리",
            mesh = { MeshId = "rbxassetid://187996568", TextureId = "rbxassetid://187996632", Attachment = "NeckAttachment",
            Offset = CFrame.new(0, 0.599999666, 0.149727643), Scale = Vector3.new(1.05, 1.05, 1.05) } },
        { name = "골드 O 왕관", id = 5731050224 },
        { name = "봄바스틱 O 왕관", id = 5731051458 },
        { name = "애듀라이트 O 왕관", id = 5731052645 },
        { name = "스파클 타임 O 왕관", id = 5731053584 },
        { name = "흑철 O 왕관", id = 5731054790 },
        { name = "원우드 O 왕관", id = 5731056029 },
        { name = "블루스틸 O 왕관", id = 5731057209 },
        { name = "일루미나 O 왕관", id = 5731975339 },
        { name = "2022 새해 축하 모자", id = 8011570046, kind = "모자", info = "8011570046 | 2022 New Year's Celebration Hat | 모자" },
        { name = "2022 새해 시계 친구", id = 8011584416, kind = "어깨 액세서리", info = "8011584416 | 2022 New Year's Clock Pal | 어깨 액세서리" },
        { name = "2022 새해 색종이 폭죽 모자", id = 8011589266, kind = "모자", info = "8011589266 | 2022 New Year's Confetti Popper Hat | 모자" },
        { name = "2022 새해 카운트다운 모자", id = 8011546326, kind = "모자", info = "8011546326 | 2022 New Year's Countdown Hat | 모자" },
        { name = "8비트 컨트롤러 백팩", id = 10369943613, kind = "등 액세서리", info = "10369943613 | 8-Bit Controller Backpack | 등 액세서리" },
        { name = "90년대 믹스 테이프", id = 9648621712, kind = "등 액세서리", info = "9648621712 | 90's Mix Tape | 등 액세서리" },
        { name = "에이스 하이 카드 뒷면", id = 11821810827, kind = "등 액세서리", info = "11821810827 | Ace High Cardback | 등 액세서리" },
        { name = "에이스 업 카드 뒷면", id = 12858403947, kind = "등 액세서리", info = "12858403947 | Ace's Up Cardback | 등 액세서리" },
        { name = "고대 미라 가면", id = 10488323544, kind = "모자", info = "10488323544 | Ancient Mummy Mask | 모자" },
        { name = "가을 분재 모자", id = 11386379854, kind = "모자", info = "11386379854 | Autumn Bonsai Hat | 모자" },
        { name = "가을 낙엽 송풍기 백팩", id = 11386269063, kind = "등 액세서리", info = "11386269063 | Autumn Leaf Blower Backpack | 등 액세서리" },
        { name = "가면올빼미 횃대 모자", id = 11385735702, kind = "모자", info = "11385735702 | Barn Owl Perch Hat | 모자" },
        { name = "튀김옷 입힌 튀김 백팩", id = 12668689004, kind = "등 액세서리", info = "12668689004 | Battered & Fried Backpack | 등 액세서리" },
        { name = "콩주머니 친구", id = 12566068921, kind = "모자", info = "12566068921 | Bean Bag Buddy | 모자" },
        { name = "못된 늑대 가면", id = 10488331223, kind = "모자", info = "10488331223 | Big Bad Wolf Mask | 모자" },
        { name = "바이너리 밴드 보스 화이트 햇", id = 173624561, kind = "모자", info = "173624561 | Binary Banded  Boss White Hat | 모자" },
        { name = "에그셀런스의 바이너리 토끼 귀", id = 4962407085, kind = "모자", info = "4962407085 | Binary Bunny Ears of Eggcellence | 모자" },
        { name = "새 분수대", id = 6736323621, kind = "모자", info = "6736323621 | Bird Fountain | 모자" },
        { name = "블레이즈버너 - 날개", id = 3210776301, kind = "등 액세서리", info = "3210776301 | Blazeburner - Wings | 등 액세서리" },
        { name = "파란 밴드 보스 화이트 햇", id = 173624602, kind = "모자", info = "173624602 | Blue Banded Boss White Hat | 모자" },
        { name = "푸른 불꽃 로보 사무라이", id = 9560383533, kind = "모자", info = "9560383533 | Blue Flame Robo Samurai | 모자" },
        { name = "블루스틸 퍼니지의 뿔", id = 233705354, kind = "모자", info = "233705354 | Bluesteel Horns of Pwnage | 모자" },
        { name = "보벅스 가방", id = 9243927199, kind = "등 액세서리", info = "9243927199 | Bobux Bag | 등 액세서리" },
        { name = "보스 화이트 햇", id = 89171071, kind = "모자", info = "89171071 | Boss White Hat | 모자" },
        { name = "브라이트아이즈의 블록시 콜라 모자", id = 24114402, kind = "모자", info = "24114402 | Brighteyes' Bloxy Cola Hat | 모자" },
        { name = "브라이트아이즈의 마녀의 약 모자", id = 305888394, kind = "모자", info = "305888394 | Brighteyes' Witches Brew Hat | 모자" },
        { name = "눈부신 불사조", id = 7958787413, kind = "어깨 액세서리", info = "7958787413 | Brilliant Phoenix | 어깨 액세서리" },
        { name = "컵 누들 모자", id = 11459175045, kind = "등 액세서리", info = "11459175045 | Cap O' Noodles | 등 액세서리" },
        { name = "카니발 머리장식", id = 11815008142, kind = "모자", info = "11815008142 | Carnival Headdress | 모자" },
        { name = "컬러 스플래시 대포", id = 12347971656, kind = "등 액세서리", info = "12347971656 | Color Splash Cannon | 등 액세서리" },
        { name = "카우보이 록스타", id = 8924331626, kind = "모자", info = "8924331626 | Cowboy Rockstar | 모자" },
        { name = "가와 한 잔", id = 10911402139, kind = "모자", info = "10911402139 | Cup of Gahwa | 모자" },
        { name = "저주받은 불꽃", id = 3756389957, kind = "앞면 액세서리", info = "3756389957 | Cursed Flames | 앞면 액세서리" },
        { name = "사이버어시스트 메카랩터", id = 7958789584, kind = "어깨 액세서리", info = "7958789584 | CyberAssist MechaRaptor | 어깨 액세서리" },
        { name = "데이비 바주카 - 바주카", id = 4416812356, kind = "등 액세서리", info = "4416812356 | Davy Bazooka - Bazooka | 등 액세서리" },
        { name = "디저트 접시 모자", id = 8862923874, kind = "모자", info = "8862923874 | Dessert Plate Hat | 모자" },
        { name = "디왈리 음식 모자", id = 10607577125, kind = "모자", info = "10607577125 | Diwali Food Hat | 모자" },
        { name = "강아지 백팩 - 마이닝 시뮬레이터 2", id = 10201646721, kind = "등 액세서리", info = "10201646721 | Doggy Backpack - Mining Simulator 2 | 등 액세서리" },
        { name = "내리막 눈사람 모자", id = 11629616540, kind = "모자", info = "11629616540 | Downhill Snowman Hat | 모자" },
        { name = "드릴 헬멧", id = 12858414692, kind = "모자", info = "12858414692 | Drill Helmet | 모자" },
        { name = "드루이드의 마법 지팡이", id = 3127608140, kind = "어깨 액세서리", info = "3127608140 | Druid's Enchanted Staff | 어깨 액세서리" },
        { name = "운명의 알", id = 153059501, kind = "모자", info = "153059501 | Egg of Destiny | 모자" },
        { name = "원소 수정 골렘 - 어깨 바위", id = 4504231783, kind = "어깨 액세서리", info = "4504231783 | Elemental Crystal Golem - Shoulder Rock | 어깨 액세서리" },
        { name = "익스트림 스노보더", id = 7674568912, kind = "모자", info = "7674568912 | Extreme Snowboarder | 모자" },
        { name = "가을 요정", id = 128217885, kind = "어깨 액세서리", info = "128217885 | Fall Fairy | 어깨 액세서리" },
        { name = "깃털 카니발 의상", id = 12057566610, kind = "목 액세서리", info = "12057566610 | Feathery Carnival Costume | 목 액세서리" },
        { name = "축제 머리 조명", id = 6059844687, kind = "모자", info = "6059844687 | Festive Head Lights | 모자" },
        { name = "불타는 여우 어깨 친구", id = 5205483683, kind = "어깨 액세서리", info = "5205483683 | Fiery Fox Shoulder Pal | 어깨 액세서리" },
        { name = "불타는 프로스티", id = 11497600575, kind = "모자", info = "11497600575 | Fiery Frosty | 모자" },
        { name = "불타는 마시멜로 머리", id = 9862651601, kind = "모자", info = "9862651601 | Fiery Marshmallow Head | 모자" },
        { name = "전투 연", id = 10647877265, kind = "등 액세서리", info = "10647877265 | Fighter Kite | 등 액세서리" },
        { name = "프랑스의 불꽃놀이 모자", id = 9375788266, kind = "모자", info = "9375788266 | Fireworks in France Hat | 모자" },
        { name = "불타는 모히칸", id = 191101707, kind = "헤어", info = "191101707 | Flaming Mohawk | 헤어" },
        { name = "향기로운 스컹크 친구", id = 11385808641, kind = "모자", info = "11385808641 | Fragrant Skunk Friend | 모자" },
        { name = "프랑켄슈타인 괴물 가면", id = 10488337367, kind = "모자", info = "10488337367 | Frankenstein's Monster Mask | 모자" },
        { name = "친절한 비행접시", id = 9648203870, kind = "모자", info = "9648203870 | Friendly Flying Saucer | 모자" },
        { name = "프릴 도마뱀", id = 10527425482, kind = "모자", info = "10527425482 | Frill-seeker Lizard | 모자" },
        { name = "서리 낀 미니 트리", id = 11497606486, kind = "모자", info = "11497606486 | Frosted Mini Tree | 모자" },
        { name = "게임 트레일러 영상 대회 우승자", id = 92719239, kind = "모자", info = "92719239 | Game Trailer Video Contest Winner | 모자" },
        { name = "제네시스 드래고노이드", id = 10205132396, kind = "어깨 액세서리", info = "10205132396 | Genesis Dragonoid | 어깨 액세서리" },
        { name = "유령 등 랜턴", id = 2413964589, kind = "등 액세서리", info = "2413964589 | Ghost Back Lantern | 등 액세서리" },
        { name = "진저브레드 머리장식", id = 11497603107, kind = "모자", info = "11497603107 | Gingerbread Headgear | 모자" },
        { name = "진저브레드 친구", id = 11459567378, kind = "어깨 액세서리", info = "11459567378 | Gingerbread Pal | 어깨 액세서리" },
        { name = "골드 스파클 타임 밴드 보스 화이트 햇", id = 173624651, kind = "모자", info = "173624651 | Gold Sparkle Time Banded Boss White Hat | 모자" },
        { name = "황금 전구", id = 7871454007, kind = "모자", info = "7871454007 | Golden Bulb | 모자" },
        { name = "황금 저주받은 불꽃", id = 8666557244, kind = "앞면 액세서리", info = "8666557244 | Golden Cursed Flames | 앞면 액세서리" },
        { name = "황금 월병 친구", id = 7583389935, kind = "어깨 액세서리", info = "7583389935 | Golden Mooncake Buddy | 어깨 액세서리" },
        { name = "골드리카: 우프", id = 8770132654, kind = "목 액세서리", info = "8770132654 | Goldlika: Oof | 목 액세서리" },
        { name = "그루비 헤어", id = 8924325633, kind = "헤어", info = "8924325633 | Groovy Hair | 헤어" },
        { name = "헤드 램프", id = 12565936871, kind = "모자", info = "12565936871 | Headtop Lamp | 모자" },
        { name = "히컵의 (개량) 헬멧", id = 262669756, kind = "모자", info = "262669756 | Hiccup’s (Improved) Helmet | 모자" },
        { name = "홀리 하이 머리", id = 12347990799, kind = "모자", info = "12347990799 | Holi Hai Head | 모자" },
        { name = "떠다니는 UFO", id = 8151404994, kind = "모자", info = "8151404994 | Hovering UFO | 모자" },
        { name = "아이스 클라이머", id = 7674576391, kind = "모자", info = "7674576391 | Ice Climber | 모자" },
        { name = "얼음장 같은 빙수", id = 9560392730, kind = "등 액세서리", info = "9560392730 | Ice Cold Shaved Ice | 등 액세서리" },
        { name = "지옥의 언데드 불멸의 검", id = 2470750640, kind = "등 액세서리", info = "2470750640 | Infernal Undead Immortal Sword | 등 액세서리" },
        { name = "잭 오브 올 스페이드 카드 뒷면", id = 11821812288, kind = "등 액세서리", info = "11821812288 | Jack of All Spades Cardback | 등 액세서리" },
        { name = "조커스 와일드 카드 뒷면", id = 12566121667, kind = "등 액세서리", info = "12566121667 | Joker's Wild Cardback | 등 액세서리" },
        { name = "즐거운 코끼리", id = 12586915194, kind = "모자", info = "12586915194 | Joyful Elephant | 모자" },
        { name = "점보 제트래그", id = 11403207924, kind = "모자", info = "11403207924 | Jumbo Jetlag | 모자" },
        { name = "저주받은 칼날 키도마루", id = 4790788200, kind = "등 액세서리", info = "4790788200 | Kidomaru the Cursed Blade | 등 액세서리" },
        { name = "복수의 사무라이 키조 - 등 깃발", id = 4739738574, kind = "등 액세서리", info = "4739738574 | Kijo the Vengeful Samurai - Back Banner | 등 액세서리" },
        { name = "킹 오브 스페이드 카드 뒷면", id = 11821814388, kind = "등 액세서리", info = "11821814388 | King of Spades Cardback | 등 액세서리" },
        { name = "잉어 깃발", id = 9296291842, kind = "등 액세서리", info = "9296291842 | Koi Flag | 등 액세서리" },
        { name = "코블록스 대원수", id = 233253311, kind = "모자", info = "233253311 | Korblox Grand Marshal | 모자" },
        { name = "로리 축제 연", id = 11771922369, kind = "등 액세서리", info = "11771922369 | Lohri Festival Kite | 등 액세서리" },
        { name = "길 잃은 영혼의 머리줄", id = 527364921, kind = "어깨 액세서리", info = "527364921 | Lost Souls Headrow | 어깨 액세서리" },
        { name = "루차도르 챔피언", id = 9071739482, kind = "모자", info = "9071739482 | Luchador Champion | 모자" },
        { name = "엄마 키위", id = 10527433092, kind = "모자", info = "10527433092 | Mama Kiwi | 모자" },
        { name = "마디 그라 스팀펑크 가면", id = 8151398197, kind = "모자", info = "8151398197 | Mardi Gras Steampunk Mask | 모자" },
        { name = "이동식 전투 기지", id = 12565700185, kind = "등 액세서리", info = "12565700185 | Mobile Battle Station | 등 액세서리" },
        { name = "미스터 블링블링 모자", id = 6443423649, kind = "모자", info = "6443423649 | Mr. Bling Bling Hat | 모자" },
        { name = "머더 미스터리 2 - 칼 왕관", id = 11453295585, kind = "모자", info = "11453295585 | Murder Mystery 2 - Knife Crown | 모자" },
        { name = "무시리오 야경꾼 모자", id = 3345327302, kind = "모자", info = "3345327302 | Mushirio Nightwatchman Hat | 모자" },
        { name = "여름 축제 백팩", id = 6970966434, kind = "등 액세서리", info = "6970966434 | Natsu Matsuri Backpack | 등 액세서리" },
        { name = "새해 전야 시계 백팩", id = 11714032174, kind = "등 액세서리", info = "11714032174 | New Year’s Eve Clock Backpack | 등 액세서리" },
        { name = "올빼미 횃대 백팩", id = 11386252129, kind = "등 액세서리", info = "11386252129 | Owl Perch Backpack | 등 액세서리" },
        { name = "종이 칠면조 친구", id = 11378307023, kind = "어깨 액세서리", info = "11378307023 | Paper Turkey Pal | 어깨 액세서리" },
        { name = "초자연 파티 스타터", id = 10607480911, kind = "모자", info = "10607480911 | Paranormal Party Starter | 모자" },
        { name = "파티 믹스 CD", id = 9648578994, kind = "등 액세서리", info = "9648578994 | Party Mix CD | 등 액세서리" },
        { name = "파스타 냄비 백팩", id = 8462197595, kind = "등 액세서리", info = "8462197595 | Pasta Pot Backpack | 등 액세서리" },
        { name = "공중전화", id = 9648618235, kind = "등 액세서리", info = "9648618235 | Pay Phone | 등 액세서리" },
        { name = "황금 항아리 백팩", id = 2910992580, kind = "등 액세서리", info = "2910992580 | Pot of Gold Backpack | 등 액세서리" },
        { name = "보라 밴드 보스 화이트 햇", id = 173624697, kind = "모자", info = "173624697 | Purple Banded Boss White Hat | 모자" },
        { name = "플라즈마 날개", id = 11713968649, kind = "등 액세서리", info = "11713968649 | Plasma Wings | 등 액세서리" },
        { name = "퀸 오브 스페이드 카드 뒷면", id = 11821816697, kind = "등 액세서리", info = "11821816697 | Queen of Spades Cardback | 등 액세서리" },
        { name = "빛나는 파누스 랜턴", id = 12576619789, kind = "모자", info = "12576619789 | Radiant Fanous Lantern | 모자" },
        { name = "레이븐 헌터 후드 - 타워 디펜스 시뮬레이터", id = 10911743463, kind = "모자", info = "10911743463 | Raven Hunter Hood - Tower Defense Simulator | 모자" },
        { name = "알바담의 굴뚝 실크햇", id = 169444515, kind = "모자", info = "169444515 | Rbadam's Smokestack Top Hat | 모자" },
        { name = "빨간 밴드 보스 화이트 햇", id = 173624749, kind = "모자", info = "173624749 | Red Banded Boss White Hat | 모자" },
        { name = "레트로 테이프 플레이어 허리 장식", id = 9648584523, kind = "허리 액세서리", info = "9648584523 | Retro Tape Player Waist Accessory | 허리 액세서리" },
        { name = "레트로 TV", id = 9648649681, kind = "등 액세서리", info = "9648649681 | Retro TV | 등 액세서리" },
        { name = "반짝이는 선글라스", id = 8924336678, kind = "얼굴 액세서리", info = "8924336678 | Shiny Shades | 얼굴 액세서리" },
        { name = "쉽 잇!", id = 1704499641, kind = "모자", info = "1704499641 | Ship It! | 모자" },
        { name = "슈레드테크 기타", id = 7958793473, kind = "등 액세서리", info = "7958793473 | ShredTech Guitar | 등 액세서리" },
        { name = "은색 전구", id = 7871423041, kind = "모자", info = "7871423041 | Silver Bulb | 모자" },
        { name = "그을린 과학자 머리", id = 2316755277, kind = "헤어", info = "2316755277 | Singed Scientist Hair | 헤어" },
        { name = "스누저 크루저", id = 12565665995, kind = "등 액세서리", info = "12565665995 | Snoozer Cruiser | 등 액세서리" },
        { name = "눈 장갑 모자", id = 7674632251, kind = "모자", info = "7674632251 | Snow Glove Hat | 모자" },
        { name = "스노보드 눈사람", id = 7674581408, kind = "모자", info = "7674581408 | Snowboard Snowman | 모자" },
        { name = "스파클 타임 클래식 호박", id = 311450131, kind = "모자", info = "311450131 | Sparkle Time Classic Pumpkin | 모자" },
        { name = "봄 요정", id = 150381051, kind = "어깨 액세서리", info = "150381051 | Spring Fairy | 어깨 액세서리" },
        { name = "성 패트릭의 날 요정", id = 226189871, kind = "어깨 액세서리", info = "226189871 | St Patrick's Day Fairy | 어깨 액세서리" },
        { name = "초음속 제트 부스터", id = 7958798888, kind = "등 액세서리", info = "7958798888 | Supersonic Jet Booster | 등 액세서리" },
        { name = "스웨터 날씨 헤어밴드", id = 11772571896, kind = "모자", info = "11772571896 | Sweat-er Weather Headband | 모자" },
        { name = "텔라몬의 닭 의상", id = 24112667, kind = "모자", info = "24112667 | Telamon's Chicken Suit | 모자" },
        { name = "철저히 테스트된 모자", id = 1470025165, kind = "모자", info = "1470025165 | Thoroughly-Tested Hat | 모자" },
        { name = "타이다이 백팩", id = 8924340810, kind = "등 액세서리", info = "8924340810 | Tie-dye Backpack | 등 액세서리" },
        { name = "너무 멋진 불여우", id = 9781880932, kind = "모자", info = "9781880932 | Too Cool Fire Fox | 모자" },
        { name = "덧없는 하모니카", id = 33070696, kind = "목 액세서리", info = "33070696 | Transient Harmonica | 목 액세서리" },
        { name = "여행하는 눕", id = 11403221240, kind = "등 액세서리", info = "11403221240 | Travel N00b | 등 액세서리" },
        { name = "개발의 시련", id = 2649326901, kind = "모자", info = "2649326901 | Trial of Development | 모자" },
        { name = "용맹한 테스트 실크햇", id = 8199693419, kind = "모자", info = "8199693419 | Valiant Top Hat of Testing | 모자" },
        { name = "용맹한 테스트 발키리", id = 7781687598, kind = "모자", info = "7781687598 | Valiant Valkyrie of Testing | 모자" },
        { name = "뱀파이어 백작 가면", id = 10488342277, kind = "모자", info = "10488342277 | Vampire Count Mask | 모자" },
        { name = "수박 조각", id = 9560398801, kind = "모자", info = "9560398801 | Watermelon Slices | 모자" },
        { name = "영원한 달빛의 날개", id = 7958785133, kind = "등 액세서리", info = "7958785133 | Wings of Eternal Moonlight | 등 액세서리" },
        { name = "대천사의 날개", id = 7958755146, kind = "등 액세서리", info = "7958755146 | Wings of the Archangel | 등 액세서리" },
        { name = "겨울 요정", id = 141742418, kind = "모자", info = "141742418 | Winter Fairy | 모자" },
    }

    local InsertService = game:GetService("InsertService")

    local function loadObjects(id)
        local ok, result = pcall(function()
            return game:GetObjects(string.format("rbxassetid://%d", id))
        end)
        if ok and type(result) == "table" and #result > 0 then return result end
        local firstError = ok and "빈 결과" or tostring(result)
        local ok2, model = pcall(function() return InsertService:LoadAsset(id) end)
        if ok2 and typeof(model) == "Instance" then return { model } end
        return nil, "GetObjects: " .. firstError .. " / LoadAsset: " .. tostring(model)
    end

    local function loadAccessory(id)
        local objects, err = loadObjects(id)
        if not objects then return nil, err end
        local accessory
        local classes = {}
        for _, object in ipairs(objects) do
            classes[#classes + 1] = object.ClassName
            if not accessory then
                accessory = object:IsA("Accessory") and object or object:FindFirstChildWhichIsA("Accessory", true)
            end
        end
        if accessory then accessory.Parent = nil end
        for _, object in ipairs(objects) do
            if object ~= accessory then pcall(object.Destroy, object) end
        end
        if not accessory then
            return nil, "Accessory 없음 (받은 클래스: " .. table.concat(classes, ", ") .. ")"
        end
        return accessory
    end

    local function buildLocalAccessory(item)
        local spec = item.mesh
        if not (spec and spec.MeshId and spec.Attachment) then return nil end
        local accessory = Instance.new("Accessory")
        accessory.Name = item.name
        local handle = Instance.new("Part")
        handle.Name = "Handle"
        handle.Size = spec.Size or Vector3.new(1, 1, 1)
        handle.CanCollide = false
        handle.Massless = true
        local mesh = Instance.new("SpecialMesh")
        mesh.MeshType = Enum.MeshType.FileMesh
        mesh.MeshId = spec.MeshId
        mesh.TextureId = spec.TextureId or ""
        mesh.Scale = spec.Scale or Vector3.new(1, 1, 1)
        mesh.Parent = handle
        local attachment = Instance.new("Attachment")
        attachment.Name = spec.Attachment
        attachment.CFrame = spec.Offset or CFrame.new()
        attachment.Parent = handle
        handle.Parent = accessory
        return accessory
    end

    local function bodyWeld(character, handle)
        for _, child in ipairs(handle:GetChildren()) do
            if child:IsA("Weld") or child:IsA("Motor6D") then
                if child.Part0 == handle and child.Part1 and child.Part1.Parent == character then
                    return child, "C1", "C0"
                end
                if child.Part1 == handle and child.Part0 and child.Part0.Parent == character then
                    return child, "C0", "C1"
                end
            end
        end
        return nil
    end

    local function ensureWeld(character, accessory)
        local handle = accessory:FindFirstChild("Handle")
        if not handle or bodyWeld(character, handle) then return end
        for _, child in ipairs(handle:GetChildren()) do
            if child.Name == "AccessoryWeld" then child:Destroy() end
        end
        for _, handleAttachment in ipairs(handle:GetChildren()) do
            if handleAttachment:IsA("Attachment") then
                for _, d in ipairs(character:GetDescendants()) do
                    if d:IsA("Attachment") and d.Name == handleAttachment.Name
                        and d.Parent:IsA("BasePart") and not d:FindFirstAncestorOfClass("Accessory") then
                        local weld = Instance.new("Weld")
                        weld.Name = "AccessoryWeld"
                        weld.Part0 = handle
                        weld.Part1 = d.Parent
                        weld.C0 = handleAttachment.CFrame
                        weld.C1 = d.CFrame
                        weld.Parent = handle
                        return
                    end
                end
            end
        end
    end

    local function transplantEffects(entry, accessory)
        local item = entry.item
        local function refresh()
            local catalog = API.Catalog
            if catalog and catalog.onChange then catalog.onChange() end
        end
        entry.fxStatus = "원본 효과 불러오는 중"
        refresh()
        local source, why = loadAccessory(item.id)
        if not source then
            entry.fxStatus = "원본 효과 로드 실패: " .. tostring(why)
            refresh()
            return
        end
        local sourceHandle = source:FindFirstChild("Handle")
        local handle = accessory:FindFirstChild("Handle")
        if not (sourceHandle and handle and accessory.Parent and entry.instance == accessory) then
            entry.fxStatus = "원본 효과를 붙이지 못함 (Handle 없음 또는 해제됨)"
            source:Destroy()
            refresh()
            return
        end
        do
            local mainName = item.mesh and item.mesh.Attachment
            local map, clones = {}, {}
            for _, child in ipairs(sourceHandle:GetChildren()) do
                local skip = child:IsA("DataModelMesh") or child:IsA("JointInstance")
                    or child:IsA("WeldConstraint") or child:IsA("TouchTransmitter")
                    or child:IsA("SurfaceAppearance") or child:IsA("LuaSourceContainer")
                    or (child:IsA("Attachment") and child.Name == mainName)
                if not skip then
                    local clone = child:Clone()
                    map[child] = clone
                    local originals, copies = child:GetDescendants(), clone:GetDescendants()
                    for i, descendant in ipairs(originals) do map[descendant] = copies[i] end
                    clones[#clones + 1] = clone
                end
            end
            local mainAttachment = mainName and handle:FindFirstChild(mainName)
            local function remap(attachment)
                if not attachment then return nil end
                if map[attachment] then return map[attachment] end
                if attachment.Name == mainName then return mainAttachment end
                return attachment
            end
            for _, clone in ipairs(clones) do
                local all = clone:GetDescendants()
                all[#all + 1] = clone
                for _, d in ipairs(all) do
                    if d:IsA("LuaSourceContainer") then
                        d:Destroy()
                    elseif d:IsA("Beam") or d:IsA("Trail") then
                        d.Attachment0 = remap(d.Attachment0)
                        d.Attachment1 = remap(d.Attachment1)
                    end
                end
                clone.Parent = handle
            end
        end
        source:Destroy()
        entry.fxStatus = "원본 효과 복사 완료"
        API.Catalog.applyEffects(entry)
        refresh()
    end

    API.CatalogItems = CatalogItems

    local MarketplaceService = game:GetService("MarketplaceService")

    local TYPE_KIND = {
        [8] = "모자", [41] = "헤어", [42] = "얼굴 액세서리", [43] = "목 액세서리", [44] = "어깨 액세서리",
        [45] = "앞면 액세서리", [46] = "등 액세서리", [47] = "허리 액세서리",
    }

    local Catalog = { entries = {}, seq = 0, limit = 30, positionLimit = 5, minScale = 0.1, maxScale = 5, onChange = nil,
        fxLimits = { rate = { 0, 10 }, speed = { 0, 5 }, life = { 0.1, 5 } } }
    API.Catalog = Catalog

    local itemById = {}
    for _, item in ipairs(CatalogItems) do
        if item.id then itemById[item.id] = item end
    end

    local function changed()
        if Catalog.onChange then Catalog.onChange() end
    end

    function Catalog.parseId(raw)
        local digits = tostring(raw or ""):match("^%s*(%d+)%s*$")
        if not digits or #digits > 15 then return nil end
        local id = tonumber(digits)
        if not id or id <= 0 then return nil end
        return id
    end

    function Catalog.lookup(raw)
        local id = Catalog.parseId(raw)
        if not id then return nil, "ID는 1~15자리 숫자만 입력하세요" end
        local registered = itemById[id]
        local ok, data = pcall(function()
            return MarketplaceService:GetProductInfo(id, Enum.InfoType.Asset)
        end)
        if not ok or type(data) ~= "table" then
            local message = "아이템 정보 조회 실패: " .. tostring(data)
            if not registered then return nil, message end
            return {
                item = registered, id = id, name = registered.name, kind = registered.kind or "분류 없음",
                warning = message .. " (등록 데이터로 표시)",
            }
        end
        local kind = TYPE_KIND[data.AssetTypeId]
        if not registered and not kind then
            return nil, "착용을 지원하지 않는 종류입니다 (AssetTypeId " .. tostring(data.AssetTypeId) .. ")"
        end
        local name = registered and registered.name or tostring(data.Name)
        kind = (registered and registered.kind) or kind or "분류 없음"
        return { item = registered or { name = name, id = id, kind = kind }, id = id, name = name, kind = kind }
    end

    function Catalog.contains(entry)
        return table.find(Catalog.entries, entry) ~= nil
    end

    function Catalog.find(item)
        for _, entry in ipairs(Catalog.entries) do
            if entry.item == item or (item.id and entry.item.id == item.id) then return entry end
        end
        return nil
    end

    function Catalog.add(item, name, kind)
        if #Catalog.entries >= Catalog.limit then return nil, "목록은 최대 " .. Catalog.limit .. "개입니다" end
        Catalog.seq = Catalog.seq + 1
        local entry = {
            uid = Catalog.seq, item = item, name = name or item.name, kind = kind or item.kind or "분류 없음",
            worn = false, status = "off", token = 0,
            position = Vector3.zero, rotation = Vector3.zero, size = 1, axis = Vector3.one,
            fx = { enabled = true, rate = 1, speed = 1, life = 1 },
            fxBase = {}, fxCount = 0, fxIdle = 0, fxStatus = "-",
        }
        table.insert(Catalog.entries, entry)
        changed()
        return entry
    end

    -- Every accessory-owned ParticleEmitter is recorded once with its original properties and home parent.
    -- All writes are rebuilt from that record: original -> section 6/7 overlay -> section 5 multipliers.
    local records = {}
    Catalog.fxRecords = records
    local PROPS = { "Rate", "Speed", "Lifetime", "Enabled", "SpreadAngle", "Acceleration", "Drag",
        "VelocityInheritance", "LockedToPart", "Size", "Transparency", "Color", "Rotation", "RotSpeed",
        "LightEmission", "Texture", "EmissionDirection" }

    function Catalog.fxRecord(accessory, emitter)
        if records[emitter] then return end
        local base = {}
        for _, name in ipairs(PROPS) do base[name] = emitter[name] end
        records[emitter] = { accessory = accessory, home = emitter.Parent, base = base }
    end

    function Catalog.fxFor(rec)
        for _, entry in ipairs(Catalog.entries) do
            if entry.instance == rec.accessory then return entry.fx end
        end
        return { enabled = true, rate = 1, speed = 1, life = 1 }
    end

    function Catalog.fxCompose(emitter)
        local rec = records[emitter]
        if not rec then return end
        local out = table.clone(rec.base)
        local forced
        if Catalog.overlay then forced = Catalog.overlay(out) end
        local fx = Catalog.fxFor(rec)
        out.Rate = out.Rate * fx.rate
        out.Speed = NumberRange.new(out.Speed.Min * fx.speed, out.Speed.Max * fx.speed)
        out.Lifetime = NumberRange.new(out.Lifetime.Min * fx.life, out.Lifetime.Max * fx.life)
        if forced == nil then forced = rec.base.Enabled end
        out.Enabled = fx.enabled and forced
        for _, name in ipairs(PROPS) do emitter[name] = out[name] end
    end

    function Catalog.fxUnhost(emitter, rec)
        if not rec.host then return end
        if rec.accessory.Parent and rec.home.Parent then
            emitter.Parent = rec.home
        else
            emitter:Destroy()
        end
        rec.host:Destroy()
        rec.host, rec.frozen = nil, nil
    end

    -- Call before the accessory is destroyed so a moved emitter goes back and dies with it.
    function Catalog.fxDrop(accessory)
        for emitter, rec in pairs(records) do
            if rec.accessory == accessory then
                Catalog.fxUnhost(emitter, rec)
                records[emitter] = nil
            end
        end
    end

    local function release(entry)
        entry.token = entry.token + 1
        if entry.fxConn then entry.fxConn:Disconnect(); entry.fxConn = nil end
        entry.fxBase, entry.fxCount, entry.fxIdle, entry.fxPending = {}, 0, 0, false
        entry.fxStatus = "-"
        local instance = entry.instance
        entry.instance, entry.rig = nil, nil
        if instance then
            Catalog.fxDrop(instance)
            pcall(instance.Destroy, instance)
        end
    end

    function Catalog.apply(entry)
        local rig = entry.rig
        if not rig or not rig.handle.Parent then return end
        local factor = entry.axis * entry.size
        local position, rotation = entry.position, entry.rotation
        rig.weld[rig.bodyKey] = rig.body * CFrame.new(position.X, position.Y, position.Z)
            * CFrame.fromEulerAnglesXYZ(math.rad(rotation.X), math.rad(rotation.Y), math.rad(rotation.Z))
        rig.weld[rig.gripKey] = (rig.grip - rig.grip.Position) + rig.grip.Position * factor
        if rig.mesh then
            rig.mesh.Scale = rig.meshScale * factor
            rig.mesh.Offset = rig.meshOffset * factor
        else
            rig.handle.Size = rig.handleSize * factor
        end
    end

    -- Returns total emitter count and how many have an original Rate of 0 (those are script-driven bursts
    -- in the original asset; a Rate multiplier cannot scale 0).
    function Catalog.applyEffects(entry)
        local instance = entry.instance
        if not instance or not instance.Parent then return 0, 0 end
        for _, descendant in ipairs(instance:GetDescendants()) do
            if descendant:IsA("ParticleEmitter") then Catalog.fxRecord(instance, descendant) end
        end
        local total, idle = 0, 0
        for emitter, rec in pairs(records) do
            if rec.accessory == instance then
                Catalog.fxCompose(emitter)
                total = total + 1
                if rec.base.Rate == 0 then idle = idle + 1 end
            end
        end
        entry.fxCount, entry.fxIdle = total, idle
        return total, idle
    end

    local function mount(entry, character, token)
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid then return false, "캐릭터를 찾을 수 없습니다" end
        local accessory, err = buildLocalAccessory(entry.item)
        local builtLocally = accessory ~= nil
        if not accessory then accessory, err = loadAccessory(entry.item.id) end
        if not accessory then return false, err end
        local function stale() return entry.token ~= token or player.Character ~= character end
        if stale() then
            accessory:Destroy()
            return false, "취소됨"
        end
        local added, addError = pcall(function() humanoid:AddAccessory(accessory) end)
        if not added then
            local parented = pcall(function() accessory.Parent = character end)
            if not parented or accessory.Parent ~= character then
                accessory:Destroy()
                return false, "장착 실패: " .. tostring(addError)
            end
        end
        entry.instance = accessory
        entry.fxBase = {}
        entry.fxConn = accessory.DescendantAdded:Connect(function(descendant)
            if not descendant:IsA("ParticleEmitter") or entry.fxPending then return end
            entry.fxPending = true
            task.defer(function()
                entry.fxPending = false
                if entry.instance ~= accessory then return end
                Catalog.applyEffects(entry)
                changed()
            end)
        end)
        task.wait()
        if stale() then
            accessory:Destroy()
            return false, "취소됨"
        end
        local handle = accessory:FindFirstChild("Handle")
        if not handle then return false, "Handle 파트가 없습니다" end
        ensureWeld(character, accessory)
        local weld, bodyKey, gripKey = bodyWeld(character, handle)
        if not weld then return false, "몸에 맞는 부착 지점이 없습니다" end
        for _, part in ipairs(accessory:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
                part.CanTouch = false
                part.Massless = true
            end
        end
        local mesh = handle:FindFirstChildWhichIsA("SpecialMesh")
        entry.rig = {
            handle = handle, weld = weld, bodyKey = bodyKey, gripKey = gripKey,
            body = weld[bodyKey], grip = weld[gripKey], handleSize = handle.Size,
            mesh = mesh, meshScale = mesh and mesh.Scale, meshOffset = mesh and mesh.Offset,
        }
        Catalog.apply(entry)
        Catalog.applyEffects(entry)
        if builtLocally then
            task.spawn(transplantEffects, entry, accessory)
        else
            entry.fxStatus = "원본 에셋 그대로 사용"
        end
        return true
    end

    function Catalog.wear(entry)
        if not Catalog.contains(entry) then return end
        if entry.item.apply then
            entry.worn, entry.status = true, "on"
            entry.item.apply(true)
            changed()
            return
        end
        if not entry.item.id then
            notify("아이템 장착", entry.name .. ": 에셋 ID가 아직 없습니다", "Error")
            return
        end
        entry.worn = true
        if entry.status == "loading" then return end
        if entry.instance and entry.instance.Parent == player.Character and entry.rig then return end
        release(entry)
        entry.status = "loading"
        local token = entry.token
        changed()
        task.spawn(function()
            local character = player.Character
            local ran, ok, err = pcall(mount, entry, character, token)
            if entry.token ~= token then return end
            if ran and ok then
                entry.status = "on"
                notify("아이템 장착", entry.name .. " 장착 완료", "Success")
            elseif player.Character ~= character then
                release(entry)
                entry.status = "off"
            else
                release(entry)
                entry.worn, entry.status = false, "error"
                notify("아이템 장착", entry.name .. ": " .. tostring(ran and err or ok), "Error")
            end
            changed()
        end)
    end

    function Catalog.unwear(entry)
        if not Catalog.contains(entry) then return end
        local wasWorn = entry.worn
        entry.worn, entry.status = false, "off"
        release(entry)
        if entry.item.apply and wasWorn then entry.item.apply(false) end
        changed()
    end

    function Catalog.remove(entry)
        local index = table.find(Catalog.entries, entry)
        if not index then return end
        Catalog.unwear(entry)
        table.remove(Catalog.entries, index)
        changed()
    end

    local function bounded(value, low, high)
        return math.clamp(math.floor(value * 100 + 0.5) / 100, low, high)
    end

    function Catalog.setPosition(entry, value)
        local limit = Catalog.positionLimit
        entry.position = Vector3.new(bounded(value.X, -limit, limit), bounded(value.Y, -limit, limit), bounded(value.Z, -limit, limit))
        Catalog.apply(entry)
    end

    function Catalog.setRotation(entry, value)
        entry.rotation = Vector3.new(bounded(value.X, -180, 180), bounded(value.Y, -180, 180), bounded(value.Z, -180, 180))
        Catalog.apply(entry)
    end

    function Catalog.setSize(entry, size, axis)
        local low, high = Catalog.minScale, Catalog.maxScale
        entry.size = bounded(size, low, high)
        entry.axis = Vector3.new(bounded(axis.X, low, high), bounded(axis.Y, low, high), bounded(axis.Z, low, high))
        Catalog.apply(entry)
    end

    function Catalog.setEffects(entry, key, value)
        local fx = entry.fx
        if key == "enabled" then
            fx.enabled = value == true
        else
            local limit = Catalog.fxLimits[key]
            if not limit or type(value) ~= "number" or value ~= value then return end
            fx[key] = bounded(value, limit[1], limit[2])
        end
        Catalog.applyEffects(entry)
    end

    function Catalog.duplicate(entry)
        if not Catalog.contains(entry) then return nil, "선택한 액세서리가 없습니다" end
        if entry.item.apply then return nil, "이 항목은 복제할 수 없습니다" end
        local copy, err = Catalog.add(entry.item, entry.name, entry.kind)
        if not copy then return nil, err end
        Catalog.setRotation(copy, entry.rotation)
        Catalog.setSize(copy, entry.size, entry.axis)
        Catalog.setPosition(copy, entry.position + Vector3.new(0.5, 0, 0))
        copy.fx = table.clone(entry.fx)
        if entry.worn then Catalog.wear(copy) end
        return copy
    end

    function Catalog.clear()
        for i = #Catalog.entries, 1, -1 do
            Catalog.remove(Catalog.entries[i])
        end
    end

    player.CharacterAdded:Connect(function(character)
        for _, entry in ipairs(Catalog.entries) do
            if not entry.item.apply then
                release(entry)
                entry.status = "off"
            end
        end
        changed()
        task.wait(1)
        if player.Character ~= character then return end
        for _, entry in ipairs(Catalog.entries) do
            if entry.worn and not entry.item.apply then Catalog.wear(entry) end
        end
    end)
end

-- Catalog phase 2: client-only control of accessory-owned particles, scripted motion, and catalog storage.
do
    local Catalog = API.Catalog
    local DIR = "HoshinoCatalog"

    local DEFAULTS = {
        rate = 20, burstCount = 30, speedMin = 2, speedMax = 4, spread = 20,
        useAxis = false, velX = 0, velY = 4, velZ = 0,
        accelX = 0, accelY = 0, accelZ = 0, drag = 0, inherit = 0, gravity = 0,
        schema = 2, anchor = "original", bodyPart = "root", accessoryId = 0, accessoryUid = 0,
        fixedSet = false, fixedX = 0, fixedY = 0, fixedZ = 0,
        offX = 0, offY = 0, offZ = 0, rangeX = 1, rangeY = 1, rangeZ = 1,
        sizeStart = 0.4, sizeEnd = 0.1, transStart = 0, transEnd = 1,
        color1 = { 1, 0.71, 1 }, color2 = { 1, 1, 1 },
        rotation = 0, rotSpeed = 0, lifeMin = 1, lifeMax = 2, light = 0.5,
        texture = "rbxasset://textures/particles/sparkles_main.dds",
        motion = "none", radius = 4, spin = 0.5, height = 6, riseSpeed = 3, satellites = 3,
        burstLoop = false, burstInterval = 1, follow = true, locked = false,
        ghost = false, ghostInterval = 0.12, ghostLife = 0.5,
    }

    local RANGE = {
        schema = { 2, 2 }, rate = { 0, 500 }, burstCount = { 1, 500 }, speedMin = { 0, 100 }, speedMax = { 0, 100 }, spread = { 0, 180 },
        velX = { -50, 50 }, velY = { -50, 50 }, velZ = { -50, 50 },
        accelX = { -100, 100 }, accelY = { -100, 100 }, accelZ = { -100, 100 },
        drag = { 0, 20 }, inherit = { 0, 1 }, gravity = { -1, 1 },
        accessoryId = { 0, 1e15 }, accessoryUid = { 0, 1e9 },
        fixedX = { -1e5, 1e5 }, fixedY = { -1e5, 1e5 }, fixedZ = { -1e5, 1e5 },
        offX = { -10, 10 }, offY = { -10, 10 }, offZ = { -10, 10 },
        rangeX = { 0.05, 20 }, rangeY = { 0.05, 20 }, rangeZ = { 0.05, 20 },
        sizeStart = { 0, 10 }, sizeEnd = { 0, 10 }, transStart = { 0, 1 }, transEnd = { 0, 1 },
        rotation = { -180, 180 }, rotSpeed = { -720, 720 }, lifeMin = { 0.1, 20 }, lifeMax = { 0.1, 20 }, light = { 0, 1 },
        radius = { 0.5, 20 }, spin = { -3, 3 }, height = { 1, 30 }, riseSpeed = { 0.5, 20 }, satellites = { 1, 6 },
        burstInterval = { 0.2, 5 }, ghostInterval = { 0.05, 0.5 }, ghostLife = { 0.1, 2 },
    }

    local ENUMS = {
        anchor = { original = true, body = true, accessory = true, fixed = true },
        bodyPart = { root = true, head = true, torso = true, leftArm = true, rightArm = true, leftLeg = true, rightLeg = true },
        motion = { none = true, circle = true, spiral = true, orbit = true, rise = true },
    }

    local BODY = {
        root = { "HumanoidRootPart" }, head = { "Head" }, torso = { "UpperTorso", "Torso" },
        leftArm = { "LeftHand", "Left Arm" }, rightArm = { "RightHand", "Right Arm" },
        leftLeg = { "LeftFoot", "Left Leg" }, rightLeg = { "RightFoot", "Right Leg" },
    }

    local function finite(v)
        return type(v) == "number" and v == v and v > -math.huge and v < math.huge
    end

    local function sanitize(raw)
        local out = {}
        raw = type(raw) == "table" and raw or {}
        for key, default in pairs(DEFAULTS) do
            local value = raw[key]
            if type(default) == "table" then
                local ok = type(value) == "table" and finite(value[1]) and finite(value[2]) and finite(value[3])
                local source = ok and value or default
                out[key] = { math.clamp(source[1], 0, 1), math.clamp(source[2], 0, 1), math.clamp(source[3], 0, 1) }
            elseif type(default) == "number" then
                if not finite(value) then value = default end
                out[key] = math.clamp(value, RANGE[key][1], RANGE[key][2])
            elseif type(default) == "boolean" then
                if type(value) ~= "boolean" then value = default end
                out[key] = value
            else
                if type(value) ~= "string" or (ENUMS[key] and not ENUMS[key][value]) then value = default end
                out[key] = value
            end
        end
        -- Presets saved before schema 2 stored "body/root" as their untouched default.
        if raw.schema ~= 2 and out.anchor == "body" and out.bodyPart == "root" then out.anchor = "original" end
        out.satellites = math.floor(out.satellites + 0.5)
        out.burstCount = math.floor(out.burstCount + 0.5)
        return out
    end

    local function motionOffset(cfg, t, index, count)
        local mode = cfg.motion
        local angle = t * cfg.spin * math.pi * 2 + (index - 1) * math.pi * 2 / count
        local x, z = math.cos(angle) * cfg.radius, math.sin(angle) * cfg.radius
        if mode == "circle" then return x, 0, z end
        if mode == "spiral" then return x, (t * cfg.riseSpeed) % cfg.height - cfg.height / 2, z end
        if mode == "orbit" then
            local tilt = math.rad(30)
            return x, z * math.sin(tilt), z * math.cos(tilt)
        end
        if mode == "rise" then return 0, (t * cfg.riseSpeed) % cfg.height - 3, 0 end
        return 0, 0, 0
    end

    local P = { cfg = sanitize(nil), playing = false, status = "off", count = 0 }
    API.Particles = P
    P.sanitize, P.motionOffset = sanitize, motionOffset

    local records = Catalog.fxRecords
    local ghosts = {}
    local touched = {} -- keys the user changed; untouched properties keep the accessory's original value
    local emitState    -- nil: original, true: forced on, false: forced off
    local folder, connection
    local clock, frameCount, scanTimer, burstTimer, ghostTimer = 0, 0, 0, 0, 0
    local dirty = false

    local function has(...)
        for _, key in ipairs({ ... }) do
            if touched[key] then return true end
        end
        return false
    end

    local function same(a, b)
        if type(a) == "number" then return math.abs(a - b) < 0.001 end
        if type(a) == "table" then return same(a[1], b[1]) and same(a[2], b[2]) and same(a[3], b[3]) end
        return a == b
    end

    local function active() return emitState ~= nil or next(touched) ~= nil end

    local function localOnly(part)
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        part.CastShadow = false
        part.Massless = true
    end

    local function color3(t) return Color3.new(t[1], t[2], t[3]) end

    Catalog.overlay = function(out)
        local c = P.cfg
        if has("rate") then out.Rate = c.rate end
        if c.useAxis then
            out.Speed = NumberRange.new(Vector3.new(c.velX, c.velY, c.velZ).Magnitude)
            out.SpreadAngle = Vector2.new(0, 0)
            out.EmissionDirection = Enum.NormalId.Top
        else
            if has("speedMin", "speedMax") then
                out.Speed = NumberRange.new(math.min(c.speedMin, c.speedMax), math.max(c.speedMin, c.speedMax))
            end
            if has("spread") then out.SpreadAngle = Vector2.new(c.spread, c.spread) end
        end
        if c.burstLoop then
            out.Rate = 0
            out.SpreadAngle = Vector2.new(180, 180)
        end
        local a = out.Acceleration
        out.Acceleration = Vector3.new(
            has("accelX") and c.accelX or a.X,
            (has("accelY") and c.accelY or a.Y) - workspace.Gravity * c.gravity,
            has("accelZ") and c.accelZ or a.Z)
        if has("drag") then out.Drag = c.drag end
        if has("inherit") then out.VelocityInheritance = c.inherit end
        if has("locked") then out.LockedToPart = c.locked end
        if has("sizeStart", "sizeEnd") then out.Size = NumberSequence.new(c.sizeStart, c.sizeEnd) end
        if has("transStart", "transEnd") then out.Transparency = NumberSequence.new(c.transStart, c.transEnd) end
        if has("color1", "color2") then out.Color = ColorSequence.new(color3(c.color1), color3(c.color2)) end
        if has("rotation") then out.Rotation = NumberRange.new(c.rotation) end
        if has("rotSpeed") then out.RotSpeed = NumberRange.new(c.rotSpeed) end
        if has("lifeMin", "lifeMax") then
            out.Lifetime = NumberRange.new(math.min(c.lifeMin, c.lifeMax), math.max(c.lifeMin, c.lifeMax))
        end
        if has("light") then out.LightEmission = c.light end
        if has("texture") then out.Texture = c.texture end
        return emitState
    end

    local function ensureFolder()
        if folder and folder.Parent == workspace then return folder end
        if folder then folder:Destroy() end
        folder = Instance.new("Folder")
        folder.Name = "HoshinoParticleHosts"
        folder.Parent = workspace
        return folder
    end

    -- Picks up emitters on every accessory the character wears (catalog-mounted and avatar).
    local function scan()
        local character = player.Character
        for emitter, rec in pairs(records) do
            if not character or rec.accessory.Parent ~= character then
                Catalog.fxUnhost(emitter, rec)
                records[emitter] = nil
            end
        end
        if character then
            for _, accessory in ipairs(character:GetChildren()) do
                if accessory:IsA("Accessory") then
                    for _, d in ipairs(accessory:GetDescendants()) do
                        if d:IsA("ParticleEmitter") and not records[d] then
                            Catalog.fxRecord(accessory, d)
                            Catalog.fxCompose(d)
                        end
                    end
                end
            end
        end
        local count = 0
        for _ in pairs(records) do count = count + 1 end
        P.count = count
    end

    local function accessoryPart()
        local fallback
        for _, entry in ipairs(Catalog.entries) do
            local handle = entry.rig and entry.rig.handle
            if handle and handle.Parent then
                if entry.uid == P.cfg.accessoryUid and entry.item.id == P.cfg.accessoryId then return handle end
                if entry.item.id == P.cfg.accessoryId then fallback = fallback or handle end
            end
        end
        return fallback
    end

    local function needsHost()
        local c = P.cfg
        return c.useAxis or not c.follow or c.motion ~= "none" or c.anchor ~= "original"
            or c.offX ~= 0 or c.offY ~= 0 or c.offZ ~= 0 or has("rangeX", "rangeY", "rangeZ")
    end

    -- Moves the accessory's own emitter onto a local invisible part; no emitter is created or cloned.
    local function place(emitter, rec, index)
        local c = P.cfg
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then return false, "캐릭터 없음" end
        local home = rec.home
        local homeFrame
        if home:IsA("Attachment") then homeFrame = home.WorldCFrame
        elseif home:IsA("BasePart") then homeFrame = home.CFrame
        else return false, "위치를 옮길 수 없는 이미터" end

        local frame
        if c.anchor == "fixed" then
            if not c.fixedSet then return false, "고정 위치가 지정되지 않음" end
            frame = CFrame.new(c.fixedX, c.fixedY, c.fixedZ)
        elseif not c.follow and rec.frozen then
            frame = rec.frozen
        else
            if c.anchor == "original" then
                frame = homeFrame
            elseif c.anchor == "accessory" then
                local part = accessoryPart()
                if not part then return false, "착용 중인 대상 액세서리 없음" end
                frame = part.CFrame
            else
                local part
                for _, name in ipairs(BODY[c.bodyPart]) do
                    part = part or character:FindFirstChild(name)
                end
                if not part then return false, "해당 신체 부위 없음" end
                frame = (root.CFrame - root.CFrame.Position) + part.Position
            end
            rec.frozen = frame
        end

        local host = rec.host
        if not host then
            host = Instance.new("Part")
            host.Name = "Host"
            localOnly(host)
            host.Transparency = 1
            host.Parent = ensureFolder()
            rec.host = host
        end
        if has("rangeX", "rangeY", "rangeZ") then
            host.Size = Vector3.new(c.rangeX, c.rangeY, c.rangeZ)
        elseif home:IsA("BasePart") then
            host.Size = home.Size
        else
            host.Size = Vector3.new(0.05, 0.05, 0.05)
        end

        -- One emitter cannot be in several places, so orbit points are visited frame by frame.
        local points = c.motion == "orbit" and c.satellites or 1
        local mx, my, mz = motionOffset(c, clock, (index + frameCount) % points + 1, points)
        local rootRotation = root.CFrame - root.CFrame.Position
        local at = frame.Position + rootRotation * Vector3.new(c.offX + mx, c.offY + my, c.offZ + mz)
        local direction = Vector3.new(c.velX, c.velY, c.velZ)
        if c.useAxis and direction.Magnitude > 0.001 then
            local up = (rootRotation * direction).Unit
            local reference = math.abs(up.Y) < 0.99 and Vector3.new(0, 1, 0) or Vector3.new(1, 0, 0)
            host.CFrame = CFrame.fromMatrix(at, up:Cross(reference).Unit, up)
        else
            host.CFrame = (frame - frame.Position) + at
        end
        host.AssemblyLinearVelocity = c.follow and root.AssemblyLinearVelocity or Vector3.zero
        if emitter.Parent ~= host then emitter.Parent = host end
        return true
    end

    local function refresh()
        if not (dirty or active()) then return end
        if dirty or scanTimer >= 0.25 then
            scanTimer = 0
            scan()
        end
        local move = needsHost()
        local index, why = 0, nil
        for emitter, rec in pairs(records) do
            index = index + 1
            if move then
                local ok, reason = place(emitter, rec, index)
                if not ok then
                    Catalog.fxUnhost(emitter, rec)
                    why = reason
                end
            else
                Catalog.fxUnhost(emitter, rec)
            end
        end
        if dirty then
            dirty = false
            for emitter in pairs(records) do Catalog.fxCompose(emitter) end
        end
        if not active() then P.status = "off"
        elseif index == 0 then P.status = "착용한 액세서리에 파티클 없음"
        else P.status = why or "ok" end
    end

    local function emitAll()
        for emitter, rec in pairs(records) do
            if Catalog.fxFor(rec).enabled then emitter:Emit(P.cfg.burstCount) end
        end
    end

    local function clearGhosts()
        for i = #ghosts, 1, -1 do
            ghosts[i].model:Destroy()
            ghosts[i] = nil
        end
    end

    local function spawnGhost()
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or root.AssemblyLinearVelocity.Magnitude < 1 then return end
        while #ghosts >= 12 do table.remove(ghosts, 1).model:Destroy() end
        local model = Instance.new("Model")
        model.Name = "Afterimage"
        local parts = {}
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") and part ~= root and part.Transparency < 1 then
                local copy = part:Clone()
                if copy then
                    for _, child in ipairs(copy:GetChildren()) do
                        if child:IsA("SpecialMesh") then child.TextureId = ""
                        elseif not child:IsA("DataModelMesh") then child:Destroy() end
                    end
                    if copy:IsA("MeshPart") then copy.TextureID = "" end
                    localOnly(copy)
                    copy.Material = Enum.Material.ForceField
                    copy.Color = color3(P.cfg.color1)
                    copy.Transparency = 0.3
                    copy.CFrame = part.CFrame
                    copy.Parent = model
                    parts[#parts + 1] = copy
                end
            end
        end
        model.Parent = ensureFolder()
        ghosts[#ghosts + 1] = { model = model, parts = parts, age = 0 }
    end

    local function stopLoopIfIdle()
        if connection and not active() and not dirty and #ghosts == 0 and not P.cfg.ghost then
            connection:Disconnect()
            connection = nil
        end
    end

    local function step(dt)
        dt = math.min(dt, 0.1)
        clock = clock + dt
        frameCount = frameCount + 1
        scanTimer = scanTimer + dt
        local c = P.cfg
        refresh()
        if active() and emitState ~= false and c.burstLoop then
            burstTimer = burstTimer + dt
            if burstTimer >= c.burstInterval then
                burstTimer = 0
                emitAll()
            end
        end
        for i = #ghosts, 1, -1 do
            local ghost = ghosts[i]
            ghost.age = ghost.age + dt
            local k = ghost.age / c.ghostLife
            if k >= 1 then
                ghost.model:Destroy()
                table.remove(ghosts, i)
            else
                for _, part in ipairs(ghost.parts) do part.Transparency = 0.3 + 0.7 * k end
            end
        end
        if c.ghost then
            ghostTimer = ghostTimer + dt
            if ghostTimer >= c.ghostInterval then
                ghostTimer = 0
                spawnGhost()
            end
        end
        stopLoopIfIdle()
    end
    P.step = step

    local function ensureLoop()
        if not connection then connection = RunService.RenderStepped:Connect(step) end
    end

    local function apply()
        dirty = true
        refresh()
        ensureLoop()
    end

    local function unfreeze()
        for _, rec in pairs(records) do rec.frozen = nil end
    end

    function P.set(key, value)
        local old = P.cfg[key]
        local draft = {}
        for k, v in pairs(P.cfg) do draft[k] = v end
        draft[key] = value
        P.cfg = sanitize(draft)
        if same(old, P.cfg[key]) then return end
        touched[key] = true
        if key == "anchor" or key == "bodyPart" or key == "accessoryUid" or key == "follow" then unfreeze() end
        apply()
    end

    function P.load(raw)
        P.cfg = sanitize(raw)
        table.clear(touched)
        for key, default in pairs(DEFAULTS) do
            if not same(default, P.cfg[key]) then touched[key] = true end
        end
        unfreeze()
        apply()
    end

    function P.play()
        P.playing, emitState = true, true
        apply()
        return P.status == "ok", P.status
    end

    function P.stop()
        P.playing, emitState = false, false
        apply()
    end

    -- Back to the accessory's original look and position (section 5 multipliers stay).
    function P.restore()
        P.playing, emitState = false, nil
        P.cfg = sanitize(nil)
        table.clear(touched)
        clearGhosts()
        apply()
    end

    function P.burst()
        apply()
        if P.count == 0 then return false, "착용한 액세서리에 파티클 없음" end
        -- Emit right after an emitter is moved can be dropped before the next rendered frame.
        task.delay(0.05, emitAll)
        return true
    end

    function P.clear()
        for emitter in pairs(records) do emitter:Clear() end
        clearGhosts()
    end

    function P.captureFixed()
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then return false end
        local at = root.Position
        P.set("fixedX", at.X); P.set("fixedY", at.Y); P.set("fixedZ", at.Z)
        P.set("fixedSet", true)
        P.set("anchor", "fixed")
        return true
    end

    function P.destroy()
        P.playing, emitState = false, nil
        P.cfg.ghost = false
        table.clear(touched)
        if connection then connection:Disconnect(); connection = nil end
        Catalog.overlay = nil
        for emitter, rec in pairs(records) do
            Catalog.fxUnhost(emitter, rec)
            Catalog.fxCompose(emitter)
        end
        clearGhosts()
        if folder then folder:Destroy(); folder = nil end
    end

    -- Storage lives outside CONFIG_DIR so it never mixes with the script's own configs.
    local Store = {}
    API.CatalogStore = Store

    local function path(name) return DIR .. "/" .. name .. ".json" end

    function Store.load(name)
        local ok, result, err = pcall(function()
            if not isfile(path(name)) then return { version = 1 } end
            local data = HttpService:JSONDecode(readfile(path(name)))
            if type(data) ~= "table" or data.version ~= 1 then return nil, "지원하지 않는 형식 또는 버전" end
            return data
        end)
        if not ok then return nil, "읽기 실패: " .. tostring(result) end
        return result, err
    end

    function Store.save(name, data)
        local current, why = Store.load(name)
        if not current then return false, name .. ".json 을 덮어쓰지 않음 (" .. tostring(why) .. ")" end
        local ok, err = pcall(function()
            if not isfolder(DIR) then makefolder(DIR) end
            if isfile(path(name)) then writefile(path(name .. ".bak"), readfile(path(name))) end
            data.version = 1
            writefile(path(name), HttpService:JSONEncode(data))
        end)
        if not ok then return false, "저장 실패: " .. tostring(err) end
        return true
    end

    local function triple(v) return { v.X, v.Y, v.Z } end

    local function vector(t, fallback)
        if type(t) == "table" and finite(t[1]) and finite(t[2]) and finite(t[3]) then
            return Vector3.new(t[1], t[2], t[3])
        end
        return fallback
    end

    function Store.record(entry)
        return {
            id = entry.item.id, special = entry.item.apply and entry.item.name or nil,
            name = entry.name, kind = entry.kind, worn = entry.worn,
            position = triple(entry.position), rotation = triple(entry.rotation),
            size = entry.size, axis = triple(entry.axis),
            fx = { enabled = entry.fx.enabled, rate = entry.fx.rate, speed = entry.fx.speed, life = entry.fx.life },
        }
    end

    function Store.outfit()
        local list = {}
        for _, entry in ipairs(Catalog.entries) do list[#list + 1] = Store.record(entry) end
        return list
    end

    function Store.applyTransform(entry, record)
        if entry.item.apply then return end
        Catalog.setPosition(entry, vector(record.position, Vector3.zero))
        Catalog.setRotation(entry, vector(record.rotation, Vector3.zero))
        Catalog.setSize(entry, finite(record.size) and record.size or 1, vector(record.axis, Vector3.one))
        local fx = type(record.fx) == "table" and record.fx or nil
        if fx then
            entry.fx.enabled = fx.enabled ~= false
            for key, limit in pairs(Catalog.fxLimits) do
                if finite(fx[key]) then entry.fx[key] = math.clamp(fx[key], limit[1], limit[2]) end
            end
            Catalog.applyEffects(entry)
        end
    end

    local function resolveItem(record, specials)
        if type(record.special) == "string" then return specials[record.special] end
        if not finite(record.id) or record.id <= 0 then return nil end
        for _, item in ipairs(API.CatalogItems) do
            if item.id == record.id then return item end
        end
        return { id = record.id, name = tostring(record.name), kind = tostring(record.kind) }
    end

    -- Replaces the current accessory list. Returns restored and skipped counts.
    function Store.restoreOutfit(list, specials)
        if type(list) ~= "table" then return 0, 0 end
        Catalog.clear()
        local done, skipped = 0, 0
        for _, record in ipairs(list) do
            local item = type(record) == "table" and resolveItem(record, specials)
            local entry = item and Catalog.add(item, tostring(record.name), tostring(record.kind))
            if entry then
                Store.applyTransform(entry, record)
                if record.worn == true then Catalog.wear(entry) end
                done = done + 1
            else
                skipped = skipped + 1
            end
        end
        return done, skipped
    end

    function Store.presets()
        local data, err = Store.load("presets")
        if not data then return nil, err end
        local list = {}
        for _, preset in ipairs(type(data.presets) == "table" and data.presets or {}) do
            if type(preset) == "table" and type(preset.name) == "string" then list[#list + 1] = preset end
        end
        return list
    end

    function Store.createPreset(rawName, includeOutfit)
        local name = tostring(rawName or ""):match("^%s*(.-)%s*$")
        local length = utf8.len(name)
        if not length or length < 1 or length > 40 then return false, "이름은 1~40자로 입력하세요" end
        local list, err = Store.presets()
        if not list then return false, err end
        if #list >= 50 then return false, "프리셋은 최대 50개입니다" end
        for _, preset in ipairs(list) do
            if preset.name == name then return false, "같은 이름의 프리셋이 있습니다" end
        end
        list[#list + 1] = {
            name = name, particle = sanitize(P.cfg), playing = P.playing,
            outfit = includeOutfit and Store.outfit() or nil,
        }
        return Store.save("presets", { presets = list })
    end

    function Store.deletePreset(name)
        local list, err = Store.presets()
        if not list then return false, err end
        for i, preset in ipairs(list) do
            if preset.name == name then
                table.remove(list, i)
                return Store.save("presets", { presets = list })
            end
        end
        return false, "프리셋을 찾을 수 없습니다"
    end

    function Store.loadPreset(name, specials)
        local list, err = Store.presets()
        if not list then return false, err end
        for _, preset in ipairs(list) do
            if preset.name == name then
                local done, skipped = 0, 0
                if preset.outfit then done, skipped = Store.restoreOutfit(preset.outfit, specials) end
                P.restore()
                P.load(preset.particle)
                if preset.playing == true then P.play() end
                return true, done, skipped
            end
        end
        return false, "프리셋을 찾을 수 없습니다"
    end
end

-- Fly: port of "FLY GUI V3 by XNEO" (hover with BodyGyro + BodyVelocity, walk with TranslateBy on MoveDirection,
-- UP / DOWN to change altitude). The original ScreenGui is replaced by the Player tab section and its library buttons.
do
    local FLY_KEYS = { Up = Enum.KeyCode.Space, Down = Enum.KeyCode.LeftControl }
    local STATES = {
        Enum.HumanoidStateType.Climbing,
        Enum.HumanoidStateType.FallingDown,
        Enum.HumanoidStateType.Flying,
        Enum.HumanoidStateType.Freefall,
        Enum.HumanoidStateType.GettingUp,
        Enum.HumanoidStateType.Jumping,
        Enum.HumanoidStateType.Landed,
        Enum.HumanoidStateType.Physics,
        Enum.HumanoidStateType.PlatformStanding,
        Enum.HumanoidStateType.Ragdoll,
        Enum.HumanoidStateType.Running,
        Enum.HumanoidStateType.RunningNoPhysics,
        Enum.HumanoidStateType.Seated,
        Enum.HumanoidStateType.StrafingNoPhysics,
        Enum.HumanoidStateType.Swimming,
    }

    local Fly = { Active = false }
    API.Fly = Fly

    local session = nil

    local function verticalAxis()
        local axis = 0
        if not UserInputService:GetFocusedTextBox() then
            if UserInputService:IsKeyDown(FLY_KEYS.Up) then axis += 1 end
            if UserInputService:IsKeyDown(FLY_KEYS.Down) then axis -= 1 end
        end
        return math.clamp(axis, -1, 1)
    end

    local function endSession(s)
        if not s or s.ended then return end
        s.ended = true
        if session == s then session = nil end
        for _, c in ipairs(s.connections) do c:Disconnect() end
        if s.gyro then s.gyro:Destroy() end
        if s.velocity then s.velocity:Destroy() end

        local hum = s.hum
        if hum.Parent then
            for state, was in pairs(s.states) do pcall(hum.SetStateEnabled, hum, state, was) end
            hum.PlatformStand = s.platformStand
            if hum.Health > 0 then pcall(hum.ChangeState, hum, Enum.HumanoidStateType.RunningNoPhysics) end
        end
        if s.animate and s.animate.Parent then s.animate.Disabled = s.animateWas end
        for track, speed in pairs(s.tracks) do pcall(track.AdjustSpeed, track, speed) end
    end

    local function startSession(char)
        endSession(session)
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then return false end

        local s = {
            char = char, hum = hum, root = root,
            states = {}, tracks = {}, connections = {},
            platformStand = hum.PlatformStand,
        }

        for _, state in ipairs(STATES) do
            local ok, was = pcall(hum.GetStateEnabled, hum, state)
            if ok then
                s.states[state] = was
                pcall(hum.SetStateEnabled, hum, state, false)
            end
        end

        local animate = char:FindFirstChild("Animate")
        if animate and animate:IsA("LocalScript") then
            s.animate = animate
            s.animateWas = animate.Disabled
            animate.Disabled = true
        end
        local animator = hum:FindFirstChildOfClass("Animator")
        local okTracks, playing = pcall(function()
            return (animator or hum):GetPlayingAnimationTracks()
        end)
        if okTracks then
            for _, track in ipairs(playing) do
                s.tracks[track] = track.Speed
                track:AdjustSpeed(0)
            end
        end

        hum.PlatformStand = true
        pcall(hum.ChangeState, hum, Enum.HumanoidStateType.Swimming)

        local gyro = Instance.new("BodyGyro")
        gyro.Name = "HoshinoFlyGyro"
        gyro.P = 9e4
        gyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
        gyro.CFrame = root.CFrame
        gyro.Parent = root
        local velocity = Instance.new("BodyVelocity")
        velocity.Name = "HoshinoFlyVelocity"
        velocity.Velocity = Vector3.new(0, 0.1, 0)
        velocity.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        velocity.Parent = root
        s.gyro, s.velocity = gyro, velocity

        s.connections[#s.connections + 1] = RunService.Heartbeat:Connect(function(dt)
            if s.ended or not root.Parent or hum.Health <= 0 then return end
            if API.IsAcquiringWeapon and API.IsAcquiringWeapon() then return end
            dt = math.min(dt, 0.1)

            local delta = Vector3.zero
            local move = hum.MoveDirection
            local levels = Settings.FlySpeed
            if move.Magnitude > 0 and levels > 0 then
                delta += move * (levels * 60 * dt)
            end
            local axis = verticalAxis()
            if axis ~= 0 then
                delta += Vector3.new(0, axis * Settings.FlyVerticalSpeed * dt, 0)
            end
            if delta.Magnitude > 0 and delta.Magnitude < 1e4 then char:TranslateBy(delta) end

            local cam = workspace.CurrentCamera
            if cam then gyro.CFrame = cam.CFrame end
        end)
        s.connections[#s.connections + 1] = hum.Died:Connect(function() endSession(s) end)
        s.connections[#s.connections + 1] = char.AncestryChanged:Connect(function(_, parent)
            if not parent then endSession(s) end
        end)

        session = s
        return true
    end

    function Fly.SetEnabled(on)
        Fly.Active = on == true
        if not Fly.Active then
            endSession(session)
            return
        end
        local char = player.Character
        if not (char and startSession(char)) then
            notify("비행", "캐릭터가 준비되면 비행이 시작됩니다.", "Info")
        end
    end

    -- One-click altitude step for the library buttons (world up axis, studs).
    function Fly.Nudge(direction)
        local s = session
        if not (Fly.Active and s and not s.ended and s.root.Parent) then
            notify("비행", "비행을 먼저 켜세요.", "Info")
            return
        end
        local step = Settings.FlyStep
        if type(step) ~= "number" or step ~= step or step <= 0 or step > 1000 then return end
        s.char:TranslateBy(Vector3.new(0, direction * step, 0))
    end

    player.CharacterAdded:Connect(function(char)
        endSession(session)
        if not Fly.Active then return end
        task.spawn(function()
            char:WaitForChild("HumanoidRootPart", 10)
            char:WaitForChild("Humanoid", 10)
            task.wait(0.7)
            if Fly.Active and player.Character == char and not session then
                startSession(char)
            end
        end)
    end)
end

do
    local CharTab = Tabs.Player

    local SpeedSec = CharTab:AddSection("이동 속도")
    local speedSlider, speedInput
    local speedSyncing = false
    local fineStep = 1

    local function speedText(v) return string.format("%g", v) end

    local function pushSpeed(raw, from)
        local ok, value = API.Speed.SetValue(raw)
        if not ok then return false end
        speedSyncing = true
        if from ~= "slider" then Ui.set(speedSlider, value) end
        if from ~= "input" then Ui.set(speedInput, speedText(value)) end
        speedSyncing = false
        return true, value
    end

    toggle(SpeedSec, "이동 속도 사용", {
        default = false, icon = "bolt",
        desc = "끄면 원래 이동 속도로 복원",
        apply = function(on) API.Speed.SetEnabled(on) end,
    })
    speedSlider = slider(SpeedSec, "이동 속도", 0, 200, {
        default = API.Speed.State.Value, step = 0.5,
        desc = "슬라이더는 0~200, 직접 입력은 0~500까지",
        apply = function(v)
            if speedSyncing then return end
            pushSpeed(v, "slider")
        end,
    })
    speedInput = text(SpeedSec, "이동 속도 직접 입력", speedText(API.Speed.State.Value), function(raw)
        if speedSyncing then return end
        local n = tonumber((tostring(raw):gsub("%s+", "")))
        if n == nil or n ~= n then
            Ui.set(speedInput, speedText(API.Speed.State.Value))
            return notify("이동 속도", "숫자를 입력하세요.", "Error")
        end
        local ok, value = pushSpeed(n, "input")
        if ok and value ~= n then
            notify("이동 속도", "허용 범위(0~500)로 보정했습니다: " .. speedText(value), "Info")
        end
    end, { desc = "소수 입력 가능" })
    Picker.single(SpeedSec, "미세 조절 단위 선택", {
        { "0.5", 0.5 }, { "1", 1 }, { "5", 5 },
    }, fineStep, function(v) fineStep = v end, { segmented = true })
    buttons(SpeedSec, {
        { Title = "감소", Callback = function() pushSpeed(API.Speed.State.Value - fineStep) end },
        { Title = "증가", Callback = function() pushSpeed(API.Speed.State.Value + fineStep) end },
        { Title = "기본 속도로", Style = "Primary", Callback = function()
            pushSpeed(API.Speed.GetDefault())
        end },
    })

    local MoveSec = CharTab:AddSection("이동과 상태")
    toggle(MoveSec, "벽 통과", { default=Settings.NoclipEnabled, apply=function(on) API.SetNoclipEnabled(on) end })
    toggle(MoveSec, "무한 점프", { default=Settings.InfiniteJumpEnabled, apply=function(on) API.SetInfiniteJumpEnabled(on) end })
    toggle(MoveSec, "무한 스태미나", { default=Settings.InfiniteStamina, apply=function(on) API.SetInfiniteStamina(on) end })
    toggle(MoveSec, "앉기 방지", { default=Settings.AntiSitEnabled, desc="켜면 의자·자동차에 앉지 않음. 끄면 정상적으로 앉기", apply=function(on) API.SetAntiSitEnabled(on) end })
    toggle(MoveSec, "테이저 무효화", { default=false, apply=function(on) API.SetAntiTaseEnabled(on) end })

    local spin = { on = false, speed = 10 }
    local function applySpin() Settings.SpinbotSpeed = spin.on and spin.speed or 0 end
    toggle(MoveSec, "회전 사용", { default=false, apply=function(on) spin.on = on; applySpin() end })
    slider(MoveSec, "회전 속도", 1, 60, { default=spin.speed, step=1, apply=function(v) spin.speed = v; applySpin() end })

    local FlySec = CharTab:AddSection("비행")
    -- the fly widgets are keyed, so their flag names stay unique; the counter is restored so later widgets keep their saved-config numbers
    local flagMark = flagSeq
    toggle(FlySec, "비행 사용", {
        key = "FlyEnabled",
        desc = "공중에 떠서 이동. 위·아래는 아래 버튼(한 번 누를 때마다 이동) 또는 PC에서 Space·왼쪽 Ctrl 누르고 있기",
        apply = function(on) API.Fly.SetEnabled(on) end,
    })
    slider(FlySec, "비행 속도", 1, 20, { key = "FlySpeed", step = 0.5, desc = "원본 Fly GUI의 단계 값. 1단계 = 60fps 기준 초당 약 60스터드" })
    slider(FlySec, "상하 이동 속도", 1, 100, { key = "FlyVerticalSpeed", step = 1, suffix = " 스터드/초" })
    slider(FlySec, "위·아래 버튼 이동 거리", 1, 100, { key = "FlyStep", step = 1, suffix = " 스터드", desc = "아래 위로·아래로 버튼을 한 번 누를 때 움직이는 거리" })
    buttons(FlySec, {
        { Title = "위로", Style = "Primary", Callback = function() API.Fly.Nudge(1) end },
        { Title = "아래로", Callback = function() API.Fly.Nudge(-1) end },
    })
    flagSeq = flagMark

    local InvisSec = CharTab:AddSection("투명화")
    toggle(InvisSec, "투명화", { default=Settings.InvisibleEnabled, apply=function(on) API.SetInvisibleEnabled(on) end })
    toggle(InvisSec, "다른 플레이어 투명화 방지", { default=Settings.AntiInvisibleEnabled, apply=function(on) API.SetAntiInvisibleEnabled(on) end })

    flagSeq += 2
    API.CatalogFlagMark = flagSeq
    flagSeq += 1

    local DeathSec = CharTab:AddSection("죽은 자리에서 바로 스폰")
    toggle(DeathSec, "무기로 죽으면 죽은 자리에서 스폰", { default=false, apply=function(on) API.DeathSpawn.SetEnabled(on) end })
    toggle(DeathSec, "무기 사망일 때만 적용", { default=true, desc="끄면 모든 사망에 적용", apply=function(on) API.DeathSpawn.SetOnlyWeapon(on) end })
end

do
    local WeaponTab = Tabs.Weapon

    local ModSec = WeaponTab:AddSection("총기 모드")
    toggle(ModSec, "총기 모드 사용", { default=Settings.GunModEnabled, apply=function(on) API.SetGunModEnabled(on) end })
    toggle(ModSec, "연사", { default=Settings.AutoFire, apply=function(on) API.SetGunModAutoFire(on) end })
    toggle(ModSec, "빠른 연사 속도", { default=Settings.FastFirerateEnabled, apply=function(on) API.SetGunModFastFirerate(on) end })
    toggle(ModSec, "자동 장전", { default=Settings.AutoReloadEnabled, apply=function(on) API.SetAutoReloadEnabled(on) end })
    slider(ModSec, "발사 간격", 0.01, 1, { default=Settings.FireRateValue, suffix=" 초", apply=function(v) API.SetGunModFireRate(v) end })

    local SwitchSec = WeaponTab:AddSection("총기 빠른 교체")
    toggle(SwitchSec, "총기 빠른 교체 사용", { default=Settings.GunSwitchEnabled, apply=function(on) API.ToggleGunSwitch(on) end })
    toggle(SwitchSec, "보유한 모든 총기 순환", { key="GunSwitchCycleAll", desc="켜면 아래에서 고른 총기 대신 보유 총기를 순환" })
    Picker.multi(SwitchSec, "교체할 총기 선택", weaponList(), Settings.GunSwitchList, function(values)
        replaceContents(Settings.GunSwitchList, values)
    end, { icon = "shuffle" })
    slider(SwitchSec, "교체 간격", 0.01, 1, { key="GunSwitchDelay", suffix=" 초" })

    local HitboxSec = WeaponTab:AddSection("히트박스 확장")
    toggle(HitboxSec, "히트박스 확장 사용", { key="HitboxExpanderEnabled" })
    toggle(HitboxSec, "같은 팀 제외", { key="HitboxTeamCheck" })
    choice(HitboxSec, "히트박스 모양 선택", { {"상자", "Box"}, {"구", "Ball"} }, "HitboxShape", nil, { segmented = true })
    slider(HitboxSec, "히트박스 크기", 1, 25, { key="HitboxSize" })
    slider(HitboxSec, "히트박스 투명도", 0, 1, { key="HitboxTransparency" })

    local GiveSec = WeaponTab:AddSection("무기 획득")
    toggle(GiveSec, "리스폰 시 자동 획득", { key="AutoGetWeapons", desc="리스폰할 때마다 선택한 무기를 획득" })
    Picker.multi(GiveSec, "획득할 무기 선택", weaponList(), Settings.GetWeaponsList, function(values)
        replaceContents(Settings.GetWeaponsList, values)
    end, { icon = "sword" })
    -- keeps later saved-config flag numbers unchanged after removing the snap-fallback toggle
    flagSeq += 1
    slider(GiveSec, "근접 시 지하 깊이", 0, 15, { key="GrabDepth", suffix=" 스터드" })
    button(GiveSec, "지금 획득", function() API.GetWeapons() end, { style = "Primary", icon = "check" })

    local SkinSec = WeaponTab:AddSection("무기 색상과 재질")
    toggle(SkinSec, "무기 색상 사용", { default=false, apply=function(on) API.SetWeaponColorEnabled(on) end })
    Picker.single(SkinSec, "무기 재질 선택", {
        {"매끈한 플라스틱", "SmoothPlastic"},
        {"보호막", "ForceField"},
        {"다이아몬드 플레이트", "DiamondPlate"},
        {"금속", "Metal"},
        {"대리석", "Marble"},
        {"네온", "Neon"},
    }, "SmoothPlastic", function(v) API.SetWeaponMaterial(v) end)
    slider(SkinSec, "무기 투명도", 0, 1, { default=0, apply=function(v) API.SetWeaponTransparency(v) end })
    color(SkinSec, "무기 색상", { default=Color3.fromRGB(255, 255, 255), apply=function(c) API.SetWeaponColorRGB(c) end })

    local TextureSec = WeaponTab:AddSection("무기 텍스처")
    assetOf(TextureSec, {
        toggle = "무기 텍스처 사용", pick = "무기 텍스처 선택",
        list = {
            {"매트릭스", "Matrix"},
            {"푸른 공허", "BlueVoid"},
            {"클래식 파랑 흰색", "ClassicBlueWhite"},
            {"초록 검정", "GreenBlack"},
            {"흰색", "White"},
            {"파란 하늘 흰 총", "BlueSkyWhiteGuns"},
            {"물 스킨", "Water"},
            {"오로라", "Aurora"},
            {"화려한 흰색", "EpicWhite"},
            {"분홍 흰색", "PinkWhite"},
            {"파란 별", "BlueStars"},
        },
        apply = function(on, v, changed)
            API.SetWeaponTexture(v)
            if changed == "toggle" then API.SetWeaponTextureEnabled(on) end
        end,
    })

    local ShotSoundSec = WeaponTab:AddSection("발사음")
    assetOf(ShotSoundSec, {
        toggle = "발사음 사용", pick = "발사음 선택", icon = "music",
        list = {
            {"소음기 발사음", "SilencedShot"},
            {"거품 발사음", "BubbleShot"},
            {"레이저 발사음", "LaserShot"},
            {"다트건", "DartGun"},
            {"에너지 발사음", "EnergyShot"},
            {"네버루즈", "Neverlose"},
        },
        apply = function(on, v) API.SetWeaponSoundPack(on and v or "None") end,
    })

    local BulletSec = WeaponTab:AddSection("탄 색상")
    toggle(BulletSec, "탄 색상 사용", { default=false, apply=function(on) API.SetCustomBulletColorEnabled(on) end })
    color(BulletSec, "탄 색상", { default=Color3.fromRGB(255, 255, 0), apply=function(c) API.SetBulletColorRGB(c) end })
    -- keyed toggle: its flag name stays unique, and the counter is restored so later widgets keep their saved-config numbers
    local bulletFlagMark = flagSeq
    toggle(BulletSec, "탄 무지개 색 사용", { key="BulletRainbow", desc="켜면 발사할 때마다 색이 무지개로 바뀜 (탄 색상 설정보다 우선)", apply=function(on) API.SetBulletRainbow(on) end })
    flagSeq = bulletFlagMark
end

local updateCarList

do
    local CarTab = Tabs.Car

    local function carEntries(names)
        local out = {}
        for _, n in ipairs(names) do out[#out + 1] = { n, n } end
        return out
    end

    local CarSec = CarTab:AddSection("차량 호출")
    local carPicker = Picker.single(CarSec, "차량 선택", {}, nil, nil, {
        searchable = true, placeholder = "차량 검색", icon = "car",
    })

    updateCarList = function()
        carPicker:setList(carEntries(API.RefreshCarList()))
    end

    local function withCar(fn)
        local name = carPicker.value
        if not name then return notify("차량", "선택된 차량이 없습니다.", "Error") end
        fn(name)
    end

    button(CarSec, "차량 목록 새로고침", function()
        updateCarList()
        notify("차량", "차량 목록을 새로고침했습니다.")
    end, { icon = "refresh" })
    buttons(CarSec, {
        { Title = "내 위치로 가져오기", Style = "Primary", Callback = function() withCar(API.BringCar) end },
        { Title = "차량으로 이동", Callback = function() withCar(API.TeleportToCar) end },
    })
    button(CarSec, "탑승 중인 차량 뒤집기", function() API.FlipVehicle() end)

    task.spawn(function()
        local container = workspace:WaitForChild("CarContainer", 10)
        if not container then return end
        local pending = false
        local function schedule()
            if pending then return end
            pending = true
            task.delay(0.3, function()
                pending = false
                updateCarList()
            end)
        end
        container.ChildAdded:Connect(schedule)
        container.ChildRemoved:Connect(schedule)
    end)

    local CarMod = CarTab:AddSection("차량 개조")
    toggle(CarMod, "차량 비행 사용", { key="VehicleFlyEnabled" })
    slider(CarMod, "비행 높이", 0, 200, { key="VehicleFlyHeight", step=1 })
    toggle(CarMod, "차량 최고 속도 사용", { key="VehicleMaxSpeedEnabled" })
    slider(CarMod, "차량 최고 속도", 10, 500, { key="VehicleMaxSpeed", step=1 })
end

do
    local EffectTab = Tabs.Effect

    local KillSec = EffectTab:AddSection("킬 화면 효과")
    toggle(KillSec, "킬 화면 효과 사용", { key="KillEffectEnabled" })
    slider(KillSec, "킬 화면 효과 지속 시간", 0.05, 2, { key="KillEffectFadeDuration", suffix=" 초" })
    color(KillSec, "킬 화면 효과 색상", { default=Settings.KillEffectColor, apply=function(c) API.SetKillEffectColor(c) end })

    local LogSec = EffectTab:AddSection("로그")
    toggle(LogSec, "킬 로그 알림", { key="KillLogsEnabled", icon="bell" })
    toggle(LogSec, "타격 로그 알림", { key="HitLogsEnabled", icon="bell" })

    local HitSoundSec = EffectTab:AddSection("타격음")
    assetOf(HitSoundSec, {
        toggle = "타격음 사용", pick = "타격음 선택", icon = "music",
        list = API.HitSoundList,
        apply = function(on, v)
            API.SetHitSound(v)
            API.SetCustomHitSoundEnabled(on)
        end,
    })

    local KillSoundSec = EffectTab:AddSection("킬 효과음")
    assetOf(KillSoundSec, {
        toggle = "킬 효과음 사용", pick = "킬 효과음 선택", icon = "music",
        list = API.KillSoundList,
        apply = function(on, v)
            API.SetKillSound(v)
            API.SetCustomKillSoundEnabled(on)
        end,
    })
end

do
    local KillTab = Tabs.Kill

    local kill = { scope = "player", syncing = false }
    local playerPicker, teamPicker, loopToggle

    local function currentScope()
        if kill.scope == "all" then return { Kind = "all" } end
        if kill.scope == "team" then return { Kind = "team", Team = teamPicker.value } end
        local name = playerPicker.value
        if not name then
            notify("킬", "선택된 플레이어가 없습니다.", "Error")
            return nil
        end
        return { Kind = "player", Name = name }
    end

    local function syncLoopToggle(on)
        kill.syncing = true
        Ui.set(loopToggle, on)
        kill.syncing = false
    end

    local function restartIfLooping()
        if API.LoopKill.State.Mode ~= "loop" then return end
        local scope = currentScope()
        if scope and API.LoopKill.Start("loop", scope) then return end
        API.LoopKill.Stop()
        syncLoopToggle(false)
    end

    local TargetSec = KillTab:AddSection("킬 대상")
    TargetSec:AddParagraph({
        Title = "사용 방법",
        Content = "대상 범위를 고른 뒤 '지금 한 번 실행' 또는 '루프 킬 사용'을 누르세요. 루프 중 범위나 대상을 바꾸면 새 대상으로 다시 시작합니다.",
    })
    Picker.single(TargetSec, "대상 범위 선택", {
        {"한 명", "player"}, {"팀", "team"}, {"서버 전체", "all"},
    }, kill.scope, function(v)
        kill.scope = v
        restartIfLooping()
    end, { segmented = true })
    playerPicker = Roster.bind(Picker.single(TargetSec, "플레이어 선택", rosterList(), nil, function()
        if kill.scope == "player" then restartIfLooping() end
    end, { searchable = true, placeholder = "플레이어 검색", desc = "범위가 한 명일 때 사용", icon = "user" }))
    Roster.refreshButton(TargetSec, "킬")
    teamPicker = Picker.single(TargetSec, "팀 선택", {
        {"탈옥수", "Criminals"}, {"죄수", "Inmates"}, {"경찰", "Guards"},
    }, "Criminals", function()
        if kill.scope == "team" then restartIfLooping() end
    end, { segmented = true })

    local RunSec = KillTab:AddSection("실행")
    loopToggle = toggle(RunSec, "루프 킬 사용", {
        default = false, icon = "bolt",
        apply = function(on)
            if kill.syncing then return end
            if not on then
                if API.LoopKill.State.Mode == "loop" then API.LoopKill.Stop() end
                return
            end
            local scope = currentScope()
            if not scope or not API.LoopKill.Start("loop", scope) then syncLoopToggle(false) end
        end,
    })
    buttons(RunSec, {
        { Title = "지금 한 번 실행", Style = "Primary", Icon = "bolt", Callback = function()
            if API.LoopKill.State.Mode == "loop" then
                return notify("킬", "루프 킬이 켜져 있습니다. 먼저 끄세요.", "Info")
            end
            local scope = currentScope()
            if scope then API.LoopKill.Start("once", scope) end
        end },
        { Title = "중지", Style = "Destructive", Icon = "close", Callback = function()
            syncLoopToggle(false)
            API.LoopKill.Stop()
        end },
    })

    local CfgSec = KillTab:AddSection("무기와 궤도")
    CfgSec:AddLabel("값은 보정 전입니다. 직접 조절하세요.")
    Picker.single(CfgSec, "킬 무기 선택", weaponList(), API.LoopKill.State.Weapon, function(v)
        API.LoopKill.State.Weapon = v
    end, { icon = "sword" })
    slider(CfgSec, "공중 높이", 2, 30, {
        default = API.LoopKill.State.Height, suffix = " 스터드", desc = "대상 중심 위",
        apply = function(v) API.LoopKill.State.Height = v end,
    })
    slider(CfgSec, "떨어진 거리", 3, 40, {
        default = API.LoopKill.State.Radius, suffix = " 스터드", desc = "궤도 반지름",
        apply = function(v) API.LoopKill.State.Radius = v end,
    })
    slider(CfgSec, "회전 속도", 0, 12, {
        default = API.LoopKill.State.OrbitSpeed, desc = "초당 라디안 (0 = 돌지 않고 고정)",
        apply = function(v) API.LoopKill.State.OrbitSpeed = v end,
    })
    slider(CfgSec, "이동 예측 배율", 0, 3, {
        default = API.LoopKill.State.LeadScale, step = 0.1, desc = "핑 × 배율만큼 앞을 쏨 (0 = 끔, 보정 전)",
        apply = function(v) API.LoopKill.State.LeadScale = v end,
    })

    local MeleeSec = KillTab:AddSection("근접 오라")
    MeleeSec:AddParagraph({
        Title = "사용 방법",
        Content = "켜면 범위 안의 모든 적에게 meleeEvent를 계속 보냅니다. 대상 조건(팀, 친구, 보호막, 제외 대상)은 조준 탭 설정을 그대로 씁니다. 범위와 간격은 보정 전 값입니다. 화면 위 요약에 '확인된 최대 타격 거리'가 쌓이니 그 값을 보고 범위를 맞추세요.",
    })
    toggle(MeleeSec, "근접 오라 사용", { key = "MeleeAuraEnabled", icon = "bolt", desc = "범위 안 모든 적을 계속 공격" })
    slider(MeleeSec, "오라 범위", 3, 60, { key = "MeleeAuraRange", step = 0.5, suffix = " 스터드", desc = "루트 파트끼리의 거리, 보정 전" })
    slider(MeleeSec, "공격 간격", 0.03, 1, { key = "MeleeInterval", step = 0.01, suffix = " 초", desc = "보정 전" })

    local MeleeViewSec = KillTab:AddSection("범위와 거리 표시")
    toggle(MeleeViewSec, "범위와 거리 표시", {
        key = "MeleeShowRange", icon = "eye",
        desc = "바닥 링(범위 안에 적이 있으면 빨강), 적 머리 위 거리, 화면 위 요약",
    })
    toggle(MeleeViewSec, "오라가 꺼져 있어도 미리 보기", { key = "MeleePreview", desc = "공격은 하지 않고 표시만" })
    button(MeleeViewSec, "타격 거리 기록 초기화", function()
        API.Melee.ResetHits()
        notify("근접", "확인된 타격 거리를 지웠습니다.")
    end, { icon = "refresh" })

    local StickKillSec = KillTab:AddSection("몸 안에 붙어서 처치")
    StickKillSec:AddParagraph({
        Title = "사용 방법",
        Content = "가장 가까운 적(또는 고른 한 명)의 몸 안에 붙어서 죽을 때까지 공격하고, 다음 적으로 넘어갑니다. 5초 동안 체력이 안 줄면 그 대상은 잠시 건너뜁니다. 끄면 원래 자리로 돌아갑니다.",
    })
    local melee = { syncing = false }
    local stickToggle
    stickToggle = toggle(StickKillSec, "붙어서 처치 사용", {
        default = false, icon = "sword",
        apply = function(on)
            if melee.syncing then return end
            if not on then
                API.Melee.StopStick()
                return
            end
            if not API.Melee.StartStick() then
                melee.syncing = true
                Ui.set(stickToggle, false)
                melee.syncing = false
            end
        end,
    })
    toggle(StickKillSec, "선택한 한 명만", { key = "MeleeStickSingle", icon = "user", desc = "켜면 팀·친구 조건 없이 고른 플레이어만" })
    local stickPicker = Roster.bind(Picker.single(StickKillSec, "처치할 플레이어", rosterList(), nil, function(v)
        API.Melee.State.Target = v
    end, { searchable = true, placeholder = "플레이어 검색", icon = "user" }))
    API.Melee.State.Target = stickPicker.value
    Roster.refreshButton(StickKillSec, "킬")
end

do
    local ArrestTab = Tabs.Arrest

    local arrest = { syncing = false }
    local loopToggle

    local function syncLoopToggle(on)
        arrest.syncing = true
        Ui.set(loopToggle, on)
        arrest.syncing = false
    end

    local ModeSec = ArrestTab:AddSection("체포 방식")
    ModeSec:AddParagraph({
        Title = "사용 방법",
        Content = "체포할 대상을 먼저 고른 뒤 맨 아래 '루프 체포 사용'을 직접 켜야 시작됩니다. 대상 토글만으로는 아무 일도 일어나지 않습니다. 죄수는 적대 또는 무단 침입 상태일 때만 찾아가고 상태가 없으면 가지 않습니다. 탈옥수는 조건 없이 찾아갑니다. 기본은 대상 몸 안에 붙어서 따라다니며 체포하고, 같은 대상은 일정 시간 다시 체포하지 않습니다. '선택한 한 명만 체포'를 고르면 나머지는 무시하고 고른 플레이어만 계속 체포합니다. 루프는 직접 끌 때까지 계속 돕니다. 아래 '선택한 플레이어 한 번 체포' 버튼은 루프 없이 딱 한 번만 체포합니다.",
    })

    toggle(ModeSec, "죄수 전체 체포", {
        key = "ArrestInmates", icon = "users",
        desc = "적대·무단 침입 상태인 죄수만 찾아가 체포 (상태 없으면 가지 않음)",
    })
    toggle(ModeSec, "탈옥수 전체 체포", {
        key = "ArrestCriminals", icon = "users", desc = "탈옥수 전원을 조건 없이 찾아가 체포",
    })
    toggle(ModeSec, "선택한 한 명만 체포", {
        key = "ArrestSingle", icon = "user", desc = "켜면 위 두 개는 무시하고 아래에서 고른 플레이어만 계속 체포 (상태 조건 없음)",
    })
    local arrestPicker = Roster.bind(Picker.single(ModeSec, "체포할 플레이어", rosterList(), nil, function(v)
        API.Arrest.State.Target = v
    end, { searchable = true, placeholder = "플레이어 검색", desc = "'선택한 한 명만 체포'가 켜져 있을 때 사용", icon = "user" }))
    API.Arrest.State.Target = arrestPicker.value
    button(ModeSec, "선택한 플레이어 한 번 체포", function()
        API.Arrest.Once()
    end, {
        icon = "shield",
        desc = "루프 없이 한 번만. 죄수면 적대·무단 침입 상태일 때만, 탈옥수면 조건 없이 체포. 다른 팀은 체포하지 않음",
    })
    Roster.refreshButton(ModeSec, "체포")

    local CheckSec = ArrestTab:AddSection("죄수 상태 조건")
    Ui.checkToggle(CheckSec, "적대 상태만", "HostileCheck", "둘 다 꺼두면 적대 또는 무단 침입 중 하나면 대상 (조준 탭과 공유)")
    Ui.checkToggle(CheckSec, "무단 침입 상태만", "TrespassCheck", "켜면 무단 침입 중인 죄수만 대상 (조준 탭과 공유)")

    local StickSec = ArrestTab:AddSection("붙어서 체포")
    toggle(StickSec, "대상 몸 안에 붙어서 체포", {
        key = "ArrestStick", icon = "user",
        desc = "걷기·달리기·비행·속도 상관없이 대상 루트 안에 매 프레임 붙어 있음. 끄면 예전처럼 옆으로 순간이동",
    })
    slider(StickSec, "붙기 이동 예측 배율", 0, 3, {
        key = "BodyLeadScale", step = 0.1,
        desc = "핑 × 배율만큼 앞으로 붙음 (0 = 끔, 미보정). 붙어서 처치와 공유",
    })
    toggle(StickSec, "체포 디버그 로그", {
        key = "ArrestDebug", desc = "콘솔에 리모트 반환값과 어떤 신호로 체포를 확인했는지 출력",
    })

    local RunSec = ArrestTab:AddSection("실행")
    loopToggle = toggle(RunSec, "루프 체포 사용", {
        default = false, icon = "bolt",
        apply = function(on)
            if arrest.syncing then return end
            if not on then
                API.Arrest.Stop()
                return
            end
            if not API.Arrest.Start() then syncLoopToggle(false) end
        end,
    })
    API.Arrest.State.OnStop = function() syncLoopToggle(false) end

    local env = (getgenv and getgenv()) or _G
    env.SetHostileCheck = function(v) Ui.setCheck("HostileCheck", v == true) end
    env.SetTrespassCheck = function(v) Ui.setCheck("TrespassCheck", v == true) end
end

do
    local CatalogTab = Tabs.Catalog
    local Catalog = API.Catalog
    local view = { info = nil, selected = nil, request = 0, step = 0.1, plane = "front", syncing = false, picking = false, preview = true }

    local host = (gethui and gethui()) or playerGui
    local gui = Instance.new("ScreenGui")
    gui.Name = "HoshinoCatalogPreview"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 1000
    gui.Enabled = false
    local card = Instance.new("Frame")
    card.AnchorPoint = Vector2.new(1, 0)
    card.Position = UDim2.new(1, -12, 0, 60)
    card.Size = UDim2.fromOffset(150, 200)
    card.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
    card.BackgroundTransparency = 0.15
    card.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 16)
    corner.Parent = card
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Transparency = 0.7
    stroke.Parent = card
    local image = Instance.new("ImageLabel")
    image.BackgroundTransparency = 1
    image.Position = UDim2.fromOffset(15, 10)
    image.Size = UDim2.fromOffset(120, 120)
    image.Parent = card
    local function cardLabel(y, height)
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Position = UDim2.fromOffset(8, y)
        label.Size = UDim2.new(1, -16, 0, height)
        label.Font = Enum.Font.GothamMedium
        label.TextSize = 12
        label.TextWrapped = true
        label.TextTruncate = Enum.TextTruncate.AtEnd
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.Parent = card
        return label
    end
    local nameLabel = cardLabel(134, 32)
    local kindLabel = cardLabel(168, 22)
    local close = Instance.new("TextButton")
    close.BackgroundTransparency = 1
    close.AnchorPoint = Vector2.new(1, 0)
    close.Position = UDim2.new(1, 0, 0, 0)
    close.Size = UDim2.fromOffset(32, 32)
    close.Font = Enum.Font.GothamBold
    close.TextSize = 16
    close.TextColor3 = Color3.fromRGB(255, 255, 255)
    close.Text = "✕"
    close.Parent = card
    close.Activated:Connect(function() gui.Enabled = false end)
    gui.Parent = host

    API.DestroyCatalogPreview = function() gui:Destroy() end

    local function setRow(row, value)
        if row then pcall(function() row:SetAccessory(value) end) end
    end

    local nameRow, kindRow, stateRow, countRow, moveRow, sizeRow

    local function showInfo(info)
        setRow(nameRow, info and info.name or "-")
        setRow(kindRow, info and info.kind or "-")
        if not info then
            gui.Enabled = false
            return
        end
        image.Image = "rbxthumb://type=Asset&id=" .. string.format("%.0f", info.id) .. "&w=420&h=420"
        nameLabel.Text = info.name
        kindLabel.Text = info.kind
        gui.Enabled = view.preview
    end

    local function lookup(raw)
        view.request = view.request + 1
        local request = view.request
        view.info = nil
        showInfo(nil)
        setRow(stateRow, "조회 중")
        task.spawn(function()
            local info, err = Catalog.lookup(raw)
            if request ~= view.request then return end
            if not info then
                setRow(stateRow, "실패")
                notify("카탈로그 조회", err, "Error")
                return
            end
            view.info = info
            showInfo(info)
            setRow(stateRow, info.warning and "등록 데이터" or "조회 완료")
            if info.warning then notify("카탈로그 조회", info.warning, "Error") end
        end)
    end

    local catalogList = {
        { "머리 없애기", { name = "머리 없애기", kind = "외형", apply = API.SetHeadlessEnabled } },
        { "코블록스 오른쪽 다리", { name = "코블록스 오른쪽 다리", kind = "외형", apply = API.SetKorbloxEnabled } },
    }
    local usedLabels = { [catalogList[1][1]] = true, [catalogList[2][1]] = true }
    local registeredList = {}
    for _, item in ipairs(API.CatalogItems) do
        local label = item.id and item.name or (item.name .. " (ID 없음)")
        if item.kind then label = label .. " (" .. item.kind .. ")" end
        if usedLabels[label] then label = label .. " [" .. tostring(item.id) .. "]" end
        usedLabels[label] = true
        catalogList[#catalogList + 1] = { label, item }
        if item.id then registeredList[#registeredList + 1] = { label, item } end
    end

    local LoadSec = CatalogTab:AddSection("1. 액세서리 불러오기")
    local typed = ""
    text(LoadSec, "카탈로그 ID 입력", "예: 192557913", function(raw) typed = tostring(raw or "") end)
    button(LoadSec, "ID 조회", function() lookup(typed) end, { style = "Primary", icon = "refresh" })
    local registered = Picker.single(LoadSec, "등록 아이템 선택", registeredList, nil, function(item)
        lookup(string.format("%.0f", item.id))
    end, { searchable = true, placeholder = "아이템 검색" })
    button(LoadSec, "선택한 등록 아이템 조회", function()
        if registered.value then lookup(string.format("%.0f", registered.value.id)) end
    end)
    nameRow = statRow(LoadSec, "아이템 이름", "info", "-")
    kindRow = statRow(LoadSec, "아이템 종류", "grid", "-")
    stateRow = statRow(LoadSec, "조회 상태", "info", "-")
    toggle(LoadSec, "미리보기 카드 표시", {
        default = true,
        apply = function(on)
            view.preview = on
            gui.Enabled = on and view.info ~= nil
        end,
    })

    local function select(entry)
        view.selected = entry
    end

    local function wearInfo()
        local info = view.info
        if not info then return notify("착용", "먼저 아이템을 조회하세요", "Error") end
        local entry = Catalog.find(info.item)
        if entry and entry.worn then
            return notify("착용", "이미 착용 중입니다. 하나 더 착용하려면 '복제'를 누르세요", "Info")
        end
        if not entry then
            local err
            entry, err = Catalog.add(info.item, info.name, info.kind)
            if not entry then return notify("착용", err, "Error") end
        end
        select(entry)
        Catalog.wear(entry)
        Catalog.onChange()
    end
    button(LoadSec, "착용", wearInfo, { style = "Primary", icon = "check" })

    local picked = {}
    local nowSeq = flagSeq
    flagSeq = API.CatalogFlagMark
    local legacy = Picker.multi(LoadSec, "카탈로그 아이템 선택", catalogList, {}, function(values)
        local want = {}
        for _, item in ipairs(values) do want[item] = true end
        view.picking = true
        for _, e in ipairs(catalogList) do
            local item = e[2]
            if (want[item] == true) ~= (picked[item] == true) then
                picked[item] = want[item] or nil
                if want[item] then
                    if item.apply or item.id then
                        local entry, err = Catalog.find(item), nil
                        if not entry then entry, err = Catalog.add(item) end
                        if entry then
                            select(entry)
                            Catalog.wear(entry)
                        else
                            picked[item] = nil
                            notify("아이템 장착", err, "Error")
                        end
                    else
                        notify("아이템 장착", item.name .. ": 에셋 ID가 아직 없습니다", "Error")
                    end
                else
                    for _, entry in ipairs(Catalog.entries) do
                        if entry.item == item then Catalog.unwear(entry) end
                    end
                end
            end
        end
        view.picking = false
        Catalog.onChange()
    end, { searchable = true, placeholder = "아이템 검색", desc = "고른 항목은 바로 장착됩니다" })
    flagSeq = nowSeq

    local function syncLegacy()
        local stale = false
        for item in pairs(picked) do
            local worn = not item.id and not item.apply
            for _, entry in ipairs(Catalog.entries) do
                if entry.item == item and entry.worn then worn = true end
            end
            if not worn then
                picked[item] = nil
                legacy.set[item] = nil
                stale = true
            end
        end
        if not stale then return end
        local labels = {}
        for _, e in ipairs(catalogList) do
            if picked[e[2]] then labels[#labels + 1] = e[1] end
        end
        legacy.silent = true
        Ui.set(legacy.dropdown, labels)
        legacy.silent = false
    end

    local ListSec = CatalogTab:AddSection("2. 액세서리 목록")
    countRow = statRow(ListSec, "착용 중 / 전체", "users", "0 / 0")
    local syncEditors
    local entryPicker = Picker.single(ListSec, "액세서리 선택", {}, nil, function(entry)
        select(entry)
        if syncEditors then syncEditors() end
    end, { searchable = true, placeholder = "목록에서 선택" })

    local function selected()
        local entry = view.selected
        if entry and Catalog.contains(entry) then return entry end
        notify("카탈로그", "목록에서 액세서리를 먼저 선택하세요", "Error")
        return nil
    end

    buttons(ListSec, {
        { Title = "착용", Style = "Primary", Callback = function()
            local entry = selected()
            if entry then Catalog.wear(entry) end
        end },
        { Title = "해제", Callback = function()
            local entry = selected()
            if entry then Catalog.unwear(entry) end
        end },
    })
    buttons(ListSec, {
        { Title = "복제", Callback = function()
            local entry = selected()
            if not entry then return end
            local copy, err = Catalog.duplicate(entry)
            if not copy then return notify("복제", err, "Error") end
            select(copy)
            Catalog.onChange()
        end },
        { Title = "삭제", Style = "Destructive", Callback = function()
            local entry = selected()
            if entry then Catalog.remove(entry) end
        end },
    })

    local sliders = {}
    local function editable()
        local entry = view.selected
        if entry and Catalog.contains(entry) and not entry.item.apply then return entry end
        return nil
    end

    local function editSlider(section, title, key, min, max, step, default, write)
        sliders[key] = slider(section, title, min, max, {
            step = step, default = default,
            apply = function(v)
                if view.syncing then return end
                local entry = editable()
                if entry then write(entry, v) end
            end,
        })
    end

    local function withAxis(vector, axis, value)
        return Vector3.new(
            axis == "X" and value or vector.X,
            axis == "Y" and value or vector.Y,
            axis == "Z" and value or vector.Z)
    end

    syncEditors = function()
        local entry = view.selected
        local label = entry and (entry.name .. " #" .. entry.uid) or "선택 없음"
        if entry and entry.item.apply then label = label .. " (편집 불가)" end
        setRow(moveRow, label)
        setRow(sizeRow, label)
        local position = entry and entry.position or Vector3.zero
        local rotation = entry and entry.rotation or Vector3.zero
        local axis = entry and entry.axis or Vector3.one
        view.syncing = true
        for _, name in ipairs({ "X", "Y", "Z" }) do
            Ui.set(sliders["p" .. name], position[name])
            Ui.set(sliders["r" .. name], rotation[name])
            Ui.set(sliders["s" .. name], axis[name])
        end
        Ui.set(sliders.size, entry and entry.size or 1)
        view.syncing = false
    end

    local function nudge(dx, dy, dz)
        local entry = editable()
        if not entry then return notify("위치", "편집할 수 있는 액세서리를 선택하세요", "Error") end
        local delta
        if dz then
            delta = Vector3.new(0, 0, dz)
        elseif view.plane == "front" then
            delta = Vector3.new(dx, dy, 0)
        else
            delta = Vector3.new(dx, 0, -dy)
        end
        Catalog.setPosition(entry, entry.position + delta * view.step)
        syncEditors()
    end

    local MoveSec = CatalogTab:AddSection("3. 위치 및 회전")
    moveRow = statRow(MoveSec, "편집 대상", "user", "선택 없음")
    Picker.single(MoveSec, "이동 간격", {
        { "0.05", 0.05 }, { "0.1", 0.1 }, { "0.25", 0.25 }, { "0.5", 0.5 },
    }, view.step, function(v) view.step = v end, { segmented = true })
    Picker.single(MoveSec, "이동 평면", {
        { "정면 (상하좌우)", "front" }, { "수평 (앞뒤좌우)", "flat" },
    }, view.plane, function(v) view.plane = v end, { segmented = true })
    local function pad(title, dx, dy)
        return { Title = title, Callback = function() nudge(dx, dy) end }
    end
    buttons(MoveSec, { pad("↖", -1, 1), pad("↑", 0, 1), pad("↗", 1, 1) })
    buttons(MoveSec, {
        pad("←", -1, 0),
        { Title = "●", Callback = function()
            local entry = editable()
            if entry then
                Catalog.setPosition(entry, Vector3.zero)
                syncEditors()
            end
        end },
        pad("→", 1, 0),
    })
    buttons(MoveSec, { pad("↙", -1, -1), pad("↓", 0, -1), pad("↘", 1, -1) })
    buttons(MoveSec, {
        { Title = "앞으로", Callback = function() nudge(0, 0, -1) end },
        { Title = "뒤로", Callback = function() nudge(0, 0, 1) end },
    })
    for _, axis in ipairs({ "X", "Y", "Z" }) do
        editSlider(MoveSec, "위치 " .. axis, "p" .. axis, -5, 5, 0.05, 0, function(entry, v)
            Catalog.setPosition(entry, withAxis(entry.position, axis, v))
        end)
    end
    for _, axis in ipairs({ "X", "Y", "Z" }) do
        editSlider(MoveSec, "회전 " .. axis, "r" .. axis, -180, 180, 1, 0, function(entry, v)
            Catalog.setRotation(entry, withAxis(entry.rotation, axis, v))
        end)
    end
    buttons(MoveSec, {
        { Title = "위치·회전 초기화", Callback = function()
            local entry = editable()
            if not entry then return end
            Catalog.setPosition(entry, Vector3.zero)
            Catalog.setRotation(entry, Vector3.zero)
            syncEditors()
        end },
    })

    local ScaleSec = CatalogTab:AddSection("4. 크기 조절")
    sizeRow = statRow(ScaleSec, "편집 대상", "user", "선택 없음")
    editSlider(ScaleSec, "전체 크기", "size", 0.1, 5, 0.05, 1, function(entry, v)
        Catalog.setSize(entry, v, entry.axis)
    end)
    local function grow(amount)
        local entry = editable()
        if not entry then return notify("크기", "편집할 수 있는 액세서리를 선택하세요", "Error") end
        Catalog.setSize(entry, entry.size + amount, entry.axis)
        syncEditors()
    end
    buttons(ScaleSec, {
        { Title = "확대", Callback = function() grow(0.1) end },
        { Title = "축소", Callback = function() grow(-0.1) end },
    })
    for _, e in ipairs({ { "X", "가로 (X)" }, { "Y", "세로 (Y)" }, { "Z", "깊이 (Z)" } }) do
        local axis = e[1]
        editSlider(ScaleSec, e[2], "s" .. axis, 0.1, 5, 0.05, 1, function(entry, v)
            Catalog.setSize(entry, entry.size, withAxis(entry.axis, axis, v))
        end)
    end
    button(ScaleSec, "크기 초기화", function()
        local entry = editable()
        if not entry then return end
        Catalog.setSize(entry, 1, Vector3.one)
        syncEditors()
    end)

    do
        -- Own flag range so no existing control's saved flag name shifts.
        local keepFlags = flagSeq
        flagSeq = 200000
        local AccFx = CatalogTab:AddSection("5. 액세서리 파티클 (모자·어깨 등)")
        local fxTarget = statRow(AccFx, "편집 대상", "user", "선택 없음")
        local fxState = statRow(AccFx, "파티클 상태", "info", "-")
        local fxControls, fxSyncing = {}, false

        local function fxText(entry)
            if not entry then return "-" end
            if not entry.instance or not entry.instance.Parent then return "착용 안 함" end
            local text = entry.fxCount .. "개"
            if entry.fxIdle > 0 then text = text .. " (Rate 0: " .. entry.fxIdle .. ")" end
            if entry.fxCount == 0 then text = "파티클 없음" end
            return text .. " · " .. tostring(entry.fxStatus)
        end

        local function fxSync()
            local entry = editable()
            local label = view.selected and (view.selected.name .. " #" .. view.selected.uid) or "선택 없음"
            if view.selected and view.selected.item.apply then label = label .. " (편집 불가)" end
            setRow(fxTarget, label)
            setRow(fxState, fxText(entry))
            local fx = entry and entry.fx or { enabled = true, rate = 1, speed = 1, life = 1 }
            fxSyncing = true
            Ui.set(fxControls.enabled, fx.enabled)
            Ui.set(fxControls.rate, fx.rate)
            Ui.set(fxControls.speed, fx.speed)
            Ui.set(fxControls.life, fx.life)
            fxSyncing = false
        end

        local function fxWrite(key, value)
            if fxSyncing then return end
            local entry = editable()
            if not entry then return end
            Catalog.setEffects(entry, key, value)
            setRow(fxState, fxText(entry))
        end

        fxControls.enabled = toggle(AccFx, "파티클 발생", {
            default = true,
            desc = "끄면 선택한 액세서리가 내는 파티클이 멈춥니다 (원래 꺼져 있던 이미터는 계속 꺼진 상태)",
            apply = function(on) fxWrite("enabled", on) end,
        })
        local function fxSlider(title, key, min, max, desc)
            fxControls[key] = slider(AccFx, title, min, max, {
                step = 0.1, default = 1, suffix = "x", desc = desc,
                apply = function(v) fxWrite(key, v) end,
            })
        end
        fxSlider("발생량 배율 (Rate)", "rate", 0, 10, "1x = 원래 양, 높일수록 파티클이 많이 나옵니다")
        fxSlider("입자 속도 배율 (Speed)", "speed", 0, 5, "입자가 퍼져 나가는 속도")
        fxSlider("입자 지속 시간 배율", "life", 0.1, 5, "입자가 남아 있는 시간")
        buttons(AccFx, {
            { Title = "목록 전체에 적용", Callback = function()
                local source = editable()
                if not source then return notify("액세서리 파티클", "편집할 수 있는 액세서리를 선택하세요", "Error") end
                for _, entry in ipairs(Catalog.entries) do
                    if entry ~= source and not entry.item.apply then
                        entry.fx = table.clone(source.fx)
                        Catalog.applyEffects(entry)
                    end
                end
                Catalog.onChange()
            end },
            { Title = "파티클 설정 초기화", Callback = function()
                local entry = editable()
                if not entry then return end
                entry.fx = { enabled = true, rate = 1, speed = 1, life = 1 }
                Catalog.applyEffects(entry)
                fxSync()
            end },
        })
        AccFx:AddParagraph({
            Title = "참고",
            Content = "액세서리가 원래 가진 ParticleEmitter의 값에 배율을 곱합니다. 상태 줄의 'Rate 0'은 원본에서 "
                .. "스크립트가 한꺼번에 터뜨리는 방식이라 발생량 배율이 적용되지 않는 이미터 수입니다. "
                .. "이 효과는 내 화면에서만 보입니다.",
        })

        local baseSync = syncEditors
        syncEditors = function()
            baseSync()
            fxSync()
        end
        flagSeq = keepFlags
    end

    do
        local P, Store = API.Particles, API.CatalogStore
        -- A separate flag range keeps every existing control's saved flag name unchanged.
        local keepSeq = flagSeq
        flagSeq = 100000

        local handles = {}
        local syncing = false
        local statusRow

        local function report(title, ok, err, message)
            if ok then notify(title, message, "Success") else notify(title, tostring(err), "Error") end
        end

        local function refreshStatus()
            local state = P.playing and "재생 중" or "중지"
            if P.status ~= "ok" and P.status ~= "off" then state = state .. " · " .. P.status end
            setRow(statusRow, state)
        end

        local function set(key, value)
            if syncing then return end
            P.set(key, value)
        end

        local function num(section, title, key, min, max, step)
            handles[key] = slider(section, title, min, max, {
                step = step, default = P.cfg[key],
                apply = function(v) set(key, v) end,
            })
        end

        local function flip(section, title, key, desc)
            handles[key] = toggle(section, title, {
                default = P.cfg[key], desc = desc,
                apply = function(on) set(key, on) end,
            })
        end

        local function paint(section, title, key)
            local c = P.cfg[key]
            handles[key] = color(section, title, {
                default = Color3.new(c[1], c[2], c[3]),
                apply = function(v) set(key, { v.R, v.G, v.B }) end,
            })
        end

        local function list(section, title, key, options)
            handles[key] = Picker.single(section, title, options, P.cfg[key], function(v) set(key, v) end)
        end

        local function syncControls()
            syncing = true
            for key, handle in pairs(handles) do
                local value = P.cfg[key]
                if type(value) == "table" then value = Color3.new(value[1], value[2], value[3]) end
                if getmetatable(handle) == Picker then
                    handle.value = P.cfg[key]
                    handle.silent = true
                    Ui.set(handle.dropdown, handle.byValue[P.cfg[key]])
                    handle.silent = false
                else
                    Ui.set(handle, value)
                end
            end
            syncing = false
            refreshStatus()
        end

        local PartSec = CatalogTab:AddSection("6. 액세서리 파티클 상세 조절 (모자·어깨 등)")
        statusRow = statRow(PartSec, "파티클 상태", "info", "중지")
        buttons(PartSec, {
            { Title = "재생", Style = "Primary", Callback = function()
                local ok, why = P.play()
                refreshStatus()
                if not ok then notify("파티클", why, "Error") end
            end },
            { Title = "발생 중지", Callback = function() P.stop(); refreshStatus() end },
        })
        buttons(PartSec, {
            { Title = "지정 개수 발생", Callback = function()
                local ok, why = P.burst()
                if not ok then notify("파티클", why, "Error") end
            end },
            { Title = "모두 지우기", Style = "Destructive", Callback = function() P.clear() end },
        })
        button(PartSec, "원본 복원", function()
            P.restore()
            syncControls()
        end)
        num(PartSec, "초당 발생량 (Rate)", "rate", 0, 500, 1)
        num(PartSec, "발생 개수 (Emit)", "burstCount", 1, 500, 1)

        PartSec:AddLabel("속도 및 움직임")
        slider(PartSec, "Speed (Min·Max 동시)", 0, 100, {
            step = 0.5, default = P.cfg.speedMin,
            apply = function(v)
                if syncing or math.abs(v - P.cfg.speedMin) < 0.001 then return end
                P.set("speedMin", v)
                P.set("speedMax", v)
                syncing = true
                Ui.set(handles.speedMin, v)
                Ui.set(handles.speedMax, v)
                syncing = false
            end,
        })
        num(PartSec, "Min Speed", "speedMin", 0, 100, 0.5)
        num(PartSec, "Max Speed", "speedMax", 0, 100, 0.5)
        num(PartSec, "확산 각도", "spread", 0, 180, 1)
        flip(PartSec, "X/Y/Z 방향 속도 사용", "useAxis", "켜면 Speed와 확산 각도 대신 아래 벡터를 사용 (캐릭터 기준)")
        num(PartSec, "방향 속도 X", "velX", -50, 50, 0.5)
        num(PartSec, "방향 속도 Y", "velY", -50, 50, 0.5)
        num(PartSec, "방향 속도 Z", "velZ", -50, 50, 0.5)
        num(PartSec, "Acceleration X (월드)", "accelX", -100, 100, 1)
        num(PartSec, "Acceleration Y (월드)", "accelY", -100, 100, 1)
        num(PartSec, "Acceleration Z (월드)", "accelZ", -100, 100, 1)
        num(PartSec, "Drag", "drag", 0, 20, 0.1)
        num(PartSec, "VelocityInheritance", "inherit", 0, 1, 0.05)
        num(PartSec, "중력 영향 (스크립트 계산)", "gravity", -1, 1, 0.05)

        PartSec:AddLabel("발생 위치")
        list(PartSec, "기준", "anchor", { { "원래 위치", "original" }, { "신체 부위", "body" }, { "액세서리 중심", "accessory" }, { "고정 위치", "fixed" } })
        list(PartSec, "신체 부위", "bodyPart", {
            { "중심", "root" }, { "머리", "head" }, { "몸통", "torso" }, { "왼팔", "leftArm" },
            { "오른팔", "rightArm" }, { "왼다리", "leftLeg" }, { "오른다리", "rightLeg" },
        })
        buttons(PartSec, {
            { Title = "선택 액세서리 중심", Callback = function()
                local entry = selected()
                if not entry then return end
                if not entry.item.id then return notify("파티클", "이 항목은 중심으로 지정할 수 없습니다", "Error") end
                P.set("accessoryId", entry.item.id)
                P.set("accessoryUid", entry.uid)
                P.set("anchor", "accessory")
                syncControls()
            end },
            { Title = "현재 위치에 고정", Callback = function()
                if not P.captureFixed() then return notify("파티클", "캐릭터 없음", "Error") end
                syncControls()
            end },
        })
        num(PartSec, "위치 X", "offX", -10, 10, 0.1)
        num(PartSec, "위치 Y", "offY", -10, 10, 0.1)
        num(PartSec, "위치 Z", "offZ", -10, 10, 0.1)
        num(PartSec, "발생 범위 X", "rangeX", 0.05, 20, 0.05)
        num(PartSec, "발생 범위 Y", "rangeY", 0.05, 20, 0.05)
        num(PartSec, "발생 범위 Z", "rangeZ", 0.05, 20, 0.05)

        PartSec:AddLabel("외형")
        num(PartSec, "시작 크기", "sizeStart", 0, 10, 0.05)
        num(PartSec, "끝 크기", "sizeEnd", 0, 10, 0.05)
        paint(PartSec, "시작 색상", "color1")
        paint(PartSec, "끝 색상", "color2")
        num(PartSec, "시작 투명도", "transStart", 0, 1, 0.05)
        num(PartSec, "끝 투명도", "transEnd", 0, 1, 0.05)
        num(PartSec, "회전", "rotation", -180, 180, 1)
        num(PartSec, "회전 속도", "rotSpeed", -720, 720, 5)
        num(PartSec, "Min 지속 시간", "lifeMin", 0.1, 20, 0.1)
        num(PartSec, "Max 지속 시간", "lifeMax", 0.1, 20, 0.1)
        num(PartSec, "LightEmission", "light", 0, 1, 0.05)
        text(PartSec, "텍스처 ID", "rbxassetid://...", function(raw)
            local value = tostring(raw or ""):match("^%s*(.-)%s*$")
            if value:match("^%d+$") then value = "rbxassetid://" .. value end
            if value ~= "" then set("texture", value) end
        end)

        local FxSec = CatalogTab:AddSection("7. 고급 효과")
        list(FxSec, "이동 효과", "motion", {
            { "없음", "none" }, { "원형 회전", "circle" }, { "나선형 이동", "spiral" },
            { "주변 공전", "orbit" }, { "솟아오르기", "rise" },
        })
        num(FxSec, "반지름", "radius", 0.5, 20, 0.5)
        num(FxSec, "회전수 (초당)", "spin", -3, 3, 0.1)
        num(FxSec, "상승 높이", "height", 1, 30, 1)
        num(FxSec, "상승 속도", "riseSpeed", 0.5, 20, 0.5)
        num(FxSec, "공전 개수", "satellites", 1, 6, 1)
        flip(FxSec, "폭발형 확산", "burstLoop", "간격마다 사방으로 발생 (Rate 대신 발생 개수 사용)")
        num(FxSec, "폭발 간격 (초)", "burstInterval", 0.2, 5, 0.1)
        flip(FxSec, "캐릭터 따라다니기", "follow", "끄면 마지막 위치에 머무름")
        flip(FxSec, "입자도 발생 위치를 따라감", "locked", "ParticleEmitter.LockedToPart")
        flip(FxSec, "잔상 효과", "ghost", "이동 중 캐릭터 복사본을 남김 (스크립트 구현)")
        num(FxSec, "잔상 간격 (초)", "ghostInterval", 0.05, 0.5, 0.01)
        num(FxSec, "잔상 지속 (초)", "ghostLife", 0.1, 2, 0.1)
        FxSec:AddParagraph({
            Title = "API 지원 안내",
            Content = "ParticleEmitter가 직접 지원하지 않는 것: 중력(Acceleration으로 계산), 축별 Speed(발사 방향 회전으로 대체), "
                .. "원형·나선·공전·상승(발생 위치를 스크립트가 이동), 잔상(파트 복사).\n"
                .. "새 파티클은 만들지 않고 착용한 액세서리의 이미터만 조절합니다. "
                .. "구현하지 않는 것: 입자 하나하나의 궤도 제어, 입자 충돌, 다른 플레이어에게 보이기.",
        })

        local PreSec = CatalogTab:AddSection("8. 프리셋 관리")

        local specials = {}
        for _, e in ipairs(catalogList) do
            if e[2].apply then specials[e[2].name] = e[2] end
        end

        local function quietly(fn)
            view.picking = true
            local results = table.pack(pcall(fn))
            view.picking = false
            Catalog.onChange()
            if not results[1] then return false, tostring(results[2]) end
            return table.unpack(results, 2, results.n)
        end

        PreSec:AddLabel("액세서리 설정")
        buttons(PreSec, {
            { Title = "선택 항목 저장", Callback = function()
                local entry = selected()
                if not entry then return end
                if not entry.item.id then return notify("저장", "위치·크기를 편집할 수 없는 항목입니다", "Error") end
                local data, err = Store.load("accessories")
                if not data then return notify("저장", err, "Error") end
                data.profiles = type(data.profiles) == "table" and data.profiles or {}
                data.profiles[string.format("%.0f", entry.item.id)] = Store.record(entry)
                local ok, why = Store.save("accessories", data)
                report("저장", ok, why, entry.name .. " 설정 저장")
            end },
            { Title = "선택 항목 복원", Callback = function()
                local entry = selected()
                if not entry then return end
                local data, err = Store.load("accessories")
                if not data then return notify("복원", err, "Error") end
                local record = entry.item.id and type(data.profiles) == "table"
                    and data.profiles[string.format("%.0f", entry.item.id)]
                if not record then return notify("복원", "저장된 설정이 없습니다", "Error") end
                Store.applyTransform(entry, record)
                if record.worn then Catalog.wear(entry) else Catalog.unwear(entry) end
                syncEditors()
            end },
        })
        buttons(PreSec, {
            { Title = "착용 상태 저장", Callback = function()
                local data, err = Store.load("accessories")
                if not data then return notify("저장", err, "Error") end
                data.outfit = Store.outfit()
                local ok, why = Store.save("accessories", data)
                report("저장", ok, why, #data.outfit .. "개 저장")
            end },
            { Title = "착용 상태 복원", Callback = function()
                local data, err = Store.load("accessories")
                if not data then return notify("복원", err, "Error") end
                if type(data.outfit) ~= "table" then return notify("복원", "저장된 착용 상태가 없습니다", "Error") end
                local done, skipped = quietly(function() return Store.restoreOutfit(data.outfit, specials) end)
                if done == false then return notify("복원", skipped, "Error") end
                notify("복원", done .. "개 복원, " .. skipped .. "개 제외", "Success")
            end },
        })

        PreSec:AddLabel("파티클 설정")
        buttons(PreSec, {
            { Title = "파티클 저장", Callback = function()
                local ok, why = Store.save("particles", { particle = P.sanitize(P.cfg) })
                report("파티클", ok, why, "설정 저장")
            end },
            { Title = "파티클 불러오기", Callback = function()
                local data, err = Store.load("particles")
                if not data then return notify("파티클", err, "Error") end
                if type(data.particle) ~= "table" then return notify("파티클", "저장된 설정이 없습니다", "Error") end
                P.load(data.particle)
                syncControls()
                notify("파티클", "설정을 불러왔습니다", "Success")
            end },
        })

        PreSec:AddLabel("프리셋")
        local typedName, includeOutfit, pendingDelete = "", true, nil
        text(PreSec, "프리셋 이름", "1~40자", function(raw) typedName = tostring(raw or "") end)
        toggle(PreSec, "프리셋에 액세서리 포함", { default = true, apply = function(on) includeOutfit = on end })
        local presetPicker = Picker.single(PreSec, "저장된 프리셋", {}, nil, function() pendingDelete = nil end,
            { searchable = true, placeholder = "프리셋 선택" })

        local function refreshPresets(preferred)
            local presets, err = Store.presets()
            if not presets then return notify("프리셋", err, "Error") end
            local options = {}
            for _, preset in ipairs(presets) do options[#options + 1] = { preset.name, preset.name } end
            presetPicker:setList(options, preferred)
        end

        button(PreSec, "새 프리셋 생성", function()
            local ok, why = Store.createPreset(typedName, includeOutfit)
            report("프리셋", ok, why, "생성 완료")
            if ok then refreshPresets(typedName:match("^%s*(.-)%s*$")) end
        end, { style = "Primary" })
        buttons(PreSec, {
            { Title = "불러오기", Style = "Primary", Callback = function()
                local name = presetPicker.value
                if not name then return notify("프리셋", "프리셋을 선택하세요", "Error") end
                local ok, done, skipped = quietly(function() return Store.loadPreset(name, specials) end)
                if not ok then return notify("프리셋", done, "Error") end
                syncControls()
                notify("프리셋", "적용 완료 (액세서리 " .. done .. "개, 제외 " .. skipped .. "개)", "Success")
            end },
            { Title = "삭제", Style = "Destructive", Callback = function()
                local name = presetPicker.value
                if not name then return notify("프리셋", "프리셋을 선택하세요", "Error") end
                if pendingDelete ~= name then
                    pendingDelete = name
                    return notify("프리셋", "'" .. name .. "' 삭제하려면 한 번 더 누르세요", "Info")
                end
                pendingDelete = nil
                local ok, why = Store.deletePreset(name)
                report("프리셋", ok, why, "삭제 완료")
                refreshPresets()
            end },
        })
        refreshPresets()

        flagSeq = keepSeq
    end

    local STATUS = { on = "착용", off = "해제", loading = "불러오는 중", error = "실패" }
    Catalog.onChange = function()
        if view.picking then return end
        local list, worn = {}, 0
        for _, entry in ipairs(Catalog.entries) do
            if entry.status == "on" then worn = worn + 1 end
            list[#list + 1] = { entry.name .. " #" .. entry.uid .. " [" .. STATUS[entry.status] .. "]", entry }
        end
        if view.selected and not Catalog.contains(view.selected) then view.selected = nil end
        entryPicker:setList(list, view.selected)
        view.selected = view.selected or entryPicker.value
        setRow(countRow, worn .. " / " .. #Catalog.entries)
        syncLegacy()
        syncEditors()
    end

    local CatalogInfoSec = CatalogTab:AddSection("카탈로그 정보")
    local catalogInfoChunks = {
        [==[
8011570046 | 2022 New Year's Celebration Hat | 모자
8011584416 | 2022 New Year's Clock Pal | 어깨 액세서리
8011589266 | 2022 New Year's Confetti Popper Hat | 모자
8011546326 | 2022 New Year's Countdown Hat | 모자
10369943613 | 8-Bit Controller Backpack | 등 액세서리
10159606132 | 8-Bit Extra Life | 모자
10159610478 | 8-Bit HP Bar | 모자
10159622004 | 8-Bit Roblox Coin | 모자
10159600649 | 8-Bit Royal Crown | 모자
10159617728 | 8-Bit Tabby Cat | 어깨 액세서리
9648621712 | 90's Mix Tape | 등 액세서리
11821810827 | Ace High Cardback | 등 액세서리
12858403947 | Ace's Up Cardback | 등 액세서리
10488323544 | Ancient Mummy Mask | 모자
11386379854 | Autumn Bonsai Hat | 모자
11386269063 | Autumn Leaf Blower Backpack | 등 액세서리
11385735702 | Barn Owl Perch Hat | 모자
12668689004 | Battered & Fried Backpack | 등 액세서리
12566068921 | Bean Bag Buddy | 모자
10488331223 | Big Bad Wolf Mask | 모자
173624561 | Binary Banded  Boss White Hat | 모자
4962407085 | Binary Bunny Ears of Eggcellence | 모자
6736323621 | Bird Fountain | 모자
496 | Blazeburner | 번들
3210776301 | Blazeburner - Wings | 등 액세서리
173624602 | Blue Banded Boss White Hat | 모자
9560383533 | Blue Flame Robo Samurai | 모자
233705354 | Bluesteel Horns of Pwnage | 모자
9243927199 | Bobux Bag | 등 액세서리
89171071 | Boss White Hat | 모자
24114402 | Brighteyes' Bloxy Cola Hat | 모자
305888394 | Brighteyes' Witches Brew Hat | 모자
7958787413 | Brilliant Phoenix | 어깨 액세서리
11459175045 | Cap O' Noodles | 등 액세서리
11815008142 | Carnival Headdress | 모자
12347971656 | Color Splash Cannon | 등 액세서리
8924331626 | Cowboy Rockstar | 모자
10911402139 | Cup of Gahwa | 모자
3756389957 | Cursed Flames | 앞면 액세서리
7958789584 | CyberAssist MechaRaptor | 어깨 액세서리]==],
        [==[
592 | Davy Bazooka | 번들
4416812356 | Davy Bazooka - Bazooka | 등 액세서리
8862923874 | Dessert Plate Hat | 모자
10607577125 | Diwali Food Hat | 모자
10201646721 | Doggy Backpack - Mining Simulator 2 | 등 액세서리
132809431 | Doomsekkar | 모자
11629616540 | Downhill Snowman Hat | 모자
12858414692 | Drill Helmet | 모자
3127608140 | Druid's Enchanted Staff | 어깨 액세서리
153059501 | Egg of Destiny | 모자
598 | Elemental Crystal Golem | 번들
4504231783 | Elemental Crystal Golem - Shoulder Rock | 어깨 액세서리
7674568912 | Extreme Snowboarder | 모자
128217885 | Fall Fairy | 어깨 액세서리
12057566610 | Feathery Carnival Costume | 목 액세서리
6059844687 | Festive Head Lights | 모자
5205483683 | Fiery Fox Shoulder Pal | 어깨 액세서리
11497600575 | Fiery Frosty | 모자
215718515 | Fiery Horns of the Netherworld | 모자
9862651601 | Fiery Marshmallow Head | 모자
10647877265 | Fighter Kite | 등 액세서리
9375788266 | Fireworks in France Hat | 모자
191101707 | Flaming Mohawk | 헤어
11385808641 | Fragrant Skunk Friend | 모자
10488337367 | Frankenstein's Monster Mask | 모자
9648203870 | Friendly Flying Saucer | 모자
10527425482 | Frill-seeker Lizard | 모자
11497606486 | Frosted Mini Tree | 모자
74891470 | Frozen Horns of the Frigid Planes | 모자
92719239 | Game Trailer Video Contest Winner | 모자
10205132396 | Genesis Dragonoid | 어깨 액세서리
183468963 | Ghosdeeri | 모자
2413964589 | Ghost Back Lantern | 등 액세서리
11497603107 | Gingerbread Headgear | 모자
11459567378 | Gingerbread Pal | 어깨 액세서리
173624651 | Gold Sparkle Time Banded Boss White Hat | 모자
7871454007 | Golden Bulb | 모자
8666557244 | Golden Cursed Flames | 앞면 액세서리
7583389935 | Golden Mooncake Buddy | 어깨 액세서리
417456127 | Golden Sparkling Wings | 등 액세서리]==],
        [==[
8770132654 | Goldlika: Oof | 목 액세서리
8924325633 | Groovy Hair | 헤어
12565936871 | Headtop Lamp | 모자
262669756 | Hiccup’s (Improved) Helmet | 모자
12347990799 | Holi Hai Head | 모자
8151404994 | Hovering UFO | 모자
7674576391 | Ice Climber | 모자
9560392730 | Ice Cold Shaved Ice | 등 액세서리
2470750640 | Infernal Undead Immortal Sword | 등 액세서리
11821812288 | Jack of All Spades Cardback | 등 액세서리
12566121667 | Joker's Wild Cardback | 등 액세서리
12586915194 | Joyful Elephant | 모자
11403207924 | Jumbo Jetlag | 모자
4790788200 | Kidomaru the Cursed Blade | 등 액세서리
4739738574 | Kijo the Vengeful Samurai - Back Banner | 등 액세서리
11821814388 | King of Spades Cardback | 등 액세서리
9296291842 | Koi Flag | 등 액세서리
233253311 | Korblox Grand Marshal | 모자
11771922369 | Lohri Festival Kite | 등 액세서리
527364921 | Lost Souls Headrow | 어깨 액세서리
9071739482 | Luchador Champion | 모자
10527433092 | Mama Kiwi | 모자
8151398197 | Mardi Gras Steampunk Mask | 모자
12565700185 | Mobile Battle Station | 등 액세서리
6443423649 | Mr. Bling Bling Hat | 모자
11453295585 | Murder Mystery 2 - Knife Crown | 모자
506 | Mushirio Nightwatchman | 번들
3345327302 | Mushirio Nightwatchman Hat | 모자
6970966434 | Natsu Matsuri Backpack | 등 액세서리
11714032174 | New Year’s Eve Clock Backpack | 등 액세서리
11386252129 | Owl Perch Backpack | 등 액세서리
11378307023 | Paper Turkey Pal | 어깨 액세서리
10607480911 | Paranormal Party Starter | 모자
9648578994 | Party Mix CD | 등 액세서리
8462197595 | Pasta Pot Backpack | 등 액세서리
9648618235 | Pay Phone | 등 액세서리
1744060292 | Poisoned Horns of the Toxic Wasteland | 모자
2910992580 | Pot of Gold Backpack | 등 액세서리
173624697 | Purple Banded Boss White Hat | 모자
11713968649 | Plasma Wings | 등 액세서리]==],
        [==[
11821816697 | Queen of Spades Cardback | 등 액세서리
12576619789 | Radiant Fanous Lantern | 모자
10911743463 | Raven Hunter Hood - Tower Defense Simulator | 모자
169444515 | Rbadam's Smokestack Top Hat | 모자
173624749 | Red Banded Boss White Hat | 모자
9648584523 | Retro Tape Player Waist Accessory | 허리 액세서리
9648649681 | Retro TV | 등 액세서리
8924336678 | Shiny Shades | 얼굴 액세서리
1704499641 | Ship It! | 모자
7958793473 | ShredTech Guitar | 등 액세서리
7871423041 | Silver Bulb | 모자
2316755277 | Singed Scientist Hair | 헤어
12565665995 | Snoozer Cruiser | 등 액세서리
7674632251 | Snow Glove Hat | 모자
187998056 | Snow Queen's Necklace | 목 액세서리
7674581408 | Snowboard Snowman | 모자
311450131 | Sparkle Time Classic Pumpkin | 모자
192557913 | Sparkling Angel Wings | 등 액세서리
150381051 | Spring Fairy | 어깨 액세서리
226189871 | St Patrick's Day Fairy | 어깨 액세서리
7958798888 | Supersonic Jet Booster | 등 액세서리
11772571896 | Sweat-er Weather Headband | 모자
24112667 | Telamon's Chicken Suit | 모자
1474657 | The Dusekkar | 모자
1470025165 | Thoroughly-Tested Hat | 모자
8924340810 | Tie-dye Backpack | 등 액세서리
9781880932 | Too Cool Fire Fox | 모자
33070696 | Transient Harmonica | 목 액세서리
11403221240 | Travel N00b | 등 액세서리
2649326901 | Trial of Development | 모자
495 | Ud'zal | 번들
8199693419 | Valiant Top Hat of Testing | 모자
7781687598 | Valiant Valkyrie of Testing | 모자
10488342277 | Vampire Count Mask | 모자
9560398801 | Watermelon Slices | 모자
7958785133 | Wings of Eternal Moonlight | 등 액세서리
7958755146 | Wings of the Archangel | 등 액세서리
141742418 | Winter Fairy | 모자]==],
    }
    for i, chunk in ipairs(catalogInfoChunks) do
        local cfg = { Content = chunk }
        if i == 1 then cfg.Title = "『 아파타 카탈로그 정보 』" end
        if i == #catalogInfoChunks then cfg.Content = chunk .. "\n\n전체 ID: 158개" end
        pcall(CatalogInfoSec.AddParagraph, CatalogInfoSec, cfg)
    end
end

LiquidGlass.OnUnload = function()
    API.Catalog.onChange = nil
    pcall(function() API.Catalog.clear() end)
    pcall(function() API.Particles.destroy() end)
    pcall(function() API.DestroyCatalogPreview() end)
    pcall(function() API.LoopKill.Stop() end)
    pcall(function() API.Arrest.Stop() end)
    pcall(function() API.Melee.StopStick() end)
    pcall(function() API.Body.Stop() end)
    pcall(function() API.Melee.ClearVisuals() end)
    pcall(function() API.Speed.SetEnabled(false) end)
    pcall(function() API.Fly.SetEnabled(false) end)
    pcall(function() API.SetHeadlessEnabled(false) end)
    pcall(function() API.SetKorbloxEnabled(false) end)
    for _, opts in ipairs(Registry.off) do
        if opts.key then Settings[opts.key] = false end
        if opts.apply then pcall(opts.apply, false) end
    end
end

task.spawn(function()
    local char = player.Character or player.CharacterAdded:Wait()
    char:WaitForChild("HumanoidRootPart", 5)
    API.Aura.rebuild()
    updateCarList()
end)

Icon.report()

Window:AddSettingsTab()
notify("호시노", "준비 완료. 모델·조준·시각·무기·차량·효과를 자유롭게 조정하세요.", "Success", 5)
