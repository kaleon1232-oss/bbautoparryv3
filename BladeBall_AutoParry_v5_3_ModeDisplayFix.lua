-- Blade Ball v5.3 | Predictive Clash Controller + Shared Parry Gate + Debug HUD
local function VectorMagnitude(v)
    return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
end
local ZERO_VECTOR = Vector3.new(0, 0, 0)
_G.GetBallVelocity = function(ball)
    if not ball then return ZERO_VECTOR end
    local ok, velocity = pcall(function() return ball.AssemblyLinearVelocity end)
    if ok and velocity then return velocity end
    ok, velocity = pcall(function() return ball.Velocity end)
    return (ok and velocity) or ZERO_VECTOR
end
local SQRT = math.sqrt
local MAX = math.max
local MIN = math.min
local Keybinds = {
    ToggleAutoParry = "Z",
    ToggleAutoclicker = "C",
    ToggleTB = "V",
    ToggleAutoAbilities = "B",
    ToggleAutoSpam = "N",
}
local AutoSpamSettings = {
    Enabled = false,
    Active = false,
    MinActivationDistance = 25,
    MaxActivationDistance = 220,
    BaseDistance = 18,
    ClosingSpeedLead = 0.26,
    SpeedLead = 0.030,
    ReleaseMargin = 32,
    ExitGraceTime = 0.42,
    TargetGraceTime = 0.28,
    MinActiveTime = 0.35,
    BallSwitchGraceTime = 0.30,
    ReleaseCheckDuration = 0.16,
    ExitClosingMultiplier = 0.25,
    ExitSpeedMultiplier = 0.55,
    LastThreatTime = 0,
    LastTargetTime = 0,
    ActiveSince = 0,
    LastReleaseCandidate = 0,
    LastBallSwitch = 0,
    LatchedActivationRange = 0,
    HoldingThroughJitter = false,
    OpponentDistance = 65,
    MaxOpponentDistance = 140,
    CloseOpponentDistance = 18,
    OpponentBonusReference = 95,
    OpponentDistanceBonusPerStud = 0.65,
    MaxOpponentBonus = 50,
    MinBallSpeed = 100,
    MinClosingSpeed = 35,
    MaxArrivalTime = 0.60,
    ExitArrivalMargin = 0.12,
    ClickInterval = 0.030,
    MinClickInterval = 0.012,
    MaxClicksPerUpdate = 3,
    LastSpamUpdate = 0,
    ClickCredit = 0,
    SmoothedClosingSpeed = 0,
    LastBall = nil,
    LastBallPosition = nil,
    LastBallSampleTime = 0,
    LastComputedInterval = 0.050,
    LastClick = 0,
    LastOpponentCheck = 0,
    NearbyOpponent = false,
    NearbyOpponentDistance = 0,
    NearestOpponentDistance = 999,
    LiveOpponentBonus = 0,
    LiveDistance = 0,
    LiveSpeed = 0,
    LiveClosingSpeed = 0,
    LiveActivationDistance = 25,
    LiveETA = 999,
}
local AutoclickerSettings = {
    Mode = "toggle",
    -- Number of click attempts made on every PreLocal update while C autoclicker is enabled.
    -- Higher values may be ignored by the game due to server-side cooldowns.
    ClicksPerUpdate = 3,
}
local Config = {
    AutoParryEnabled = true,
    AutoUseAbilitiesInsteadOfParry = false,
    DirectionCheckEnabled = true,
    IgnoreDirectionAtCloseRange = true,
    CloseRangeDistance = 30,
    BaseParryTime = 0.30,
    ParryBufferDistance = 2,
    PingCompensation = 0.2,
    MinParrySpeed = 3,
    ParryAggressiveness = 1.20,
    UseDistanceSpeedCorrelation = true,
    DistanceSpeedRanges = {
        {0, 20, 0.75, 0.00014},
        {20, 40, 0.78, 0.00016},
        {40, 60, 0.82, 0.00020},
        {60, 85, 0.88, 0.00022},
        {85, 999, 0.94, 0.00024},
    },
    ProgressiveDistanceEnabled = true,
    ProgressiveDistanceRanges = {
        {15, 1.6},
        {25, 1.4},
        {35, 1.2},
        {50, 1.05},
        {70, 0.98},
        {999, 0.95},
    },
    DynamicClickRates = true,
    ClickRateZones = {
        {12, 5, 3},
        {20, 4, 5},
        {30, 3, 10},
        {45, 2, 20},
        {65, 1, 35},
        {999, 1, 50},
    },
    SpeedBasedRapidParry = true,
    SpeedRapidParryTiers = {
        {500, 80},
        {700, 100},
        {900, 120},
        {1100, 150},
    },
    -- Conservative cooldown policy: use the longest known base cooldown for
    -- each ability regardless of V1/V2/V3. Unknown values remain estimates.
    AutoPopAbilities = {
        DefensivePopTiming = 0.3,
        OffensivePopDelay = 0.0,
        Infinity = { enabled = true, cooldown = 28 },
        RagingDeflection = { enabled = true, cooldown = 35 }, -- base; upgrades 30/25
        CalmingDeflection = { enabled = true, cooldown = 27 },
        Singularity = { enabled = true, useOnParry = true, cooldown = 24 }, -- upgrade 20
        AerodynamicSlash = { enabled = true, useOnParry = true, cooldown = 40 },
        Rapture = { enabled = true, useOnParry = true, cooldown = 30 },
        Dribble = {
            enabled = true, useOnParry = true,
            cooldown = 13.5, -- published base cooldown per independent charge
            maxUses = 3,
            minimumUseGap = 0.30,
            autoQLeadSeconds = 0.48, -- cast Q on an actual incoming pass, not far in advance
            autoQCloseDistance = 24, -- fallback if ETA is unreliable near impact
        },
        Fracture = { enabled = true, useOnParry = true, cooldown = 17 },
        FlashCounter = { enabled = true, useOnParry = true, cooldown = 40 }, -- upgrade 30
        Forcefield = { enabled = true, useOnParry = true, cooldown = 30 }, -- verified fully upgraded; base cooldown not confirmed
        Freeze = { enabled = true, useOnParry = true, cooldown = 35 },
        DragonSpirit = {
            enabled = true, useOnParry = true,
            cooldown = 15, -- conservative V1/base recharge; no version detection required
            normalCooldown = 15, -- longest documented per-dragon recharge
            standoffCooldown = 15, -- conservative estimate; exact standoff recharge unverified
            maxUses = 3, minimumUseGap = 0.30,
        },
        Invisibility = { enabled = true, useOnParry = true, cooldown = 35 },
        BunnyLeap = { enabled = true, useOnParry = true, cooldown = 12 },
        DeathSlash = {
            enabled = true,
            useOnParry = true,
            cooldown = 29.5, -- published base cooldown
            qteEnabled = true,
            qteDelay = 2.45,
            qtePressCount = 1,
        },
        SlashOfFury = {
            enabled = true,
            useOnParry = true,
            cooldown = 24, -- published base cooldown
            clickCount = 38,
            clickDelay = 0.1,
            prepareForReturn = true,
            activateMaxDistance = 100,
            activateMinDistance = 40,
            activateMinSpeed = 150,
        },
    },
    AeroDefenseEnabled = true,
    AeroDefense = {
        useVFXDetection = true,
        useDynamicDelay = true,
        baseParryDelay = 0.35,
        delayPerDistance = 0.002,
        minDelay = 0.25,
        maxDelay = 0.75,
        minSpeedForParry = 150,
        alignmentThreshold = 0.75,
        debugMode = false,
    },
    MartyrdomDetectionEnabled = true,
    MartyrdomSafeDistance = 50,
    MartyrdomExplosionDelay = 0.3,
    MartyrdomPreventDistance = 60,
    MartyrdomHealthThreshold = 30,
    MartyrdomDebugMode = false,
    FreezeDetectionEnabled = true,
    FreezeBallSpeedThreshold = 10,
    FreezeMinDuration = 0.1,
    FreezeParryEnabled = true,
    FreezeParryDelay = 0.10,
    FreezeDebugMode = false,
    TelekinesisDetectionEnabled = true,
    TelekinesisVelocityThreshold = 400,
    TelekinesisSpeedThreshold = 400,
    TelekinesisRetargetDelay = 0.12,
    TelekinesisParryDelay = 0.12,
    TelekinesisDebugMode = false,
}
local TBSettings = {
    Enabled = false,
    ClickDelay = 0,
    LastClickTime = 0,
    WasGPressed = false,
    Keybind = "V",
    Mode = "Instant", -- Instant-only TB; V toggles
    PredictionMinSpeed = 650,
    PredictionETA = 0.12,
    RedirectMinSpeed = 500,
    RedirectETA = 0.165,
    LastSignal = "NONE",
    LastResult = "READY",
    LastReactionMs = 0,
    LastETA = 999,
    LastClosing = 0,
    LastSpeed = 0,
    LastRearm = 0,
    SensorConfirmedUntil = 0,
}
local ESPSettings = {
    Enabled = true,
    PlayerListRefresh = 0.15, -- refresh ESP player list ~7 times/s instead of every frame
    AbilityRefresh = 0.35, -- refresh equipped ability data ~3 times/s
    DisplayRefresh = 0.20, -- refresh status HUD 5 times/s; parry logic stays full speed
    AbilityColor = Color3.fromRGB(255, 255, 255),
    Opacity = 1,
    TextSize = 14,
}
if _G.AutoParryState then _G.AutoParryState.ThreadRunning = false end
if type(_G.AutoParryCleanup) == "function" then pcall(_G.AutoParryCleanup) end
_G.AutoParryState = {
    LocalPlayer = game:GetService("Players").LocalPlayer,
    Clicked = false,
    AutoclickerMode = false,
    CachedCharacter = nil,
    CachedHRP = nil,
    CachedPlayerModel = nil,
    CachedBallsFolder = nil,
    CachedAliveFolder = nil,
    ThreadRunning = true,
    CompensatedParryTime = 0.47,
    LastPingUpdate = 0,
    BallData = {
        isTargeted = false,
        lastSpeed = 0,
        speedHistory = {},
        highestRecentSpeed = 0,
        lastHighSpeedTime = 0,
        lastDistance = 999,
        lastBallPosition = nil,
        approachVelocity = 0,
        wasTargetedLastFrame = false,
        ballExists = false,
        ballRespawnTime = 0,
    },
    BallTracking = {
        lastBallSpeed = 0,
        lastCheckTime = 0,
        lastBallDistance = 999,
        peakSpeed = 0,
        peakSpeedTime = 0,
        speedSmoothWindow = 0.1,
        lastTargetedPlayer = nil,
        lastTargetedPlayerAbility = nil,
        speedBeforeSpike = 0,
        spikeDetected = false,
        spikeTime = 0,
    },
    LastParryTime = 0,
    DeathTracking = {
        wasAlive = true,
        lastDeathSpeed = 0,
        lastDeathDistance = 0,
        lastDeathMultiplier = 0,
    },
    DynamicClick = {
        lastClickTime = 0,
        clickCount = 0,
    },
    AbilityTracking = {
        InfinityActive = false,
        InfinityPauseUntil = 0,
        InfinityCooldownUntil = 0,
        SingularityEquipped = false,
        SingularityCooldownUntil = 0,
        SingularityDuration = 10,
        SingularityCooldown = 18,
        LastAbilityPress = 0,
        SingularityCapeWasActive = false,
        EnemyUsedSingularity = false,
        EnemyUsedInfinity = false,
        DangerousAbilityDetectedTime = 0,
        LastAutoPop = 0,
        LastDefensivePop = 0,
        CurrentAbility = "",
        LastAbilityCheck = 0,
        SoFActive = false,
        SoFStartTime = 0,
        SoFPreparedForReturn = false,
        AeroVFXDetected = false,
        AeroVFXDetectionTime = 0,
        AeroTornadoStartTime = 0,
        AeroUserPosition = nil,
        AeroCalculatedDelay = 0.88,
        ActiveMartyrdoms = {},
        LastPlayerStates = {},
        PlayersWithMartyrdom = {},
        LowHealthPlayers = {},
        DangerZones = {},
        BallFrozen = false,
        FreezeStartTime = 0,
        FreezeDetectedTime = 0,
        FreezeJustExpired = false,
        FreezeExpireTime = 0,
        LastBallSpeed = 0,
        TelekinesisActive = false,
        TelekinesisDetectedTime = 0,
        TelekinesisTargetChanged = false,
        PreTelekinesisTarget = nil,
        TelekinesisRetargetTime = 0,
        TelekinesisLastTarget = nil,
        LastTargetCheck = 0,
        AbilityCooldowns = {
            Infinity = 0,
            RagingDeflection = 0,
            CalmingDeflection = 0,
            Singularity = 0,
            AerodynamicSlash = 0,
            Rapture = 0,
            Dribble = 0,
            DeathSlash = 0,
            SlashOfFury = 0,
            Fracture = 0,
            FlashCounter = 0,
            Forcefield = 0,
            Freeze = 0,
            DragonSpirit = 0,
            Invisibility = 0,
            BunnyLeap = 0,
        },
    }
}
local State = _G.AutoParryState
local LiveTune = {
    MinTime = 0.300,
    MaxTime = 0.550,
    MinDistance = 0,
    MaxDistance = 5,
    Selected = 1,
}
local TuneFields = {"MinTime", "MaxTime", "MaxDistance"}
local TuneNames = {"Minimum time", "Maximum time", "Extra distance"}
local function ChangeTune(delta)
    local field = TuneFields[LiveTune.Selected]
    if field == "MinTime" then
        LiveTune.MinTime = math.clamp(math.floor((LiveTune.MinTime + delta * 0.01) * 100 + 0.5) / 100, 0.05, LiveTune.MaxTime)
    elseif field == "MaxTime" then
        LiveTune.MaxTime = math.clamp(math.floor((LiveTune.MaxTime + delta * 0.01) * 100 + 0.5) / 100, LiveTune.MinTime, 0.8)
    else
        LiveTune.MaxDistance = math.clamp(LiveTune.MaxDistance + delta, 0, 15)
    end
    print(string.format("Parry settings: %.3f-%.3fs | extra distance 0-%d studs", LiveTune.MinTime, LiveTune.MaxTime, LiveTune.MaxDistance))
end
local function ChooseParryWindow()
    return LiveTune.MinTime + math.random() * (LiveTune.MaxTime - LiveTune.MinTime)
end
State.RandomParryWindow = nil
local function ChooseDistanceLead()
    return LiveTune.MinDistance + math.random() * (LiveTune.MaxDistance - LiveTune.MinDistance)
end
State.RandomDistanceLead = nil
-- Per-script ESP cache: never carry old player ability guesses across reloads.
local _ESPAbilityCache = {}
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
task.spawn(function()
    while State.ThreadRunning do
        task.wait(2.0)
        if not State.ThreadRunning then break end
        pcall(function()
            local ping = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
            if ping and ping > 0 then
                local compensation = (ping / 1000) * Config.PingCompensation
                _G.AutoParryState.CompensatedParryTime = MAX(0.15, MIN(0.7, Config.BaseParryTime + compensation))
                local oldPing = State.SmoothedPingSeconds or (ping / 1000)
                State.SmoothedPingSeconds = oldPing * 0.8 + (ping / 1000) * 0.2
            end
        end)
    end
end)
local CachedBallRef = nil
local LastBallCheckTime = 0
local function GetCurrentBall()
    local currentTime = tick()
    local folder = _G.AutoParryState.CachedBallsFolder
    if not folder or not folder.Parent then
        CachedBallRef = nil
        LastBallCheckTime = currentTime
        return nil
    end
    if not CachedBallRef or CachedBallRef.Parent ~= folder or
       (currentTime - LastBallCheckTime) > 0.012 then
        CachedBallRef = folder:FindFirstChildOfClass("Part")
        LastBallCheckTime = currentTime
    end
    return CachedBallRef
end
local function GetPlayerPosition()
    if _G.AutoParryState.CachedHRP then
        return _G.AutoParryState.CachedHRP.Position
    end
    return nil
end
local CachedHighlight = nil
local LastHighlightCheck = 0
local function IsTargeted()
    local currentTime = tick()
    if CachedHighlight and not CachedHighlight.Parent then CachedHighlight = nil end
    if currentTime - LastHighlightCheck > 0.03 or not CachedHighlight then
        if _G.AutoParryState.CachedPlayerModel then
            CachedHighlight = _G.AutoParryState.CachedPlayerModel:FindFirstChild("Highlight")
            LastHighlightCheck = currentTime
        end
    end
    return CachedHighlight ~= nil and CachedHighlight.Parent ~= nil
end
local function IsTargetedDirect()
    local aliveFolder = workspace:FindFirstChild("Alive")
    if not aliveFolder then return false end
    local playerModel = aliveFolder:FindFirstChild(_G.AutoParryState.LocalPlayer.Name)
    if not playerModel then return false end
    return playerModel:FindFirstChild("Highlight") ~= nil
end
local function IsBallComingTowardsPlayer(ballPos, ballVel, playerPos)
    local toPlayer = playerPos - ballPos
    local toPlayerMag = VectorMagnitude(toPlayer)
    if toPlayerMag < 0.01 then
        return true
    end
    local toPlayerNorm = toPlayer / toPlayerMag
    local ballSpeed = VectorMagnitude(ballVel)
    if ballSpeed < 1 then
        return true
    end
    local ballDirNorm = ballVel / ballSpeed
    local dotProduct = toPlayerNorm.X * ballDirNorm.X + toPlayerNorm.Y * ballDirNorm.Y + toPlayerNorm.Z * ballDirNorm.Z
    local distance = toPlayerMag
    local threshold
    if distance < 25 then
        threshold = -0.5
    elseif distance < 50 then
        threshold = -0.2
    elseif distance < 75 then
        threshold = 0.1
    else
        threshold = 0.2
    end
    return dotProduct > threshold
end
local function GetDynamicCurveMultiplier(ballPos, ballVel, playerPos, currentSpeed)
    local toPlayer = playerPos - ballPos
    local toPlayerMag = VectorMagnitude(toPlayer)
    if toPlayerMag < 0.01 or currentSpeed < 1 then
        return 1.0
    end
    local toPlayerNorm = toPlayer / toPlayerMag
    local ballDirNorm = ballVel / VectorMagnitude(ballVel)
    local dotProduct = toPlayerNorm.X * ballDirNorm.X + toPlayerNorm.Y * ballDirNorm.Y + toPlayerNorm.Z * ballDirNorm.Z
    local curveMultiplier
    if dotProduct > 0.8 then
        curveMultiplier = 1.0
    elseif dotProduct > 0.5 then
        curveMultiplier = 1.02
    elseif dotProduct > 0.2 then
        curveMultiplier = 1.04
    elseif dotProduct > -0.2 then
        curveMultiplier = 1.06
    else
        curveMultiplier = 1.08
    end
    local speedMultiplier
    if currentSpeed < 100 then
        speedMultiplier = 1.08
    elseif currentSpeed < 300 then
        speedMultiplier = 0.95
    elseif currentSpeed < 500 then
        speedMultiplier = 0.82
    elseif currentSpeed < 700 then
        speedMultiplier = 0.72
    elseif currentSpeed < 900 then
        speedMultiplier = 0.65
    else
        speedMultiplier = 0.60
    end
    return curveMultiplier * speedMultiplier
end
local function ShouldCheckDirection(distance)
    if not Config.DirectionCheckEnabled then return false end
    if Config.IgnoreDirectionAtCloseRange and distance <= Config.CloseRangeDistance then return false end
    return true
end
local function HasSingularityCape()
    local character = _G.AutoParryState.LocalPlayer.Character
    if character then
        local primaryPart = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
        if primaryPart and primaryPart:FindFirstChild("SingularityCape") then
            return true
        end
    end
    return false
end
local function GetCurrentBallTarget()
    local aliveFolder = workspace:FindFirstChild("Alive")
    if not aliveFolder then return nil, nil end
    for _, character in aliveFolder:GetChildren() do
        if character:FindFirstChild("Highlight") then
            local playerName = character.Name
            local player = Players:FindFirstChild(playerName)
            local ability = nil
            if player then
                ability = player:GetAttribute("EquippedAbility")
            end
            if not ability then
                ability = character:GetAttribute("EquippedAbility")
            end
            return playerName, ability and tostring(ability) or nil
        end
    end
    return nil, nil
end
local function FindAeroUserAndCalculateDelay()
    local aliveFolder = workspace:FindFirstChild("Alive")
    if not aliveFolder then return nil, 0.88 end
    local localName = _G.AutoParryState.LocalPlayer.Name
    local playerPos = GetPlayerPosition()
    if not playerPos then return nil, 0.88 end
    for _, character in aliveFolder:GetChildren() do
        if character.Name ~= localName then
            local player = Players:FindFirstChild(character.Name)
            if player then
                local ability = player:GetAttribute("EquippedAbility")
                if ability then
                    local abilityStr = tostring(ability):lower()
                    if abilityStr:find("aerodynamic") or abilityStr:find("aero") then
                        local enemyHRP = character:FindFirstChild("HumanoidRootPart")
                        if enemyHRP then
                            local enemyPos = enemyHRP.Position
                            local distance = VectorMagnitude(enemyPos - playerPos)
                            local aeroConfig = Config.AeroDefense
                            if aeroConfig.useDynamicDelay then
                                local calculatedDelay = aeroConfig.baseParryDelay + (distance * aeroConfig.delayPerDistance)
                                calculatedDelay = MAX(aeroConfig.minDelay, MIN(aeroConfig.maxDelay, calculatedDelay))
                                if aeroConfig.debugMode then
                                    print(string.format("🌪️ Aero: %s | D:%d | Delay:%.2fs",
                                        character.Name, math.floor(distance), calculatedDelay))
                                end
                                return enemyPos, calculatedDelay
                            else
                                return enemyPos, aeroConfig.baseParryDelay
                            end
                        end
                    end
                end
            end
        end
    end
    return nil, Config.AeroDefense.baseParryDelay or 0.88
end
local function GetPlayerHealth(player)
    if not player or not player.Character then return 0 end
    local humanoid = player.Character:FindFirstChild("Humanoid")
    return humanoid and humanoid.Health or 0
end
local function HasMartyrdomAbility(player)
    if not player or not player.Character then return false end
    if player.Character:FindFirstChild("Martyrdom") then
        return true
    end
    local backpack = player:FindFirstChild("Backpack")
    if backpack and backpack:FindFirstChild("Martyrdom") then
        return true
    end
    local ability = player:GetAttribute("EquippedAbility")
    if ability then
        local abilityStr = tostring(ability):lower()
        if abilityStr:find("martyrdom") then
            return true
        end
    end
    return false
end
local function GetDistanceToPlayer(playerCharacter)
    if not playerCharacter then return math.huge end
    local myPos = GetPlayerPosition()
    if not myPos then return math.huge end
    local targetHRP = playerCharacter:FindFirstChild("HumanoidRootPart")
    if not targetHRP then return math.huge end
    return VectorMagnitude(targetHRP.Position - myPos)
end
local function TrackMartyrdomExplosion(playerName, deathPosition, deathTime)
    if not Config.MartyrdomDetectionEnabled then return end
    local explosionData = {
        position = deathPosition,
        time = deathTime,
        explodeTime = deathTime + Config.MartyrdomExplosionDelay,
        radius = Config.MartyrdomSafeDistance
    }
    local tracking = _G.AutoParryState.AbilityTracking
    tracking.ActiveMartyrdoms[playerName] = explosionData
    tracking.DangerZones[playerName] = explosionData
    if Config.MartyrdomDebugMode then
        print(string.format("💀 Martyrdom: %s died at distance %.1f", playerName,
            VectorMagnitude(deathPosition - GetPlayerPosition())))
    end
end
local function IsInMartyrdomDangerZone()
    if not Config.MartyrdomDetectionEnabled then return false end
    local myPos = GetPlayerPosition()
    if not myPos then return false end
    local tracking = _G.AutoParryState.AbilityTracking
    for playerName, zone in pairs(tracking.DangerZones) do
        local distance = VectorMagnitude(zone.position - myPos)
        if distance <= zone.radius then
            return true, playerName, distance
        end
    end
    return false
end
local function IsNearLowHealthMartyrdom()
    if not Config.MartyrdomDetectionEnabled then return false end
    local myPos = GetPlayerPosition()
    if not myPos then return false end
    local tracking = _G.AutoParryState.AbilityTracking
    for playerName, data in pairs(tracking.LowHealthPlayers) do
        if data.hasMartyrdom and data.health > 0 and data.health < Config.MartyrdomHealthThreshold then
            local distance = data.distance
            if distance <= Config.MartyrdomPreventDistance then
                return true, playerName, data.health, distance
            end
        end
    end
    return false
end
local function CheckMartyrdomDanger()
    if not Config.MartyrdomDetectionEnabled then return false, nil end
    local currentTime = tick()
    local myPos = GetPlayerPosition()
    if not myPos then return false, nil end
    local tracking = _G.AutoParryState.AbilityTracking
    local inZone, zoneName, zoneDistance = IsInMartyrdomDangerZone()
    if inZone then
        return true, { type = "zone", name = zoneName, distance = zoneDistance }
    end
    local nearLowHealth, playerName, health, distance = IsNearLowHealthMartyrdom()
    if nearLowHealth then
        return true, { type = "low_health", name = playerName, health = health, distance = distance }
    end
    for playerName, martyrdomData in pairs(tracking.ActiveMartyrdoms) do
        if currentTime >= martyrdomData.explodeTime - 0.1 then
            local distance = VectorMagnitude(martyrdomData.position - myPos)
            if distance <= Config.MartyrdomSafeDistance then
                return true, { type = "explosion", name = playerName, distance = distance }
            end
            if currentTime >= martyrdomData.explodeTime + 1.0 then
                tracking.ActiveMartyrdoms[playerName] = nil
                tracking.DangerZones[playerName] = nil
            end
        end
    end
    return false, nil
end
local function ShouldAvoidMartyrdom()
    local inDanger, dangerData = CheckMartyrdomDanger()
    if inDanger and dangerData and Config.MartyrdomDebugMode then
        if dangerData.type == "zone" then
            print(string.format("💀 Danger Zone: %s (%.1fm)", dangerData.name, dangerData.distance))
        elseif dangerData.type == "low_health" then
            print(string.format("💀 Low HP: %s (%.0fHP, %.1fm)", dangerData.name, dangerData.health, dangerData.distance))
        elseif dangerData.type == "explosion" then
            print(string.format("💀 Explosion: %s (%.1fm)", dangerData.name, dangerData.distance))
        end
    end
    return inDanger
end
local function DetectBallFreeze(currentSpeed, currentTime)
    if not Config.FreezeDetectionEnabled then return end
    local tracking = _G.AutoParryState.AbilityTracking
    if not tracking.BallFrozen and currentSpeed < 10 and tracking.LastBallSpeed > 50 then
        _G.AutoParryState.Clicked = false
        if Config.FreezeDebugMode then
            print(string.format("❄️ Rapid drop (%.0f→%.0f) - RESET clicked", tracking.LastBallSpeed, currentSpeed))
        end
    end
    if currentSpeed <= 3 and tracking.LastBallSpeed > 5 then
        tracking.BallFrozen = true
        tracking.FreezeStartTime = currentTime
        _G.AutoParryState.Clicked = false
        if Config.FreezeDebugMode then
            print(string.format("❄️ Frozen (%.1f) - RESET clicked", currentSpeed))
        end
    end
    if tracking.BallFrozen and currentSpeed > 30 then
        local freezeDuration = currentTime - tracking.FreezeStartTime
        tracking.BallFrozen = false
        tracking.FreezeJustExpired = true
        tracking.FreezeExpireTime = currentTime
        _G.AutoParryState.Clicked = false
        if Config.FreezeDebugMode then
            print(string.format("❄️ Unfrozen after %.2fs (speed: %.0f) - RESET, ready to parry", freezeDuration, currentSpeed))
        end
    end
    tracking.LastBallSpeed = currentSpeed
end
local function DetectTelekinesis(currentSpeed, currentTime)
    if not Config.TelekinesisDetectionEnabled then return end
    local tracking = _G.AutoParryState.AbilityTracking
    if tracking.BallFrozen and currentSpeed >= Config.TelekinesisSpeedThreshold then
        local currentTarget = GetCurrentBallTarget()
        local targetChanged = currentTarget ~= tracking.TelekinesisLastTarget
        if targetChanged or (currentTime - tracking.LastTargetCheck) > 0.5 then
            tracking.TelekinesisActive = true
            tracking.TelekinesisRetargetTime = currentTime
            tracking.TelekinesisLastTarget = currentTarget
            tracking.BallFrozen = false
            if Config.TelekinesisDebugMode then
                print(string.format("🔮 Telekinesis detected | Speed: %d | Retargeted", math.floor(currentSpeed)))
            end
        end
        tracking.LastTargetCheck = currentTime
    end
    if tracking.TelekinesisActive and (currentTime - tracking.TelekinesisRetargetTime) > 1.0 then
        tracking.TelekinesisActive = false
    end
end
local function ShouldDelayForTelekinesis(currentTime)
    if not Config.TelekinesisDetectionEnabled then return false end
    local tracking = _G.AutoParryState.AbilityTracking
    if tracking.TelekinesisActive then
        local timeSinceRetarget = currentTime - tracking.TelekinesisRetargetTime
        if timeSinceRetarget < Config.TelekinesisRetargetDelay then
            if Config.TelekinesisDebugMode then
                print(string.format("🔮 Waiting for telekinesis: %.2fs / %.2fs", timeSinceRetarget, Config.TelekinesisRetargetDelay))
            end
            return true
        end
    end
    return false
end
local function CheckFreezeAbility()
    if not Config.FreezeDetectionEnabled then return false end
    local Ball = GetCurrentBall()
    if not Ball then return false end
    local ballVel = _G.GetBallVelocity(Ball)
    local currentSpeed = VectorMagnitude(ballVel)
    local tracking = _G.AutoParryState.AbilityTracking
    local currentTime = tick()
    if currentSpeed < Config.FreezeBallSpeedThreshold then
        if not tracking.BallFrozen then
            tracking.BallFrozen = true
            tracking.FreezeStartTime = currentTime
            tracking.FreezeDetectedTime = currentTime
            if Config.FreezeDebugMode then
                print(string.format("❄️ Freeze detected | Speed: %.1f", currentSpeed))
            end
        end
        return true
    else
        if tracking.BallFrozen then
            local freezeDuration = currentTime - tracking.FreezeStartTime
            if freezeDuration >= Config.FreezeMinDuration then
                if Config.FreezeDebugMode then
                    print(string.format("❄️ Freeze ended | Duration: %.2fs", freezeDuration))
                end
            end
            tracking.BallFrozen = false
        end
        return false
    end
end
local function CheckTelekinesisAbility()
    if not Config.TelekinesisDetectionEnabled then return false end
    local Ball = GetCurrentBall()
    if not Ball then return false end
    local ballVel = _G.GetBallVelocity(Ball)
    local currentSpeed = VectorMagnitude(ballVel)
    local tracking = _G.AutoParryState.AbilityTracking
    local currentTime = tick()
    if tracking.BallFrozen and currentSpeed >= Config.TelekinesisVelocityThreshold then
        local currentTarget = nil
        local aliveFolder = workspace:FindFirstChild("Alive")
        if aliveFolder then
            for _, character in aliveFolder:GetChildren() do
                if character:FindFirstChild("Highlight") then
                    currentTarget = character.Name
                    break
                end
            end
        end
        if not tracking.TelekinesisActive then
            tracking.TelekinesisActive = true
            tracking.TelekinesisDetectedTime = currentTime
            tracking.TelekinesisTargetChanged = (currentTarget ~= tracking.PreTelekinesisTarget)
            if Config.TelekinesisDebugMode then
                print(string.format("🧠 Telekinesis detected | Speed: %.0f | Target: %s",
                    currentSpeed, currentTarget or "Unknown"))
            end
            return true
        end
    end
    if tracking.TelekinesisActive and (currentTime - tracking.TelekinesisDetectedTime) > 2.0 then
        tracking.TelekinesisActive = false
    end
    if IsTargeted() then
        tracking.PreTelekinesisTarget = _G.AutoParryState.LocalPlayer.Name
    end
    tracking.LastBallSpeed = currentSpeed
    return tracking.TelekinesisActive
end
local function ShouldParryFrozenBall()
    if not Config.FreezeDetectionEnabled or not Config.FreezeParryEnabled then return false end
    local tracking = _G.AutoParryState.AbilityTracking
    local currentTime = tick()
    if tracking.BallFrozen and IsTargeted() then
        local timeSinceFreeze = currentTime - tracking.FreezeDetectedTime
        if timeSinceFreeze >= Config.FreezeParryDelay then
            return true
        end
    end
    return false
end
local function ShouldParryTelekinesis()
    if not Config.TelekinesisDetectionEnabled then return false end
    local tracking = _G.AutoParryState.AbilityTracking
    local currentTime = tick()
    if tracking.TelekinesisActive and IsTargeted() then
        local timeSinceTelekinesis = currentTime - tracking.TelekinesisDetectedTime
        if timeSinceTelekinesis >= Config.TelekinesisParryDelay then
            if Config.TelekinesisDebugMode then
                print("🧠 Telekinesis parry triggered")
            end
            return true
        end
    end
    return false
end
local function CheckAeroSlashVFX()
    if not Config.AeroDefenseEnabled or not Config.AeroDefense.useVFXDetection then
        return false
    end
    local Ball = GetCurrentBall()
    if not Ball then return false end
    local tracking = _G.AutoParryState.AbilityTracking
    local currentTime = tick()
    if tracking.AeroVFXDetected and (currentTime - tracking.AeroVFXDetectionTime) < 2.0 then
        return false
    end
    local hasVFX = Ball:FindFirstChild('AeroDynamicSlashVFX')
    if hasVFX then
        if not tracking.AeroVFXDetected then
            local aeroUserPos, calculatedDelay = FindAeroUserAndCalculateDelay()
            tracking.AeroTornadoStartTime = currentTime
            tracking.AeroVFXDetected = true
            tracking.AeroVFXDetectionTime = currentTime
            tracking.AeroUserPosition = aeroUserPos
            tracking.AeroCalculatedDelay = calculatedDelay
            if Config.AeroDefense.debugMode then
                print(string.format("🌪️ Aero detected | Delay: %.2fs", calculatedDelay))
            end
            return true
        end
    end
    return false
end
local function IsWithinTornadoDuration()
    local tracking = _G.AutoParryState.AbilityTracking
    if tracking.AeroTornadoStartTime == 0 then return false end
    local currentTime = tick()
    local timeSinceTornado = currentTime - tracking.AeroTornadoStartTime
    if timeSinceTornado < 2.5 then
        if Config.AeroDefense.debugMode and math.random() < 0.02 then
            print(string.format("🌪️ [AERO WINDOW] %.2fs / 2.5s", timeSinceTornado))
        end
        return true
    end
    if timeSinceTornado > 3.0 then
        tracking.AeroTornadoStartTime = 0
        tracking.AeroVFXDetected = false
        print("🌪️ [TIMEOUT] Aero window expired after 3s")
    end
    return false
end
local function CheckAeroSlashParryVFX(ballPos, ballVel, playerPos, currentSpeed, currentTime)
    if not Config.AeroDefenseEnabled or not Config.AeroDefense.useVFXDetection then
        return false
    end
    local tracking = _G.AutoParryState.AbilityTracking
    local aeroConfig = Config.AeroDefense
    if not tracking.AeroVFXDetected then
        return false
    end
    if not IsTargeted() then
        if aeroConfig.debugMode and math.random() < 0.1 then
            print("🌪️ [NOT TARGETED] Aero detected but not targeted yet")
        end
        return false
    end
    local timeSinceVFX = currentTime - tracking.AeroVFXDetectionTime
    local requiredDelay = tracking.AeroCalculatedDelay or aeroConfig.baseParryDelay
    if timeSinceVFX < requiredDelay then
        if aeroConfig.debugMode and math.floor(timeSinceVFX * 5) % 1 == 0 then
            print(string.format("🌪️ [WAITING VFX] %.2fs / %.2fs", timeSinceVFX, requiredDelay))
        end
        return false
    end
    if not IsWithinTornadoDuration() then
        if aeroConfig.debugMode then
            print("🌪️ [TIMEOUT] Tornado duration expired")
        end
        tracking.AeroVFXDetected = false
        return false
    end
    if currentSpeed < aeroConfig.minSpeedForParry then
        if aeroConfig.debugMode then
            print(string.format("🌪️ [SPEED TOO LOW] Current: %d / Required: %d", math.floor(currentSpeed), aeroConfig.minSpeedForParry))
        end
        return false
    end
    local distance = VectorMagnitude(ballPos - playerPos)
    local toPlayer = (playerPos - ballPos)
    local toPlayerMag = VectorMagnitude(toPlayer)
    if toPlayerMag < 0.01 then
        return false
    end
    local toPlayerNorm = toPlayer / toPlayerMag
    local ballDirNorm = ballVel / currentSpeed
    local alignment = toPlayerNorm.X * ballDirNorm.X + toPlayerNorm.Y * ballDirNorm.Y + toPlayerNorm.Z * ballDirNorm.Z
    if alignment >= aeroConfig.alignmentThreshold then
        print(string.format("🌪️ ✅ AERO VFX PARRY READY | Time: %.2fs | A:%.2f | S:%d | D:%d",
            timeSinceVFX, alignment, math.floor(currentSpeed), math.floor(distance)))
        tracking.AeroVFXDetected = false
        tracking.AeroTornadoStartTime = 0
        return true
    else
        if aeroConfig.debugMode and math.random() < 0.2 then
            print(string.format("🌪️ [ALIGNMENT LOW] Current: %.2f / Required: %.2f", alignment, aeroConfig.alignmentThreshold))
        end
    end
    return false
end
local function GetClickSettings(distance, approachVelocity)
    if not Config.DynamicClickRates then
        return 1, 50
    end
    if approachVelocity < 50 then
        return 1, 50
    end
    for _, zone in ipairs(Config.ClickRateZones) do
        local maxDist = zone[1]
        local clickCount = zone[2]
        local minDelay = zone[3]
        if distance <= maxDist then
            if approachVelocity < 200 and clickCount > 1 then
                clickCount = clickCount - 1
            end
            return clickCount, minDelay
        end
    end
    return 1, 50
end
local function GetSpeedAdjustedRapidDistance(speed)
    if not Config.SpeedBasedRapidParry then
        return 65
    end
    for i = #Config.SpeedRapidParryTiers, 1, -1 do
        local tier = Config.SpeedRapidParryTiers[i]
        local speedThreshold = tier[1]
        local maxDistance = tier[2]
        if speed >= speedThreshold then
            return maxDistance
        end
    end
    return 65
end
-- Shared click gate. A successful input latches until the same ball has
-- visibly departed and then approaches us again. This is independent of
-- State.Clicked, which the game-specific trackers can reset prematurely.
local AutoParryClickGate = {
    Ball = nil,
    Locked = false,
    SawDeparture = false,
    AwaySince = nil,
    LastClick = 0,
    LastClosing = 0,
}

local function UpdateAutoParryClickGate()
    local gate = AutoParryClickGate
    local ball = GetCurrentBall()
    local myPos = GetPlayerPosition()
    if not ball or not myPos then
        gate.Ball = ball
        gate.Locked = false
        gate.SawDeparture = false
        gate.AwaySince = nil
        return
    end
    if gate.Ball ~= ball then
        gate.Ball = ball
        gate.Locked = false
        gate.SawDeparture = false
        gate.AwaySince = nil
    end
    local delta = myPos - ball.Position
    local distance = VectorMagnitude(delta)
    local velocity = _G.GetBallVelocity(ball)
    local speed = VectorMagnitude(velocity)
    local closing = distance > 0.01 and
        (delta.X * velocity.X + delta.Y * velocity.Y + delta.Z * velocity.Z) / distance or 0
    gate.LastClosing = closing
    if not gate.Locked then return end
    local now = tick()
    local targeted = IsTargetedDirect()
    if closing < -math.max(35, speed * 0.15) then
        gate.SawDeparture = true
    end
    if not targeted then
        gate.AwaySince = gate.AwaySince or now
        if now - gate.AwaySince >= 0.045 then gate.SawDeparture = true end
    else
        gate.AwaySince = nil
    end
    if gate.SawDeparture and targeted and closing > math.max(35, speed * 0.18) then
        gate.Locked = false
        gate.SawDeparture = false
        -- A real return is a new incoming pass even if Highlight never disappeared.
        -- Otherwise State.Clicked can suppress high-speed defense indefinitely.
        State.Clicked = false
    end
end

RunService.PreLocal:Connect(function()
    if State.ThreadRunning then pcall(UpdateAutoParryClickGate) end
end)

-- Normalized equipped ability detection shared by the Q-only replacement path
-- and EVERY automatic mouse-click path. TB (V) and autoclicker (C) are independent.
local AutoAbilityAliases = {
    infinity = "Infinity", ragingdeflect = "RagingDeflection", ragingdeflection = "RagingDeflection",
    calmingdeflect = "CalmingDeflection", calmingdeflection = "CalmingDeflection",
    singularity = "Singularity", aerodynamicslash = "AerodynamicSlash",
    rapture = "Rapture", deathslash = "DeathSlash",
    slashoffury = "SlashOfFury", slashesoffury = "SlashOfFury",
    fracture = "Fracture", flashcounter = "FlashCounter", forcefield = "Forcefield",
    freeze = "Freeze", dragonspirit = "DragonSpirit", invisibility = "Invisibility",
    bunnyleap = "BunnyLeap", dribble = "Dribble",
}
local function ResolveAutoAbility(ability)
    if not ability then return nil end
    local id = tostring(ability):lower():gsub("[^%w]", "")
    id = id:gsub("^ability", ""):gsub("ability$", "")
    return AutoAbilityAliases[id]
end
local function GetAutoAbilityName()
    if not Config.AutoUseAbilitiesInsteadOfParry then return nil end
    local player = State.LocalPlayer
    if not player then return nil end
    local ability = player:GetAttribute("EquippedAbility")
    if not ability and player.Character then
        ability = player.Character:GetAttribute("EquippedAbility")
    end
    if not ability then ability = State.AbilityTracking.CurrentAbility end
    local name = ResolveAutoAbility(ability)
    if name and Config.AutoPopAbilities[name] and Config.AutoPopAbilities[name].enabled then
        return name
    end
    return nil
end
-- Assigned after the charge and cooldown trackers are initialized. This check
-- must reflect *availability*, not simply the fact that B is ON.
local IsAutoAbilityReady
local function IsAbilityOnlyMode()
    local name = GetAutoAbilityName()
    return name ~= nil and IsAutoAbilityReady ~= nil and IsAutoAbilityReady(name, tick())
end
local function IsDribbleQOnlyMode()
    return GetAutoAbilityName() == "Dribble"
end

local function SafeAutoParryClick()
    if IsAbilityOnlyMode() then return false end
    UpdateAutoParryClickGate()
    local gate = AutoParryClickGate
    local now = tick()
    local ball = GetCurrentBall()
    local speed = ball and VectorMagnitude(_G.GetBallVelocity(ball)) or 0
    local minimumGap = speed >= 500 and 0.070 or 0.105
    if gate.Locked or now - gate.LastClick < minimumGap then return false end
    gate.LastClick = now
    gate.Ball = ball
    gate.Locked = true
    gate.SawDeparture = false
    gate.AwaySince = nil
    mouse1click()
    return true
end

local function ExecuteDynamicClicks(distance, approachVelocity)
    local clickCount, minDelayMs = GetClickSettings(distance, approachVelocity)
    local currentTime = tick()
    local timeSinceLastClick = (currentTime - _G.AutoParryState.DynamicClick.lastClickTime) * 1000
    if timeSinceLastClick < minDelayMs then
        return false
    end
    -- One actual input per approach. More clicks here consumed parry cooldown.
    if not SafeAutoParryClick() then return false end
    _G.AutoParryState.DynamicClick.lastClickTime = currentTime
    _G.AutoParryState.DynamicClick.clickCount = 1
    return true
end
local function GetDistanceSpeedMultiplier(distance, speed)
    if not Config.UseDistanceSpeedCorrelation then
        return 1.0, 0
    end
    for _, range in ipairs(Config.DistanceSpeedRanges) do
        local minDist = range[1]
        local maxDist = range[2]
        local baseMultiplier = range[3]
        local speedScaling = range[4]
        if distance >= minDist and distance < maxDist then
            local speedAdjustment = speed * speedScaling
            return baseMultiplier, speedAdjustment
        end
    end
    return 1.0, 0
end
local function GetProgressiveDistanceMultiplier(distance)
    if not Config.ProgressiveDistanceEnabled then
        return 1.0
    end
    for _, range in ipairs(Config.ProgressiveDistanceRanges) do
        local maxDist = range[1]
        local multiplier = range[2]
        if distance <= maxDist then
            return multiplier
        end
    end
    return 1.0
end
local function GetEquippedAbility()
    local currentTime = tick()
    if currentTime - _G.AutoParryState.AbilityTracking.LastAbilityCheck < 0.02 then
        return _G.AutoParryState.AbilityTracking.CurrentAbility
    end
    _G.AutoParryState.AbilityTracking.LastAbilityCheck = currentTime
    local player = _G.AutoParryState.LocalPlayer
    if player then
        local ability = player:GetAttribute("EquippedAbility")
        if ability then
            local abilityStr = tostring(ability)
            if abilityStr ~= _G.AutoParryState.AbilityTracking.CurrentAbility then
                local oldAbility = _G.AutoParryState.AbilityTracking.CurrentAbility
                _G.AutoParryState.AbilityTracking.CurrentAbility = abilityStr
                -- Do not reset an existing cooldown just because an ability was re-equipped.
                -- Cooldowns are tracked by ability name until their expiry.
                if oldAbility and oldAbility ~= "" then
                    print(string.format("🔄 Ability changed: %s → %s", oldAbility, abilityStr))
                end
            end
            return abilityStr
        end
    end
    local character = player.Character
    if character then
        local ability = character:GetAttribute("EquippedAbility")
        if ability then
            return tostring(ability)
        end
    end
    State.AbilityTracking.CurrentAbility = ""
    return nil
end
local function PressQKey()
    keypress(0x51)
    keyrelease(0x51)
end
-- Three Dribble activations per charge cycle. The configured recharge period is
-- cooldown is a published base value; local remaining-charge counts are estimates.
local DribbleCharges = {
    Uses = 0,
    LastUse = 0,
    RefreshAt = 0,
    RechargeTimes = {},
    LastEquipped = "",
    AutoKeyUntil = 0,
    LastManualObservation = 0,
}
-- Dribble uses independent recharge timers: each individual Q use
-- returns an estimated charge after the configured period.
local function RefreshDribbleCharges(now)
    local pending = DribbleCharges.RechargeTimes
    for i = #pending, 1, -1 do
        if now >= pending[i] then table.remove(pending, i) end
    end
    DribbleCharges.Uses = #pending
    local nextRecharge = 0
    for _, at in ipairs(pending) do
        if nextRecharge == 0 or at < nextRecharge then nextRecharge = at end
    end
    DribbleCharges.RefreshAt = nextRecharge
    -- A recharging charge must not prevent activation while other charges are ready.
    State.AbilityTracking.AbilityCooldowns.Dribble = (#pending >= (Config.AutoPopAbilities.Dribble.maxUses or 3)) and nextRecharge or 0
end
local function CanSpendDribble(now)
    RefreshDribbleCharges(now)
    local cfg = Config.AutoPopAbilities.Dribble
    if DribbleCharges.Uses >= (cfg.maxUses or 3) then return false end
    if now - DribbleCharges.LastUse < (cfg.minimumUseGap or 0.30) then return false end
    if now - (State.AbilityTracking.LastAutoPop or 0) < 0.2 then return false end
    return true
end
local function SpendDribble(now, manual)
    RefreshDribbleCharges(now)
    local cfg = Config.AutoPopAbilities.Dribble
    local capacity = cfg.maxUses or 3
    if DribbleCharges.Uses >= capacity then return false end
    table.insert(DribbleCharges.RechargeTimes, now + (cfg.cooldown or 13.5))
    DribbleCharges.LastUse = now
    RefreshDribbleCharges(now)
    if not manual then State.AbilityTracking.LastAutoPop = now end
    print(string.format("Dribble %s: %d/%d used (%d estimated remaining)",
        manual and "manual Q" or "auto Q", DribbleCharges.Uses, capacity,
        capacity - DribbleCharges.Uses))
    return true
end

-- Dragon Spirit: 3 uses, with independent per-dragon recharge timers.
-- The standoff modifier is an adjustable estimate, not a verified game stat.
-- Count <=2 survivors in the current Alive folder as standoff; no per-frame scan.
local DragonSpiritCharges = {
    Uses = 0,
    LastUse = 0,
    RefreshAt = 0,
    RechargeTimes = {},
    AutoKeyUntil = 0,
    LastManualObservation = 0,
    LastModeCheck = -100,
    Standoff = false,
}
local function IsDragonSpiritStandoff(now)
    if now - DragonSpiritCharges.LastModeCheck < 0.20 then
        return DragonSpiritCharges.Standoff
    end
    DragonSpiritCharges.LastModeCheck = now
    local folder = State.CachedAliveFolder
    if not folder then
        folder = workspace:FindFirstChild("Alive")
    end
    local count = 0
    if folder then
        local ok, children = pcall(function() return folder:GetChildren() end)
        if ok and children then
            for _, model in ipairs(children) do
                local okName, name = pcall(function() return model.Name end)
                -- An Alive character usually has a corresponding Players entry.
                if okName and name and Players:FindFirstChild(name) then
                    count = count + 1
                    if count > 2 then break end
                end
            end
        end
    end
    -- Do not call a missing/empty Alive folder a standoff.
    DragonSpiritCharges.Standoff = (count == 2)
    return DragonSpiritCharges.Standoff
end
local function GetDragonSpiritCooldown(now)
    local cfg = Config.AutoPopAbilities.DragonSpirit
    if IsDragonSpiritStandoff(now) then
        return cfg.standoffCooldown or 15
    end
    return cfg.normalCooldown or cfg.cooldown or 10
end
local function RefreshDragonSpiritCharges(now)
    local pending = DragonSpiritCharges.RechargeTimes
    for i = #pending, 1, -1 do
        if now >= pending[i] then table.remove(pending, i) end
    end
    DragonSpiritCharges.Uses = #pending
    local nearest = 0
    for _, at in ipairs(pending) do
        if nearest == 0 or at < nearest then nearest = at end
    end
    DragonSpiritCharges.RefreshAt = nearest
    -- A nonzero next-recharge timestamp should not block a usable charge.
    State.AbilityTracking.AbilityCooldowns.DragonSpirit = (#pending >= (Config.AutoPopAbilities.DragonSpirit.maxUses or 3)) and nearest or 0
end
local function CanSpendDragonSpirit(now)
    RefreshDragonSpiritCharges(now)
    local cfg = Config.AutoPopAbilities.DragonSpirit
    if DragonSpiritCharges.Uses >= (cfg.maxUses or 3) then return false end
    if now - DragonSpiritCharges.LastUse < (cfg.minimumUseGap or 0.30) then return false end
    if now - (State.AbilityTracking.LastAutoPop or 0) < 0.2 then return false end
    return true
end
local function SpendDragonSpirit(now, manual)
    RefreshDragonSpiritCharges(now)
    local cfg = Config.AutoPopAbilities.DragonSpirit
    local capacity = cfg.maxUses or 3
    if DragonSpiritCharges.Uses >= capacity then return false end
    local cooldown = GetDragonSpiritCooldown(now)
    table.insert(DragonSpiritCharges.RechargeTimes, now + cooldown)
    DragonSpiritCharges.LastUse = now
    RefreshDragonSpiritCharges(now)
    if not manual then State.AbilityTracking.LastAutoPop = now end
    print(string.format("Dragon Spirit %s: %d/%d used (%d est. remaining; %s %.1fs recharge)",
        manual and "manual Q" or "auto Q", DragonSpiritCharges.Uses,
        capacity, capacity - DragonSpiritCharges.Uses,
        DragonSpiritCharges.Standoff and "standoff" or "round", cooldown))
    return true
end

-- Q availability is shared by the ordinary parry gate, Auto Spam, and the
-- replacement handler. Once the ability is cooling down, parrying takes over.
IsAutoAbilityReady = function(name, now)
    if name == "Dribble" then
        return CanSpendDribble(now)
    elseif name == "DragonSpirit" then
        return CanSpendDragonSpirit(now)
    end
    local cooldownEnd = State.AbilityTracking.AbilityCooldowns[name] or 0
    return now >= cooldownEnd and now - (State.AbilityTracking.LastAutoPop or 0) >= 0.2
end

-- A physical Q press is counted even when Auto Parry (Z) or Auto Abilities (B)
-- are OFF. Ignore Q synthesized by this script to prevent double counting.
local function OnManualChargeQ(now)
    local player = State.LocalPlayer
    if not player then return end
    local ability = player:GetAttribute("EquippedAbility")
    local char = player.Character
    if not ability and char then ability = char:GetAttribute("EquippedAbility") end
    if not ability then ability = State.AbilityTracking.CurrentAbility end
    local name = ResolveAutoAbility(ability)
    if name == "Dribble" then
        if now <= DribbleCharges.AutoKeyUntil then return end
        if now - DribbleCharges.LastManualObservation < 0.20 then return end
        DribbleCharges.LastManualObservation = now
        -- This observes an input; it cannot confirm server-side charge usage.
        SpendDribble(now, true)
    elseif name == "DragonSpirit" then
        if now <= DragonSpiritCharges.AutoKeyUntil then return end
        if now - DragonSpiritCharges.LastManualObservation < 0.20 then return end
        DragonSpiritCharges.LastManualObservation = now
        SpendDragonSpirit(now, true)
    end
end
local function CanUseAbility(abilityName)
    local currentTime = tick()
    local cooldownEnd = _G.AutoParryState.AbilityTracking.AbilityCooldowns[abilityName] or 0
    if currentTime < cooldownEnd then
        return false, string.format("%.1fs", cooldownEnd - currentTime)
    end
    if currentTime - _G.AutoParryState.AbilityTracking.LastAutoPop < 0.2 then
        return false, "global CD"
    end
    return true, "ready"
end
local function UseAbility(abilityName, cooldownDuration)
    local currentTime = tick()
    if abilityName == "Dribble" then
        if not CanSpendDribble(currentTime) then return false end
        -- Mark synthesized Q before dispatch so the physical-key tracker
        -- will not count our own automated activation again.
        DribbleCharges.AutoKeyUntil = currentTime + 0.18
        PressQKey()
        return SpendDribble(currentTime, false)
    end
    if abilityName == "DragonSpirit" then
        if not CanSpendDragonSpirit(currentTime) then return false end
        DragonSpiritCharges.AutoKeyUntil = currentTime + 0.18
        PressQKey()
        return SpendDragonSpirit(currentTime, false)
    end
    local canUse, reason = CanUseAbility(abilityName)
    if not canUse then return false end
    PressQKey()
    -- Single source of truth: each ability uses its own configured cooldown.
    -- Dribble and Dragon Spirit are handled above using independent charge timers.
    local abilityConfig = Config.AutoPopAbilities[abilityName]
    local actualCooldown = (abilityConfig and abilityConfig.cooldown) or cooldownDuration or 15
    _G.AutoParryState.AbilityTracking.AbilityCooldowns[abilityName] = currentTime + actualCooldown
    _G.AutoParryState.AbilityTracking.LastAutoPop = currentTime
    print(string.format("⚡ AUTO-POPPED: %s (CD: %.1fs)", abilityName, actualCooldown))
    if abilityName == "DeathSlash" and Config.AutoPopAbilities.DeathSlash.qteEnabled then
        print(string.format("💀 Death Slash QTE scheduled (waiting %.2fs)", Config.AutoPopAbilities.DeathSlash.qteDelay))
        task.spawn(function()
            local waitTime = Config.AutoPopAbilities.DeathSlash.qteDelay
            task.wait(waitTime)
            if not State.ThreadRunning then return end
            print(string.format("💀 Death Slash QTE firing now! (after %.2fs)", waitTime))
            for i = 1, Config.AutoPopAbilities.DeathSlash.qtePressCount do
                if not State.ThreadRunning then return end
                print(string.format("💀 QTE Click %d/%d", i, Config.AutoPopAbilities.DeathSlash.qtePressCount))
                mouse1click()
                if i < Config.AutoPopAbilities.DeathSlash.qtePressCount then
                    task.wait(0.05)
                end
            end
            print("💀 Death Slash QTE completed")
        end)
    end
    if abilityName == "SlashOfFury" then
        print("⚔️ Slash of Fury activated - 38 clicks (0.3s delay, then 0.10s x23, then 0.05s x15)")
        _G.AutoParryState.AbilityTracking.SoFActive = true
        _G.AutoParryState.AbilityTracking.SoFStartTime = currentTime
        _G.AutoParryState.AbilityTracking.SoFPreparedForReturn = false
        task.spawn(function()
            task.wait(0.3)
            if not State.ThreadRunning then return end
            for i = 1, Config.AutoPopAbilities.SlashOfFury.clickCount do
                if not State.ThreadRunning then return end
                mouse1click()
                if i < Config.AutoPopAbilities.SlashOfFury.clickCount then
                    local delay = i <= 23 and 0.100 or 0.050
                    task.wait(delay)
                end
            end
            local duration = tick() - _G.AutoParryState.AbilityTracking.SoFStartTime
            print(string.format("⚔️ Slash of Fury done! (%.1fs, 38 clicks complete)", duration))
            _G.AutoParryState.AbilityTracking.SoFActive = false
            if Config.AutoPopAbilities.SlashOfFury.prepareForReturn then
                _G.AutoParryState.AbilityTracking.SoFPreparedForReturn = true
                print("⚡ SoF: INSTANT PARRY MODE ACTIVE!")
                task.spawn(function()
                    task.wait(5.0)
                    if not State.ThreadRunning then return end
                    if _G.AutoParryState.AbilityTracking.SoFPreparedForReturn then
                        _G.AutoParryState.AbilityTracking.SoFPreparedForReturn = false
                        print("⚡ SoF: Return window expired")
                    end
                end)
            end
        end)
    end
    pcall(function()
        send_notification("⚡ " .. abilityName)
    end)
    return true
end
RunService.PreLocal:Connect(function()
    if not State.ThreadRunning then return end
    pcall(function()
        if _G.AutoParryState.LocalPlayer then
            _G.AutoParryState.CachedCharacter = _G.AutoParryState.LocalPlayer.Character
            _G.AutoParryState.CachedHRP = _G.AutoParryState.CachedCharacter and _G.AutoParryState.CachedCharacter:FindFirstChild("HumanoidRootPart") or nil
        end
        _G.AutoParryState.CachedBallsFolder = workspace:FindFirstChild("Balls")
        _G.AutoParryState.CachedAliveFolder = workspace:FindFirstChild("Alive")
        if _G.AutoParryState.CachedAliveFolder then
            _G.AutoParryState.CachedPlayerModel = _G.AutoParryState.CachedAliveFolder:FindFirstChild(_G.AutoParryState.LocalPlayer.Name)
        end
    end)
end)
-- Ultra-low-overhead TB: handle an already-confirmed Highlight event directly.
-- The click is dispatched before book-keeping, lookups, or debug output.
local TBTargetModel = nil
local TBHighlightAddedConnection = nil
local TBHighlightRemovedConnection = nil
local TBHighlightEnabledConnection = nil
local TBModelAttributeConnections = {}
local TBObservedHighlight = nil
local TBAliveFolder = nil
local TBAliveAddedConnection = nil
local TBWorkspaceAddedConnection = nil

-- Explicit target attributes are used only when they identify THIS player.
-- Some Blade Ball versions provide no such attributes: Highlight remains the fallback.
local TBTargetAttributeNames = {"target", "Target", "TargetPlayer", "targetPlayer", "TargetName", "targetName"}
local TBMotion = {Ball = nil, WasAway = false, AwayAt = 0, LastClosing = 0, LastSpeed = 0,
                  LastVelocity = nil, LastTarget = false, ReturnObserved = false, ReturnAt = 0}
local TBBallAttributeConnections = {}
local TBObservedBall = nil

local function IsExplicitTBTarget(ball)
    if not ball then return false end
    local myName = State.LocalPlayer.Name
    for _, name in ipairs(TBTargetAttributeNames) do
        local value = ball:GetAttribute(name)
        if value == myName or (typeof(value) == "Instance" and value == State.LocalPlayer) then
            return true
        end
    end
    return false
end

-- Some V-Severe clients expose Highlight but not its Enabled property.
-- In those clients, presence is the same targeting signal used by original auto-parry.
local function IsTBHighlightActive(highlight)
    if not highlight then return false end
    local ok, enabled = pcall(function() return highlight.Enabled end)
    return not ok or enabled ~= false
end

local function HasTBTargetSignal(ball)
    local highlight = TBObservedHighlight
    if TBTargetModel and highlight and highlight.Parent == TBTargetModel and IsTBHighlightActive(highlight) then
        return true, "HIGHLIGHT"
    end
    -- A failed event registration must not prevent instant TB; use the reliable
    -- original FindFirstChild signal even when listeners can't attach.
    local model = TBTargetModel or State.CachedPlayerModel
    if not model then
        local alive = State.CachedAliveFolder or workspace:FindFirstChild("Alive")
        model = alive and alive:FindFirstChild(State.LocalPlayer.Name)
    end
    if model then
        local live = model:FindFirstChild("Highlight")
        if IsTBHighlightActive(live) then return true, "HIGHLIGHT FALLBACK" end
        local ok, targeted = pcall(function()
            return model:GetAttribute("IsTargeted") == true or model:GetAttribute("Targeted") == true
        end)
        if ok and targeted then return true, "MODEL ATTRIBUTE" end
    end
    local ok, explicit = pcall(IsExplicitTBTarget, ball)
    if ok and explicit then return true, "BALL ATTRIBUTE" end
    return false, "NO TARGET"
end

local function RecordTBClick(now, ball, source, detectionTime)
    TBSettings.TargetLatched = true
    TBSettings.LastClickTime = now
    TBSettings.LastSignal = source
    TBSettings.LastResult = "CLICK " .. source
    TBSettings.LastReactionMs = math.max(0, (now - (detectionTime or now)) * 1000)
    State.LastParryTime = now
    State.Clicked = true
    State.WasTargeted = true
    State.TargetedSince = now
    State.BallData.isTargeted = true
    AutoParryClickGate.LastClick = now
    AutoParryClickGate.Ball = ball
    AutoParryClickGate.Locked = true
    AutoParryClickGate.SawDeparture = false
    AutoParryClickGate.AwaySince = nil
end

-- Instant-only TB. Dispatch on the first confirmed target signal, without
-- waiting for velocity, ETA, a follow-up frame, or predictive state.
local function TryTBImmediateParry(confirmedHighlight, source)
    if not State.ThreadRunning or not TBSettings.Enabled then return false end
    if TBSettings.TargetLatched then return false end
    local now = tick()
    if not confirmedHighlight then
        local targeted = HasTBTargetSignal(GetCurrentBall())
        if not targeted then return false end
    end
    -- Prevent two handlers firing an input for the *same* targeting event.
    -- A recent normal parry also counts, to avoid immediately consuming another.
    if now - (AutoParryClickGate.LastClick or 0) < 0.035 then
        TBSettings.LastResult = "RECENT CLICK"
        return false
    end
    TBSettings.TargetLatched = true
    mouse1click()
    RecordTBClick(tick(), GetCurrentBall(), source or "TARGET", now)
    return true
end

-- Some V-Severe workspace objects do not expose standard Roblox child events.
-- Keep event-based detection where available and poll as a safe fallback.
local function TryConnectTBEvent(instance, eventName, callback)
    if not instance then return nil end
    local ok, connection = pcall(function()
        local signal = instance[eventName]
        if signal then return signal:Connect(callback) end
    end)
    return (ok and connection) or nil
end

local function TryConnectTBAttribute(instance, attributeName, callback)
    if not instance then return nil end
    local ok, connection = pcall(function()
        return instance:GetAttributeChangedSignal(attributeName):Connect(callback)
    end)
    return (ok and connection) or nil
end

local function BindTBBallAttributes(ball)
    if TBObservedBall == ball then return end
    for _, connection in ipairs(TBBallAttributeConnections) do connection:Disconnect() end
    TBBallAttributeConnections = {}
    TBObservedBall = ball
    if not ball then return end
    for _, name in ipairs(TBTargetAttributeNames) do
        local connection = TryConnectTBAttribute(ball, name, function()
            if not State.ThreadRunning or not TBSettings.Enabled then return end
            if IsExplicitTBTarget(ball) then
                TBSettings.SensorConfirmedUntil = tick() + 0.08
                TryTBImmediateParry(true, "BALL ATTRIBUTE")
            end
        end)
        if connection then TBBallAttributeConnections[#TBBallAttributeConnections+1] = connection end
    end
end

RunService.PreLocal:Connect(function()
    if not State.ThreadRunning then return end
    pcall(function()
        BindTBBallAttributes(GetCurrentBall())
        -- Instant-only TB: no prediction or ball-motion processing
    end)
end)

local function WatchTBHighlight(highlight)
    if TBHighlightEnabledConnection then TBHighlightEnabledConnection:Disconnect() end
    TBHighlightEnabledConnection = nil
    TBObservedHighlight = highlight
    if not highlight then return end
    TBHighlightEnabledConnection = (function()
        local ok, connection = pcall(function()
            return highlight:GetPropertyChangedSignal('Enabled'):Connect(function()
        if not State.ThreadRunning or TBObservedHighlight ~= highlight then return end
        if IsTBHighlightActive(highlight) then
            TryTBImmediateParry(true, "HIGHLIGHT ENABLED")
        else
            TBSettings.TargetLatched = false
        end
            end)
        end)
        return (ok and connection) or nil
    end)()
    if IsTBHighlightActive(highlight) then TryTBImmediateParry(true, "HIGHLIGHT EXISTING") end
end

local function BindTBTargetModel(model)
    if TBTargetModel == model then return end
    if TBHighlightAddedConnection then TBHighlightAddedConnection:Disconnect() end
    if TBHighlightRemovedConnection then TBHighlightRemovedConnection:Disconnect() end
    if TBHighlightEnabledConnection then TBHighlightEnabledConnection:Disconnect() end
    for _, connection in ipairs(TBModelAttributeConnections) do connection:Disconnect() end
    TBModelAttributeConnections = {}
    TBHighlightAddedConnection = nil
    TBHighlightRemovedConnection = nil
    TBHighlightEnabledConnection = nil
    TBObservedHighlight = nil
    TBTargetModel = model
    TBSettings.TargetLatched = false
    if not model then return end
    for _, attributeName in ipairs({"IsTargeted", "Targeted"}) do
        local connection = TryConnectTBAttribute(model, attributeName, function()
            if not State.ThreadRunning or not TBSettings.Enabled then return end
            if model:GetAttribute(attributeName) == true then
                TryTBImmediateParry(true, "MODEL ATTRIBUTE")
            else
                local targeted = HasTBTargetSignal(GetCurrentBall())
                if not targeted then TBSettings.TargetLatched = false end
            end
        end)
        if connection then TBModelAttributeConnections[#TBModelAttributeConnections+1] = connection end
    end
    TBHighlightAddedConnection = TryConnectTBEvent(model, 'ChildAdded', function(child)
        if child.Name == 'Highlight' then
            -- The first input is dispatched directly from ChildAdded.
            if IsTBHighlightActive(child) then TryTBImmediateParry(true, "HIGHLIGHT ADDED") end
            WatchTBHighlight(child)
        end
    end)
    TBHighlightRemovedConnection = TryConnectTBEvent(model, 'ChildRemoved', function(child)
        if child == TBObservedHighlight or child.Name == 'Highlight' then
            WatchTBHighlight(nil)
            TBSettings.TargetLatched = false
        end
    end)
    WatchTBHighlight(model:FindFirstChild('Highlight'))
end

local function BindTBAliveFolder(folder)
    if TBAliveFolder == folder then return end
    if TBAliveAddedConnection then TBAliveAddedConnection:Disconnect() end
    TBAliveAddedConnection = nil
    TBAliveFolder = folder
    if not folder then BindTBTargetModel(nil) return end
    TBAliveAddedConnection = TryConnectTBEvent(folder, 'ChildAdded', function(model)
        if model.Name == State.LocalPlayer.Name then BindTBTargetModel(model) end
    end)
    BindTBTargetModel(folder:FindFirstChild(State.LocalPlayer.Name))
end

-- Bind immediately; don't wait until the next PreLocal callback to attach listeners.
BindTBAliveFolder(workspace:FindFirstChild('Alive'))
TBWorkspaceAddedConnection = TryConnectTBEvent(workspace, 'ChildAdded', function(child)
    if child.Name == 'Alive' then BindTBAliveFolder(child) end
end)

RunService.PreLocal:Connect(function()
    if not State.ThreadRunning then return end
    pcall(function()
        local aliveFolder = workspace:FindFirstChild('Alive')
        BindTBAliveFolder(aliveFolder)
        -- Poll for player model/Highlight changes if child events aren't exposed.
        -- This also handles stale cached models when a round replaces Alive.
        local liveModel = aliveFolder and aliveFolder:FindFirstChild(State.LocalPlayer.Name) or nil
        if liveModel ~= TBTargetModel then BindTBTargetModel(liveModel) end
        if TBTargetModel then
            local liveHighlight = TBTargetModel:FindFirstChild('Highlight')
            if liveHighlight ~= TBObservedHighlight then WatchTBHighlight(liveHighlight) end
        end
        local isTargeted = TBSettings.Enabled and HasTBTargetSignal(GetCurrentBall()) or IsTargeted()
        if isTargeted and not State.WasTargeted then
            State.TargetedSince = tick()
            State.RandomParryWindow = ChooseParryWindow()
            State.RandomDistanceLead = ChooseDistanceLead()
        elseif not isTargeted then
            State.RandomParryWindow = nil
            State.RandomDistanceLead = nil
        end
        if TBSettings.Enabled then
            if not isTargeted then
                TBSettings.TargetLatched = false
            else
                -- Backup in case the Highlight existed before it could be observed.
                TryTBImmediateParry()
            end
        end
        State.WasTargeted = isTargeted
        State.BallData.isTargeted = isTargeted
        if not isTargeted then State.Clicked = false end
        if isTargeted and not TBSettings.Enabled and State.AbilityTracking.BallFrozen then
            if State.Clicked then
                State.Clicked = false
                if Config.FreezeDebugMode then print('Freeze: reset clicked') end
            end
        end
    end)
end)
local LastAutoclickerState = false
local LastNotificationTime = 0
RunService.PreLocal:Connect(function()
    if not State.ThreadRunning or AutoclickerSettings.Mode ~= "hold" then return end
    pcall(function()
        local pressedKeys = getpressedkeys()
        local autoclickerKeyHeld = false
        for _, key in ipairs(pressedKeys) do
            local keyStr = tostring(key):upper()
            if keyStr == Keybinds.ToggleAutoclicker:upper() then
                autoclickerKeyHeld = true
                break
            end
        end
        local stateChanged = autoclickerKeyHeld ~= LastAutoclickerState
        _G.AutoParryState.AutoclickerMode = autoclickerKeyHeld
        if stateChanged then
            local currentTime = tick()
            if currentTime - LastNotificationTime > 0.5 then
                LastNotificationTime = currentTime
                pcall(function()
                    send_notification("🔥 Autoclicker " .. (autoclickerKeyHeld and "HELD" or "RELEASED"))
                end)
            end
            LastAutoclickerState = autoclickerKeyHeld
        end
    end)
end)
-- Dedicated, resilient TB keybind detector: V is independent of Z and of
-- every parry handler. A failure during an immediate click cannot break V toggling.
local TBKeyState = { WasDown = false, LastToggle = -100, LastPoll = 0 }
local function IsVKeyDown(keys)
    if type(keys) ~= "table" then return false end
    for _, key in ipairs(keys) do
        local value = tostring(key):upper()
        if value == "V" or value == "ENUM.KEYCODE.V" or value == "KEYCODE.V"
           or value == "0X56" or value == "86" then
            return true
        end
    end
    return false
end

local function ToggleTBFromKey()
    TBSettings.Enabled = not TBSettings.Enabled
    TBSettings.TargetLatched = false
    TBKeyState.LastToggle = tick()
    print("Instant TB: " .. (TBSettings.Enabled and "ON" or "OFF") .. " | V toggle")
    pcall(function()
        send_notification("🎯 TB " .. (TBSettings.Enabled and "ON" or "OFF"))
    end)
    if TBSettings.Enabled then
        State.WasTargeted = false
        -- Click attempts are isolated: even an error in TB detection must never
        -- break the ability to press V again to turn TB off.
        pcall(TryTBImmediateParry)
    end
end

local function PollTBVKey()
    if not State.ThreadRunning then return end
    local ok, keys = pcall(getpressedkeys)
    if not ok or type(keys) ~= "table" then return end
    local down = IsVKeyDown(keys)
    local now = tick()
    if down and not TBKeyState.WasDown and now - TBKeyState.LastToggle >= 0.12 then
        ToggleTBFromKey()
    end
    TBKeyState.WasDown = down
end

-- Run during render updates for low-latency press detection.
RunService.PreLocal:Connect(PollTBVKey)
-- A short polling fallback covers missed/slow render updates.
task.spawn(function()
    while State.ThreadRunning do
        task.wait(0.008)
        pcall(PollTBVKey)
    end
end)

local cachedTime = 0
task.spawn(function()
    local previousKeys = {}
    while State.ThreadRunning do
        task.wait(0.02)
        local currentTime = tick()
        local ok, pressedKeys = pcall(getpressedkeys)
        if not ok or type(pressedKeys) ~= "table" then
            -- Do not kill the entire keybind loop if V-Severe briefly fails to read input.
            task.wait(0.01)
        else
        local held = {}
        for _, key in ipairs(pressedKeys) do
            local keyStr = tostring(key):upper()
            held[keyStr] = true
        end
        for keyStr in pairs(held) do
            if not previousKeys[keyStr] then
                if keyStr == "Q" then
                    if OnManualChargeQ then pcall(OnManualChargeQ, currentTime) end
                elseif keyStr == "H" then
                    LiveTune.Selected = LiveTune.Selected % #TuneFields + 1
                    print("Adjusting " .. TuneNames[LiveTune.Selected])
                elseif keyStr == "J" then
                    ChangeTune(-1)
                elseif keyStr == "K" then
                    ChangeTune(1)
                elseif keyStr == Keybinds.ToggleAutoParry:upper() then
                    Config.AutoParryEnabled = not Config.AutoParryEnabled
                    cachedTime = currentTime
                    pcall(function()
                        send_notification("🎯 Auto Parry " .. (Config.AutoParryEnabled and "ON" or "OFF"))
                    end)
                elseif keyStr == Keybinds.ToggleAutoAbilities:upper() then
                    Config.AutoUseAbilitiesInsteadOfParry = not Config.AutoUseAbilitiesInsteadOfParry
                    pcall(function()
                        send_notification("⚡ Auto Abilities " .. (Config.AutoUseAbilitiesInsteadOfParry and "ON" or "OFF"))
                    end)
                    print("Auto Abilities: " .. (Config.AutoUseAbilitiesInsteadOfParry and "ON" or "OFF"))
                elseif keyStr == Keybinds.ToggleAutoSpam:upper() then
                    AutoSpamSettings.Enabled = not AutoSpamSettings.Enabled
                    if not AutoSpamSettings.Enabled then
                        AutoSpamSettings.Active = false
                        State.Clicked = false
                    end
                    print("Auto Spam: " .. (AutoSpamSettings.Enabled and "ON" or "OFF"))
                    pcall(function()
                        send_notification("Auto Spam " .. (AutoSpamSettings.Enabled and "ON" or "OFF"))
                    end)
                elseif keyStr == Keybinds.ToggleAutoclicker:upper() and AutoclickerSettings.Mode == "toggle" then
                    _G.AutoParryState.AutoclickerMode = not _G.AutoParryState.AutoclickerMode
                    cachedTime = currentTime
                    pcall(function()
                        send_notification("🔥 Autoclicker " .. (_G.AutoParryState.AutoclickerMode and "ON" or "OFF"))
                    end)
                end
            end
        end
        previousKeys = held
        end
    end
end)
-- Burst multiple click attempts on every PreLocal update when autoclicker is enabled.
RunService.PreLocal:Connect(function()
    if not State.ThreadRunning or not State.AutoclickerMode then return end
    if TBSettings.Enabled and tick() - (TBSettings.LastClickTime or 0) < 0.075 then return end
    for _ = 1, math.clamp(AutoclickerSettings.ClicksPerUpdate, 1, 8) do
        mouse1click()
    end
end)
RunService.PreLocal:Connect(function()
    if not State.ThreadRunning or not Config.MartyrdomDetectionEnabled then return end
    if tick() - ( _G.AutoParryState.LastMartyrdomScan or 0) < 0.20 then return end
    _G.AutoParryState.LastMartyrdomScan = tick()
    pcall(function()
        local myPos = GetPlayerPosition()
        if not myPos then return end
        local tracking = _G.AutoParryState.AbilityTracking
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= _G.AutoParryState.LocalPlayer and player.Character then
                local playerName = player.Name
                local health = GetPlayerHealth(player)
                local distance = GetDistanceToPlayer(player.Character)
                local hasMartyrdom = HasMartyrdomAbility(player)
                tracking.LowHealthPlayers[playerName] = {
                    health = health,
                    distance = distance,
                    hasMartyrdom = hasMartyrdom,
                    time = tick()
                }
                local isDead = health <= 0
                local wasAlive = tracking.LastPlayerStates[playerName]
                if isDead and wasAlive and hasMartyrdom and distance <= Config.MartyrdomSafeDistance * 2 then
                    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        TrackMartyrdomExplosion(playerName, hrp.Position, tick())
                    end
                end
                tracking.LastPlayerStates[playerName] = not isDead
            end
        end
        local currentTime = tick()
        for playerName, data in pairs(tracking.LowHealthPlayers) do
            if currentTime - data.time > 5 then
                tracking.LowHealthPlayers[playerName] = nil
            end
        end
    end)
end)
local function IsActualParryWindow(ball, playerPos, now)
    if not ball or not playerPos or not IsTargeted() then return false end
    local ok, allowed = pcall(function()
        local delta = playerPos - ball.Position
        local dist = VectorMagnitude(delta)
        local vel = _G.GetBallVelocity(ball)
        local speed = VectorMagnitude(vel)
        if dist <= 0.01 then return true end
        if speed < 3 then return false end
        local closing = (delta.X * vel.X + delta.Y * vel.Y + delta.Z * vel.Z) / dist
        local ping = State.SmoothedPingSeconds or 0
        local window = State.RandomParryWindow or LiveTune.MinTime
        if closing > 3 then
            local eta = math.max(0, dist - (Config.ParryBufferDistance + (State.RandomDistanceLead or 0))) / closing
            if eta <= window then return true end
        end
        local emergencyDistance = math.clamp(12 + speed * 0.035 + ping * 35, 12, 32)
        return dist <= emergencyDistance and closing > -speed * 0.15
    end)
    return ok and allowed or false
end
-- Fast-return defense: independent of normal random timing and ability delay.
-- A single click is sent only for a confirmed, approaching, high-speed threat.
local HighSpeedDefense = {
    Enabled = true,
    MinSpeed = 475,
    MinClosingFraction = 0.32,
    BaseLeadSeconds = 0.145,
    SpeedLeadPerStud = 0.00012,
    MaxLeadSeconds = 0.295,
    AbilityBonusSeconds = 0.030,
    MinimumGap = 0.095,
    LastAttempt = 0,
}


-- Q instead of a normal parry for all supported equipped abilities. This is
-- invoked before high-speed and freeze/telekinesis defensive mouse-click paths.
local function TryAutoAbilityInsteadOfParry(ball, playerPos, now)
    local name = GetAutoAbilityName()
    if not name then return false end
    if name == "Dribble" then
        -- Dribble Q is handled earlier. When its 3 charges are unavailable,
        -- normal auto-parry must take over.
        return IsAutoAbilityReady(name, now)
    end
    if not IsAutoAbilityReady(name, now) then return false end
    if not ball or not playerPos or not IsTargetedDirect() then return true end
    if State.Clicked then return true end
    if not IsActualParryWindow(ball, playerPos, now) then return true end
    local cfg = Config.AutoPopAbilities[name]
    if cfg and cfg.useOnParry ~= false then
        if UseAbility(name, cfg.cooldown or 15) then
            -- Exactly one Q per incoming pass. Future passes use normal parry
            -- while Q is in cooldown or all 3 charges have been exhausted.
            State.Clicked = true
            print("AUTO ABILITY Q (instead of parry): " .. name)
            return true
        end
    end
    -- When Q is not ready, don't prevent the normal parry handler running.
    return not (cfg and cfg.useOnParry ~= false)
end

local function TryHighSpeedDefense(ball, playerPos, now)
    if not HighSpeedDefense.Enabled or State.Clicked then return false end
    if now - HighSpeedDefense.LastAttempt < HighSpeedDefense.MinimumGap then return false end
    if not ball or not playerPos then return false end
    -- Check the live target, rather than waiting for the 30-ms cached highlight.
    if not IsTargetedDirect() then return false end

    local success, shouldClick, speed, distance, eta = pcall(function()
        local delta = playerPos - ball.Position
        local dist = VectorMagnitude(delta)
        local velocity = _G.GetBallVelocity(ball)
        local ballSpeed = VectorMagnitude(velocity)
        if ballSpeed < HighSpeedDefense.MinSpeed or dist < 0.01 then
            return false, ballSpeed, dist, 999
        end
        local closing = (delta.X * velocity.X + delta.Y * velocity.Y + delta.Z * velocity.Z) / dist
        if closing < math.max(150, ballSpeed * HighSpeedDefense.MinClosingFraction) then
            return false, ballSpeed, dist, 999
        end
        local timeToImpact = math.max(0, dist - Config.ParryBufferDistance) / closing
        local pingLead = math.min(0.035, (State.SmoothedPingSeconds or 0) * 0.25)
        local lead = math.clamp(
            HighSpeedDefense.BaseLeadSeconds + closing * HighSpeedDefense.SpeedLeadPerStud + pingLead,
            0.165, HighSpeedDefense.MaxLeadSeconds
        )
        local ability = State.AbilityTracking
        if ability.AeroVFXDetected or ability.TelekinesisActive or ability.SoFPreparedForReturn or HasSingularityCape() then
            lead = math.min(0.325, lead + HighSpeedDefense.AbilityBonusSeconds)
        end
        return timeToImpact <= lead, ballSpeed, dist, timeToImpact
    end)
    if not success or not shouldClick then return false end
    -- Do not send a burst. Other loops respect State.Clicked.
    if not SafeAutoParryClick() then return false end
    State.Clicked = true
    State.LastParryTime = now
    HighSpeedDefense.LastAttempt = now
    State.LastHighSpeedDefense = {speed = speed, distance = distance, eta = eta, time = now}
    return true
end

-- Dribble bounce tracking: the ball can return without changing target Highlight.
-- Keep the original-approach safety parry, but identify the actual Dribble
-- return using velocity reversal and distance movement, not target resets.
local DribbleReturn = {
    Pending = false,
    Ball = nil,
    UsedAt = 0,
    LastDistance = nil,
    LastClosing = nil,
    SawDeparture = false,
    DepartDistance = nil,
    OutwardPeak = nil,
    ReturnSamples = 0,
    SafetyClicked = false,
    MaxWait = 3.0,
    LastFollowupTime = 0,
}

local function ClearDribbleReturn()
    DribbleReturn.Pending = false
    DribbleReturn.Ball = nil
    DribbleReturn.UsedAt = 0
    DribbleReturn.LastDistance = nil
    DribbleReturn.LastClosing = nil
    DribbleReturn.SawDeparture = false
    DribbleReturn.DepartDistance = nil
    DribbleReturn.OutwardPeak = nil
    DribbleReturn.ReturnSamples = 0
    DribbleReturn.SafetyClicked = false
end

local function ArmDribbleReturn(ball, playerPos, now)
    DribbleReturn.Pending = true
    DribbleReturn.Ball = ball
    DribbleReturn.UsedAt = now
    DribbleReturn.LastDistance = ball and playerPos and VectorMagnitude(ball.Position - playerPos) or nil
    DribbleReturn.LastClosing = nil
    DribbleReturn.SawDeparture = false
    DribbleReturn.DepartDistance = nil
    DribbleReturn.OutwardPeak = nil
    DribbleReturn.ReturnSamples = 0
    DribbleReturn.SafetyClicked = false
end

-- A Dribble Q is a fake, not an automatic parry. Don't spend the parry
-- during the long original-approach window: reserve it for the bounce.
-- If the Q fails, only attempt a defensive click near actual impact.
-- Dribble bounce auto-parry listener removed: this mode uses Q only.

local function GetNearestOpponentDistance(myPos, now)
    if now - AutoSpamSettings.LastOpponentCheck < 0.06 then
        return AutoSpamSettings.NearestOpponentDistance
    end
    AutoSpamSettings.LastOpponentCheck = now
    local nearest = math.huge
    local folder = State.CachedAliveFolder
    if not folder or not myPos then
        AutoSpamSettings.NearestOpponentDistance = nearest
        return nearest
    end
    local ok, characters = pcall(function() return folder:GetChildren() end)
    if ok and characters then
        for _, character in ipairs(characters) do
            if character.Name ~= State.LocalPlayer.Name then
                local root = character:FindFirstChild("HumanoidRootPart")
                if root then
                    local distance = VectorMagnitude(root.Position - myPos)
                    if distance < nearest then nearest = distance end
                end
            end
        end
    end
    AutoSpamSettings.NearestOpponentDistance = nearest
    return nearest
end

-- Predictive clash controller. Armed != clicking; only a confirmed incoming
-- approach enters the click window. Keep regular parry and Dribble isolated.
AutoSpamSettings.Enabled = false
AutoSpamSettings.Active = false
AutoSpamSettings.ClashDistance = 42
AutoSpamSettings.OpponentDistance = 95
AutoSpamSettings.MinActivationDistance = 45
AutoSpamSettings.MaxActivationDistance = 155
AutoSpamSettings.ExitGraceTime = 0.48
AutoSpamSettings.TargetGraceTime = 0.13
AutoSpamSettings.MinArmedTime = 0.28
AutoSpamSettings.ClickingNow = false
AutoSpamSettings.SuppressNormalParry = false
AutoSpamSettings.HoldingThroughJitter = false
AutoSpamSettings.LastTargetTime = 0
AutoSpamSettings.LastThreatTime = 0
AutoSpamSettings.ActiveSince = 0
AutoSpamSettings.ReleaseStart = 0
AutoSpamSettings.LatchedActivationRange = 45
AutoSpamSettings.LastComputedInterval = 0.025
AutoSpamSettings.LiveClickETA = 0.20
AutoSpamSettings.LiveETA = 999
AutoSpamSettings.LiveDistance = 999
AutoSpamSettings.LiveSpeed = 0
AutoSpamSettings.LiveClosingSpeed = 0
AutoSpamSettings.LiveActivationDistance = 45
AutoSpamSettings.NearestOpponentDistance = 999
AutoSpamSettings.DebugReason = "READY"
AutoSpamSettings.DebugTarget = false
AutoSpamSettings.DebugReturn = "NONE"
AutoSpamSettings.DebugLocked = false
AutoSpamSettings.LastBallForMotion = nil
AutoSpamSettings.LastDistanceForMotion = nil
AutoSpamSettings.LastMotionTime = 0
AutoSpamSettings.ReturnPhase = "UNKNOWN"
AutoSpamSettings.AwaySamples = 0
AutoSpamSettings.TowardSamples = 0
AutoSpamSettings.LastApproachTime = 0
AutoSpamSettings.BurstOwnsGate = false
AutoSpamSettings.BurstClicks = 0
AutoSpamSettings.TotalBurstClicks = 0
AutoSpamSettings.ConfirmedIncomingSamples = 0
AutoSpamSettings.ClashMode = "NONE"
AutoSpamSettings.TargetlessEmergencySpeed = 700
AutoSpamSettings.TargetlessEmergencyETA = 0.18
AutoSpamSettings.TargetlessEmergencyDistance = 75
AutoSpamSettings.LongRangeSpeed = 500
AutoSpamSettings.MinBurstETA = 0.015
-- Clash-only burst count. The C autoclicker remains at 3.
AutoSpamSettings.ClashClicksPerUpdate = 6
AutoSpamSettings.LastBurstStopReason = "NONE"
AutoSpamSettings.FastRedirectClickETA = 0.32
-- Keep the old low-speed anti-spam thresholds.
AutoSpamSettings.MinClashBallSpeed = 220
AutoSpamSettings.MinClashClosingSpeed = 165
AutoSpamSettings.KeepClashBallSpeed = 175
AutoSpamSettings.KeepClashClosingSpeed = 120

local function ClearClashSpam(reason)
    local spam = AutoSpamSettings
    spam.Active = false
    spam.ClickingNow = false
    spam.SuppressNormalParry = false
    spam.BurstOwnsGate = false
    spam.BurstClicks = 0
    spam.HoldingThroughJitter = false
    spam.ReleaseStart = 0
    spam.ActiveSince = 0
    spam.DebugReason = reason or "READY"
end

local function HoldClashSpam(now, reason)
    local spam = AutoSpamSettings
    spam.ClickingNow = false
    spam.SuppressNormalParry = false -- never block normal parry when holding
    spam.BurstOwnsGate = false
    spam.BurstClicks = 0
    spam.HoldingThroughJitter = true
    spam.DebugReason = reason or "HOLD"
    if not spam.Active then return end
    if spam.ReleaseStart == 0 then spam.ReleaseStart = now end
    if now - spam.ActiveSince >= spam.MinArmedTime and
       now - spam.ReleaseStart >= spam.ExitGraceTime then
        ClearClashSpam(reason or "READY")
    end
end

RunService.PreLocal:Connect(function()
    if not State.ThreadRunning then return end
    local spam = AutoSpamSettings
    if not spam.Enabled or not Config.AutoParryEnabled or State.AutoclickerMode or
       TBSettings.Enabled or IsAbilityOnlyMode() or DribbleReturn.Pending or
       tick() - DribbleReturn.LastFollowupTime < 0.22 then
        ClearClashSpam(not spam.Enabled and "OFF" or "OTHER MODE")
        return
    end
    local ok, err = pcall(function()
        local now = tick()
        spam.ClickingNow = false
        spam.SuppressNormalParry = false
        local ball = GetCurrentBall()
        local myPos = GetPlayerPosition()
        if not ball or not myPos then
            HoldClashSpam(now,"NO BALL")
            return
        end

        local relative = myPos - ball.Position
        local distance = VectorMagnitude(relative)
        local velocity = _G.GetBallVelocity(ball)
        local speed = VectorMagnitude(velocity)
        local closing = distance > 0.01 and
            (relative.X * velocity.X + relative.Y * velocity.Y + relative.Z * velocity.Z) / distance or 0
        local targeted = IsTargetedDirect()
        if targeted then spam.LastTargetTime = now end
        local lastDistance = spam.LastDistanceForMotion
        local sampleDelta = now - spam.LastMotionTime
        local measuredClosing = nil
        if spam.LastBallForMotion ~= ball or sampleDelta > 0.16 then
            if spam.LastBallForMotion ~= ball then
                spam.LastTargetTime = targeted and now or 0
                spam.BurstOwnsGate = false
                spam.BurstClicks = 0
            end
            -- A new ball or stale measurement invalidates motion tracking.
            -- Tiny deltas at high FPS do NOT invalidate an active clash burst.
            spam.AwaySamples = 0
            spam.TowardSamples = 0
            spam.ReturnPhase = "UNKNOWN"
            spam.ConfirmedIncomingSamples = 0
            spam.BurstOwnsGate = false
        elseif lastDistance and sampleDelta >= 0.001 then
            measuredClosing = (lastDistance - distance) / sampleDelta
        end
        if spam.LastBallForMotion ~= ball or sampleDelta >= 0.001 then
            spam.LastBallForMotion = ball
            spam.LastDistanceForMotion = distance
            spam.LastMotionTime = now
        end
        -- Losing the incoming pass must end burst ownership immediately.
        -- Highlight may lag after a parry; velocity/distance provide the exit signal.
        if closing < -math.max(45, speed * 0.12) or
           (measuredClosing and measuredClosing < -math.max(60, speed * 0.12)) then
            if spam.BurstOwnsGate then spam.LastBurstStopReason = "BALL DEPARTED" end
            spam.BurstOwnsGate = false
            spam.BurstClicks = 0
            spam.ClickingNow = false
            spam.SuppressNormalParry = false
        end
        -- Motion is used to confirm departure / return, not to force a parry.
        if measuredClosing then
            if measuredClosing < -math.max(40, speed * 0.14) and closing < 0 then
                spam.AwaySamples = math.min(spam.AwaySamples + 1, 5)
                spam.TowardSamples = 0
                if spam.AwaySamples >= 2 then spam.ReturnPhase = "AWAY" end
            elseif measuredClosing > math.max(55, speed * 0.16) and closing > 0 then
                spam.TowardSamples = math.min(spam.TowardSamples + 1, 5)
                if spam.ReturnPhase == "AWAY" and spam.TowardSamples >= 1 then
                    spam.ReturnPhase = "RETURN"
                end
                spam.AwaySamples = 0
                spam.LastApproachTime = now
            end
        end
        if measuredClosing and closing > spam.MinClashClosingSpeed and
           measuredClosing > spam.MinClashClosingSpeed * 0.55 and speed >= spam.MinClashBallSpeed then
            spam.ConfirmedIncomingSamples = math.min(6, spam.ConfirmedIncomingSamples + 1)
        else
            spam.ConfirmedIncomingSamples = math.max(0, spam.ConfirmedIncomingSamples - 1)
        end
        -- The shared gate protects NORMAL parry and the first clash click.
        -- After Clash Spam owns that gate, it can intentionally burst until
        -- the ball leaves or the incoming threat disappears.
        UpdateAutoParryClickGate()
        spam.DebugLocked = AutoParryClickGate.Locked
        spam.DebugTarget = targeted
        spam.DebugReturn = spam.ReturnPhase

        local eta = closing > 1 and distance / closing or 999
        spam.LiveDistance = distance
        spam.LiveSpeed = speed
        spam.LiveClosingSpeed = closing
        spam.LiveETA = eta

        local opponentDistance = GetNearestOpponentDistance(myPos, now)
        spam.NearestOpponentDistance = opponentDistance
        local nearOpponent = opponentDistance <= spam.OpponentDistance
        local opponentBonus = math.clamp((65 - opponentDistance) * 0.28, 0, 12)
        local computedRange = math.clamp(
            spam.ClashDistance + math.max(0, closing) * 0.14 + speed * 0.018 + opponentBonus,
            spam.MinActivationDistance, spam.MaxActivationDistance)
        spam.LatchedActivationRange = spam.Active and
            math.max(computedRange, spam.LatchedActivationRange * 0.96) or computedRange
        local range = spam.LatchedActivationRange
        spam.LiveActivationDistance = range
        local cps = math.clamp(25 + math.max(0, closing - 150) * 0.027, 25, 55)
        spam.LastComputedInterval = 1 / cps
        local pingLead = math.min(0.030, (State.SmoothedPingSeconds or 0) * 0.20)
        -- Arm a little earlier on extreme closing speeds, compensating for
        -- frame/update delay without changing the ordinary slow-ball path.
        local clickETA = math.clamp(0.155 + closing * 0.00010 + pingLead, 0.17, 0.285)
        if closing >= 900 then
            clickETA = math.max(clickETA, spam.FastRedirectClickETA)
        end
        -- A confirmed sharp redirect may need an earlier reaction, but never
        -- fires from ball speed alone: targeting + closing still required.
        local ability = State.AbilityTracking
        local abilityRedirect = ability.TelekinesisActive or ability.AeroVFXDetected or
            ability.SoFPreparedForReturn or HasSingularityCape()
        if abilityRedirect and speed >= 475 then
            clickETA = math.min(0.315, clickETA + 0.025)
        end
        spam.LiveClickETA = clickETA

        if ability.SoFActive or ability.BallFrozen or ability.AeroVFXDetected then
            HoldClashSpam(now, "ABILITY HOLD")
            return
        end
        if speed < spam.MinClashBallSpeed and not spam.Active then
            spam.DebugReason = "LOW SPEED"
            return
        end
        if closing < spam.MinClashClosingSpeed and not spam.Active then
            spam.DebugReason = "NOT CLOSING"
            return
        end

        local recentTarget = now - spam.LastTargetTime <= spam.TargetGraceTime
        local confirmedIncoming = spam.ConfirmedIncomingSamples >= 2
        -- If the game's highlight already confirms we're targeted, do not
        -- require an extra frame of position samples to start a fast clash.
        local targetedFastApproach = targeted and speed >= 500 and closing >= 350
        -- At close-range clashes, Roblox sometimes briefly drops Highlight.
        -- Corroborate with two independent position samples instead of
        -- requiring the Highlight to be present on every single update.
        local closeClash = nearOpponent and (confirmedIncoming or targetedFastApproach) and
            speed >= 300 and closing >= 220 and eta <= 0.36 and distance <= 90
        -- Extremely fast shots across the map are valid without an opponent.
        local longRangeThreat = speed >= spam.LongRangeSpeed and closing >= 350 and
            (targeted or recentTarget) and eta <= 0.75
        -- In an extreme redirect, allow a very narrow highlight-free window,
        -- but ONLY when actual position samples confirm the approach.
        local emergencyThreat = speed >= spam.TargetlessEmergencySpeed and
            closing >= 540 and confirmedIncoming and
            distance <= spam.TargetlessEmergencyDistance and
            eta <= spam.TargetlessEmergencyETA
        local validTarget = targeted or (recentTarget and closing >= 230 and speed >= 350)
            or closeClash or emergencyThreat
        local validIncoming = closing >= spam.MinClashClosingSpeed and
            speed >= spam.MinClashBallSpeed and
            (distance <= range or longRangeThreat or closeClash or emergencyThreat)
        local incomingSoon = validTarget and validIncoming and
            eta <= math.max(0.58, clickETA + 0.24)
        if incomingSoon and not spam.Active then
            spam.Active = true
            spam.ActiveSince = now
            spam.ReleaseStart = 0
        end
        spam.ClashMode = emergencyThreat and "EMERGENCY" or
            longRangeThreat and "LONG RANGE" or
            closeClash and "CLOSE CLASH" or "TARGETED"
        if not spam.Active then
            spam.DebugReason = not validTarget and "NOT TARGETED" or
                (not validIncoming and "OUT OF RANGE" or "WAIT APPROACH")
            return
        end

        local sustained = speed >= spam.KeepClashBallSpeed and
            closing >= spam.KeepClashClosingSpeed and
            (distance <= range + 8 or longRangeThreat or closeClash or emergencyThreat)
        if not validTarget or not sustained then
            HoldClashSpam(now, not validTarget and "TARGET LOST" or "BALL AWAY")
            return
        end
        if eta > clickETA then
            spam.ReleaseStart = 0
            spam.HoldingThroughJitter = true
            spam.DebugReason = "WAIT ETA"
            return
        end
        -- Never repeatedly click a departing ball, even during brief
        -- targeting-signal jitter. This avoids unnecessary post-parry bursts.
        if closing <= 0 or (measuredClosing and measuredClosing < -65) then
            HoldClashSpam(now, "BALL AWAY")
            return
        end
        -- Allow verified fast returns to re-arm even when Highlight briefly
        -- lags, provided the previous parry's departure was observed.
        if AutoParryClickGate.Locked and AutoParryClickGate.SawDeparture and
           confirmedIncoming and (closeClash or emergencyThreat) and
           now - AutoParryClickGate.LastClick > 0.075 then
            AutoParryClickGate.Locked = false
            AutoParryClickGate.SawDeparture = false
        end
        if AutoParryClickGate.Locked and not spam.BurstOwnsGate then
            spam.ReleaseStart = 0
            spam.DebugReason = "PARRY LOCK"
            return
        end
        spam.ReleaseStart = 0
        spam.ClickingNow = true
        spam.SuppressNormalParry = true
        spam.HoldingThroughJitter = false
        if not spam.BurstOwnsGate then
            -- First click is owned by the shared input gate. Other automatic
            -- parry systems cannot issue a second simultaneous click.
            if not SafeAutoParryClick() then
                spam.ClickingNow = false
                spam.SuppressNormalParry = false
                spam.DebugReason = "CLICK GUARDED"
                return
            end
            spam.BurstOwnsGate = true
            local firstBurstCount = math.clamp(spam.ClashClicksPerUpdate, 1, 8)
            for _ = 2, firstBurstCount do mouse1click() end
            spam.BurstClicks = firstBurstCount
            spam.TotalBurstClicks = spam.TotalBurstClicks + firstBurstCount
        else
            -- Match the C autoclicker's clicks-per-update burst rate while
            -- this specific incoming clash is still confirmed. Does NOT
            -- bypass the shared gate for the first click or other systems.
            local count = math.clamp(spam.ClashClicksPerUpdate, 1, 8)
            for _ = 1, count do mouse1click() end
            spam.BurstClicks = spam.BurstClicks + count
            spam.TotalBurstClicks = spam.TotalBurstClicks + count
        end
        spam.LastClick = now
        spam.LastThreatTime = now
        spam.DebugReason = "BURST " .. spam.ClashMode
        State.LastParryTime = now
        State.Clicked = true
    end)
    if not ok then
        HoldClashSpam(tick(), "ERROR")
        if tick() - (spam.LastErrorTime or 0) > 3 then
            spam.LastErrorTime = tick()
            print("Clash Auto Spam error: " .. tostring(err))
        end
    end
end)

RunService.PreLocal:Connect(function()
    if not State.ThreadRunning then return end
    pcall(function()
        local Ball = GetCurrentBall()
        local currentTime = tick()
        if not Ball then
            if _G.AutoParryState.BallData.ballExists then
                print("⚠️ Ball disappeared - waiting for respawn")
                _G.AutoParryState.BallData.ballExists = false
            end
            _G.AutoParryState.BallTracking.lastBallSpeed = 0
            _G.AutoParryState.BallTracking.lastBallDistance = 999
            _G.AutoParryState.BallData.lastBallPosition = nil
            _G.AutoParryState.BallData.approachVelocity = 0
            _G.AutoParryState.BallTracking.peakSpeed = 0
            return
        end
        if not _G.AutoParryState.BallData.ballExists then
            print("✅ Ball respawned - resetting ALL state")
            _G.AutoParryState.BallData.ballExists = true
            _G.AutoParryState.BallData.ballRespawnTime = currentTime
            _G.AutoParryState.Clicked = false
            _G.AutoParryState.LastParryTime = 0
            _G.AutoParryState.AbilityTracking.AeroVFXDetected = false
            _G.AutoParryState.AbilityTracking.SoFActive = false
            _G.AutoParryState.AbilityTracking.SoFPreparedForReturn = false
            _G.AutoParryState.AbilityTracking.BallFrozen = false
            _G.AutoParryState.AbilityTracking.FreezeJustExpired = false
            _G.AutoParryState.AbilityTracking.TelekinesisActive = false
        end
        local ballVel = _G.GetBallVelocity(Ball)
        local currentSpeed = VectorMagnitude(ballVel)
        local lastSpeed = _G.AutoParryState.BallTracking.lastBallSpeed
        local speedDifference = currentSpeed - lastSpeed
        if lastSpeed > 200 and currentSpeed < 50 and _G.AutoParryState.Clicked then
            print("⚠️ Sudden speed drop - likely ball respawn, resetting Clicked")
            _G.AutoParryState.Clicked = false
            _G.AutoParryState.LastParryTime = 0
        end
        CheckFreezeAbility()
        CheckTelekinesisAbility()
        CheckAeroSlashVFX()
        local currentTarget, currentAbility = GetCurrentBallTarget()
        local lastTarget = _G.AutoParryState.BallTracking.lastTargetedPlayer
        if currentTarget and currentTarget ~= _G.AutoParryState.LocalPlayer.Name then
            if lastTarget == _G.AutoParryState.LocalPlayer.Name and _G.AutoParryState.Clicked then
                print("🔄 Ball target changed to someone else - resetting Clicked")
                _G.AutoParryState.Clicked = false
                _G.AutoParryState.LastParryTime = 0
            end
        end
        _G.AutoParryState.BallTracking.lastTargetedPlayer = currentTarget
        _G.AutoParryState.BallTracking.lastTargetedPlayerAbility = currentAbility
        local peakSpeed = _G.AutoParryState.BallTracking.peakSpeed
        local peakSpeedTime = _G.AutoParryState.BallTracking.peakSpeedTime
        if currentSpeed > peakSpeed then
            peakSpeed = currentSpeed
            peakSpeedTime = currentTime
            _G.AutoParryState.BallTracking.peakSpeed = peakSpeed
            _G.AutoParryState.BallTracking.peakSpeedTime = peakSpeedTime
        end
        if currentTime - peakSpeedTime > _G.AutoParryState.BallTracking.speedSmoothWindow then
            peakSpeed = currentSpeed
            peakSpeedTime = currentTime
            _G.AutoParryState.BallTracking.peakSpeed = peakSpeed
            _G.AutoParryState.BallTracking.peakSpeedTime = peakSpeedTime
        end
        local playerPos = GetPlayerPosition()
        local approachVelocity = 0
        local distance = 999
        if playerPos then
            local ballPos = Ball.Position
            distance = VectorMagnitude(ballPos - playerPos)
            _G.AutoParryState.BallTracking.lastBallDistance = distance
            local lastBallPos = _G.AutoParryState.BallData.lastBallPosition
            if lastBallPos then
                local lastDistance = VectorMagnitude(lastBallPos - playerPos)
                local distanceChange = lastDistance - distance
                local sampleDt = currentTime - (_G.AutoParryState.BallTracking.lastCheckTime or currentTime)
                if sampleDt > 0.001 and sampleDt < 0.25 then
                    approachVelocity = MAX(0, distanceChange / sampleDt)
                end
                _G.AutoParryState.BallData.approachVelocity = approachVelocity
            end
            _G.AutoParryState.BallData.lastBallPosition = ballPos
        end
        _G.AutoParryState.BallTracking.lastBallSpeed = currentSpeed
        _G.AutoParryState.BallTracking.lastCheckTime = currentTime
        local isTargeted = IsTargeted()
        if Config.AutoParryEnabled and not DribbleReturn.Pending and not TBSettings.Enabled and not (AutoSpamSettings.ClickingNow or AutoSpamSettings.SuppressNormalParry) and not _G.AutoParryState.AutoclickerMode and _G.AutoParryState.AbilityTracking.SoFPreparedForReturn and isTargeted then
            if currentSpeed >= 400 and not _G.AutoParryState.Clicked and IsActualParryWindow(Ball, playerPos, currentTime) then
                if not SafeAutoParryClick() then return end
                _G.AutoParryState.Clicked = true
                _G.AutoParryState.LastParryTime = currentTime
                _G.AutoParryState.AbilityTracking.SoFPreparedForReturn = false
                print(string.format("⚡ SoF INSTANT RETURN PARRY (TRIGGERBOT) | S:%d | D:%d", math.floor(currentSpeed), math.floor(distance)))
            end
        end
        if not _G.AutoParryState.AbilityTracking.AeroVFXDetected then
            local spikeThreshold = 200
            if peakSpeed >= 600 then
                spikeThreshold = 150
            end
            local timeSinceLastParry = currentTime - (_G.AutoParryState.LastParryTime or 0)
            local allowSpikeDetection = timeSinceLastParry > 0.3
            if allowSpikeDetection and speedDifference >= spikeThreshold and lastSpeed > 30 and distance > 50 and isTargeted and not _G.AutoParryState.Clicked and Config.AutoParryEnabled and not DribbleReturn.Pending and not TBSettings.Enabled and not (AutoSpamSettings.ClickingNow or AutoSpamSettings.SuppressNormalParry) and not _G.AutoParryState.AutoclickerMode and IsActualParryWindow(Ball, playerPos, currentTime) then
                if not SafeAutoParryClick() then return end
                _G.AutoParryState.Clicked = true
                _G.AutoParryState.LastParryTime = currentTime
                print(string.format("⚡ SPIKE PARRY | Jump: %d→%d (+%d) | D:%d", math.floor(lastSpeed), math.floor(currentSpeed), math.floor(speedDifference), math.floor(distance)))
            end
        else
            if Config.AeroDefense.debugMode and speedDifference >= 200 then
                print(string.format("🌪️ [SPIKE BLOCKED] Aero active, ignoring spike: %d→%d", math.floor(lastSpeed), math.floor(currentSpeed)))
            end
        end
    end)
end)
RunService.PreLocal:Connect(function()
    if not State.ThreadRunning or not Config.AutoParryEnabled or TBSettings.Enabled or _G.AutoParryState.AutoclickerMode or AutoSpamSettings.ClickingNow or AutoSpamSettings.SuppressNormalParry or DribbleReturn.Pending then
        return
    end
    pcall(function()
        local currentTime = tick()
        local isTargeted = _G.AutoParryState.BallData.isTargeted
        local safetyBall = GetCurrentBall()
        local safetyPosition = GetPlayerPosition()
        -- Dribble: use each READY charge on an incoming targeted pass.
        -- Do not require a mid-speed ball or the old narrow 0.60-1.20 ETA band:
        -- those restrictions made Q fail completely during fast exchanges.
        -- When all charges are cooling down (or the inter-use gap is active),
        -- normal auto-parry is allowed to run instead.
        if IsDribbleQOnlyMode() and IsAutoAbilityReady("Dribble", currentTime) then
            if not State.Clicked and safetyBall and safetyPosition and IsTargetedDirect() then
                local cfg = Config.AutoPopAbilities.Dribble
                local offset = safetyPosition - safetyBall.Position
                local distance = VectorMagnitude(offset)
                local vel = _G.GetBallVelocity(safetyBall)
                local speed = VectorMagnitude(vel)
                local closing = distance > 0.01 and
                    (offset.X*vel.X + offset.Y*vel.Y + offset.Z*vel.Z) / distance or 0
                local eta = closing > 3 and math.max(0, distance-Config.ParryBufferDistance)/closing or math.huge
                local insideWindow = closing > 3 and eta <= (cfg.autoQLeadSeconds or 0.48)
                local closeThreat = distance <= (cfg.autoQCloseDistance or 24) and closing > 3
                if speed > 3 and (insideWindow or closeThreat) then
                    if UseAbility("Dribble", cfg.cooldown) then
                        State.Clicked = true -- one Q per incoming pass; next pass can use another charge
                        print(string.format("Dribble Q ONLY | D:%d | S:%d | ETA:%.3f | Remaining:%d",
                            math.floor(distance), math.floor(speed), eta,
                            math.max(0, (cfg.maxUses or 3) - DribbleCharges.Uses)))
                    end
                end
            end
            -- Q is ready: do not auto-click instead of using Dribble.
            return
        end
        -- Ability Q replacements take priority over EVERY normal click path.
        if TryAutoAbilityInsteadOfParry(safetyBall, safetyPosition, currentTime) then
            return
        end
        if not State.AbilityTracking.SoFActive and
           TryHighSpeedDefense(safetyBall, safetyPosition, currentTime) then
            return
        end
        local safeToParry = IsActualParryWindow(safetyBall, safetyPosition, currentTime)
        if _G.AutoParryState.AbilityTracking.SoFActive then
            return
        end
        if ShouldAvoidMartyrdom() then
            return
        end
        if not safeToParry then return end
        if ShouldParryFrozenBall() then
            local Ball = GetCurrentBall()
            if Ball and not _G.AutoParryState.Clicked then
                if not SafeAutoParryClick() then return end
                _G.AutoParryState.Clicked = true
                _G.AutoParryState.LastParryTime = currentTime
                if Config.FreezeDebugMode then
                    print("❄️ Freeze parry executed (manual)")
                end
                return
            end
        end
        if _G.AutoParryState.AbilityTracking.FreezeJustExpired then
            local timeSinceExpire = currentTime - _G.AutoParryState.AbilityTracking.FreezeExpireTime
            if timeSinceExpire > 0.2 then
                _G.AutoParryState.AbilityTracking.FreezeJustExpired = false
                if Config.FreezeDebugMode then
                    print("❄️ Freeze flag cleared - normal parry resumed")
                end
            end
        end
        if ShouldParryTelekinesis() then
            local Ball = GetCurrentBall()
            if Ball and not _G.AutoParryState.Clicked then
                if not SafeAutoParryClick() then return end
                _G.AutoParryState.Clicked = true
                _G.AutoParryState.LastParryTime = currentTime
                _G.AutoParryState.AbilityTracking.TelekinesisActive = false
                return
            end
        end
        if _G.AutoParryState.AbilityTracking.AeroVFXDetected then
            local Ball = GetCurrentBall()
            local playerPos = GetPlayerPosition()
            if Ball and playerPos and not _G.AutoParryState.Clicked then
                local ballPos = Ball.Position
                local ballVel = _G.GetBallVelocity(Ball)
                local currentSpeed = VectorMagnitude(ballVel)
                if CheckAeroSlashParryVFX(ballPos, ballVel, playerPos, currentSpeed, currentTime) then
                    if not SafeAutoParryClick() then return end
                    _G.AutoParryState.Clicked = true
                    _G.AutoParryState.LastParryTime = currentTime
                    pcall(function()
                        send_notification("🌪️ Aero Defended!")
                    end)
                end
            end
            return
        end
        local hasCape = HasSingularityCape()
        if hasCape then
            local Ball = GetCurrentBall()
            if Ball and isTargeted then
                local ballVel = _G.GetBallVelocity(Ball)
                local speed = VectorMagnitude(ballVel)
                local playerPos = GetPlayerPosition()
                if playerPos then
                    local ballPos = Ball.Position
                    local distance = VectorMagnitude(ballPos - playerPos)
                    if speed > 300 and distance < 100 then
                        print(string.format("⚠️ EMERGENCY PARRY through cape | S:%d | D:%d", math.floor(speed), math.floor(distance)))
                    else
                        return
                    end
                else
                    return
                end
            else
                return
            end
        end
        local Ball = GetCurrentBall()
        local playerPos = GetPlayerPosition()
        if not Ball or not playerPos or not isTargeted then
            return
        end
        local ballPos = Ball.Position
        local ballVel = _G.GetBallVelocity(Ball)
        local dx = ballPos.X - playerPos.X
        local dy = ballPos.Y - playerPos.Y
        local dz = ballPos.Z - playerPos.Z
        local distance = SQRT(dx*dx + dy*dy + dz*dz)
        local velX, velY, velZ = ballVel.X, ballVel.Y, ballVel.Z
        local currentSpeed = SQRT(velX*velX + velY*velY + velZ*velZ)
        local approachVelocity = _G.AutoParryState.BallData.approachVelocity or 0
        if currentSpeed <= Config.MinParrySpeed then return end
        local speedForMultiplier = MAX(_G.AutoParryState.BallTracking.peakSpeed, currentSpeed)
        if speedForMultiplier >= 700 and not _G.AutoParryState.Clicked then
            if distance < 40 or (distance < 100 and IsBallComingTowardsPlayer(ballPos, ballVel, playerPos)) then
                if not SafeAutoParryClick() then return end
                _G.AutoParryState.Clicked = true
                _G.AutoParryState.LastParryTime = currentTime
                print(string.format("⚡ ULTRA-SPEED | S:%d(P:%d) | D:%d",
                    math.floor(currentSpeed),
                    math.floor(speedForMultiplier),
                    math.floor(distance)))
                return
            end
        end
        local movingToward = true
        if ShouldCheckDirection(distance) then
            movingToward = IsBallComingTowardsPlayer(ballPos, ballVel, playerPos)
        end
        if not movingToward then return end
        local adjustedDistance = MAX(0, distance - Config.ParryBufferDistance - (State.RandomDistanceLead or 0))
        local timeToReach = adjustedDistance / currentSpeed
        local distanceMultiplier, speedAdjustment = GetDistanceSpeedMultiplier(distance, speedForMultiplier)
        local progressiveDistMultiplier = GetProgressiveDistanceMultiplier(distance)
        local dynamicMultiplier = GetDynamicCurveMultiplier(ballPos, ballVel, playerPos, currentSpeed)
        local baseParryTime = timeToReach * distanceMultiplier
        baseParryTime = baseParryTime * progressiveDistMultiplier
        baseParryTime = baseParryTime * dynamicMultiplier
        if speedAdjustment ~= 0 then
            baseParryTime = baseParryTime - speedAdjustment
        end
        baseParryTime = baseParryTime / Config.ParryAggressiveness
        local adjustedTimeToReach = baseParryTime
        local speedAdjustedRapidDistance = GetSpeedAdjustedRapidDistance(speedForMultiplier)
        local shouldUseRapidParry = distance <= speedAdjustedRapidDistance
        if shouldUseRapidParry and speedForMultiplier >= 500 then
            local clickCount, minDelay = 1, 0 -- shared gate sends one click
            local rapidThreshold = (State.RandomParryWindow or LiveTune.MinTime) * 1.3
            if adjustedTimeToReach <= rapidThreshold and not _G.AutoParryState.Clicked then
                if _G.AutoParryState.AbilityTracking.BallFrozen then
                    if Config.FreezeDebugMode then
                        print("❄️ Skipped rapid parry - ball is frozen")
                    end
                    return
                end
                local success = ExecuteDynamicClicks(distance, approachVelocity)
                if success then
                    _G.AutoParryState.Clicked = true
                    _G.AutoParryState.LastParryTime = tick()
                    print(string.format("⚡ SPEED-RAPID PARRY | S:%d(P:%d) | D:%d | C:%dx%dms",
                        math.floor(currentSpeed),
                        math.floor(speedForMultiplier),
                        math.floor(distance),
                        clickCount,
                        minDelay))
                    return
                end
            end
        end
        if adjustedTimeToReach <= (State.RandomParryWindow or LiveTune.MinTime) and not _G.AutoParryState.Clicked then
            if _G.AutoParryState.AbilityTracking.BallFrozen then
                if Config.FreezeDebugMode then
                    print("❄️ Skipped parry - ball is frozen")
                end
                return
            end
            if currentSpeed < 20 then
                return
            end
            if distance > 300 then
                return
            end
            -- Automatic Q replacements are dispatched earlier in this callback.
            -- This path is for normal parry only (B off or unsupported ability).
            local abilityUsed = false
            if not abilityUsed then
                local clicksExecuted = ExecuteDynamicClicks(distance, approachVelocity)
                if clicksExecuted then
                    _G.AutoParryState.Clicked = true
                    _G.AutoParryState.LastParryTime = tick()
                    local clickCount, minDelay = 1, 0 -- shared gate sends exactly one click
                    local displayMultiplier = (timeToReach > 0 and adjustedTimeToReach > 0) and (timeToReach / adjustedTimeToReach) or 1.0
                    print(string.format("🎯 PARRY | D:%d | S:%d(P:%d) | DM:%.2fx | C:%dx%dms",
                        math.floor(distance),
                        math.floor(currentSpeed),
                        math.floor(speedForMultiplier),
                        displayMultiplier,
                        clickCount,
                        minDelay))
                end
            end
        end
    end)
end)
local StatusUI = {
    Container = nil,
    StatusText = nil,
    ModeText = nil,
    PingText = nil,
    BallInfoText = nil,
    BallDebugText = nil,
    MartyrdomText = nil,
    Keybinds = nil,
    AbilityStatusText = nil,
    TuningText = nil,
    AutoSpamText = nil,
    TBText = nil,
    Initialized = false,
}
local function InitializeUI()
    if StatusUI.Initialized then return end
    local camera = workspace.CurrentCamera
    if not camera then return end
    local screenSize = camera.ViewportSize
    local bottomY = screenSize.Y - 265
    StatusUI.Container = Drawing.new("Square")
    StatusUI.Container.Size = Vector2.new(670, 265)
    StatusUI.Container.Position = Vector2.new(10, bottomY)
    StatusUI.Container.Color = Color3.fromRGB(15, 15, 20)
    StatusUI.Container.Filled = true
    StatusUI.Container.Opacity = 0.85
    StatusUI.Container.Rounding = 8
    StatusUI.Container.Visible = true
    StatusUI.Container.ZIndex = 100
    StatusUI.StatusText = Drawing.new("Text")
    StatusUI.StatusText.Text = "AUTO PARRY: OFF"
    StatusUI.StatusText.Size = 16
    StatusUI.StatusText.Position = Vector2.new(20, bottomY + 10)
    StatusUI.StatusText.Color = Color3.fromRGB(255, 80, 80)
    StatusUI.StatusText.Center = false
    StatusUI.StatusText.Outline = true
    StatusUI.StatusText.Font = 2
    StatusUI.StatusText.Visible = true
    StatusUI.StatusText.ZIndex = 101
    StatusUI.ModeText = Drawing.new("Text")
    StatusUI.ModeText.Text = "Mode: Normal"
    StatusUI.ModeText.Size = 14
    StatusUI.ModeText.Position = Vector2.new(20, bottomY + 30)
    StatusUI.ModeText.Color = Color3.fromRGB(200, 200, 200)
    StatusUI.ModeText.Center = false
    StatusUI.ModeText.Outline = true
    StatusUI.ModeText.Font = 2
    StatusUI.ModeText.Visible = true
    StatusUI.ModeText.ZIndex = 101
    StatusUI.PingText = Drawing.new("Text")
    StatusUI.PingText.Text = "Ball Speed: 0"
    StatusUI.PingText.Size = 12
    StatusUI.PingText.Position = Vector2.new(20, bottomY + 50)
    StatusUI.PingText.Color = Color3.fromRGB(150, 150, 255)
    StatusUI.PingText.Center = false
    StatusUI.PingText.Outline = true
    StatusUI.PingText.Font = 2
    StatusUI.PingText.Visible = true
    StatusUI.PingText.ZIndex = 101
    StatusUI.BallInfoText = Drawing.new("Text")
    StatusUI.BallInfoText.Text = "Waiting for ball..."
    StatusUI.BallInfoText.Size = 11
    StatusUI.BallInfoText.Position = Vector2.new(20, bottomY + 68)
    StatusUI.BallInfoText.Color = Color3.fromRGB(100, 255, 100)
    StatusUI.BallInfoText.Center = false
    StatusUI.BallInfoText.Outline = true
    StatusUI.BallInfoText.Font = 2
    StatusUI.BallInfoText.Visible = true
    StatusUI.BallInfoText.ZIndex = 101
    StatusUI.BallDebugText = Drawing.new("Text")
    StatusUI.BallDebugText.Text = "Ball: X:0 Y:0 Z:0 | Vel: X:0 Y:0 Z:0"
    StatusUI.BallDebugText.Size = 10
    StatusUI.BallDebugText.Position = Vector2.new(20, bottomY + 86)
    StatusUI.BallDebugText.Color = Color3.fromRGB(255, 200, 100)
    StatusUI.BallDebugText.Center = false
    StatusUI.BallDebugText.Outline = true
    StatusUI.BallDebugText.Font = 2
    StatusUI.BallDebugText.Visible = true
    StatusUI.BallDebugText.ZIndex = 101
    StatusUI.MartyrdomText = Drawing.new("Text")
    StatusUI.MartyrdomText.Text = "💀 Safe"
    StatusUI.MartyrdomText.Size = 11
    StatusUI.MartyrdomText.Position = Vector2.new(20, bottomY + 104)
    StatusUI.MartyrdomText.Color = Color3.fromRGB(100, 255, 100)
    StatusUI.MartyrdomText.Center = false
    StatusUI.MartyrdomText.Outline = true
    StatusUI.MartyrdomText.Font = 2
    StatusUI.MartyrdomText.Visible = true
    StatusUI.MartyrdomText.ZIndex = 101
    StatusUI.Keybinds = Drawing.new("Text")
    StatusUI.Keybinds.Text = "Z: Parry | C: AC | V: TB | B: Ability | N: Spam"
    StatusUI.Keybinds.Size = 10
    StatusUI.Keybinds.Position = Vector2.new(20, bottomY + 124)
    StatusUI.Keybinds.Color = Color3.fromRGB(150, 150, 150)
    StatusUI.Keybinds.Center = false
    StatusUI.Keybinds.Outline = true
    StatusUI.Keybinds.Font = 2
    StatusUI.Keybinds.Visible = true
    StatusUI.Keybinds.ZIndex = 101
    StatusUI.AbilityStatusText = Drawing.new("Text")
    StatusUI.AbilityStatusText.Text = "AUTO ABILITIES: OFF"
    StatusUI.AbilityStatusText.Size = 13
    StatusUI.AbilityStatusText.Position = Vector2.new(20, bottomY + 144)
    StatusUI.AbilityStatusText.Color = Color3.fromRGB(255, 90, 90)
    StatusUI.AbilityStatusText.Center = false
    StatusUI.AbilityStatusText.Outline = true
    StatusUI.AbilityStatusText.Font = 2
    StatusUI.AbilityStatusText.Visible = true
    StatusUI.AbilityStatusText.ZIndex = 101
    StatusUI.TuningText = Drawing.new("Text")
    StatusUI.TuningText.Size = 11
    StatusUI.TuningText.Position = Vector2.new(20, bottomY + 166)
    StatusUI.TuningText.Color = Color3.fromRGB(255, 220, 130)
    StatusUI.TuningText.Center = false
    StatusUI.TuningText.Outline = true
    StatusUI.TuningText.Font = 2
    StatusUI.TuningText.Visible = true
    StatusUI.TuningText.ZIndex = 101
    StatusUI.AutoSpamText = Drawing.new("Text")
    StatusUI.AutoSpamText.Size = 11
    StatusUI.AutoSpamText.Position = Vector2.new(20, bottomY + 199)
    StatusUI.AutoSpamText.Color = Color3.fromRGB(255, 90, 90)
    StatusUI.AutoSpamText.Center = false
    StatusUI.AutoSpamText.Outline = true
    StatusUI.AutoSpamText.Font = 2
    StatusUI.AutoSpamText.Visible = true
    StatusUI.AutoSpamText.ZIndex = 101
    StatusUI.TBText = Drawing.new("Text")
    StatusUI.TBText.Size = 11
    StatusUI.TBText.Position = Vector2.new(20, bottomY + 224)
    StatusUI.TBText.Color = Color3.fromRGB(160, 220, 255)
    StatusUI.TBText.Center = false
    StatusUI.TBText.Outline = true
    StatusUI.TBText.Font = 2
    StatusUI.TBText.Visible = true
    StatusUI.TBText.ZIndex = 101
    StatusUI.Initialized = true
end
local function UpdateUI()
    if not StatusUI.Initialized then return end
    pcall(function()
        local camera = workspace.CurrentCamera
        if camera then
            local screenSize = camera.ViewportSize
            local bottomY = screenSize.Y - 265
            StatusUI.Container.Position = Vector2.new(10, bottomY)
            StatusUI.StatusText.Position = Vector2.new(20, bottomY + 10)
            StatusUI.ModeText.Position = Vector2.new(20, bottomY + 30)
            StatusUI.PingText.Position = Vector2.new(20, bottomY + 50)
            StatusUI.BallInfoText.Position = Vector2.new(20, bottomY + 68)
            StatusUI.BallDebugText.Position = Vector2.new(20, bottomY + 86)
            StatusUI.MartyrdomText.Position = Vector2.new(20, bottomY + 104)
            StatusUI.Keybinds.Position = Vector2.new(20, bottomY + 124)
            StatusUI.AbilityStatusText.Position = Vector2.new(20, bottomY + 144)
            StatusUI.TuningText.Position = Vector2.new(20, bottomY + 166)
            StatusUI.AutoSpamText.Position = Vector2.new(20, bottomY + 199)
            StatusUI.TBText.Position = Vector2.new(20, bottomY + 224)
        end
        StatusUI.TBText.Text = string.format("TB: %s | Instant | V toggle",
            TBSettings.Enabled and "ON" or "OFF")
        local spamStatus = (AutoSpamSettings.Active and (AutoSpamSettings.ClickingNow and "SPAMMING" or "READY")) or (AutoSpamSettings.Enabled and "READY" or "OFF")
        StatusUI.AutoSpamText.Text = string.format("AUTO SPAM: %s | N toggle", spamStatus)
        StatusUI.AutoSpamText.Color = AutoSpamSettings.Active and Color3.fromRGB(80,255,120) or (AutoSpamSettings.Enabled and Color3.fromRGB(255,210,90) or Color3.fromRGB(255,90,90))
        StatusUI.TuningText.Text = string.format("Time %.3f-%.3fs | Extra 0-%d studs\nH select (%s) | J - | K +", LiveTune.MinTime, LiveTune.MaxTime, LiveTune.MaxDistance, TuneNames[LiveTune.Selected])
        local abilitiesOn = Config.AutoUseAbilitiesInsteadOfParry
        StatusUI.AbilityStatusText.Text = abilitiesOn and "AUTO ABILITIES: ON" or "AUTO ABILITIES: OFF"
        local activeAbility = GetEquippedAbility()
        if ResolveAutoAbility(activeAbility) == "Dribble" then
            RefreshDribbleCharges(tick())
            local total = Config.AutoPopAbilities.Dribble.maxUses or 3
            local remaining = math.max(0, total - DribbleCharges.Uses)
            StatusUI.AbilityStatusText.Text = StatusUI.AbilityStatusText.Text .. " | DRIBBLE: " .. remaining .. "/" .. total .. " est."
        elseif ResolveAutoAbility(activeAbility) == "DragonSpirit" then
            RefreshDragonSpiritCharges(tick())
            local total = Config.AutoPopAbilities.DragonSpirit.maxUses or 3
            local remaining = math.max(0, total - DragonSpiritCharges.Uses)
            StatusUI.AbilityStatusText.Text = StatusUI.AbilityStatusText.Text .. " | DRAGON SPIRIT: " .. remaining .. "/" .. total .. " est."
        end
        StatusUI.AbilityStatusText.Color = abilitiesOn
            and Color3.fromRGB(80, 255, 80)
            or Color3.fromRGB(255, 90, 90)
        if Config.AutoParryEnabled then
            StatusUI.StatusText.Text = "AUTO PARRY: ON"
            StatusUI.StatusText.Color = Color3.fromRGB(80, 255, 80)
        else
            StatusUI.StatusText.Text = "AUTO PARRY: OFF"
            StatusUI.StatusText.Color = Color3.fromRGB(255, 80, 80)
        end
        if _G.AutoParryState.AbilityTracking.BallFrozen then
            local freezeDuration = tick() - _G.AutoParryState.AbilityTracking.FreezeStartTime
            StatusUI.ModeText.Text = string.format("❄️ Frozen %.1fs", freezeDuration)
            StatusUI.ModeText.Color = Color3.fromRGB(100, 200, 255)
        elseif _G.AutoParryState.AbilityTracking.TelekinesisActive then
            local timeSince = tick() - _G.AutoParryState.AbilityTracking.TelekinesisDetectedTime
            StatusUI.ModeText.Text = string.format("🧠 TELE %.1fs", timeSince)
            StatusUI.ModeText.Color = Color3.fromRGB(200, 100, 255)
        elseif _G.AutoParryState.AbilityTracking.AeroVFXDetected then
            local timeSince = tick() - _G.AutoParryState.AbilityTracking.AeroVFXDetectionTime
            local withinWindow = IsWithinTornadoDuration()
            StatusUI.ModeText.Text = string.format("🌪️ %.1fs %s", timeSince, withinWindow and "✓" or "✗")
            StatusUI.ModeText.Color = Color3.fromRGB(255, 165, 0)
        elseif _G.AutoParryState.AbilityTracking.SoFActive then
            StatusUI.ModeText.Text = "⚔️ SoF: 38 CLICKS..."
            StatusUI.ModeText.Color = Color3.fromRGB(255, 100, 255)
        elseif _G.AutoParryState.AbilityTracking.SoFPreparedForReturn then
            StatusUI.ModeText.Text = "⚡ SoF: INSTANT PARRY MODE"
            StatusUI.ModeText.Color = Color3.fromRGB(255, 0, 255)
        elseif _G.AutoParryState.AutoclickerMode then
            StatusUI.ModeText.Text = "Mode: AUTOCLICKER"
            StatusUI.ModeText.Color = Color3.fromRGB(255, 100, 255)
        elseif TBSettings.Enabled then
            StatusUI.ModeText.Text = "TB: Instant"
            StatusUI.ModeText.Color = Color3.fromRGB(255, 200, 50)
        else
            local equippedAbility = GetEquippedAbility()
            local abilityModeOn = Config.AutoUseAbilitiesInsteadOfParry and Config.AutoParryEnabled
            local supportedAbility = abilityModeOn and equippedAbility and ResolveAutoAbility(equippedAbility)
            local modeText = "Mode: Normal"
            if supportedAbility then
                modeText = "Mode: Auto Ability"
            end
            StatusUI.ModeText.Text = modeText
            StatusUI.ModeText.Color = supportedAbility and Color3.fromRGB(100, 255, 100) or Color3.fromRGB(200, 200, 200)
        end
        local Ball = GetCurrentBall()
        if Ball then
            local ballVel = _G.GetBallVelocity(Ball)
            local speed = VectorMagnitude(ballVel)
            local isTargeted = _G.AutoParryState.BallData.isTargeted
            local trackingText = isTargeted and "" or " [TRACKING]"
            StatusUI.PingText.Text = string.format("Ball Speed: %d%s", math.floor(speed), trackingText)
            if speed < 200 then
                StatusUI.PingText.Color = Color3.fromRGB(100, 255, 100)
            elseif speed < 400 then
                StatusUI.PingText.Color = Color3.fromRGB(255, 255, 100)
            elseif speed < 600 then
                StatusUI.PingText.Color = Color3.fromRGB(255, 150, 100)
            else
                StatusUI.PingText.Color = Color3.fromRGB(255, 100, 100)
            end
            local ballPos = Ball.Position
            StatusUI.BallDebugText.Text = string.format("Pos: X:%.0f Y:%.0f Z:%.0f | Vel: X:%.0f Y:%.0f Z:%.0f",
                ballPos.X, ballPos.Y, ballPos.Z,
                ballVel.X, ballVel.Y, ballVel.Z)
        else
            StatusUI.PingText.Text = "Ball Speed: --"
            StatusUI.PingText.Color = Color3.fromRGB(150, 150, 150)
            StatusUI.BallDebugText.Text = "Ball: No ball detected"
        end
        local inDanger, dangerData = CheckMartyrdomDanger()
        if inDanger and dangerData then
            if dangerData.type == "zone" then
                StatusUI.MartyrdomText.Text = string.format("💀 Zone: %.0fm", dangerData.distance)
                StatusUI.MartyrdomText.Color = Color3.fromRGB(255, 50, 50)
            elseif dangerData.type == "low_health" then
                StatusUI.MartyrdomText.Text = string.format("💀 Low: %.0fHP", dangerData.health)
                StatusUI.MartyrdomText.Color = Color3.fromRGB(255, 150, 0)
            elseif dangerData.type == "explosion" then
                StatusUI.MartyrdomText.Text = "💀 EXPLOSION!"
                StatusUI.MartyrdomText.Color = Color3.fromRGB(255, 0, 0)
            end
        else
            local tracking = _G.AutoParryState.AbilityTracking
            local activeCount = 0
            for _ in pairs(tracking.ActiveMartyrdoms) do
                activeCount = activeCount + 1
            end
            if activeCount > 0 then
                StatusUI.MartyrdomText.Text = string.format("💀 %d active", activeCount)
                StatusUI.MartyrdomText.Color = Color3.fromRGB(255, 200, 80)
            else
                StatusUI.MartyrdomText.Text = "💀 Safe"
                StatusUI.MartyrdomText.Color = Color3.fromRGB(100, 255, 100)
            end
        end
        local Ball = GetCurrentBall()
        if Ball then
            local playerPos = GetPlayerPosition()
            if playerPos then
                local isTargeted = _G.AutoParryState.BallData.isTargeted
                local ballVel = _G.GetBallVelocity(Ball)
                local currentSpeed = VectorMagnitude(ballVel)
                local distance = _G.AutoParryState.BallTracking.lastBallDistance
                local adjustedDist = MAX(0, distance - Config.ParryBufferDistance)
                local ttr = adjustedDist / MAX(currentSpeed, 1)
                local distMult, speedAdj = GetDistanceSpeedMultiplier(distance, currentSpeed)
                local progMult = GetProgressiveDistanceMultiplier(distance)
                local adjustedTTR = (ttr * distMult * progMult) - speedAdj
                local displayMult = (ttr > 0 and adjustedTTR > 0) and (ttr / adjustedTTR) or 1.0
                local targetText = isTargeted and "" or " [NOT TARGETED]"
                local clickCount, clickDelay = GetClickSettings(distance, _G.AutoParryState.BallData.approachVelocity or 0)
                StatusUI.BallInfoText.Text = string.format("D:%d | DM:%.2fx | C:%dx%dms | AV:%d%s",
                    math.floor(distance),
                    displayMult,
                    clickCount,
                    clickDelay,
                    math.floor(_G.AutoParryState.BallData.approachVelocity or 0),
                    targetText)
            end
        else
            StatusUI.BallInfoText.Text = "No ball in arena"
        end
    end)
end
_G.AutoParryCleanup = function()
    State.ThreadRunning = false
    if TBHighlightAddedConnection then TBHighlightAddedConnection:Disconnect() end
    if TBHighlightRemovedConnection then TBHighlightRemovedConnection:Disconnect() end
    if TBAliveAddedConnection then TBAliveAddedConnection:Disconnect() end
    if TBWorkspaceAddedConnection then TBWorkspaceAddedConnection:Disconnect() end
    if TBHighlightEnabledConnection then TBHighlightEnabledConnection:Disconnect() end
    for _, connection in ipairs(TBModelAttributeConnections) do connection:Disconnect() end
    for _, connection in ipairs(TBBallAttributeConnections) do connection:Disconnect() end
    for _, drawing in pairs(StatusUI) do
        if type(drawing) ~= "boolean" and drawing then
            pcall(function() drawing:Remove() end)
        end
    end
end
pcall(function()
    InitializeUI()
end)
task.spawn(function()
    while State.ThreadRunning do
        task.wait(ESPSettings.DisplayRefresh)
        if not State.ThreadRunning then break end
        pcall(function()
            UpdateUI()
        end)
    end
end)
-- ESP renders every frame but scans players and their abilities at a lower rate.
-- This keeps label motion smooth without repeating expensive GetChildren / GetAttribute work.
local ESPPlayerEntries = {}
local ESPLastPlayerRefresh = 0
local ESPLastAbilityRefresh = 0
local ESPLastAliveFolder = nil
local function RefreshESPPlayers(aliveFolder, now)
    if aliveFolder == ESPLastAliveFolder and now - ESPLastPlayerRefresh < ESPSettings.PlayerListRefresh then return end
    ESPLastAliveFolder = aliveFolder
    ESPLastPlayerRefresh = now
    local entries = {}
    local aliveNames = {}
    local ok, characters = pcall(function() return aliveFolder:GetChildren() end)
    if not ok or not characters then return end
    local localName = State.LocalPlayer.Name
    for _, character in ipairs(characters) do
        local name = character.Name
        aliveNames[name] = true
        if name ~= localName then
            local head = character:FindFirstChild("Head")
            if head then
                entries[#entries + 1] = {name = name, character = character, head = head}
            end
        end
    end
    for name in pairs(_ESPAbilityCache) do
        if not aliveNames[name] then _ESPAbilityCache[name] = nil end
    end
    ESPPlayerEntries = entries
end
local function RefreshESPAbilities(now)
    if now - ESPLastAbilityRefresh < ESPSettings.AbilityRefresh then return end
    ESPLastAbilityRefresh = now
    for _, entry in ipairs(ESPPlayerEntries) do
        local character = entry.character
        local ability
        local player = Players:FindFirstChild(entry.name)
        if player then ability = player:GetAttribute("EquippedAbility") end
        if not ability or tostring(ability) == "" then
            ability = character:GetAttribute("EquippedAbility")
        end
        if not ability or tostring(ability) == "" then
            local hrp = character:FindFirstChild("HumanoidRootPart")
            if hrp then ability = hrp:GetAttribute("EquippedAbility") end
        end
        if ability and tostring(ability) ~= "" then
            _ESPAbilityCache[entry.name] = {name = tostring(ability), observedAt = now}
        end
    end
end
RunService.Render:Connect(function()
    if not State.ThreadRunning or not ESPSettings.Enabled then return end
    pcall(function()
        local camera = workspace.CurrentCamera
        if not camera then return end
        local aliveFolder = State.CachedAliveFolder or workspace:FindFirstChild("Alive")
        if not aliveFolder then
            ESPPlayerEntries = {}
            ESPLastAliveFolder = nil
            return
        end
        local now = tick()
        RefreshESPPlayers(aliveFolder, now)
        RefreshESPAbilities(now)
        for _, entry in ipairs(ESPPlayerEntries) do
            local head = entry.head
            if head and head.Parent then
                local cached = _ESPAbilityCache[entry.name]
                if cached and now - cached.observedAt < 2.0 then
                    local screenPos, onScreen = camera:WorldToScreenPoint(head.Position + Vector3.new(0, 2, 0))
                    if onScreen then
                        DrawingImmediate.OutlinedText(
                            vector.create(screenPos.X, screenPos.Y - 20),
                            ESPSettings.TextSize, ESPSettings.AbilityColor, ESPSettings.Opacity,
                            cached.name, true, nil
                        )
                    end
                end
            end
        end
    end)
end)

pcall(function()
    send_notification("⚡ v5.3 + SoF + AERO DEF | Ready!")
end)
print(string.rep("=", 50))
print("⚡ AUTO-PARRY v5.3 HIGH-SPEED DEFENSE LOADED")
print("🌪️ Aero Defense: ENABLED")
print("⚔️ Slash of Fury: ENABLED")
print("💀 Martyrdom Detection: ENABLED")
print("❄️ Freeze Detection: ENABLED")
print("🧠 Telekinesis Detection: ENABLED")
print("⚡ High-speed emergency defense: ENABLED (475+ studs/s)")
print("🎯 Keybinds: Z=Parry | V=TB | C=AC | B=Auto Abilities | N=Auto Spam | H=Select Tune | J=Lower | K=Raise")
print("⚡ Auto Abilities: " .. (Config.AutoUseAbilitiesInsteadOfParry and "ON" or "OFF"))
print(string.rep("=", 50))
