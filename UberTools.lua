script_name('UberTools')
script_author('Claude & kentuha')
script_version('4.2')

-- ============================================================================
-- КАРТА СТРУКТУРЫ UberTools
-- 1. CORE: библиотеки, конфигурация, UI-состояния и общие бинды.
-- 2. MOVEMENT: Fast Anim / All Skills / Quick Turn / Bunny Hop.
-- 3. COMBAT: RapidFire, помощник стрельбы, Skeletal WallHack, Damager.
-- 4. VEHICLE CORE: GM Car, AirBrake, SpeedHack, Jump/Ramp, автопилот,
--    защита и действия с транспортом.
-- 5. ADDONS: Anti-lomka, Suicide, Climate, Mouse Macros, Car Info,
--    Test Drive, DelStream, ClickWarp, Anti-Mask и прочие независимые модули.
-- 6. UI: страницы меню и окна отдельных модулей.
-- 7. EVENTS: единая регистрация событий SA-MP / Windows.
-- 8. FRAME SCHEDULER: покадровые этапы и очистка при выгрузке.
--
-- Для каждой функции ниже используются одинаковые метки:
-- SETTINGS / STATE — настройки и состояние; LOGIC — игровая логика;
-- INPUT — клавиши/события; DRAW — отрисовка; UI — меню;
-- CLEANUP — восстановление и завершение.
-- Общие функции и точки интеграции помечаются CORE / SHARED.
-- ============================================================================

-- Скрипт хранится в UTF-8. Для ImGui используем u8(), для SA-MP — cp().
local encoding = require 'encoding'
encoding.default = 'CP1251'
local u8 = encoding.UTF8
local function cp(text) return u8:decode(text) end

require 'lib.moonloader'
require 'lib.sampfuncs'
local imgui = require 'mimgui'
local ffi = require 'ffi'
local bit = require 'bit'
local memory = require 'memory'
local inicfg = require 'inicfg'
local vkeys = require 'vkeys'
local sampev = require 'samp.events'
local Matrix3X3 = require 'matrix3x3'
local Vector3D = require 'vector3d'

-- [CORE / RAPIDFIRE / SETTINGS] Таблица поддерживаемого оружия и значений по умолчанию.
local rapidFireWeaponDefs = {
    {id = 22, name = 'Pistol', default = 3.0, enabled = true},
    {id = 23, name = 'Silenced Pistol', default = 4.0, enabled = false},
    {id = 24, name = 'Desert Eagle', default = 2.5, enabled = true},
    {id = 25, name = 'Shotgun', default = 1.5, enabled = true},
    {id = 26, name = 'Sawn-off Shotgun', default = 10.0, enabled = true},
    {id = 27, name = 'Combat Shotgun', default = 10.0, enabled = true},
    {id = 28, name = 'Micro Uzi', default = 2.0, enabled = true},
    {id = 29, name = 'MP5', default = 5.0, enabled = true},
    {id = 30, name = 'AK-47', default = 3.5, enabled = true},
    {id = 31, name = 'M4', default = 3.0, enabled = true},
    {id = 32, name = 'TEC-9', default = 2.0, enabled = true},
    {id = 33, name = 'Rifle', default = 10.0, enabled = true},
    {id = 34, name = 'Sniper Rifle', default = 10.0, enabled = true}
}

-- [CORE / CONFIG / SETTINGS] Единый INI-конфиг: параметры всех функций.
local cfg = inicfg.load({
    main = {
        -- [SETTINGS / CORE] Главное меню и базовое управление.
        menuKey = 0x79,       -- F10
        airKey = 0xA1,        -- Right Shift
        jumpKey = 0x42,       -- B
        rampKey = 0x74,       -- F5
        airSpeed = 1.1,
        jumpHeight = 0.1,
        rampDistance = 5.0,
        rampModel = 1634,
        airEnabled = true,
        jumpEnabled = true,
        -- [SETTINGS / VEHICLE] GM Car, защита, двигатель, AirBrake, Jump/Ramp.
        godEnabled = false,
        godKey = 0x47,
        showGodStatus = true,
        godStatusText = 'GM CAR ВКЛЮЧЕН',
        rampEnabled = true,
        hit = true,
        explosion = true,
        fire = true,
        fullProtect = true,
        protectTires = true,
        engineOff = false,
        engineOffKey = '',
        engineText = true,
        heliDrawLines = true,
        heliSpeed = 0,
        speedHackEnabled = false,
        speedHackMax = 300,        
        speedHackKey = 18,
        -- ClickWarp: включение и горячая клавиша (основная логика ниже, в модуле CLICK WARP).
        clickWarpEnabled = false,
        clickWarpKey = 0x7B,
        -- [SETTINGS / VEHICLE / NETWORK] Anti-Radar, штрафы и CarSkill.
        antiRadar = true,
        antiFine = true,
        antiCarskill = 0,
        clearAnimStand = false,
        clearAnimVehicle = false,
        clearAnimFreeze = false,
        clearAnimStandKey = 0x58,
        clearAnimVehicleKey = 0x58,
        clearAnimFreezeKey = 0x5A,
        clickerEnabled = true,
        noProps = false,
        carFlip = true,
        cameraLock = false,
        fishEye = false,
        fishEyeFov = 90.0,
        -- [SETTINGS / COMBAT / VISUAL] WallHack, Anti-Mask и помощник стрельбы.
        wallhack = false,
        wallhackKey = 0x47, -- G
        wallhackKeyMode = 1, -- 0 = hold, 1 = toggle
        wallhackText = true,
        antiMask = false,
        antiMaskKey = '',
        attachTrailer = true,
        noCollisionCar = true,
        noCollisionCarMode = 0,
        cutBrake = true,
        flatTires = false,
        flatTiresKey = '', -- пусто = только через меню
        reloadWeapon = false,
        reloadKey = 0x45, -- E
        swapDelay = 100,
        autoSwap = false,
        autoSwapFrom = 31,
        autoSwapTo = 24,
        autoSwapAmmo = 3,
        activeFlip = true,
        quickExit = true,
        explosionInvert = true,
        attachTrailerKey = 0x4A, -- J
        noCollisionCarKey = 0x4E, -- N
        cutBrakeKey = 0x4B, -- K
        activeFlipKey = 0x2E, -- Delete
        quickExitKey = 0x54, -- T
        cameraLockKey = 0xA6,
        -- [SETTINGS / ADDONS] Anti-Lomka, Suicide, Climate и Mouse Macros.
        antiLomka = true,
        antiLomkaHideMsg = true,
        antiLomkaBlockDrunk = true,
        antiLomkaClear = true,
        antiLomkaRadar = true,
        antiLomkaTime = 30,
        antiLomkaWeatherMode = 0, -- 0 = не менять, 1 = поставить по номеру, 2 = запретить смену сервером
        antiLomkaWeatherId = 1,
        suicide = false,
        suicideKey = '90+49', -- Z + 1
        suicideMode = 0, -- 0 = по зажатию, 1 = одно нажатие
        suicideDelay = 1000,
        suicideText = true,
        climateTimeLock = false,
        climateTimeValue = 12,
        climateWeatherLock = false,
        climateWeatherValue = 1,
        mouseMacros = true,
        mouseMacrosRealClick = false,
        -- [SETTINGS / COMBAT] Damager и отображение его статуса.
        damager = false,
        damagerDamage = 5.28,
        damagerWeapon = 0,
        damagerCount = 31,
        damagerDelay = 228,
        damagerRandomPart = true,
        damagerPart = 3,
        damagerText = true,
        -- [SETTINGS / VEHICLE ADDONS] Car Info и Test Drive.
        carInfo = true,
        carInfoKey = '', -- клавиша не задана (включение через /carinfo, меню или назначенную клавишу)
        carInfoLauncher = true,
        carInfoShowDistance = true,
        carInfoDistance = 100,
        testDrive = true,
        testDriveExitKey = 0x46, -- F
        testDriveColor1 = 1,
        testDriveColor2 = 1,
        testDriveProofs = true,
        testDriveOpenMenu = true,
        -- [SETTINGS / WORLD] DelStream и его фильтры/ESP.
        delStream = false,
        delStreamKey = '17+68', -- Ctrl + D
		intentionalKickKey = '', -- пусто = только через меню или /ikick
		crashMeKey = '', -- пусто = только через меню или /crashme
        delStreamPlayers = true,
        delStreamVehicles = true,
        delStreamObjects = false,
        delStreamRadius = 50,
        delStreamHard = false,
        delStreamEspPlayers = false,
        delStreamEspVehicles = false,
        delStreamEspObjects = false,
        delStreamEspNpc = false,
        delStreamNpc = true,
        delStreamClientObjects = true,
        delStreamLabels = false,
        delStreamObjDelete = false,      -- false = скрывать (обратимо), true = удалять через RPC
        delStreamObjAll = false,         -- объекты: весь стрим, без радиуса
        delStreamObjServer = true,       -- объекты: серверные (с ID)
        delStreamObjCustomOnly = false,  -- объекты: только кастомные модели лаунчера
        delStreamObjKeepSupport = true,  -- не трогать объекты под ногами
        delStreamLavki = false,          -- удалять лавки (всегда, независимо от радиуса и режима)
        delStreamLavkiGroups = '1,2,3,4,5,6,7,8,9,10,11', -- включённые группы лавок (номера)
        delStreamLavkiExtra = '',        -- свои ID моделей лавок через пробел/запятую
        -- [SETTINGS / MOVEMENT + COMBAT] Movement Extras и RapidFire.
        fastAnimEnabled = false,
        fastAnimSpeed = 2.0,
        fullSkillsEnabled = false,
        quickTurnEnabled = false,
        quickTurnSpeed = 14.0,
        bunnyHopEnabled = false,
        rapidFireEnabled = false,
        rapidFireAll = true,
        rapidFireAllMultiplier = 3.0,
        -- [SETTINGS / PLAYER WATCH + BUBBLE CHAT] Перенесено из PlayerWatch StreamChat.
        pwChatEnabled = true,
        pwSampChatEnabled = false,
        pwOverheadEnabled = true,
        pwRadiusEnabled = true,
        pwRadius = 80,
        pwMaxLines = 8,
        pwLineSpace = 16,
        pwFontSize = 9,
        pwShowId = true,
        pwShowNick = true,
        pwShowDistance = true,
        pwOverheadDuration = 8000,
        pwAutoUpdate = true,
        pwUpdateKey = 82, -- R
        pwCamDistance = 6,
        pwCamHeight = 2,
        pwCamSmooth = 25,
        pwBlacklistWords = '',
        pwChatX = 30,
        pwChatY = 300,
        -- [SETTINGS / SCOREBOARD] Управление встроенным Scoreboard.
        scoreboardEnabled = true,
        scoreboardActivationMode = 1, -- 0 = только через меню, 1 = по клавише
        scoreboardKey = 9, -- TAB
        -- [SETTINGS / ADDONS / AUTOBREAK] Авторазрыв наручников.
        autoBreakDelay = 1000,
        autoBreakStopKey = 32,
        autoBreakResponse = 'Fucking this police',
        autoBreakEnabled = true,
        autoBreakDebugMessages = true
    }
}, 'UberTools.ini')

-- Настройки статуса и клавиши GM Car для старых конфигов.
if cfg.main.godKey == nil then cfg.main.godKey = 0x47 end
if cfg.main.showGodStatus == nil then cfg.main.showGodStatus = true end
if cfg.main.godStatusText == nil then cfg.main.godStatusText = 'GM CAR ВКЛЮЧЕН' end

-- Миграция настроек RapidFire для уже существующего INI.
for _, weapon in ipairs(rapidFireWeaponDefs) do
    local enabledKey = 'rapidFireW' .. weapon.id .. 'Enabled'
    local multiplierKey = 'rapidFireW' .. weapon.id .. 'Multiplier'
    if cfg.main[enabledKey] == nil then cfg.main[enabledKey] = weapon.enabled end
    if cfg.main[multiplierKey] == nil then cfg.main[multiplierKey] = weapon.default end
end

-- [CORE / CONFIG / SAVE] Сохранение общего INI.
local function save()
    inicfg.save(cfg, 'UberTools.ini')
end

local ui, menuPage -- forward declarations для модуля AutoBreak и общего меню.

-- [CORE / UI STATE] ImGui-переменные, связанные с cfg.main.
-- Поля сгруппированы по функциям; логика функций расположена ниже в своих секциях.
ui = {
    -- [UI STATE / CORE + VEHICLE]
    show = imgui.new.bool(false),
    scoreboardEnabled = imgui.new.bool(cfg.main.scoreboardEnabled ~= false),
    scoreboardMode = imgui.new.int(cfg.main.scoreboardActivationMode or 1),
    air = imgui.new.bool(cfg.main.airEnabled),
    god = imgui.new.bool(cfg.main.godEnabled),
    jump = imgui.new.bool(cfg.main.jumpEnabled),
    ramp = imgui.new.bool(cfg.main.rampEnabled),
    hit = imgui.new.bool(cfg.main.hit),
    explosion = imgui.new.bool(cfg.main.explosion),
    fire = imgui.new.bool(cfg.main.fire),
    full = imgui.new.bool(cfg.main.fullProtect),
    tires = imgui.new.bool(cfg.main.protectTires),
    engineOff = imgui.new.bool(cfg.main.engineOff),
    engineText = imgui.new.bool(cfg.main.engineText),
    heliDrawLines = imgui.new.bool(cfg.main.heliDrawLines),
    heliSpeed = imgui.new.int(cfg.main.heliSpeed),
    speedHack = imgui.new.bool(cfg.main.speedHackEnabled),
    speedHackMax = imgui.new.int(cfg.main.speedHackMax),
    -- ClickWarp: состояние чекбокса страницы меню.
    clickWarp = imgui.new.bool(cfg.main.clickWarpEnabled),
    -- [UI STATE / VEHICLE / NETWORK]
    antiRadar = imgui.new.bool(cfg.main.antiRadar),
    antiFine = imgui.new.bool(cfg.main.antiFine),
    clearStand = imgui.new.bool(cfg.main.clearAnimStand),
    clearVehicle = imgui.new.bool(cfg.main.clearAnimVehicle),
    clearFreeze = imgui.new.bool(cfg.main.clearAnimFreeze),
    clicker = imgui.new.bool(cfg.main.clickerEnabled),
    noProps = imgui.new.bool(cfg.main.noProps),
    carFlip = imgui.new.bool(cfg.main.carFlip),
    cameraLock = imgui.new.bool(cfg.main.cameraLock),
    fishEye = imgui.new.bool(cfg.main.fishEye),
    -- [UI STATE / COMBAT / VISUAL]
    wallhack = imgui.new.bool(cfg.main.wallhack or false),
    wallhackMode = imgui.new.int(cfg.main.wallhackKeyMode or 1),
    wallhackText = imgui.new.bool(cfg.main.wallhackText ~= false),
    antiMask = imgui.new.bool(cfg.main.antiMask == true),
    fishEyeFov = imgui.new.float(cfg.main.fishEyeFov or 90.0),
    attachTrailer = imgui.new.bool(cfg.main.attachTrailer ~= false),
    noCollisionCar = imgui.new.bool(cfg.main.noCollisionCar ~= false),
    cutBrake = imgui.new.bool(cfg.main.cutBrake ~= false),
    flatTires = imgui.new.bool(cfg.main.flatTires or false),
    reloadWeapon = imgui.new.bool(cfg.main.reloadWeapon or false),
    swapDelay = imgui.new.int(cfg.main.swapDelay or 100),
    autoSwap = imgui.new.bool(cfg.main.autoSwap or false),
    autoSwapFrom = imgui.new.int(cfg.main.autoSwapFrom or 31),
    autoSwapTo = imgui.new.int(cfg.main.autoSwapTo or 24),
    autoSwapAmmo = imgui.new.int(cfg.main.autoSwapAmmo or 3),
    activeFlip = imgui.new.bool(cfg.main.activeFlip ~= false),
    quickExit = imgui.new.bool(cfg.main.quickExit ~= false),
    explosionInvert = imgui.new.bool(cfg.main.explosionInvert ~= false),
    -- [UI STATE / ADDONS]
    antiLomka = imgui.new.bool(cfg.main.antiLomka ~= false),
    antiLomkaHideMsg = imgui.new.bool(cfg.main.antiLomkaHideMsg ~= false),
    antiLomkaBlockDrunk = imgui.new.bool(cfg.main.antiLomkaBlockDrunk ~= false),
    antiLomkaClear = imgui.new.bool(cfg.main.antiLomkaClear ~= false),
    antiLomkaRadar = imgui.new.bool(cfg.main.antiLomkaRadar ~= false),
    antiLomkaTime = imgui.new.int(cfg.main.antiLomkaTime or 30),
    antiLomkaWeatherMode = imgui.new.int(cfg.main.antiLomkaWeatherMode or 0),
    antiLomkaWeatherId = imgui.new.int(cfg.main.antiLomkaWeatherId or 1),
    suicide = imgui.new.bool(cfg.main.suicide or false),
    suicideMode = imgui.new.int(cfg.main.suicideMode or 0),
    suicideDelay = imgui.new.int(cfg.main.suicideDelay or 1000),
    suicideText = imgui.new.bool(cfg.main.suicideText ~= false),
    climateTimeLock = imgui.new.bool(cfg.main.climateTimeLock or false),
    climateTime = imgui.new.int(cfg.main.climateTimeValue or 12),
    climateWeatherLock = imgui.new.bool(cfg.main.climateWeatherLock or false),
    climateWeather = imgui.new.int(cfg.main.climateWeatherValue or 1),
    mouseMacros = imgui.new.bool(cfg.main.mouseMacros ~= false),
    mouseMacrosRealClick = imgui.new.bool(cfg.main.mouseMacrosRealClick or false),
    -- [UI STATE / COMBAT]
    damager = imgui.new.bool(cfg.main.damager or false),
    damagerTarget = imgui.new.int(0),
    damagerDamage = imgui.new.float(cfg.main.damagerDamage or 5.28),
    damagerWeapon = imgui.new.int(cfg.main.damagerWeapon or 0),
    damagerCount = imgui.new.int(cfg.main.damagerCount or 31),
    damagerDelay = imgui.new.int(cfg.main.damagerDelay or 228),
    damagerRandomPart = imgui.new.bool(cfg.main.damagerRandomPart ~= false),
    damagerPart = imgui.new.int(cfg.main.damagerPart or 3),
    damagerText = imgui.new.bool(cfg.main.damagerText ~= false),
    -- [UI STATE / VEHICLE ADDONS]
    carInfo = imgui.new.bool(cfg.main.carInfo ~= false),
    carInfoLauncher = imgui.new.bool(cfg.main.carInfoLauncher == true),
    carInfoShowDistance = imgui.new.bool(cfg.main.carInfoShowDistance ~= false),
    carInfoDistance = imgui.new.int(cfg.main.carInfoDistance or 100),
    testDrive = imgui.new.bool(cfg.main.testDrive ~= false),
    testDriveColor1 = imgui.new.int(cfg.main.testDriveColor1 or 1),
    testDriveColor2 = imgui.new.int(cfg.main.testDriveColor2 or 1),
    testDriveProofs = imgui.new.bool(cfg.main.testDriveProofs ~= false),
    testDriveOpenMenu = imgui.new.bool(cfg.main.testDriveOpenMenu ~= false),
    -- [UI STATE / WORLD]
    delStream = imgui.new.bool(cfg.main.delStream or false),
    delStreamPlayers = imgui.new.bool(cfg.main.delStreamPlayers ~= false),
    delStreamVehicles = imgui.new.bool(cfg.main.delStreamVehicles ~= false),
    delStreamObjects = imgui.new.bool(cfg.main.delStreamObjects or false),
    delStreamRadius = imgui.new.int(cfg.main.delStreamRadius or 50),
    delStreamHard = imgui.new.bool(cfg.main.delStreamHard or false),
    delStreamEspPlayers = imgui.new.bool(cfg.main.delStreamEspPlayers or false),
    delStreamEspVehicles = imgui.new.bool(cfg.main.delStreamEspVehicles or false),
    delStreamEspObjects = imgui.new.bool(cfg.main.delStreamEspObjects or false),
    delStreamEspNpc = imgui.new.bool(cfg.main.delStreamEspNpc or false),
    delStreamLabels = imgui.new.bool(cfg.main.delStreamLabels or false),
    delStreamNpc = imgui.new.bool(cfg.main.delStreamNpc ~= false),
    delStreamClientObjects = imgui.new.bool(cfg.main.delStreamClientObjects ~= false),
    delStreamObjDelete = imgui.new.bool(cfg.main.delStreamObjDelete or false),
    delStreamObjAll = imgui.new.bool(cfg.main.delStreamObjAll or false),
    delStreamObjServer = imgui.new.bool(cfg.main.delStreamObjServer ~= false),
    delStreamObjCustomOnly = imgui.new.bool(cfg.main.delStreamObjCustomOnly or false),
    delStreamObjKeepSupport = imgui.new.bool(cfg.main.delStreamObjKeepSupport ~= false),
    delStreamLavki = imgui.new.bool(cfg.main.delStreamLavki or false),
    delStreamType = imgui.new.int(0),
    delStreamTargetId = imgui.new.int(0),
    airSpeed = imgui.new.float(cfg.main.airSpeed),
    jumpHeight = imgui.new.float(cfg.main.jumpHeight),
    rampDistance = imgui.new.float(cfg.main.rampDistance),
    rampModel = imgui.new.int(cfg.main.rampModel),
    -- [UI STATE / MOVEMENT + RAPIDFIRE]
    fastAnim = imgui.new.bool(cfg.main.fastAnimEnabled or false),
    fastAnimSpeed = imgui.new.float(cfg.main.fastAnimSpeed or 2.0),
    fullSkills = imgui.new.bool(cfg.main.fullSkillsEnabled or false),
    quickTurn = imgui.new.bool(cfg.main.quickTurnEnabled or false),
    quickTurnSpeed = imgui.new.float(cfg.main.quickTurnSpeed or 14.0),
    bunnyHop = imgui.new.bool(cfg.main.bunnyHopEnabled or false),
    rapidFire = imgui.new.bool(cfg.main.rapidFireEnabled or false),
    rapidFireAll = imgui.new.bool(cfg.main.rapidFireAll ~= false),
    rapidFireAllMultiplier = imgui.new.float(cfg.main.rapidFireAllMultiplier or 3.0),
    rapidFireWeaponEnabled = {},
    rapidFireWeaponMultiplier = {}
}
for _, weapon in ipairs(rapidFireWeaponDefs) do
    ui.rapidFireWeaponEnabled[weapon.id] = imgui.new.bool(cfg.main['rapidFireW' .. weapon.id .. 'Enabled'] ~= false)
    ui.rapidFireWeaponMultiplier[weapon.id] = imgui.new.float(cfg.main['rapidFireW' .. weapon.id .. 'Multiplier'] or weapon.default)
end

-- Страница главного меню объявлена до PlayerWatch, чтобы модуль менял именно её.
menuPage = 'home'

-- ============================================================================
-- PLAYER WATCH + BUBBLE CHAT
-- Полная интеграция PlayerWatch StreamChat в общий конфиг и меню UberTools.
-- Команды исходника сохранены: /sp, /spmenu, /spoff, /spauto.
-- ============================================================================
local playerWatch = (function()
    local M = {}
    local settings = {
        chatEnabled = imgui.new.bool(cfg.main.pwChatEnabled ~= false),
        sampChatEnabled = imgui.new.bool(cfg.main.pwSampChatEnabled == true),
        overheadEnabled = imgui.new.bool(cfg.main.pwOverheadEnabled ~= false),
        radiusEnabled = imgui.new.bool(cfg.main.pwRadiusEnabled ~= false),
        radius = imgui.new.int(cfg.main.pwRadius or 80),
        maxLines = imgui.new.int(cfg.main.pwMaxLines or 8),
        lineSpace = imgui.new.int(cfg.main.pwLineSpace or 16),
        fontSize = imgui.new.int(cfg.main.pwFontSize or 9),
        showId = imgui.new.bool(cfg.main.pwShowId ~= false),
        showNick = imgui.new.bool(cfg.main.pwShowNick ~= false),
        showDistance = imgui.new.bool(cfg.main.pwShowDistance ~= false),
        overheadDuration = imgui.new.int(cfg.main.pwOverheadDuration or 8000),
        autoUpdate = imgui.new.bool(cfg.main.pwAutoUpdate ~= false),
        updateKey = imgui.new.int(cfg.main.pwUpdateKey or 82),
        camDistance = imgui.new.int(cfg.main.pwCamDistance or 6),
        camHeight = imgui.new.int(cfg.main.pwCamHeight or 2),
        camSmooth = imgui.new.int(cfg.main.pwCamSmooth or 25)
    }
    local blacklistBuffer = imgui.new.char[128]()
    local blacklistWords = {}
    local cameraDistance = math.max(1, math.min(70, tonumber(cfg.main.pwCamDistance) or 6))
    local cameraWheelStep = 2
    -- Автомобильный зум управляется штатным script-значением CCamera:
    -- +0x39 = m_bUseScriptZoomValueCar, +0xC4 = m_fCarZoomValueScript.
    -- Это не дискретный индекс m_nCarZoom: движок плавно применяет заданное значение.
    local carCameraZoomValue = nil
    local carCameraWheelStep = 0.5
    local savedCameraZoomFlags = nil
    local cameraAddress = 0xB6F028 -- CCamera, GTA SA 1.0

    local function saveCameraZoomFlags()
        if savedCameraZoomFlags == nil then
            savedCameraZoomFlags = {
                ped = memory.getuint8(cameraAddress + 0x38),
                car = memory.getuint8(cameraAddress + 0x39),
                pedValue = memory.getfloat(cameraAddress + 0xD8),
                carValue = memory.getfloat(cameraAddress + 0xC4)
            }
        end
    end

    local function restoreCameraZoomFlags()
        if savedCameraZoomFlags ~= nil then
            memory.setfloat(cameraAddress + 0xD8, savedCameraZoomFlags.pedValue)
            memory.setfloat(cameraAddress + 0xC4, savedCameraZoomFlags.carValue)
            memory.setuint8(cameraAddress + 0x38, savedCameraZoomFlags.ped)
            memory.setuint8(cameraAddress + 0x39, savedCameraZoomFlags.car)
            savedCameraZoomFlags = nil
        end
    end

    local function getInitialCarZoomValue()
        -- +0xC0 — текущее сглаженное значение автомобильного зума.
        local value = memory.getfloat(cameraAddress + 0xC0)
        if type(value) ~= 'number' or value ~= value or value < 0.05 or value > 15.0 then
            value = 1.9 -- штатный средний уровень автомобильного зума GTA SA
        end
        return value
    end

    local targetId = -1
    local watching = false
    local streamWaitToken = 0
    local chatLines = {}
    local bubbles = {}
    local font = nil
    local chatX, chatY = cfg.main.pwChatX or 30, cfg.main.pwChatY or 300
    local editingPosition = false
    local bindingKey = false

    local function loadBlacklistWords()
        blacklistWords = {}
        local raw = tostring(cfg.main.pwBlacklistWords or '')
        for word in raw:gmatch('[^|]+') do
            word = word:gsub('^%s+', ''):gsub('%s+$', '')
            if word ~= '' then blacklistWords[#blacklistWords + 1] = word end
        end
    end

    local function saveBlacklistWords()
        cfg.main.pwBlacklistWords = table.concat(blacklistWords, '|')
        save()
    end

    local function lowerText(text)
        -- Текст Bubble Chat приходит в CP1251. Переводим его в UTF-8,
        -- чтобы корректно сравнивать русские слова без учёта регистра.
        local utf = u8:encode(tostring(text or ''))
        local upperToLower = {
            ['А']='а',['Б']='б',['В']='в',['Г']='г',['Д']='д',['Е']='е',['Ё']='ё',
            ['Ж']='ж',['З']='з',['И']='и',['Й']='й',['К']='к',['Л']='л',['М']='м',
            ['Н']='н',['О']='о',['П']='п',['Р']='р',['С']='с',['Т']='т',['У']='у',
            ['Ф']='ф',['Х']='х',['Ц']='ц',['Ч']='ч',['Ш']='ш',['Щ']='щ',['Ъ']='ъ',
            ['Ы']='ы',['Ь']='ь',['Э']='э',['Ю']='ю',['Я']='я'
        }
        for upper, lower in pairs(upperToLower) do
            utf = utf:gsub(upper, lower)
        end
        return string.lower(utf)
    end

    local function isBlacklisted(text)
        if #blacklistWords == 0 then return false end
        local normalized = lowerText(text)
        for _, word in ipairs(blacklistWords) do
            local needle = lowerText(word)
            if needle ~= '' and normalized:find(needle, 1, true) then return true end
        end
        return false
    end

    local function notify(text)
        sampAddChatMessage(cp('[UberTools / PlayerWatch] ' .. text), 0xFF8BE9FD)
    end

    local function keyName(id)
        return vkeys.id_to_name(id) or ('KEY ' .. tostring(id))
    end

    local function inputBlocked()
        return sampIsChatInputActive() or sampIsDialogActive()
    end

    local function getPlayerPed(id)
        if not sampIsPlayerConnected(id) then return false, nil end
        local ok, ped = sampGetCharHandleBySampPlayerId(id)
        if ok and doesCharExist(ped) then return true, ped end
        return false, nil
    end

    local function getPlayerPosition(id)
        local ok, ped = getPlayerPed(id)
        if not ok then return nil end
        local x, y, z = getCharCoordinates(ped)
        return {x = x, y = y, z = z}
    end

    local function distance3d(a, b)
        local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
        return math.sqrt(dx * dx + dy * dy + dz * dz)
    end

    local function getLocalPosition()
        local x, y, z = getCharCoordinates(PLAYER_PED)
        return {x = x, y = y, z = z}
    end

    local function getRefPosition()
        if watching and targetId >= 0 then
            local pos = getPlayerPosition(targetId)
            if pos then return pos end
        end
        return getLocalPosition()
    end

    local function isInParserRadius(id)
        if not settings.radiusEnabled[0] then return true end
        local pos = getPlayerPosition(id)
        if not pos then return false end
        return distance3d(getRefPosition(), pos) <= math.max(1, settings.radius[0])
    end

    local function clearData()
        chatLines = {}
        bubbles = {}
    end

    local function updateFont()
        if font then renderReleaseFont(font) end
        local size = math.max(6, math.min(24, settings.fontSize[0]))
        font = renderCreateFont('Trebuchet MS', size, 5)
    end

    local function savePlayerWatchSettings()
        cfg.main.pwChatEnabled = settings.chatEnabled[0]
        cfg.main.pwSampChatEnabled = settings.sampChatEnabled[0]
        cfg.main.pwOverheadEnabled = settings.overheadEnabled[0]
        cfg.main.pwRadiusEnabled = settings.radiusEnabled[0]
        cfg.main.pwRadius = settings.radius[0]
        cfg.main.pwMaxLines = settings.maxLines[0]
        cfg.main.pwLineSpace = settings.lineSpace[0]
        cfg.main.pwFontSize = settings.fontSize[0]
        cfg.main.pwShowId = settings.showId[0]
        cfg.main.pwShowNick = settings.showNick[0]
        cfg.main.pwShowDistance = settings.showDistance[0]
        cfg.main.pwOverheadDuration = settings.overheadDuration[0]
        cfg.main.pwAutoUpdate = settings.autoUpdate[0]
        cfg.main.pwUpdateKey = settings.updateKey[0]
        cfg.main.pwCamDistance = settings.camDistance[0]
        cfg.main.pwCamHeight = settings.camHeight[0]
        cfg.main.pwCamSmooth = settings.camSmooth[0]
        cfg.main.pwBlacklistWords = table.concat(blacklistWords, '|')
        cfg.main.pwChatX, cfg.main.pwChatY = chatX, chatY
        save()
    end

    local function getTargetVehicle(ped)
        if not isCharInAnyCar(ped) then return nil end
        local car = storeCarCharIsInNoSave(ped)
        if car and car ~= 0 and doesVehicleExist(car) then return car end
        return nil
    end

    -- Используем штатную камеру GTA и для пешей цели, и для игрока в транспорте.
    -- Игра сама выбирает корректный ракурс относительно автомобиля,
    -- а мышь и колёсико остаются под её управлением. Наведение выполняется
    -- только при старте/ручном обновлении/возвращении цели в стрим,
    -- поэтому управление камерой не перезаписывается каждый кадр.
    local function updateCamera()
        if not watching or targetId < 0 then return false end
        local ok, ped = getPlayerPed(targetId)
        if not ok then return false end
        setCameraInFrontOfChar(ped)
        return true
    end

    -- Меняем дистанцию штатной камеры GTA, не трогая её угол:
    -- мышь продолжает свободно вращать камеру после setCameraInFrontOfChar.
    -- Для машины используется штатный script-зум автомобиля, а не индекс m_nCarZoom.
    local function applyCameraDistance()
        if not watching or targetId < 0 then return end
        local ok, ped = getPlayerPed(targetId)
        if not ok then return end

        if isCharInAnyCar(ped) then
            if carCameraZoomValue == nil then
                carCameraZoomValue = getInitialCarZoomValue()
            end
            -- Камера может работать и в режиме педа (локальный игрок пешком),
            -- и в режиме авто, поэтому задаём оба зума одновременно.
            memory.setuint8(cameraAddress + 0x38, 1)
            memory.setuint8(cameraAddress + 0x39, 1)
            memory.setfloat(cameraAddress + 0xD4, cameraDistance)
            memory.setfloat(cameraAddress + 0xD8, cameraDistance)
            memory.setfloat(cameraAddress + 0xC4, carCameraZoomValue)
            return
        end

        carCameraZoomValue = nil
        memory.setuint8(cameraAddress + 0x38, 1)
        memory.setuint8(cameraAddress + 0x39, 0)
        memory.setfloat(cameraAddress + 0xD4, cameraDistance)
        memory.setfloat(cameraAddress + 0xD8, cameraDistance)
    end

    function M.onWindowMessage(msg, wparam, lparam)
        if not watching or targetId < 0 or msg ~= 0x020A or sampIsCursorActive() or inputBlocked() then return end
        local targetOk, targetPed = getPlayerPed(targetId)
        local targetInVehicle = targetOk and getTargetVehicle(targetPed) ~= nil

        local delta = bit.rshift(bit.band(tonumber(wparam) or 0, 0xFFFF0000), 16)
        if delta >= 32768 then delta = delta - 65536 end
        if delta == 0 then return end

        if targetInVehicle then
            if carCameraZoomValue == nil then
                carCameraZoomValue = getInitialCarZoomValue()
            end
            -- Колёсико двигает сразу оба зума: автомобильный и пеший.
            carCameraZoomValue = math.max(0.05, math.min(15.0,
                carCameraZoomValue - (delta / 120) * carCameraWheelStep))
            cameraDistance = math.max(1, math.min(70, cameraDistance - (delta / 120) * cameraWheelStep))
            settings.camDistance[0] = math.floor(cameraDistance + 0.5)
            cfg.main.pwCamDistance = cameraDistance
            applyCameraDistance()
            save()
            consumeWindowMessage(true, false)
            return
        end

        cameraDistance = math.max(1, math.min(70, cameraDistance - (delta / 120) * cameraWheelStep))
        settings.camDistance[0] = math.floor(cameraDistance + 0.5)
        cfg.main.pwCamDistance = cameraDistance
        applyCameraDistance()
        save()
        consumeWindowMessage(true, false)
    end

    local function stopWatch(reason, silent)
        if watching then
            carCameraZoomValue = nil
            watching = false
            targetId = -1
            streamWaitToken = streamWaitToken + 1
            if type(restoreCameraJumpcut) == 'function' then
                restoreCameraJumpcut()
            elseif type(restoreCamera) == 'function' then
                restoreCamera()
            end
            if type(setCameraBehindPlayer) == 'function' then
                setCameraBehindPlayer()
            end
            restoreCameraZoomFlags()
            clearData()
            if not silent and reason then notify(reason) end
        end
    end

    local function startWatch(id)
        carCameraZoomValue = nil
        id = tonumber(id)
        if not id or id < 0 or id > 999 then
            notify('Использование: /sp [ID]')
            return
        end
        if not sampIsPlayerConnected(id) then
            notify('Игрок с таким ID не подключен.')
            return
        end
        local ok = getPlayerPed(id)
        if not ok then
            notify('Игрок не находится в зоне стрима.')
            return
        end
        clearData()
        saveCameraZoomFlags()
        watching = true
        targetId = id
        updateCamera(true)
        applyCameraDistance()
        local mode = settings.autoUpdate[0] and 'автонаведение при возвращении цели в стрим' or ('мышь/колёсико свободны, ручное наведение: ' .. keyName(settings.updateKey[0]))
        notify('Слежка за ' .. sampGetPlayerNickname(id) .. ' [' .. id .. '] включена (' .. mode .. '). Shift — выход.')
    end

    local function addChatLine(id, color, sentAt, text)
        local nick = sampGetPlayerNickname(id)
        local playerColor = sampGetPlayerColor(id)
        local nickHex = string.sub(bit.tohex(playerColor), 3, 8)
        local textHex = string.sub(bit.tohex(color), 1, 6)
        local prefix = ''
        if settings.showNick[0] then prefix = '{' .. nickHex .. '}' .. nick end
        if settings.showId[0] then
            if prefix ~= '' then prefix = prefix .. ' ' end
            prefix = prefix .. '{FFFFFF}[' .. id .. ']'
        end
        local identity = prefix ~= '' and (prefix .. ': ') or ''
        chatLines[#chatLines + 1] = '{FFFFFF}[' .. sentAt .. '] ' .. identity .. '{' .. textHex .. '}' .. text
        while #chatLines > 100 do table.remove(chatLines, 1) end
    end

    function M.onPlayerChatBubble(playerId, color, distance, duration, text)
        if not watching or not sampIsPlayerConnected(playerId) then return end
        if not isInParserRadius(playerId) then return end

        -- Чёрный список влияет только на визуальный вывод PlayerWatch:
        -- само событие Bubble Chat не отменяется и не блокируется.
        local hiddenFromDisplay = isBlacklisted(text)
        local sentAt = os.date('%H:%M:%S')
        if not hiddenFromDisplay then
            addChatLine(playerId, color, sentAt, text)
            if settings.sampChatEnabled[0] then
                -- Используем ту же строку: время первым, затем ник/ID и текст.
                sampAddChatMessage(chatLines[#chatLines], -1)
            end
            local ok = getPlayerPed(playerId)
            if ok then
                bubbles[playerId] = {
                    text = text,
                    sentAt = sentAt,
                    color = bit.bor(bit.band(color, 0xFFFFFF), 0xFF000000),
                    expires = os.clock() * 1000 + math.max(1000, math.min(settings.overheadDuration[0], 15000)),
                    distance = distance or 0
                }
            end
        end
    end

    function M.onPlayerStreamIn(id)
        if watching and id == targetId then
            streamWaitToken = streamWaitToken + 1
            local token = streamWaitToken
            lua_thread.create(function()
                wait(250)
                if watching and targetId == id and token == streamWaitToken and settings.autoUpdate[0] then
                    updateCamera()
                    applyCameraDistance()
                end
            end)
        end
    end

    function M.onPlayerStreamOut(id)
        bubbles[id] = nil
        if watching and id == targetId then
            streamWaitToken = streamWaitToken + 1
            local token = streamWaitToken
            lua_thread.create(function()
                wait(2500)
                if watching and targetId == id and token == streamWaitToken then
                    stopWatch('Игрок покинул зону стрима. Слежка выключена.')
                end
            end)
        end
    end

    function M.onPlayerQuit(id)
        bubbles[id] = nil
        if watching and id == targetId then
            stopWatch('Игрок вышел с сервера. Слежка выключена.')
        end
    end

    function M.onSendSpawn()
        if watching then stopWatch('После респавна слежка выключена.') end
    end

    function M.drawChat()
        if not font or not settings.chatEnabled[0] then return end
        if not watching and not editingPosition then return end
        local x, y = chatX, chatY
        if editingPosition then
            x, y = getCursorPos()
            if wasKeyPressed(1) then
                chatX, chatY = x, y
                editingPosition = false
                savePlayerWatchSettings()
            end
        end
        renderFontDrawText(font, cp('Bubble Chat — зона стрима:'), x, y, 0xAAFFFFFF, 0x90000000)
        y = y + settings.lineSpace[0]
        local first = math.max(1, #chatLines - math.max(1, settings.maxLines[0]) + 1)
        for i = first, #chatLines do
            renderFontDrawText(font, chatLines[i], x, y, 0xFFFFFFFF, 0x90000000)
            y = y + settings.lineSpace[0]
        end
    end

    function M.drawBubbles()
        if not watching or not settings.overheadEnabled[0] or not font then return end
        local now = os.clock() * 1000
        local ref = getRefPosition()
        for id, data in pairs(bubbles) do
            if now > data.expires or not sampIsPlayerConnected(id) then
                bubbles[id] = nil
            else
                local ok, ped = getPlayerPed(id)
                if ok then
                    local x, y, z = getCharCoordinates(ped)
                    local dist = distance3d(ref, {x = x, y = y, z = z})
                    local zz = z + 1.05
                    if isPointOnScreen(x, y, zz, 0) then
                        local sx, sy = convert3DCoordsToScreen(x, y, zz)
                        local prefix = ''
                        if settings.showNick[0] then prefix = sampGetPlayerNickname(id) end
                        if settings.showId[0] then
                            if prefix ~= '' then prefix = prefix .. ' ' end
                            prefix = prefix .. '[' .. id .. ']'
                        end
                        local distText = ''
                        if settings.showDistance[0] then distText = string.format(' (%.0fm)', dist) end
                        local identity = prefix ~= '' and (prefix .. ': ') or ''
                        local line = '[' .. data.sentAt .. '] ' .. identity .. data.text .. distText
                        local width = renderGetFontDrawTextLength(font, line)
                        renderFontDrawText(font, line, sx - width / 2, sy, data.color, 0x90000000)
                    end
                end
            end
        end
    end

    function M.tick()
        if watching then
            -- Не обновляем направление камеры каждый кадр: GTA должна сама
            -- сопровождать пед/автомобиль и принимать вращение мышью.
            applyCameraDistance()
        end
        if bindingKey then
            for key = 3, 254 do
                if wasKeyPressed(key) then
                    if key == 27 then
                        bindingKey = false
                        notify('Назначение клавиши отменено.')
                    elseif key ~= 16 and key ~= 160 and key ~= 161 then
                        settings.updateKey[0] = key
                        bindingKey = false
                        savePlayerWatchSettings()
                        notify('Клавиша обновления слежки: ' .. keyName(key))
                    end
                    return
                end
            end
        elseif watching then
            if not inputBlocked() and wasKeyPressed(16) then
                stopWatch('Слежка остановлена.')
            else
                local ok = getPlayerPed(targetId)
                if not ok then
                    if not sampIsPlayerConnected(targetId) then
                        stopWatch('Игрок недоступен. Слежка выключена.')
                    end
                elseif not inputBlocked() and not sampIsCursorActive() and wasKeyPressed(settings.updateKey[0]) then
                    -- Ручное повторное наведение по назначенной клавише.
                    -- В остальное время мышь и колёсико остаются под управлением GTA.
                    updateCamera()
                    applyCameraDistance()
                end
            end
        end
    end

    function M.isWatching()
        return watching
    end

    function M.syncConfig()
        cfg.main.pwChatEnabled = settings.chatEnabled[0]
        cfg.main.pwSampChatEnabled = settings.sampChatEnabled[0]
        cfg.main.pwOverheadEnabled = settings.overheadEnabled[0]
        cfg.main.pwRadiusEnabled = settings.radiusEnabled[0]
        cfg.main.pwRadius = settings.radius[0]
        cfg.main.pwMaxLines = settings.maxLines[0]
        cfg.main.pwLineSpace = settings.lineSpace[0]
        cfg.main.pwFontSize = settings.fontSize[0]
        cfg.main.pwShowId = settings.showId[0]
        cfg.main.pwShowNick = settings.showNick[0]
        cfg.main.pwShowDistance = settings.showDistance[0]
        cfg.main.pwOverheadDuration = settings.overheadDuration[0]
        cfg.main.pwAutoUpdate = settings.autoUpdate[0]
        cfg.main.pwUpdateKey = settings.updateKey[0]
        cfg.main.pwCamDistance = settings.camDistance[0]
        cfg.main.pwCamHeight = settings.camHeight[0]
        cfg.main.pwCamSmooth = settings.camSmooth[0]
        cfg.main.pwBlacklistWords = table.concat(blacklistWords, '|')
        cfg.main.pwChatX, cfg.main.pwChatY = chatX, chatY
    end

    function M.drawSettingsPage()
        imgui.Text('PLAYER WATCH + BUBBLE CHAT')
        imgui.TextWrapped('Слежка за игроком и перехват Bubble Chat в зоне стрима. Камера управляется штатно мышью и колёсиком. Команды: /sp ID, /spoff, /spauto.')
        imgui.Separator()
        imgui.Text('СЛЕЖКА ЗА ИГРОКОМ')
        imgui.Text('Текущая цель: ' .. (watching and (sampGetPlayerNickname(targetId) .. ' [' .. targetId .. ']') or 'нет'))
        if imgui.Button('Остановить слежку', imgui.ImVec2(-1, 28)) then stopWatch('Слежка выключена.') end
        if imgui.Checkbox('Автообновление камеры', settings.autoUpdate) then
            savePlayerWatchSettings()
            if watching and settings.autoUpdate[0] then updateCamera(); applyCameraDistance() end
        end
        imgui.TextWrapped('Пешком используется штатная камера GTA. В машине камера сопровождает автомобиль штатно; мышь вращает обзор, колесо зума обрабатывает сама GTA. При выходе из машины возвращается штатная камера.')
        local keyLabel = bindingKey and 'Нажми клавишу... (Esc — отмена)'
            or ('Клавиша обновления: ' .. keyName(settings.updateKey[0]))
        if imgui.Button(keyLabel, imgui.ImVec2(-1, 28)) then bindingKey = true end
        imgui.Separator()
        imgui.Text('BUBBLE CHAT')
        if imgui.Checkbox('Отображать сообщения в чате (экран PlayerWatch)', settings.chatEnabled) then savePlayerWatchSettings() end
        if imgui.Checkbox('Дублировать сообщения в стандартном чате SA-MP', settings.sampChatEnabled) then savePlayerWatchSettings() end
        if imgui.Checkbox('Дублировать текст над игроками', settings.overheadEnabled) then savePlayerWatchSettings() end
        if imgui.Checkbox('Ограничить парсер радиусом', settings.radiusEnabled) then savePlayerWatchSettings() end
        if imgui.SliderInt('Радиус парсера (м)', settings.radius, 10, 500) then savePlayerWatchSettings() end
        if imgui.SliderInt('Количество строк чата', settings.maxLines, 1, 30) then savePlayerWatchSettings() end
        if imgui.SliderInt('Интервал строк', settings.lineSpace, 10, 30) then savePlayerWatchSettings() end
        if imgui.SliderInt('Размер шрифта', settings.fontSize, 6, 24) then updateFont(); savePlayerWatchSettings() end
        if imgui.SliderInt('Время текста над игроком (мс)', settings.overheadDuration, 1000, 15000) then savePlayerWatchSettings() end
        if imgui.Checkbox('Показывать ник', settings.showNick) then savePlayerWatchSettings() end
        imgui.SameLine()
        if imgui.Checkbox('Показывать ID', settings.showId) then savePlayerWatchSettings() end
        if imgui.Checkbox('Показывать расстояние', settings.showDistance) then savePlayerWatchSettings() end
        imgui.Separator()
        imgui.Text('ЧЁРНЫЙ СПИСОК СЛОВ ДЛЯ BUBBLE CHAT')
        imgui.TextWrapped('Скрывает совпавшие сообщения в чате PlayerWatch, стандартном чате SA-MP и над головой игрока. Само событие сообщения не блокируется. Регистр не учитывается.')
        imgui.InputText('Слово или фраза', blacklistBuffer, ffi.sizeof(blacklistBuffer))
        imgui.SameLine()
        if imgui.Button('Добавить##pwblacklist', imgui.ImVec2(100, 0)) then
            local word = ffi.string(blacklistBuffer):gsub('^%s+', ''):gsub('%s+$', '')
            if word ~= '' then
                word = cp(word)
                local duplicate = false
                local candidate = lowerText(word)
                for _, existing in ipairs(blacklistWords) do
                    if lowerText(existing) == candidate then duplicate = true; break end
                end
                if not duplicate then
                    blacklistWords[#blacklistWords + 1] = word
                    saveBlacklistWords()
                end
                ffi.fill(blacklistBuffer, ffi.sizeof(blacklistBuffer))
            end
        end
        if #blacklistWords == 0 then
            imgui.TextDisabled('Список пуст.')
        else
            for i = 1, #blacklistWords do
                imgui.Text(u8:decode(blacklistWords[i]) .. '##pwbltext' .. i)
                imgui.SameLine()
                if imgui.SmallButton('Удалить##pwbl' .. i) then
                    table.remove(blacklistWords, i)
                    saveBlacklistWords()
                    break
                end
            end
        end
        if imgui.Button('Изменить положение чата', imgui.ImVec2(-1, 28)) then
            editingPosition = true
            ui.show[0] = false
            notify('Перетащи курсор и нажми ЛКМ для сохранения позиции чата.')
        end
        if imgui.Button('Сохранить настройки PlayerWatch', imgui.ImVec2(-1, 30)) then
            updateFont()
            savePlayerWatchSettings()
            notify('Настройки PlayerWatch сохранены.')
        end
        if imgui.Button('Назад к функциям', imgui.ImVec2(-1, 32)) then menuPage = 'home' end
    end

    function M.init()
        loadBlacklistWords()
        updateFont()
        addEventHandler('onWindowMessage', M.onWindowMessage)
        sampRegisterChatCommand('sp', function(arg)
            if arg == nil or arg == '' then
                notify('Использование: /sp [ID]')
                return
            end
            startWatch(arg)
        end)
        sampRegisterChatCommand('spmenu', function()
            if ui.show[0] and menuPage == 'playerwatch' then
                ui.show[0] = false
            else
                ui.show[0] = true
                menuPage = 'playerwatch'
            end
        end)
        sampRegisterChatCommand('spoff', function()
            if watching then stopWatch('Слежка выключена.') else notify('Слежка сейчас не активна.') end
        end)
        sampRegisterChatCommand('spauto', function()
            settings.autoUpdate[0] = not settings.autoUpdate[0]
            savePlayerWatchSettings()
            if watching and settings.autoUpdate[0] then updateCamera(); applyCameraDistance() end
            notify(settings.autoUpdate[0] and 'Камера: автонаведение при возвращении цели в стрим.' or ('Камера: свободное управление, ручное наведение — ' .. keyName(settings.updateKey[0]) .. '.'))
        end)
        notify('Модуль загружен. /sp ID — слежка, /spmenu — настройки, /spauto — авто/ручной режим, Shift — выход.')
    end

    function M.shutdown()
        stopWatch(nil, true)
        if font then renderReleaseFont(font); font = nil end
    end

    return M
end)()


-- ============================================================================
-- CHARACTER / MOVEMENT EXTRAS
-- Fast Anim, All Skills, Quick Turn и Bunny Hop из Stop Whining.
-- ============================================================================
local movementExtras = (function()
    local M = {}
    local statIds = {70, 71, 72, 76, 77, 78, 79}
    local savedStats = nil
    local skillsApplied = false
    local fastAnimWasEnabled = false
    local quickTurnPed = nil
    local quickTurnOriginal = nil
    local animationNames = {
        'WALK_PLAYER', 'GUNCROUCHFWD', 'GUNCROUCHBWD', 'GUNMOVE_BWD',
        'GUNMOVE_FWD', 'GUNMOVE_L', 'GUNMOVE_R', 'RUN_GANG1', 'JOG_FEMALEA',
        'JOG_MALEA', 'RUN_CIVI', 'RUN_CSAW', 'RUN_FAT', 'RUN_FATOLD',
        'RUN_OLD', 'RUN_ROCKET', 'RUN_WUZI', 'SPRINT_WUZI', 'WALK_ARMED',
        'WALK_CIVI', 'WALK_CSAW', 'WALK_DRUNK', 'WALK_FAT', 'WALK_FATOLD',
        'WALK_GANG1', 'WALK_GANG2', 'WALK_OLD', 'WALK_SHUFFLE', 'WALK_START',
        'WALK_START_ARMED', 'WALK_START_CSAW', 'WALK_START_ROCKET', 'WALK_WUZI',
        'WOMAN_WALKBUSY', 'WOMAN_WALKFATOLD', 'WOMAN_WALKNORM',
        'WOMAN_WALKOLD', 'WOMAN_RUNFATOLD', 'WOMAN_WALKPRO',
        'WOMAN_WALKSEXY', 'WOMAN_WALKSHOP', 'RUN_1ARMED', 'RUN_ARMED',
        'RUN_PLAYER', 'WALK_ROCKET', 'CLIMB_IDLE', 'MUSCLESPRINT',
        'CLIMB_PULL', 'CLIMB_STAND', 'CLIMB_STAND_FINISH', 'SWIM_BREAST',
        'SWIM_CRAWL', 'SWIM_DIVE_UNDER', 'SWIM_GLIDE', 'MUSCLERUN',
        'WOMAN_RUN', 'WOMAN_RUNBUSY', 'WOMAN_RUNPANIC', 'WOMAN_RUNSEXY',
        'SPRINT_CIVI', 'SPRINT_PANIC', 'SWAT_RUN', 'FATSPRINT'
    }

    local function restoreSkills()
        if skillsApplied and savedStats then
            for i, statId in ipairs(statIds) do
                if savedStats[i] ~= nil then
                    registerIntStat(statId, savedStats[i])
                end
            end
        end
        savedStats = nil
        skillsApplied = false
    end

    local function updateSkills()
        if ui.fullSkills[0] then
            if not skillsApplied then
                savedStats = {}
                for i, statId in ipairs(statIds) do
                    savedStats[i] = getIntStat(statId)
                end
                skillsApplied = true
            end
            for _, statId in ipairs(statIds) do
                registerIntStat(statId, 1000)
            end
        elseif skillsApplied then
            restoreSkills()
        end
    end

    local function writeQuickTurn(ptr, value)
        if ptr and ptr ~= 0 then
            pcall(writeMemory, ptr + 0x560, 4, representFloatAsInt(value), false)
        end
    end

    local function updateQuickTurn()
        local ptr = getCharPointer(PLAYER_PED)
        if not ptr or ptr == 0 then return end

        if ui.quickTurn[0] then
            if quickTurnPed ~= ptr then
                if quickTurnPed then
                    writeQuickTurn(quickTurnPed, quickTurnOriginal or 7.5)
                end
                quickTurnPed = ptr
                quickTurnOriginal = representIntAsFloat(readMemory(ptr + 0x560, 4, false))
            end
            writeQuickTurn(ptr, ui.quickTurnSpeed[0])
        elseif quickTurnPed then
            writeQuickTurn(quickTurnPed, quickTurnOriginal or 7.5)
            quickTurnPed, quickTurnOriginal = nil, nil
        end
    end

    function M.tick()
        updateSkills()
        updateQuickTurn()

        if ui.fastAnim[0] then
            for _, anim in ipairs(animationNames) do
                setCharAnimSpeed(PLAYER_PED, anim, ui.fastAnimSpeed[0])
            end
            setPlayerNeverGetsTired(PLAYER_HANDLE, true)
            fastAnimWasEnabled = true
        elseif fastAnimWasEnabled then
            for _, anim in ipairs(animationNames) do
                setCharAnimSpeed(PLAYER_PED, anim, 1.0)
            end
            setPlayerNeverGetsTired(PLAYER_HANDLE, false)
            fastAnimWasEnabled = false
        end
    end

    function M.onSendPlayerSync(data)
        if ui.bunnyHop[0] and bit.band(data.keysData, 0x28) == 0x28 then
            data.keysData = bit.bxor(data.keysData, 0x20)
        end
    end

    function M.shutdown()
        restoreSkills()
        if quickTurnPed then
            writeQuickTurn(quickTurnPed, quickTurnOriginal or 7.5)
            quickTurnPed, quickTurnOriginal = nil, nil
        end
        if fastAnimWasEnabled then
            for _, anim in ipairs(animationNames) do
                pcall(setCharAnimSpeed, PLAYER_PED, anim, 1.0)
            end
            pcall(setPlayerNeverGetsTired, PLAYER_HANDLE, false)
            fastAnimWasEnabled = false
        end
    end

    return M
end)()

-- ============================================================================
-- RAPIDFIRE
-- Меняет интервалы анимации выстрела в CWeaponInfo для всех трёх уровней навыка.
-- Работает с кастомными скинами оружия, если они используют стандартный weapon ID.
-- ============================================================================
local rapidFire = (function()
    local M = {}
    local weaponInfoFn = nil
    local original = nil
    local appliedSignature = nil
    local cdefOk = pcall(ffi.cdef, [[
        typedef struct UberTools_CWeaponInfo {
            int m_iWeaponFire;
            float m_fTargetRange;
            float m_fWeaponRange;
            int m_dwModelId1;
            int m_dwModelId2;
            unsigned int m_dwSlot;
            int m_iWeaponFlags;
            unsigned int m_dwAnimGroup;
            unsigned short m_wAmmoClip;
            unsigned short m_wDamage;
            float m_vFireOffset_x;
            float m_vFireOffset_y;
            float m_vFireOffset_z;
            unsigned int m_dwSkillLevel;
            unsigned int m_dwReqStatLevel;
            float m_fAccuracy;
            float m_fMoveSpeed;
            float m_fAnimLoopStart;
            float m_fAnimLoopEnd;
            float m_fAnimLoopFire;
            float m_fAnimLoop2Start;
            float m_fAnimLoop2End;
            float m_fAnimLoop2Fire;
        } UberTools_CWeaponInfo;
    ]])

    -- Даже если cdef сообщает о повторном typedef после перезагрузки скрипта,
    -- тип уже может существовать в FFI, поэтому cast пробуем в любом случае.
    pcall(function()
        weaponInfoFn = ffi.cast('UberTools_CWeaponInfo* (__cdecl*)(int, int)', 0x743C60)
    end)

    local function getWeaponInfo(id, skill)
        if not weaponInfoFn then return nil end
        local ptr = weaponInfoFn(id, skill)
        if ptr == nil then return nil end
        return ptr
    end

    local function restore()
        if original then
            for _, entry in ipairs(original) do
                local w = getWeaponInfo(entry.id, entry.skill)
                if w then
                    w.m_fAccuracy = entry.accuracy
                    w.m_fAnimLoopStart = entry.animLoopStart
                    w.m_fAnimLoopEnd = entry.animLoopEnd
                    w.m_fAnimLoop2Start = entry.animLoop2Start
                    w.m_fAnimLoop2End = entry.animLoop2End
                end
            end
        end
        original = nil
        appliedSignature = nil
    end

    local function currentSignature()
        local values = {ui.rapidFireAll[0] and 'all' or 'selected', string.format('%.3f', ui.rapidFireAllMultiplier[0])}
        for _, weapon in ipairs(rapidFireWeaponDefs) do
            values[#values + 1] = tostring(ui.rapidFireWeaponEnabled[weapon.id][0])
            values[#values + 1] = string.format('%.3f', ui.rapidFireWeaponMultiplier[weapon.id][0])
        end
        return table.concat(values, ':')
    end

    local function apply()
        if not weaponInfoFn then return end
        local changes = {}
        for _, weapon in ipairs(rapidFireWeaponDefs) do
            local enabled = ui.rapidFireAll[0] or ui.rapidFireWeaponEnabled[weapon.id][0]
            if enabled then
                local multiplier = ui.rapidFireAll[0] and ui.rapidFireAllMultiplier[0] or ui.rapidFireWeaponMultiplier[weapon.id][0]
                multiplier = math.max(1.0, math.min(20.0, multiplier))
                for skill = 0, 2 do
                    local w = getWeaponInfo(weapon.id, skill)
                    if w then
                        local entry = {
                            id = weapon.id, skill = skill,
                            accuracy = tonumber(w.m_fAccuracy),
                            animLoopStart = tonumber(w.m_fAnimLoopStart),
                            animLoopEnd = tonumber(w.m_fAnimLoopEnd),
                            animLoop2Start = tonumber(w.m_fAnimLoop2Start),
                            animLoop2End = tonumber(w.m_fAnimLoop2End),
                            animLoopFire = tonumber(w.m_fAnimLoopFire),
                            animLoop2Fire = tonumber(w.m_fAnimLoop2Fire)
                        }
                        original[#original + 1] = entry
                        local mul = 1.0 / multiplier
                        if weapon.id ~= 25 and weapon.id ~= 26 and weapon.id ~= 27 then
                            w.m_fAccuracy = entry.accuracy / (mul * 1.4)
                        end
                        w.m_fAnimLoopStart = entry.animLoopFire - (entry.animLoopFire - entry.animLoopStart) * mul
                        w.m_fAnimLoop2Start = entry.animLoop2Fire - (entry.animLoop2Fire - entry.animLoop2Start) * mul
                        w.m_fAnimLoopEnd = entry.animLoopFire + (entry.animLoopEnd - entry.animLoopFire) * mul
                        w.m_fAnimLoop2End = entry.animLoop2Fire + (entry.animLoop2End - entry.animLoop2Fire) * mul
                    end
                end
            end
        end
    end

    function M.tick()
        if not ui.rapidFire[0] or not isPlayerPlaying(PLAYER_HANDLE) then
            if original then restore() end
            return
        end
        local signature = currentSignature()
        if signature ~= appliedSignature then
            restore()
            original = {}
            apply()
            if #original == 0 then original = nil end
            appliedSignature = signature
        end
    end

    function M.shutdown()
        restore()
    end

    return M
end)()

local function parseKeybind(value, fallback)
    local result = {}
    if type(value) == 'number' then return {value} end
    if type(value) == 'string' then
        if value == '' then return {} end
        for part in value:gmatch('[^+]+') do
            local n = tonumber(part)
            if n and n >= 1 and n <= 255 then result[#result + 1] = math.floor(n) end
        end
    end
    if #result == 0 then result[1] = fallback end
    return result
end
-- [CORE / INPUT] Общий разбор, сохранение и опрос сочетаний клавиш.
local function saveKeybind(bind)
    return table.concat(bind, '+')
end
local keys = {
    menu = parseKeybind(cfg.main.menuKey, 0x79), air = parseKeybind(cfg.main.airKey, 0xA1),
    god = parseKeybind(cfg.main.godKey, 0x47),
    jump = parseKeybind(cfg.main.jumpKey, 0x42), ramp = parseKeybind(cfg.main.rampKey, 0x74),
    speedHack = parseKeybind(cfg.main.speedHackKey, 18),
    -- ClickWarp: разобранный биндинг для keybindJustPressed().
    clickWarp = parseKeybind(cfg.main.clickWarpKey, 0x7B),
    clearStand = parseKeybind(cfg.main.clearAnimStandKey, 0x58), clearVehicle = parseKeybind(cfg.main.clearAnimVehicleKey, 0x58),
    clearFreeze = parseKeybind(cfg.main.clearAnimFreezeKey, 0x5A), cameraLock = parseKeybind(cfg.main.cameraLockKey, 0xA6),
    attachTrailer = parseKeybind(cfg.main.attachTrailerKey, 0x4A), noCollisionCar = parseKeybind(cfg.main.noCollisionCarKey, 0x4E),
    reload = parseKeybind(cfg.main.reloadKey, 0x45),
    cutBrake = parseKeybind(cfg.main.cutBrakeKey, 0x4B), flatTires = parseKeybind(cfg.main.flatTiresKey, nil),
    activeFlip = parseKeybind(cfg.main.activeFlipKey, 0x2E),
    quickExit = parseKeybind(cfg.main.quickExitKey, 0x54), wallhack = parseKeybind(cfg.main.wallhackKey, 0x47),
    antiMask = parseKeybind(cfg.main.antiMaskKey, nil),
    engineOff = parseKeybind(cfg.main.engineOffKey, nil),
    shootingLock = parseKeybind(cfg.main.shootingLockKey, 0x4C),
    shootingPlayers = parseKeybind(cfg.main.shootingPlayersKey, 0x48),
    suicide = parseKeybind(cfg.main.suicideKey, 0x5A),
    carInfo = parseKeybind(cfg.main.carInfoKey, 0x30),
    testDriveExit = parseKeybind(cfg.main.testDriveExitKey, 0x46),
    delStream = parseKeybind(cfg.main.delStreamKey, 0x44),
    intentionalKick = parseKeybind(cfg.main.intentionalKickKey, nil),
    crashMe = parseKeybind(cfg.main.crashMeKey, nil),
    scoreboard = parseKeybind(cfg.main.scoreboardKey, 9),
    -- Режим погони: по умолчанию без клавиши (только через меню).
    copchase = parseKeybind(cfg.main.copchaseKey, nil)
}
if #keys.menu == 0 then keys.menu = {0x79} end -- F10 по умолчанию, меню всегда открывается по клавише
if cfg.main.carInfoKey == '18+48' then keys.carInfo = {} end -- убрать старый дефолт ALT+0
local keyPressedState = {}
keyPressedState.blockedUntilRelease = {}
local capture = nil
local captureIgnoreUntilRelease = false

-- [CORE / INPUT / ACTIVATION CONDITIONS] Индивидуальные ограничения для каждого бинда.
-- По умолчанию блокируем активацию в чате и диалоге; проверка курсора выключена.
keyActivationConditions = {}
keyActivationConditionIds = {
    'air', 'god', 'jump', 'ramp', 'speedHack', 'clickWarp', 'clearStand', 'clearVehicle',
    'clearFreeze', 'cameraLock', 'attachTrailer', 'noCollisionCar', 'reload', 'cutBrake',
    'flatTires', 'activeFlip', 'quickExit', 'wallhack', 'antiMask', 'engineOff',
    'shootingLock', 'shootingPlayers', 'suicide', 'carInfo', 'delStream', 'intentionalKick',
    'crashMe', 'scoreboard', 'testDriveExit', 'copchase'
}
-- Один раз снимаем галочку курсора, сохранённую в конфиге прежними версиями.
-- Дальше выбор пользователя не трогаем.
if not cfg.main.keyActivationCursorDefaultOff then
    for _, id in ipairs(keyActivationConditionIds) do
        cfg.main['keyActivation_' .. id .. '_cursor'] = false
    end
    cfg.main.keyActivationCursorDefaultOff = true
end
for _, id in ipairs(keyActivationConditionIds) do
    local defaults = {chat = true, dialog = true, vehicle = false, onFoot = false, cursor = false}
    keyActivationConditions[id] = {}
    for condition, defaultValue in pairs(defaults) do
        local configKey = 'keyActivation_' .. id .. '_' .. condition
        if cfg.main[configKey] == nil then cfg.main[configKey] = defaultValue end
        keyActivationConditions[id][condition] = imgui.new.bool(cfg.main[configKey] ~= false)
    end
end

-- Курсор Windows: инвентарь Arizona и TAB-список показывают только его,
-- методы SA-MP и MoonLoader такой курсор не видят.
ffi.cdef[[
    typedef struct { long x; long y; } UT_CURSOR_POINT;
    typedef struct { unsigned int cbSize; unsigned int flags; void* hCursor; UT_CURSOR_POINT pos; } UT_CURSORINFO;
    int __stdcall UT_GetCursorInfo(UT_CURSORINFO* info) __asm__("GetCursorInfo");
    short __stdcall UT_GetAsyncKeyState(int vKey) __asm__("GetAsyncKeyState");
]]

-- Окна UberTools, которые должны закрываться своей же клавишей, несмотря на курсор.
keyActivationOwnWindow = {}

-- Единая проверка курсора для ВСЕХ клавишных активаций.
-- В разных окнах курсор может быть поднят через SA-MP или через mimgui,
-- поэтому одной sampIsCursorActive() недостаточно.
function keyActivationCursorActive()
    -- Проверяем фактический режим курсора SA-MP двумя штатными API.
    -- В некоторых режимах sampIsCursorActive() может не отразить включённый курсор,
    -- поэтому дополнительно проверяем sampGetCursorMode(): 0 — курсор выключен.
    if type(sampIsCursorActive) == 'function' then
        local ok, active = pcall(sampIsCursorActive)
        if ok and active then return true end
    end
    if type(sampGetCursorMode) == 'function' then
        local ok, mode = pcall(sampGetCursorMode)
        if ok and tonumber(mode) and tonumber(mode) ~= 0 then return true end
    end
    -- Дополнительная проверка курсора GTA/MoonLoader, если он используется отдельно.
    if type(isCursorActive) == 'function' then
        local ok, active = pcall(isCursorActive)
        if ok and active then return true end
    end
    local info = ffi.new('UT_CURSORINFO')
    info.cbSize = ffi.sizeof(info)
    -- flags == 1 (CURSOR_SHOWING): курсор Windows виден на экране.
    if ffi.C.UT_GetCursorInfo(info) ~= 0 and info.flags == 1 then return true end
    return false
end

function keyActivationAllowed(id)
    -- Во время назначения бинда клавиши не должны запускать игровые функции.
    if capture ~= nil then return false end
    local conditions = keyActivationConditions and keyActivationConditions[id]
    if not conditions then return true end
    if conditions.chat[0] and sampIsChatInputActive() then return false end
    if conditions.dialog[0] and sampIsDialogActive() then return false end
    if conditions.vehicle[0] and isCharInAnyCar(PLAYER_PED) then return false end
    if conditions.onFoot[0] and not isCharInAnyCar(PLAYER_PED) then return false end
    local ownWindowOpen = keyActivationOwnWindow[id] and keyActivationOwnWindow[id]()
    if conditions.cursor[0] and not ownWindowOpen and keyActivationCursorActive() then return false end
    return true
end

ui.godStatusBuffer = imgui.new.char[128](tostring(cfg.main.godStatusText or 'GM CAR ВКЛЮЧЕН'))
ui.godShowStatus = imgui.new.bool(cfg.main.showGodStatus ~= false)
ui.godStatusActiveNow = false
-- Единый опрос клавиш и трёх основных кнопок мыши.
-- GetAsyncKeyState нужен для VK_LBUTTON/RBUTTON/MBUTTON: isKeyDown в MoonLoader
-- не во всех сборках возвращает состояние мыши.
local function inputKeyDown(key)
    if key == 0x01 or key == 0x02 or key == 0x04 then
        return bit.band(tonumber(ffi.C.UT_GetAsyncKeyState(key)) or 0, 0x8000) ~= 0
    end
    return isKeyDown(key)
end

local function keybindDown(id)
    local bind = keys[id]
    if not bind or #bind == 0 then return false end
    for _, key in ipairs(bind) do
        if not inputKeyDown(key) then return false end
    end
    return true
end

function keybindActivationDown(id)
    local down = keybindDown(id)
    if not down then
        keyPressedState.blockedUntilRelease[id] = nil
        return false
    end
    if not keyActivationAllowed(id) then
        keyPressedState.blockedUntilRelease[id] = true
        return false
    end
    -- Если клавишу нажали в запрещённом состоянии, удержание не активирует
    -- функцию после закрытия курсора/чата/диалога: нужно отпустить и нажать снова.
    return not keyPressedState.blockedUntilRelease[id]
end
local function keybindJustPressed(id)
    local down = keybindDown(id)
    local pressed = down and not keyPressedState[id]
    keyPressedState[id] = down
    if not down then keyPressedState.blockedUntilRelease[id] = nil end
    if pressed and not keyActivationAllowed(id) then
        keyPressedState.blockedUntilRelease[id] = true
        return false
    end
    return pressed and not keyPressedState.blockedUntilRelease[id]
end
-- ============================================================================
-- [ADDON / SCOREBOARD] Перенос исходного ImGui Scoreboard в отдельный модуль.
-- Сохранены темы, цвета, поиск, фильтры, группы, маркеры, журнал и INI-настройки.
-- ============================================================================
local scoreboard = {}
scoreboard = (function()
    local M = scoreboard
    local encoding = require 'encoding'
    local inicfg = require 'inicfg'
    local imgui = require 'imgui' -- legacy Dear ImGui API из исходного scoreboard.lua
    local vkeys = require 'vkeys'
    local bitex = require 'bitex'
    local bit = require 'bit'
    local memory = require 'memory'
    require 'SAMPFUNCS'
    local u8 = setmetatable({decode = function(_, value) return encoding.UTF8:decode(value) end}, {__call = function(_, value) return value end})
    local notf
    if doesFileExist(getWorkingDirectory() .. "\\imgui_notf.lua") then notf = import 'imgui_notf.lua' end

local scoreboardEvents = {}
local drawScoreboardPlayer -- forward declaration: OnDrawFrame uses this function before its definition
local getPlayerSGroup -- forward declaration: OnDrawFrame uses this function before its definition


local russian_characters = {
	[168] = 'Ё', [184] = 'ё', [192] = 'А', [193] = 'Б', [194] = 'В', [195] = 'Г', [196] = 'Д', [197] = 'Е', [198] = 'Ж', [199] = 'З', [200] = 'И', [201] = 'Й', [202] = 'К', [203] = 'Л', [204] = 'М', [205] = 'Н', [206] = 'О', [207] = 'П', [208] = 'Р', [209] = 'С', [210] = 'Т', [211] = 'У', [212] = 'Ф', [213] = 'Х', [214] = 'Ц', [215] = 'Ч', [216] = 'Ш', [217] = 'Щ', [218] = 'Ъ', [219] = 'Ы', [220] = 'Ь', [221] = 'Э', [222] = 'Ю', [223] = 'Я', [224] = 'а', [225] = 'б', [226] = 'в', [227] = 'г', [228] = 'д', [229] = 'е', [230] = 'ж', [231] = 'з', [232] = 'и', [233] = 'й', [234] = 'к', [235] = 'л', [236] = 'м', [237] = 'н', [238] = 'о', [239] = 'п', [240] = 'р', [241] = 'с', [242] = 'т', [243] = 'у', [244] = 'ф', [245] = 'х', [246] = 'ц', [247] = 'ч', [248] = 'ш', [249] = 'щ', [250] = 'ъ', [251] = 'ы', [252] = 'ь', [253] = 'э', [254] = 'ю', [255] = 'я',
}
local quitReason = {
  encoding.UTF8:decode("вылетел / краш"),
  encoding.UTF8:decode("вышел из игры"),
  encoding.UTF8:decode("кикнут / забанен")
}
local themsDir = getWorkingDirectory() .. "\\resource\\scoreboard"
local allset = inicfg.load({
	set = {
		enabled = true,
		curTheme = "main",
		type = 1,
		titlebar = 0,
		streamcheck = false,
		npcshow = false,
		fontSize = 2,
		nickType = 0,
		list = 0
	},
	cheat = {
		clog = false
	}
}, "scoreboard")
local groups = inicfg.load({
	friend = {},
	admin = {},
	enemy = {}
}, "playergroupscoreboard")

-- размеры шрифта от 12 до 30
local sizesFont = {}
for i = 12, 30 do
	sizesFont[#sizesFont + 1] = tostring(i)
end
if allset.set.fontSize < 0 or allset.set.fontSize > #sizesFont - 1 then
	allset.set.fontSize = 2
end

local cfg = nil
local copColor = {
	[12] = {11},
	[6] = {29},
	[3] = {5, 19},
	[8] = {15},
	[23] = {16},
	[24] = {17},
	[25] = {18}
}
local setTable = {
	["Поле ввода / маркер"] = {
		[8] = "Без эффектов",
		[9] = "При наведении",
		[10] = "При нажатии"
	},
	["Список"] = {
		[26] = "Без эффектов",
		[27] = "При наведении",
		[28] = "При нажатии"
	},
	["Окно"] = {
		[12] = "Заголовок",
		[3] = "Фон окна",
		[6] = "Разделители",
		[1] = "Текст"
	},
	["Кнопка"] = {
		[23] = "Без эффектов",
		[24] = "При наведении",
		[25] = "При нажатии"
	}
}
local sFont = {}
local style = imgui.GetStyle()
local colors = style.Colors
local clr = imgui.Col
local ImVec4 = imgui.ImVec4
local background = nil
local bgImage = imgui.ImBool(false)

-- цвета, которые раньше были "стандартными" и не менялись из меню
local extraColors = {
	{"titleActive", "Заголовок активный", {"TitleBgActive"}},
	{"textDisabled", "Неактивный текст", {"TextDisabled"}},
	{"popup", "Всплывающие окна", {"PopupBg", "ComboBg"}},
	{"checkMark", "Галочка", {"CheckMark"}},
	{"scrollBg", "Фон прокрутки", {"ScrollbarBg"}},
	{"scrollGrab", "Ползунок", {"ScrollbarGrab"}},
	{"scrollHover", "Ползунок: навед.", {"ScrollbarGrabHovered"}},
	{"scrollActive", "Ползунок: нажат", {"ScrollbarGrabActive"}},
	{"sepHover", "Колонки: навед.", {"SeparatorHovered"}},
	{"sepActive", "Колонки: нажат", {"SeparatorActive"}},
	{"close", "Крестик", {"CloseButton"}},
	{"closeHover", "Крестик: навед.", {"CloseButtonHovered"}},
	{"closeActive", "Крестик: нажат", {"CloseButtonActive"}},
	{"textSelect", "Выделенный текст", {"TextSelectedBg"}}
}
local groupColors = {
	{"friend", "Друг", {10, 140, 10}},
	{"admin", "Админ", {230, 230, 10}},
	{"enemy", "Враг", {180, 10, 10}}
}
local baseColors = nil

-- сдвиг между номерами imgui.Col и индексами style.Colors (в этом скрипте текст = 1)
local function colorIndex(name)
	return clr[name] + (1 - clr.Text)
end

local function copyVec(c)
	return ImVec4(c.x, c.y, c.z, c.w)
end

local function refreshColors()
	if baseColors then
		for idx, v in pairs(baseColors) do
			colors[idx] = copyVec(v)
		end
	end
	for k, v in pairs(cfg.colors) do
		colors[k] = imgui.ImColor(v):GetVec4()
	end
	for k, v in pairs(copColor) do
		for _, iv in ipairs(v) do
			colors[iv] = colors[k]
		end
	end
	for _, e in ipairs(extraColors) do
		local value = cfg.extra[e[1]]
		if value then
			for _, name in ipairs(e[3]) do
				colors[colorIndex(name)] = imgui.ImColor(value):GetVec4()
			end
		end
	end
end

local function loadTheme(name)
	cfg = inicfg.load({
		colors = {
			[1] = imgui.ImColor(240, 240, 240, 240):GetU32(),
			[3] = imgui.ImColor(3, 3, 0, 230):GetU32(),
			[8] = imgui.ImColor(210, 210, 0, 100):GetU32(),
			[6] = imgui.ImColor(110, 110, 127, 127):GetU32(),
			[9] = imgui.ImColor(210, 210, 0, 140):GetU32(),
			[10] = imgui.ImColor(210, 210, 0, 70):GetU32(),
			[12] = imgui.ImColor(120, 120, 0, 232):GetU32(),
			[23] = imgui.ImColor(180, 180, 0, 163):GetU32(),
			[24] = imgui.ImColor(180, 180, 0, 100):GetU32(),
			[25] = imgui.ImColor(180, 180, 0, 100):GetU32(),
			[26] = imgui.ImColor(160, 160, 160, 60):GetU32(),
			[27] = imgui.ImColor(160, 160, 160, 60):GetU32(),
			[28] = imgui.ImColor(160, 160, 160, 30):GetU32()
		},
		set = {
			bgimg = false,
			imageColor = imgui.ImColor(255, 255, 255, 255):GetU32()
		},
		extra = {}
	}, name and (themsDir .. "\\" .. name .. "\\data.ini") or ("moonloader\\resource\\scoreboard\\main\\data.ini"))
	cfg.extra = cfg.extra or {}
	bgImage.v = cfg.set.bgimg
	refreshColors()
	if doesFileExist(name and (themsDir .. "\\" .. name .. "\\scoreboard.png") or ("moonloader\\resource\\scoreboard\\main\\scoreboard.png")) then
		background = imgui.CreateTextureFromFile(name and (themsDir .. "\\" .. name .. "\\scoreboard.png") or ("moonloader\\resource\\scoreboard\\main\\scoreboard.png"))
	else
		background = nil
	end
end

local ToScreen = convertGameScreenCoordsToWindowScreenCoords
local show_main_window = imgui.ImBool(false)
local show_set_window = imgui.ImBool(false)
local searchBuf = imgui.ImBuffer(256)
local createThemBuf = imgui.ImBuffer(32)
local playerCount = 0
local streamCheck = imgui.ImBool(allset.set.streamcheck)
local cStyle = imgui.ImInt(0)
local cType = imgui.ImInt(allset.set.type)
local bTitlebar = imgui.ImInt(allset.set.titlebar)
local cSize = imgui.ImInt(allset.set.fontSize)
local cNType = imgui.ImInt(allset.set.nickType)
local bNpcShow = imgui.ImBool(allset.set.npcshow)
local bEnabled = imgui.ImBool(allset.set.enabled)
local bConnectLog = imgui.ImBool(allset.cheat.clog)
local logConFilter = imgui.ImBuffer(128)
local ScrollToButton = false
local logConnect = {}
local thems = {}
local themsId = {}
local notThems = false
local focusId = -1
local scrollToId = false
local gameInit = false
local pMarker = {}
local bMarkPlayer = imgui.ImBool(false)
local mColor = {}
local cFilter = imgui.ImInt(allset.set.list)
local cSetGroup = imgui.ImInt(0)
loadTheme(allset.set.curTheme)
bgImage.v = cfg.set.bgimg
if not doesDirectoryExist("moonloader\\resource") then
	createDirectory("moonloader\\resource")
end
if not doesDirectoryExist("moonloader\\resource\\scoreboard") then
	createDirectory("moonloader\\resource\\scoreboard")
end
do
local function apply_custom_style()
	local style = imgui.GetStyle()
	local colors = style.Colors
	local clr = imgui.Col
	local ImVec4 = imgui.ImVec4
	style.WindowRounding = 1.5
	style.WindowTitleAlign = imgui.ImVec2(0.5, 0.5)
	style.ChildWindowRounding = 1.5
	style.FrameRounding = 1.0
	style.ItemSpacing = imgui.ImVec2(5.0, 4.0)
	style.ScrollbarSize = 13.0
	style.ScrollbarRounding = 0
	style.GrabMinSize = 8.0
	style.GrabRounding = 1.0
	style.WindowPadding = imgui.ImVec2(0.0, 0.0)
	style.FramePadding = imgui.ImVec2(2.5, 3.5)
	style.ButtonTextAlign = imgui.ImVec2(0.5, 0.5)
	colors[clr.TextDisabled]           = ImVec4(0.50, 0.50, 0.50, 1.00)
	colors[clr.ChildWindowBg]          = ImVec4(1.00, 1.00, 1.00, 0.00)
	colors[clr.ComboBg]                = colors[clr.PopupBg]
	colors[clr.BorderShadow]           = ImVec4(0.00, 0.00, 0.00, 0.00)
	colors[clr.TitleBgCollapsed]       = ImVec4(0.05, 0.05, 0.05, 0.79)
	colors[clr.MenuBarBg]              = ImVec4(0.14, 0.14, 0.14, 1.00)
	colors[clr.CheckMark]              = ImVec4(1.00, 1.00, 1.00, 1.00)
	colors[clr.SliderGrab]             = ImVec4(0.28, 0.28, 0.28, 1.00)
	colors[clr.SliderGrabActive]       = ImVec4(0.35, 0.35, 0.35, 1.00)
	colors[clr.SeparatorHovered]       = ImVec4(0.26, 0.59, 0.98, 0.78)
	colors[clr.SeparatorActive]        = ImVec4(0.26, 0.59, 0.98, 1.00)
	colors[clr.ResizeGrip]             = ImVec4(0.26, 0.59, 0.98, 0.25)
	colors[clr.ResizeGripHovered]      = ImVec4(0.26, 0.59, 0.98, 0.67)
	colors[clr.ResizeGripActive]       = ImVec4(0.26, 0.59, 0.98, 0.95)
	colors[clr.CloseButton]            = ImVec4(0.41, 0.41, 0.41, 0.50)
	colors[clr.CloseButtonHovered]     = ImVec4(0.98, 0.39, 0.36, 1.00)
	colors[clr.CloseButtonActive]      = ImVec4(0.98, 0.39, 0.36, 1.00)
	colors[clr.PlotLines]              = ImVec4(0.61, 0.61, 0.61, 1.00)
	colors[clr.PlotLinesHovered]       = ImVec4(1.00, 0.43, 0.35, 1.00)
	colors[clr.PlotHistogram]          = ImVec4(0.90, 0.70, 0.00, 1.00)
	colors[clr.PlotHistogramHovered]   = ImVec4(1.00, 0.60, 0.00, 1.00)
	colors[clr.TextSelectedBg]         = ImVec4(0.26, 0.59, 0.98, 0.35)
	colors[clr.ModalWindowDarkening]   = ImVec4(0.10, 0.10, 0.10, 0.35)
end
apply_custom_style()
end

-- запоминаем стандартные цвета (для кнопки сброса и смены тем), затем применяем свои
baseColors = {}
for _, e in ipairs(extraColors) do
	for _, name in ipairs(e[3]) do
		baseColors[colorIndex(name)] = copyVec(colors[colorIndex(name)])
	end
end
refreshColors()

-- включение / отключение нового таба
local function setEnabled(state)
	allset.set.enabled = state
	bEnabled.v = state
	if not state then
		show_main_window.v = false
		show_set_window.v = false
		imgui.Process = false
	end
	inicfg.save(allset, "scoreboard")
	sampAddChatMessage(encoding.UTF8:decode(state and "[Scoreboard] Новый таб включен. Отключить: /sbtab" or "[Scoreboard] Новый таб отключен. Включить: /sbtab"), 0xFFD2D200)
end

local scoreboardThreadStarted = false
local scoreboardActivationAllowed
local fontChanged = false
local function scoreboardMain()
	if not isSampfuncsLoaded() or not isSampLoaded() then return end
	while not isSampAvailable() do wait(0) end

	sampRegisterChatCommand("sbtab", function()
		setEnabled(not allset.set.enabled)
	end)

	local h, n = findFirstFile('moonloader\\resource\\scoreboard\\*')
	local i = 1
	while true do
		wait(0)
		if h then
			if n then
				if doesDirectoryExist("moonloader\\resource\\scoreboard\\" .. n) and n ~= "." and n ~= ".." then
					table.insert(thems, n)
					themsId[tostring(n)] = i
					if allset.set.curTheme == n then
						cStyle.v = i - 1
					end
					i = i + 1
				end
				n = findNextFile(h)
			else
				findClose(h)
				h = nil
				if #thems == 0 then
					thems[1] = "main"
					themsId["main"] = 1
					notThems = true
					loadTheme()
				end
			end
		end
		imgui.Process = show_main_window.v and ui.scoreboardEnabled[0] and allset.set.enabled
		for k, v in pairs(pMarker) do
			local result, ped = sampGetCharHandleBySampPlayerId(k)
			if result then
				local color = sampGetPlayerColor(k)
				if doesBlipExist(pMarker[k]) then
					if mColor[v] ~= color then
						removeBlip(v)
						pMarker[k] = addBlipForChar(ped)
						mColor[pMarker[k]] = color
						changeBlipColour(pMarker[k], alpha255(color))
						changeBlipDisplay(pMarker[k], 3)
						setBlipAlwaysDisplayOnZoomedRadar(pMarker[k], true)
					end
				else
					pMarker[k] = addBlipForChar(ped)
					mColor[pMarker[k]] = color
					changeBlipColour(pMarker[k], alpha255(color))
					changeBlipDisplay(pMarker[k], 3)
					setBlipAlwaysDisplayOnZoomedRadar(pMarker[k], true)
				end
			end
		end
	end
end

local function toggleScoreboard(flag)
	if type(flag) == 'boolean' then
		show_main_window.v = flag
	else
		show_main_window.v = not show_main_window.v
	end
	if show_main_window.v then
		if focusId > -1 then
			scrollToId = true
		end
		if bConnectLog.v then
			ScrollToButton = true
		end
	end
end

local function getLocalPlayerId()
	local _, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
	return id
end

local function scoreboardOnWindowMessage(msg, wparam, lparam)
	if(msg == 0x100 or msg == 0x101) then
		-- Перехватываем назначенную клавишу только в режиме активации по клавише.
		if scoreboardActivationAllowed and scoreboardActivationAllowed() and ui.scoreboardMode[0] == 1 then
            for _, key in ipairs(keys.scoreboard or {}) do
                if wparam == key then consumeWindowMessage(true, false); break end
            end
        end
		if(wparam == 0x1B and show_main_window.v) and not isPauseMenuActive() then
			consumeWindowMessage(true, false)
			if(msg == 0x101)then
				toggleScoreboard(false)
			end
		end
	end
end


local glyph_ranges = nil
function imgui.BeforeDrawFrame()
	if not fontChanged then
		fontChanged = true
		glyph_ranges = imgui.GetIO().Fonts:GetGlyphRangesCyrillic()
		imgui.GetIO().Fonts:Clear()
		imgui.GetIO().Fonts:AddFontFromFileTTF(getFolderPath(0x14) .. '\\arialbd.ttf', 14, nil, glyph_ranges)
		for _, v in ipairs(sizesFont) do
			sFont[tonumber(v)] = imgui.GetIO().Fonts:AddFontFromFileTTF(getFolderPath(0x14) .. '\\arialbd.ttf', tonumber(v), nil, glyph_ranges)
		end
		imgui.RebuildFonts()
	end
end

-- ширина колонок по размеру текущего шрифта: {id, ник, группа, афк, дистанция, цвет, счет, пинг}
local function getColumnWidths(winW)
	local function width(header, sample)
		return math.max(imgui.CalcTextSize(header).x, imgui.CalcTextSize(sample).x) + 14
	end
	local list = {}
	list[1] = width("ID", "0000")
	local group = cFilter.v > 0 and width(u8'Группа', u8'Админ') or nil
	local afk = streamCheck.v and width(u8'Афк', u8'Нет') or nil
	local dist = streamCheck.v and width(u8'Дистанция', "0000.0") or nil
	local color = cNType.v == 1 and width(u8'Цвет', "0xDDDDDDDD") or nil
	local score = width(u8'Счет', "0000000")
	local ping = width(u8'Пинг', "0000")
	local used = list[1] + (group or 0) + (afk or 0) + (dist or 0) + (color or 0) + score + ping + 13
	list[2] = math.max(winW - used, imgui.CalcTextSize("WWWWWWWW").x)
	if group then list[#list + 1] = group end
	if afk then list[#list + 1] = afk end
	if dist then list[#list + 1] = dist end
	if color then list[#list + 1] = color end
	list[#list + 1] = score
	list[#list + 1] = ping
	return list
end

local function colorPicker(label, id, vec)
	local color = imgui.ImFloat4(vec.x, vec.y, vec.z, vec.w)
	imgui.AlignTextToFramePadding()
	imgui.Text(u8(label))
	imgui.SameLine(185)
	if imgui.ColorEdit4("##" .. id, color, imgui.ColorEditFlags.NoInputs + imgui.ColorEditFlags.NoLabel + imgui.ColorEditFlags.AlphaBar) then
		return imgui.ImColor.FromFloat4(color.v[1], color.v[2], color.v[3], color.v[4]):GetU32()
	end
	return nil
end

local function getGroupColor(index)
	local g = groupColors[index]
	if cfg.extra[g[1]] then
		return imgui.ImColor(cfg.extra[g[1]]):GetVec4()
	end
	return imgui.ImColor(g[3][1], g[3][2], g[3][3], 255):GetVec4()
end

local function drawExtraColors()
	if imgui.CollapsingHeader(u8"Остальные цвета") then
		imgui.BeginChild("##extraColors", imgui.ImVec2(212, 220))
		for _, e in ipairs(extraColors) do
			local value = colorPicker(e[2], e[1], colors[colorIndex(e[3][1])])
			if value then
				cfg.extra[e[1]] = value
				refreshColors()
			end
		end
		imgui.Separator()
		imgui.Text(u8"Цвета групп:")
		for i, g in ipairs(groupColors) do
			local value = colorPicker(g[2], g[1], getGroupColor(i))
			if value then
				cfg.extra[g[1]] = value
			end
		end
		imgui.EndChild()
		if imgui.Button(u8"Сбросить эти цвета", imgui.ImVec2(212, 0)) then
			cfg.extra = {}
			-- удаляем и из файла темы
			if notThems then
				inicfg.save(cfg, "..\\resource\\scoreboard\\main\\data.ini")
			else
				inicfg.save(cfg, "..\\resource\\scoreboard\\" .. allset.set.curTheme .. "\\data.ini")
			end
			refreshColors()
		end
	end
end

function imgui.OnDrawFrame()
	if show_main_window.v then
		if show_set_window.v then
			local x, y = ToScreen(510, 30)
			local w, h = ToScreen(638, 175)
			imgui.PushStyleVar(imgui.StyleVar.WindowPadding, imgui.ImVec2(4.0, 4.0))
			imgui.SetNextWindowPos(imgui.ImVec2(w-220, y), imgui.Cond.FirstUseEver, imgui.ImVec2(0.0, 0.0))
			imgui.SetNextWindowSize(imgui.ImVec2(220, 270), imgui.Cond.FirstUseEver)
			imgui.Begin(u8'Настройки', show_set_window, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.AlwaysAutoResize)
			if imgui.Checkbox(u8"Новый таб (/sbtab)", bEnabled) then
				setEnabled(bEnabled.v)
			end
			imgui.Separator()
			imgui.AlignTextToFramePadding()
			imgui.Text(u8"Тема:")
			imgui.SameLine()
			imgui.PushItemWidth(113)
			local rThems = {}
			for k, v in ipairs(thems) do
				rThems[k] = encoding.UTF8(v)
			end
			if imgui.Combo("##thems", cStyle, rThems) and #thems > 0 then
				if notThems then
					inicfg.save(cfg, "..\\resource\\scoreboard\\main\\data.ini")
					notThems = false
				else
					inicfg.save(cfg, "..\\resource\\scoreboard\\" .. allset.set.curTheme .. "\\data.ini")
				end
				allset.set.curTheme = thems[cStyle.v + 1]
				inicfg.save(allset, "scoreboard")
				loadTheme(allset.set.curTheme)
			end
			imgui.PopItemWidth()
			imgui.SameLine()
			if imgui.Button(u8"Создать") then
				imgui.OpenPopup(u8"Создать тему")
			end
			if imgui.BeginPopupModal(u8"Создать тему", _, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoMove) then
				imgui.Text(u8"Введите назване:")
				imgui.InputText("##createThemBuf", createThemBuf, imgui.InputTextFlags.CharsNoBlank)
				if imgui.Button(u8"Продолжить", imgui.ImVec2(100, 0)) then
					imgui.CloseCurrentPopup()
					if createThemBuf.v:len() > 0 and themsId[tostring(u8:decode(createThemBuf.v))] == nil then
						createDirectory(themsDir .. "\\" .. u8:decode(createThemBuf.v))
						themsId[tostring(u8:decode(createThemBuf.v))] = #themsId
						thems[#thems+1] = u8:decode(createThemBuf.v)
					end
				end
				imgui.SameLine()
				if imgui.Button(u8"Закрыть", imgui.ImVec2(100, 0)) then
					imgui.CloseCurrentPopup()
				end
				imgui.EndPopup()
			end
			imgui.Separator()
			if imgui.CollapsingHeader(u8"Общие настройки") then
				imgui.AlignTextToFramePadding()
				imgui.Text(u8"Размер окна:")
				imgui.SameLine()
				imgui.PushItemWidth(127)
				if imgui.Combo("##type", cType, {u8"Маленький", u8"Средний", u8"Большой", u8"На весь экран"}) and #thems > 0 then
					allset.set.type = cType.v
				end
				imgui.Separator()
				imgui.AlignTextToFramePadding()
				imgui.Text(u8"Заголовок:")
				imgui.SameLine()
				imgui.PushItemWidth(139)
				if imgui.Combo("##header", bTitlebar, {u8"Стандарт", u8"Только текст", u8"Скрыть"}) then
					allset.set.titlebar = bTitlebar.v
				end
				imgui.Separator()
				imgui.AlignTextToFramePadding()
				imgui.Text(u8"Размер текста:")
				imgui.SameLine()
				imgui.PushItemWidth(100)
				if imgui.Combo("##size", cSize, sizesFont) then
					allset.set.fontSize = cSize.v
				end
				imgui.Separator()
				imgui.AlignTextToFramePadding()
				imgui.Text(u8"Ники игроков:")
				imgui.SameLine()
				imgui.PushItemWidth(120)
				if imgui.Combo("##ntype", cNType, {u8"Стандарт", u8"Цвет отдельно", u8"Без цвета"}) then
					allset.set.nickType = cNType.v
				end
			end
			imgui.Separator()
			if imgui.CollapsingHeader(u8"Изображение") then
				if imgui.Checkbox(u8"Показывать изображение", bgImage) then
					cfg.set.bgimg = bgImage.v
				end
				local color = imgui.ImFloat4(imgui.ImColor(cfg.set.imageColor):GetFloat4())
				imgui.AlignTextToFramePadding()
				if bgImage.v then imgui.Text(u8("Изображение")) else imgui.TextDisabled(u8"Изображение") end
				imgui.SameLine(195)
				if imgui.ColorEdit4("##imageColor", color, imgui.ColorEditFlags.NoInputs + imgui.ColorEditFlags.NoLabel + imgui.ColorEditFlags.AlphaBar) then
					cfg.set.imageColor = imgui.ImColor.FromFloat4(color.v[1], color.v[2], color.v[3], color.v[4]):GetU32()
				end
			end
			for k, v in pairs(setTable) do
				if imgui.CollapsingHeader(u8(k)) then
					for sk, sv in pairs(v) do
						local color = imgui.ImFloat4(imgui.ImColor(cfg.colors[sk]):GetFloat4())
						imgui.AlignTextToFramePadding()
						imgui.Text(u8(sv))
						imgui.SameLine(195)
						if imgui.ColorEdit4("##" .. sk, color, imgui.ColorEditFlags.NoInputs + imgui.ColorEditFlags.NoLabel + imgui.ColorEditFlags.AlphaBar) then
							cfg.colors[sk] = imgui.ImColor.FromFloat4(color.v[1], color.v[2], color.v[3], color.v[4]):GetU32()
							refreshColors()
						end
					end
				end
			end
			drawExtraColors()
			imgui.Separator()
			if imgui.Checkbox(u8"Журнал подключений", bConnectLog) then
				allset.cheat.clog = bConnectLog.v
			end
			if imgui.Checkbox(u8"Показывать NPC", bNpcShow) then
				allset.set.npcshow = bNpcShow.v
			end
			imgui.Separator()
			if imgui.Button(u8"Сохранить изменения", imgui.ImVec2(212, 0)) then
				if notThems then
					inicfg.save(cfg, "..\\resource\\scoreboard\\main\\data.ini")
					notThems = false
				else
					inicfg.save(cfg, "..\\resource\\scoreboard\\" .. allset.set.curTheme .. "\\data.ini")
				end
				inicfg.save(allset, "scoreboard")
				if notf then
					notf.addNotification("Настройки успешно сохранены", 5)
				end
			end
			imgui.End()
			imgui.PopStyleVar()
		end
		playerCount = 0
		local xOffset = 0
		if bConnectLog.v then
			local x, y = ToScreen(0, 0)
			local w, h = ToScreen(180, 448)
			xOffset = w-x
			imgui.PushStyleVar(imgui.StyleVar.WindowPadding, imgui.ImVec2(4.0, 4.0))
			imgui.SetNextWindowPos(imgui.ImVec2(x, y), imgui.Cond.FirstUseEver)
			imgui.SetNextWindowSize(imgui.ImVec2(w-x, h), imgui.Cond.FirstUseEver)
			imgui.Begin(u8"##connectLogBar", _, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoMove + imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoScrollWithMouse + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoBringToFrontOnFocus)
			imgui.SetWindowFontScale(1.05)
			imgui.AlignTextToFramePadding()
			imgui.Text(u8"Журнал подключений:")
			imgui.SetWindowFontScale(1.0)
			imgui.SameLine(w-x-153)
			imgui.PushItemWidth(150)
			imgui.InputText("##logConFilter", logConFilter)
			if not imgui.IsItemActive() and logConFilter.v:len() == 0 then
				local r, g, b, a = imgui.ImColor(colors[1]):GetRGBA()
				imgui.SameLine(w-x-150)
				imgui.TextColored(imgui.ImColor(r, g, b, 180):GetVec4(), u8"Поиск по журналу")
			end
			imgui.PopItemWidth()
			imgui.Separator()
			local _, hb = ToScreen(_, 428)
			imgui.BeginChild("##connectLog", imgui.ImVec2(w-x-4, hb))
			imgui.PushStyleVar(imgui.StyleVar.ItemSpacing, imgui.ImVec2(1, 2))
			if #logConnect > 0 then
				local fCount = 0
				local viewLog = {}
				for k, v in ipairs(logConnect) do
					if logConFilter.v:len() > 0 then
						if string.find(rlower(v), rlower(u8:decode(logConFilter.v)), 1, true) then
							table.insert(viewLog, v)
							fCount = fCount + 1
						end
					else
						table.insert(viewLog, v)
					end
				end
				local clipper = imgui.ImGuiListClipper(#viewLog)
				while clipper:Step() do
					for i = clipper.DisplayStart + 1, clipper.DisplayEnd do
						imgui.Text(encoding.UTF8(viewLog[i]))
						if (imgui.IsItemClicked(0) or imgui.IsItemClicked(1)) and (logConFilter.v:len() == 0 or fCount > 0) then
							setClipboardText(viewLog[i])
						end
					end
				end
				if logConFilter.v:len() > 0 and fCount == 0 then
					imgui.Text(u8"Совпадения не найдены ...")
				end
			else
				imgui.Text(u8"Журнал пуст ...")
			end
			if ScrollToButton then
				imgui.SetScrollHere()
				ScrollToButton = false
			end
			imgui.PopStyleVar()
			imgui.EndChild()
			imgui.End()
			imgui.PopStyleVar()
		end
		if allset.set.type == 0 then
			x, y = ToScreen(160, 90)
			w, h = ToScreen(480, 358)
			if bConnectLog.v then
				x = x + xOffset / 2
				w = w + xOffset / 2
			end
		elseif allset.set.type == 1 then
			x, y = ToScreen(130, 60)
			w, h = ToScreen(510, 388)
			if bConnectLog.v then
				x = x + xOffset / 2
				w = w + xOffset / 2
			end
		elseif allset.set.type == 2 then
			x, y = ToScreen(100, 30)
			w, h = ToScreen(540, 418)
			if bConnectLog.v then
				x = x + xOffset / 2
				w = w + xOffset / 2
			end
		elseif allset.set.type == 3 then
			if bConnectLog.v then
				x, y = ToScreen(181, 0)
				w, h = ToScreen(640, 448)
			else
				x, y = ToScreen(0, 0)
				w, h = ToScreen(640, 448)
			end
		end
		imgui.SetNextWindowPos(imgui.ImVec2(x, y), _, imgui.ImVec2(0.0, 0.0))
		imgui.SetNextWindowSize(imgui.ImVec2(w-x , h-y))
		local servername = encoding.UTF8(sampGetCurrentServerName())
		imgui.PushFont(sFont[tonumber(sizesFont[allset.set.fontSize + 1])])
		imgui.Begin(servername, show_main_window, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoMove + imgui.WindowFlags.NoBringToFrontOnFocus + imgui.WindowFlags.NoScrollWithMouse + imgui.WindowFlags.NoScrollbar + (bTitlebar.v > 0 and imgui.WindowFlags.NoTitleBar or 0))

		local winW = w - x
		local fontH = imgui.CalcTextSize("A").y
		local titleH = fontH + 7
		local scale = fontH / 14

		if background and bgImage.v then
			local size = imgui.GetWindowSize()
			local bColor = cfg.set.imageColor
			imgui.Image(background, imgui.ImVec2(size.x , size.y-(bTitlebar.v == 0 and titleH or 0)), imgui.ImVec2(0, 0), imgui.ImVec2(1, 1), imgui.ImColor(bColor):GetVec4())
		end
		local snSize
		if bTitlebar.v == 1 then
			snSize = imgui.CalcTextSize(servername)
		end
		imgui.SetCursorPos(imgui.ImVec2(bTitlebar.v == 1 and (winW / 2) - (snSize.x / 2) or 6, bTitlebar.v == 0 and titleH + 3 or 3))
		if bTitlebar.v == 1 then
			imgui.Text(servername)
			imgui.Separator()
		end
		imgui.AlignTextToFramePadding()
		local countText = u8('Всего: ' .. sampGetPlayerCount(false) .. ' | Рядом: ' .. sampGetPlayerCount(true)-1)
		imgui.Indent(4); imgui.Text(countText)

		-- верхняя панель: при крупном шрифте переносится на вторую строку
		local bText = u8"Настройки"
		local sText = u8"Поиск игроков"
		local stText = u8"В зоне стрима"
		local checkW = imgui.CalcTextSize(stText).x + fontH + 12
		local comboW = imgui.CalcTextSize(u8"С маркером").x + fontH + 20
		local btnW = imgui.CalcTextSize(bText).x + 5
		local searchW = math.max(150, imgui.CalcTextSize(sText).x + 12)
		local fixedW = checkW + comboW + btnW + 20
		searchW = math.max(60, math.min(searchW, winW - fixedW - 5))
		local controlsX = math.max(6, winW - fixedW - searchW)
		if imgui.CalcTextSize(countText).x + 20 < controlsX then
			imgui.SameLine(controlsX)
		else
			imgui.SetCursorPos(imgui.ImVec2(controlsX, imgui.GetCursorPos().y))
		end
		-- Checkbox
		if imgui.Checkbox(stText, streamCheck) then
			allset.set.streamcheck = streamCheck.v
		end
		-- Combo
		imgui.SameLine()
		imgui.PushItemWidth(comboW)
		if imgui.Combo("##PlayerListFilter", cFilter, {u8"Без групп", u8"Все игроки", u8"Друзья", u8"Админы", u8"Враги", u8"С маркером"}) then
			allset.set.list = cFilter.v
		end
		imgui.PopItemWidth()
		-- Button
		imgui.SameLine()
		if imgui.Button(bText) then
			show_set_window.v = not show_set_window.v
		end
		-- Search
		imgui.SameLine()
		local searchX = imgui.GetCursorPos().x
		imgui.PushItemWidth(searchW)
		imgui.PushAllowKeyboardFocus(false)
		imgui.InputText("##search", searchBuf, imgui.InputTextFlags.EnterReturnsTrue + imgui.InputTextFlags.CharsNoBlank)
		imgui.PopAllowKeyboardFocus()
		imgui.PopItemWidth()
		if not imgui.IsItemActive() and #searchBuf.v == 0 then
			local r, g, b, a = imgui.ImColor(colors[1]):GetRGBA()
			imgui.SameLine(searchX + 3)
			imgui.PushStyleColor(imgui.Col.Text, imgui.ImColor(r, g, b, 180):GetVec4())
			imgui.Text(sText)
			imgui.PopStyleColor()
		end

		local widths = getColumnWidths(winW)
		local cColumns = #widths
		local headers = {"ID", u8'Никнейм'}
		if cFilter.v > 0 then headers[#headers + 1] = u8'Группа' end
		if streamCheck.v then
			headers[#headers + 1] = u8'Афк'
			headers[#headers + 1] = u8'Дистанция'
		end
		if cNType.v == 1 then headers[#headers + 1] = u8'Цвет' end
		headers[#headers + 1] = u8'Счет'
		headers[#headers + 1] = u8'Пинг'

		imgui.Columns(cColumns)
		imgui.Separator()
		imgui.NewLine()
		imgui.SameLine(2)
		for i = 1, cColumns do
			imgui.SetColumnWidth(-1, widths[i]); imgui.Text(headers[i]); imgui.NextColumn()
		end
		imgui.Columns(1)
		imgui.Separator()
		imgui.BeginChild("##scroll", imgui.ImVec2(0, 0), false)
		imgui.Columns(cColumns)
		for i = 1, cColumns do
			imgui.SetColumnWidth(-1, widths[i]); imgui.NextColumn()
		end
		local local_player_id = getLocalPlayerId()
		if(#searchBuf.v < 1 and not streamCheck.v and cFilter.v < 2) then
			drawScoreboardPlayer(local_player_id)
		else
			if (string.find(sampGetPlayerNickname(local_player_id):lower(), searchBuf.v:lower(), 1, true) or local_player_id == tonumber(searchBuf.v)) and not streamCheck.v and cFilter.v < 2 then
				drawScoreboardPlayer(local_player_id)
			end
		end
		local viewPlayers = {}
		for i = 0, sampGetMaxPlayerId(false) do
			if local_player_id ~= i and sampIsPlayerConnected(i) and (not bNpcShow.v and not sampIsPlayerNpc(i) or bNpcShow.v) then
				local isInStream = sampGetCharHandleBySampPlayerId(i)
				if(#searchBuf.v > 0) then
					if(string.find(sampGetPlayerNickname(i):lower(), searchBuf.v:lower(), 1, true) or i == tonumber(searchBuf.v))then
						if not streamCheck.v or (streamCheck.v and isInStream) then
							local nickname = encoding.UTF8(sampGetPlayerNickname(i))
							local group, gId = getPlayerSGroup(nickname)
							if not ((cFilter.v > 1 and cFilter.v < 5 and gId ~= cFilter.v - 1) or (cFilter.v == 5 and pMarker[i] == nil)) then
								table.insert(viewPlayers, i)
							end
						end
					end
				else
					if not streamCheck.v or (streamCheck.v and isInStream) then
						local nickname = encoding.UTF8(sampGetPlayerNickname(i))
						local group, gId = getPlayerSGroup(nickname)
						if not ((cFilter.v > 1 and cFilter.v < 5 and gId ~= cFilter.v - 1) or (cFilter.v == 5 and pMarker[i] == nil)) then
							table.insert(viewPlayers, i)
						end
					end
				end
			end
		end
		if #viewPlayers > 0 then
			local clipper = imgui.ImGuiListClipper(#viewPlayers)
			while clipper:Step() do
				for i = clipper.DisplayStart + 1, clipper.DisplayEnd do
					drawScoreboardPlayer(viewPlayers[i])
				end
			end
		end

		imgui.Columns(1)
		if(playerCount == 0)then
			imgui.SameLine(5.0); imgui.Text(u8"Список пуст ...")
		end
		imgui.Separator()
		imgui.EndChild()

		imgui.End()
		imgui.PopFont()
	end
end

getPlayerSGroup = function(name)
	local name = tostring(name)
	if #name < 1 then
		return nil
	end
	local group, groupId = nil, 0
	if groups.friend[name] then
		group = "Друг"
		groupId = 1
	elseif groups.admin[name] then
		group = "Админ"
		groupId = 2
	elseif groups.enemy[name] then
		group = "Враг"
		groupId = 3
	end
	return group, groupId
end

local function getDistanceToPlayer(playerId)
	if sampIsPlayerConnected(playerId) then
		local result, ped = sampGetCharHandleBySampPlayerId(playerId)
		if result and doesCharExist(ped) then
			local myX, myY, myZ = getCharCoordinates(PLAYER_PED)
			local playerX, playerY, playerZ = getCharCoordinates(ped)
			return getDistanceBetweenCoords3d(myX, myY, myZ, playerX, playerY, playerZ)
		end
	end
	return nil
end

drawScoreboardPlayer = function(id)
	local pop
	local playerInStream, ped = sampGetCharHandleBySampPlayerId(id)
	local nickname = encoding.UTF8(sampGetPlayerNickname(id))
	local group, gId = getPlayerSGroup(nickname)
	local score = sampGetPlayerScore(id)
	local ping = sampGetPlayerPing(id)
	local color = sampGetPlayerColor(id)
	local health = playerInStream and tostring(sampGetPlayerHealth(id)) or "-"
	local armor = playerInStream and tostring(sampGetPlayerArmor(id)) or "-"
	local model = playerInStream and tostring(getCharModel(ped)) or "-"
	local speed = playerInStream and tostring(math.floor(getCharSpeed(ped))) or "-"
	local distance = getDistanceToPlayer(id)
	local r, g, b = bitex.bextract(color, 16, 8), bitex.bextract(color, 8, 8), bitex.bextract(color, 0, 8)
	local imgui_RGBA = imgui.ImVec4(r / 255.0, g / 255.0, b / 255.0, 1)
	local fontH = imgui.CalcTextSize("A").y
	playerCount = playerCount + 1
	imgui.NewLine()
	imgui.SameLine(2)
	if imgui.Selectable(tostring(id), id == focusId, imgui.SelectableFlags.SpanAllColumns + imgui.SelectableFlags.AllowDoubleClick) then
		if imgui.IsMouseDoubleClicked(0) then
			sampSendClickPlayer(id, 0)
			lua_thread.create(function ()
				wait(150)
				toggleScoreboard(false)
			end)
		else
			focusId = focusId == id and -1 or id
		end
	end

	imgui.PushStyleVar(imgui.StyleVar.WindowPadding, imgui.ImVec2(4.0, 3.0))
	if id ~= getLocalPlayerId() and imgui.BeginPopupContextItem() then
		local menuW = math.max(150, imgui.CalcTextSize(u8"Написать сообщение").x + 16, imgui.CalcTextSize(nickname .. "[" .. id .. "]").x + 8)
		imgui.BeginChild("##pMenu", imgui.ImVec2(menuW, fontH * 6 + 54))
		pop = true
		imgui.TextColored(imgui_RGBA, nickname .. "[" .. id .. "]")
		local btnSize = imgui.ImVec2(-0.001, 0.0)
		imgui.Separator()
		if id ~= getLocalPlayerId() then
			bMarkPlayer.v = pMarker[id] and true or false
			if imgui.Checkbox(u8"Показать маркер", bMarkPlayer) then
				if pMarker[id] then
					if doesBlipExist(pMarker[id]) then
						removeBlip(pMarker[id])
					end
					mColor[pMarker[id]] = nil
					pMarker[id] = nil
					if notf then
						notf.addNotification("Маркер игрока " .. nickname .. " удален", 5)
					end
				elseif playerInStream then
					pMarker[id] = addBlipForChar(ped)
					local mCol = alpha255(color)
					changeBlipColour(pMarker[id], mCol)
					mColor[pMarker[id]] = color
					changeBlipDisplay(pMarker[id], 3)
					setBlipAlwaysDisplayOnZoomedRadar(pMarker[id], true)
					if notf then
						notf.addNotification("Маркер игрока " .. nickname .. " установлен", 5)
					end
				else
					pMarker[id] = -1
					if notf then
						notf.addNotification("Игрока " .. nickname .. " сейчас нет рядом. Маркер будет установлен при поялении игрока в зоне стрима.", 5)
					end
				end
				imgui.CloseCurrentPopup()
			end
			if imgui.Button(u8'Написать сообщение', btnSize) then
				imgui.CloseCurrentPopup()
				toggleScoreboard(false)
				sampSetChatInputText("/sms " .. id .. " ")
				sampSetChatInputEnabled(true)
			end
		end
		if imgui.Button(u8'Копировать никнейм', btnSize) then
			setClipboardText(nickname)
			imgui.CloseCurrentPopup()
		end
		imgui.Text(u8"Группа игрока:")
		imgui.PushItemWidth(-0.001)
		_, cSetGroup.v = getPlayerSGroup(nickname)
		if imgui.Combo("##cSetGroup", cSetGroup, {u8"Без группы", u8"Друг", u8"Админ", u8"Враг"}) then
			if cSetGroup.v == 0 then
				groups.friend[tostring(nickname)] = nil
				groups.admin[tostring(nickname)] = nil
				groups.enemy[tostring(nickname)] = nil
			elseif cSetGroup.v == 1 then
				groups.friend[tostring(nickname)] = true
				groups.admin[tostring(nickname)] = nil
				groups.enemy[tostring(nickname)] = nil
			elseif cSetGroup.v == 2 then
				groups.friend[tostring(nickname)] = nil
				groups.admin[tostring(nickname)] = true
				groups.enemy[tostring(nickname)] = nil
			elseif cSetGroup.v == 3 then
				groups.friend[tostring(nickname)] = nil
				groups.admin[tostring(nickname)] = nil
				groups.enemy[tostring(nickname)] = true
			end
			imgui.CloseCurrentPopup()
		end
		imgui.PopItemWidth()
		imgui.EndChild()
		imgui.EndPopup()
	else
		pop = false
	end
	imgui.PopStyleVar()
	if imgui.IsItemHovered() and not pop and id ~= getLocalPlayerId() then
		imgui.BeginTooltip();
		imgui.PushStyleVar(imgui.StyleVar.WindowPadding, imgui.ImVec2(4.0, 3.0))
		imgui.PushStyleVar(imgui.StyleVar.ItemSpacing, imgui.ImVec2(4.0, 2.0))
		local tipW = math.max(157 * fontH / 14, imgui.CalcTextSize(nickname .. "[" .. id .. "]").x + 16)
		imgui.BeginChild("##Test", imgui.ImVec2(tipW, (fontH + 2) * 7 + 7), true)
		imgui.Text(nickname .. "[" .. id .. "]")
		imgui.Separator()
		imgui.Text(u8(string.format("В зоне стрима: %s", playerInStream and "Да" or "Нет")))
		imgui.Text(u8(string.format("Афк: %s", playerInStream and (sampIsPlayerPaused(id) and "Да" or "Нет") or "-")))
		imgui.Text(u8(string.format("Жизни: %s", health)))
		imgui.Text(u8(string.format("Броня: %s", armor)))
		imgui.Text(u8(string.format("Скин: %s", model)))
		imgui.Text(u8(string.format("Скорость: %s", speed)))
		imgui.EndChild()
		imgui.Separator()
		imgui.PopStyleVar(2)
		imgui.EndTooltip();
	end

	imgui.NextColumn()

	if cNType.v == 0 then
		imgui.TextColored(imgui_RGBA, nickname)
	else
		imgui.Text(nickname)
	end
	imgui.NextColumn()
	if allset.set.list > 0 then
		if gId == 0 then
			imgui.Text(u8("-"))
		else
			imgui.TextColored(getGroupColor(gId), u8(group))
		end
		imgui.NextColumn()
	end
	if streamCheck.v then
		imgui.Text(sampIsPlayerPaused(id) and u8"Да" or u8"Нет"); imgui.NextColumn()
		imgui.Text(string.format("%0.1f", distance or 0)); imgui.NextColumn()
	end
	if cNType.v == 1 then
		imgui.TextColored(imgui_RGBA, "0x" .. string.upper(string.format("%0.8s", bit.tohex(color)))); imgui.NextColumn()
	end
	imgui.Text(tostring(score)); imgui.NextColumn()
	imgui.Text(tostring(ping)); imgui.NextColumn()

	if scrollToId and focusId > -1 and focusId == id then
		scrollToId = false
		imgui.SetScrollHere(0.43)
	end
end

local function scoreboardShutdown(script, quitGame)
	if script == thisScript() then
		for k, v in pairs(pMarker) do
			if doesBlipExist(v) then
				removeBlip(v)
			end
		end
		if not doesDirectoryExist("moonloader\\config") then
			createDirectory("moonloader\\config")
		end
		if notThems then
			inicfg.save(cfg, "..\\resource\\scoreboard\\main\\data.ini")
			notThems = false
		else
			inicfg.save(cfg, "..\\resource\\scoreboard\\" .. allset.set.curTheme .. "\\data.ini")
		end
		inicfg.save(allset, "scoreboard")
		inicfg.save(groups, "playergroupscoreboard")
	end
end

local function rlower(s)
	s = s:lower()
	local strlen = s:len()
	if strlen == 0 then return s end
	local output = ''
	for i = 1, strlen do
		local ch = s:byte(i)
		if ch >= 192 and ch <= 223 then -- upper russian characters
			output = output .. russian_characters[ch + 32]
		elseif ch == 168 then -- Ё
			output = output .. russian_characters[184]
		else
			output = output .. string.char(ch)
		end
	end
	return output
end
local function rupper(s)
	s = s:upper()
	local strlen = s:len()
	if strlen == 0 then return s end
	local output = ''
	for i = 1, strlen do
		local ch = s:byte(i)
		if ch >= 224 and ch <= 255 then -- lower russian characters
			output = output .. russian_characters[ch - 32]
		elseif ch == 184 then -- ё
			output = output .. russian_characters[168]
		else
			output = output .. string.char(ch)
		end
	end
	return output
end
local addConLog -- forward declaration: scoreboard event callbacks below use this local
function scoreboardEvents.onPlayerJoin(id, color, isNpc, nickname)
	if gameInit then
		addConLog(string.format("%s[%d] %s", nickname, id, encoding.UTF8:decode("подключился")))
	end
end
function scoreboardEvents.onPlayerQuit(id, reason)
	if gameInit then
		addConLog(string.format("%s[%d] %s", sampGetPlayerNickname(id), id, quitReason[reason+1]))
	end
end
function scoreboardEvents.onRequestClassResponse()
	gameInit = true
end
function scoreboardEvents.onShowDialog()
	gameInit = true
end
function scoreboardEvents.onServerMessage()
	gameInit = true
end
addConLog = function(string)
	logConnect[#logConnect+1] = string.format("[%s] %s", os.date("%H:%M:%S"), string)
end
local function explode_color(color)
	local a = bit.band(bit.rshift(color, 24), 0xFF)
	local r = bit.band(bit.rshift(color, 16), 0xFF)
	local g = bit.band(bit.rshift(color, 8), 0xFF)
	local b = bit.band(color, 0xFF)
	return a, r, g, b
end

local function join_color(a, r, g, b)
	local color = b  -- b
	color = bit.bor(color, bit.lshift(g, 8))  -- g
	color = bit.bor(color, bit.lshift(r, 16)) -- r
	color = bit.bor(color, bit.lshift(a, 24)) -- a
	return color
end

local function convertARGBToRGBA(color)
	local color = tonumber(color)
	local a, r, g, b = explode_color(color)
	return join_color(r, g, b, a)
end

local function convertRGBAToARGB(color)
	local color = tonumber(color)
	local r, g, b, a = explode_color(color)
	return join_color(a, r, g, b)
end
local function alpha255(color)
	local color = tonumber(color)
	local a, r, g, b = explode_color(color)
	return join_color(r, g, b, 255)
end


-- [SCOREBOARD / SHARED API] Управление из общего меню и общего обработчика клавиш UberTools.
scoreboardActivationAllowed = function()
    return ui.scoreboardEnabled[0] and allset.set.enabled
end

function M.start()
    if not scoreboardThreadStarted then
        scoreboardThreadStarted = true
        lua_thread.create(scoreboardMain)
    end
end

function M.toggle(state)
    if not scoreboardActivationAllowed() then return false end
    toggleScoreboard(state)
    return true
end

function M.close()
    toggleScoreboard(false)
end

function M.isOpen()
    return show_main_window.v
end
keyActivationOwnWindow.scoreboard = M.isOpen

function M.handleHotkey()
    local pressed = keybindJustPressed('scoreboard')
    if not pressed then return end
    if not scoreboardActivationAllowed() or ui.scoreboardMode[0] ~= 1 then return end
    if ui.show[0] or isPauseMenuActive() then return end
    toggleScoreboard()
end

function M.onWindowMessage(msg, wparam, lparam)
    scoreboardOnWindowMessage(msg, wparam, lparam)
end

function M.onEvent(name, ...)
    local fn = scoreboardEvents[name]
    if fn then return fn(...) end
end

function M.shutdown(script, quitGame)
    scoreboardShutdown(script, quitGame)
end

return M
end)()
capture = nil
local captureKeys = {}
local captureSawKey = false
-- ImGui считает отпускание ЛКМ щелчком по кнопке под курсором. Если ЛКМ входит
-- в набираемое сочетание, такой щелчок не должен запускать захват заново.
keyPressedState.captureClickAllowed = function()
    if os.clock() < (keyPressedState.captureClickBlockedUntil or 0) then return false end
    if capture and captureKeys[0x01] then
        for key in pairs(captureKeys) do
            if key ~= 0x01 then return false end
        end
    end
    return true
end
local antiCarskillMode = cfg.main.antiCarskill or 0
local godActive = false
local flatTiresActive = false
local flatTiresLastReported = false
local flatTiresNoticeUntil = 0
local flatTiresNoticeText = nil
local engineOffActive = false
local rampObject = nil
local rampDeleteAt = 0
local lastCar = nil
local radarPoints = {}
local ownedVehicles = {}
local antiRadarNopSpeed = false
local clearFreezeToggle = false
local statusFont = renderCreateFont('Tahoma', 12, 5)
local clickerActive = false
local noPropsLastAt = 0
local cameraLockMode = 0
local cameraLockVehicle = nil
local oneHitApplied = false
local attachTrailerActive = true
local attachTrailerTarget = nil
local attachTrailerKeyWasDown = false
local noCollisionTarget = nil
local noCollisionToggleActive = false
ui.noCollisionActiveNow = false
local cutBrakeActive = false
local wallhackEnabled = false
local wallhackWaitForRelease = false
ui.mainSpeedHackActive = false
ui.mainNoCollisionActive = false
ui.mainWallHackActive = false

-- [CORE / SHARED INPUT] Общие названия клавиш и состояние персонажа/автомобиля.
local function keyName(key)
    local mouseNames = {
        [0x01] = 'ЛКМ',
        [0x02] = 'ПКМ',
        [0x04] = 'СКМ'
    }
    if mouseNames[key] then return mouseNames[key] end
    local name = vkeys.key_names[key]

    -- Некоторые версии vkeys возвращают таблицу вариантов для клавиш со знаками.
    if type(name) == 'table' then
        local preferred = name[1]
        if type(preferred) == 'string' and preferred ~= '' then
            name = preferred
        else
            name = nil
            for _, value in pairs(vkeys.key_names[key]) do
                if type(value) == 'string' and value ~= '' then
                    name = value
                    break
                end
            end
        end
    end

    if type(name) == 'string' and name ~= '' then
        return name
    end

    -- Windows VK_OEM_2: клавиша / (при Shift — ?).
    if key == 0xBF then
        return '/'
    end

    return 'VK_' .. tostring(key)
end

local function inVehicle()
    return isCharInAnyCar(PLAYER_PED)
end

local function currentCar()
    if not inVehicle() then return nil end
    return storeCarCharIsInNoSave(PLAYER_PED)
end

-- [CORE / CONFIG SYNC] Сбор текущих значений всех страниц меню в cfg.main.
-- Это общий механизм; отдельные функции не должны дублировать сохранение INI.
local function syncConfig()
    -- [SYNC / VEHICLE CORE]
    cfg.main.airEnabled = ui.air[0]
    cfg.main.godEnabled = ui.god[0]
    cfg.main.godKey = saveKeybind(keys.god)
    cfg.main.showGodStatus = ui.godShowStatus[0]
    cfg.main.godStatusText = ffi.string(ui.godStatusBuffer)
    cfg.main.jumpEnabled = ui.jump[0]
    cfg.main.rampEnabled = ui.ramp[0]
    cfg.main.hit = ui.hit[0]
    cfg.main.explosion = ui.explosion[0]
    cfg.main.fire = ui.fire[0]
    cfg.main.fullProtect = ui.full[0]
    cfg.main.protectTires = ui.tires[0]
    cfg.main.engineOff = ui.engineOff[0]
    cfg.main.engineOffKey = saveKeybind(keys.engineOff)
    cfg.main.engineText = ui.engineText[0]
    cfg.main.heliDrawLines = ui.heliDrawLines[0]
    cfg.main.heliSpeed = ui.heliSpeed[0]
    cfg.main.speedHackEnabled = ui.speedHack[0]
    cfg.main.speedHackMax = ui.speedHackMax[0]
    cfg.main.speedHackKey = saveKeybind(keys.speedHack)
    -- ClickWarp: сохранение чекбокса и бинда в общий конфиг.
    cfg.main.clickWarpEnabled = ui.clickWarp[0]
    cfg.main.clickWarpKey = saveKeybind(keys.clickWarp)
    -- [SYNC / VEHICLE NETWORK + VISUAL]
    cfg.main.antiRadar = ui.antiRadar[0]
    cfg.main.antiFine = ui.antiFine[0]
    cfg.main.antiCarskill = antiCarskillMode
    cfg.main.clearAnimStand = ui.clearStand[0]
    cfg.main.clearAnimVehicle = ui.clearVehicle[0]
    cfg.main.clearAnimFreeze = ui.clearFreeze[0]
    cfg.main.clickerEnabled = ui.clicker[0]
    cfg.main.noProps = ui.noProps[0]
    cfg.main.carFlip = ui.carFlip[0]
    cfg.main.cameraLock = ui.cameraLock[0]
    cfg.main.fishEye = ui.fishEye[0]
    cfg.main.wallhack = ui.wallhack[0]
    cfg.main.wallhackKey = saveKeybind(keys.wallhack)
    cfg.main.shootingLockKey = saveKeybind(keys.shootingLock)
    cfg.main.shootingPlayersKey = saveKeybind(keys.shootingPlayers)
    cfg.main.wallhackKeyMode = ui.wallhackMode[0]
    cfg.main.wallhackText = ui.wallhackText[0]
	cfg.main.antiMask = ui.antiMask[0]
    cfg.main.antiMaskKey = saveKeybind(keys.antiMask)
    cfg.main.fishEyeFov = ui.fishEyeFov[0]
    cfg.main.attachTrailer = ui.attachTrailer[0]
    cfg.main.noCollisionCar = ui.noCollisionCar[0]
    cfg.main.noCollisionCarMode = cfg.main.noCollisionCarMode or 0
    cfg.main.cutBrake = ui.cutBrake[0]
    cfg.main.flatTires = ui.flatTires[0]
    cfg.main.flatTiresKey = saveKeybind(keys.flatTires)
    cfg.main.reloadWeapon = ui.reloadWeapon[0]
    cfg.main.swapDelay = ui.swapDelay[0]
    cfg.main.autoSwap = ui.autoSwap[0]
    cfg.main.autoSwapFrom = ui.autoSwapFrom[0]
    cfg.main.autoSwapTo = ui.autoSwapTo[0]
    cfg.main.autoSwapAmmo = ui.autoSwapAmmo[0]
    cfg.main.reloadKey = saveKeybind(keys.reload)
    cfg.main.activeFlip = ui.activeFlip[0]
    cfg.main.quickExit = ui.quickExit[0]
    cfg.main.explosionInvert = ui.explosionInvert[0]
    cfg.main.cameraLockKey = saveKeybind(keys.cameraLock)
    cfg.main.attachTrailerKey = saveKeybind(keys.attachTrailer)
    cfg.main.noCollisionCarKey = saveKeybind(keys.noCollisionCar)
    cfg.main.cutBrakeKey = saveKeybind(keys.cutBrake)
    cfg.main.activeFlipKey = saveKeybind(keys.activeFlip)
    cfg.main.quickExitKey = saveKeybind(keys.quickExit)
    cfg.main.clearAnimStandKey = saveKeybind(keys.clearStand)
    cfg.main.clearAnimVehicleKey = saveKeybind(keys.clearVehicle)
    cfg.main.clearAnimFreezeKey = saveKeybind(keys.clearFreeze)
    -- [SYNC / ADDONS]
    cfg.main.antiLomka = ui.antiLomka[0]
    cfg.main.antiLomkaHideMsg = ui.antiLomkaHideMsg[0]
    cfg.main.antiLomkaBlockDrunk = ui.antiLomkaBlockDrunk[0]
    cfg.main.antiLomkaClear = ui.antiLomkaClear[0]
    cfg.main.antiLomkaRadar = ui.antiLomkaRadar[0]
    cfg.main.antiLomkaTime = ui.antiLomkaTime[0]
    cfg.main.antiLomkaWeatherMode = ui.antiLomkaWeatherMode[0]
    cfg.main.antiLomkaWeatherId = ui.antiLomkaWeatherId[0]
    cfg.main.suicide = ui.suicide[0]
    cfg.main.suicideKey = saveKeybind(keys.suicide)
    cfg.main.suicideMode = ui.suicideMode[0]
    cfg.main.suicideDelay = ui.suicideDelay[0]
    cfg.main.suicideText = ui.suicideText[0]
    cfg.main.climateTimeLock = ui.climateTimeLock[0]
    cfg.main.climateTimeValue = ui.climateTime[0]
    cfg.main.climateWeatherLock = ui.climateWeatherLock[0]
    cfg.main.climateWeatherValue = ui.climateWeather[0]
    cfg.main.mouseMacros = ui.mouseMacros[0]
    cfg.main.mouseMacrosRealClick = ui.mouseMacrosRealClick[0]
    -- [SYNC / COMBAT]
    cfg.main.damager = ui.damager[0]
    cfg.main.damagerDamage = ui.damagerDamage[0]
    cfg.main.damagerWeapon = ui.damagerWeapon[0]
    cfg.main.damagerCount = ui.damagerCount[0]
    cfg.main.damagerDelay = ui.damagerDelay[0]
    cfg.main.damagerRandomPart = ui.damagerRandomPart[0]
    cfg.main.damagerPart = ui.damagerPart[0]
    cfg.main.damagerText = ui.damagerText[0]
    -- [SYNC / VEHICLE ADDONS]
    cfg.main.carInfo = ui.carInfo[0]
    cfg.main.carInfoKey = saveKeybind(keys.carInfo)
    cfg.main.carInfoLauncher = ui.carInfoLauncher[0]
    cfg.main.carInfoShowDistance = ui.carInfoShowDistance[0]
    cfg.main.carInfoDistance = ui.carInfoDistance[0]
    cfg.main.testDrive = ui.testDrive[0]
    cfg.main.testDriveExitKey = saveKeybind(keys.testDriveExit)
    cfg.main.testDriveColor1 = ui.testDriveColor1[0]
    cfg.main.testDriveColor2 = ui.testDriveColor2[0]
    cfg.main.testDriveProofs = ui.testDriveProofs[0]
    cfg.main.testDriveOpenMenu = ui.testDriveOpenMenu[0]
    -- [SYNC / WORLD]
    cfg.main.delStream = ui.delStream[0]
    cfg.main.delStreamKey = saveKeybind(keys.delStream)
	cfg.main.intentionalKickKey = saveKeybind(keys.intentionalKick)
	cfg.main.crashMeKey = saveKeybind(keys.crashMe)
    cfg.main.delStreamPlayers = ui.delStreamPlayers[0]
    cfg.main.delStreamVehicles = ui.delStreamVehicles[0]
    cfg.main.delStreamObjects = ui.delStreamObjects[0]
    cfg.main.delStreamRadius = ui.delStreamRadius[0]
    cfg.main.delStreamHard = ui.delStreamHard[0]
    cfg.main.delStreamEspPlayers = ui.delStreamEspPlayers[0]
    cfg.main.delStreamEspVehicles = ui.delStreamEspVehicles[0]
    cfg.main.delStreamEspObjects = ui.delStreamEspObjects[0]
    cfg.main.delStreamEspNpc = ui.delStreamEspNpc[0]
    cfg.main.delStreamLabels = ui.delStreamLabels[0]
    cfg.main.delStreamNpc = ui.delStreamNpc[0]
    cfg.main.delStreamClientObjects = ui.delStreamClientObjects[0]
    cfg.main.delStreamObjDelete = ui.delStreamObjDelete[0]
    cfg.main.delStreamObjAll = ui.delStreamObjAll[0]
    cfg.main.delStreamObjServer = ui.delStreamObjServer[0]
    cfg.main.delStreamObjCustomOnly = ui.delStreamObjCustomOnly[0]
    cfg.main.delStreamObjKeepSupport = ui.delStreamObjKeepSupport[0]
    cfg.main.delStreamLavki = ui.delStreamLavki[0]
    -- [SYNC / MOVEMENT EXTRAS + RAPIDFIRE]
    cfg.main.airSpeed = ui.airSpeed[0]
    cfg.main.jumpHeight = ui.jumpHeight[0]
    cfg.main.rampDistance = ui.rampDistance[0]
    cfg.main.rampModel = ui.rampModel[0]
    cfg.main.fastAnimEnabled = ui.fastAnim[0]
    cfg.main.fastAnimSpeed = ui.fastAnimSpeed[0]
    cfg.main.fullSkillsEnabled = ui.fullSkills[0]
    cfg.main.quickTurnEnabled = ui.quickTurn[0]
    cfg.main.quickTurnSpeed = ui.quickTurnSpeed[0]
    cfg.main.bunnyHopEnabled = ui.bunnyHop[0]
    cfg.main.rapidFireEnabled = ui.rapidFire[0]
    cfg.main.rapidFireAll = ui.rapidFireAll[0]
    cfg.main.rapidFireAllMultiplier = ui.rapidFireAllMultiplier[0]
    for _, weapon in ipairs(rapidFireWeaponDefs) do
        cfg.main['rapidFireW' .. weapon.id .. 'Enabled'] = ui.rapidFireWeaponEnabled[weapon.id][0]
        cfg.main['rapidFireW' .. weapon.id .. 'Multiplier'] = ui.rapidFireWeaponMultiplier[weapon.id][0]
    end
    playerWatch.syncConfig()
    cfg.main.scoreboardEnabled = ui.scoreboardEnabled[0]
    cfg.main.scoreboardActivationMode = ui.scoreboardMode[0]
    cfg.main.scoreboardKey = saveKeybind(keys.scoreboard)
    cfg.main.copchaseKey = saveKeybind(keys.copchase)
    cfg.main.menuKey = saveKeybind(keys.menu)
    cfg.main.airKey = saveKeybind(keys.air)
    cfg.main.jumpKey = saveKeybind(keys.jump)
    cfg.main.rampKey = saveKeybind(keys.ramp)
    save()
end

-- [VEHICLE / RAMP / STATE + CLEANUP] Состояние временного трамплина и его удаление.
local function removeRamp()
    if rampObject and doesObjectExist(rampObject) then
        deleteObject(rampObject)
    end
    rampObject = nil
    rampDeleteAt = 0
end

-- Springboard placement: исходный код из предоставленного пользователем скрипта.
-- [VEHICLE / RAMP / LOGIC] Создание и удаление временного трамплина.
local function placeRamp(car)
    car = car or currentCar()
    if not car then
        sampAddChatMessage(cp('[UberTools] Сначала сядь в автомобиль.'), 0xFFFF7777)
        return
    end

    removeRamp()

    local model = math.floor(ui.rampModel[0])
    requestModel(model)
    loadAllModelsNow()
    if not hasModelLoaded(model) then
        sampAddChatMessage(cp('[UberTools] Не удалось загрузить модель трамплина.'), 0xFFFF7777)
        return
    end

    -- Springboard из исходного скрипта:
    -- координаты берутся относительно локальной системы автомобиля,
    -- поэтому объект правильно ориентируется при любом угле машины.
    local heading = getCarHeading(car)
    local distance = ui.rampDistance[0]
    local px, py, pz = getOffsetFromCarInWorldCoords(car, 0.0, distance, -1.3)

    rampObject = createObject(model, px, py, pz)
    if rampObject and doesObjectExist(rampObject) then
        setObjectHeading(rampObject, heading)
        rampDeleteAt = os.clock() + 5.0
        sampAddChatMessage(cp('[UberTools] Трамплин установлен на 5 секунд.'), 0xFF8BE9FD)
    else
        sampAddChatMessage(cp('[UberTools] Не удалось создать объект.'), 0xFFFF7777)
    end
    markModelAsNoLongerNeeded(model)
end

-- Vehicle protection / no tire burst: исходный код предыдущей версии VehicleTools.
-- [VEHICLE / GM CAR / LOGIC] Защита транспорта и настройка пробития шин.
local function applyVehicleGodMode(car)
    if not car or not doesVehicleExist(car) then return end

    -- false запрещает прокол шин; функция работает независимо от GodMode.
    setCanBurstCarTires(car, not ui.tires[0])
    if ui.god[0] and godActive then
        -- Порядок аргументов: bullet, fire, explosion, collision, melee.
        setCarProofs(car, true, ui.fire[0], ui.explosion[0], ui.hit[0], true)
        setCarHeavy(car, true)
    else
        setCarProofs(car, false, false, false, false, false)
        setCarHeavy(car, false)
    end
end

-- [VEHICLE / AIRBRAKE]
-- Состояние, активация, захват координат и перемещение разделены,
-- при этом исходные формулы и порядок покадрового перемещения сохранены.
local airBrake = (function()
    local M = {
        active = false,
        position = nil
    }

    -- [STATE / CLEANUP] Сброс без дополнительного телепорта:
    -- координаты персонажа уже обновляются в move() на каждом кадре.
    function M.reset()
        M.active = false
        M.position = nil
    end

    function M.setActive(active)
        active = not not active
        if active and not M.active then
            M.active = true
            M.capturePosition()
        elseif not active then
            M.reset()
        end
    end

    -- [STATE] Захват текущего положения персонажа при включении.
    function M.capturePosition()
        local x, y, z = getCharCoordinates(PLAYER_PED)
        M.position = {x, y, z}
    end

    -- [ACTIVATION / INPUT] Сохраняет прежнюю модель:
    -- пустая привязка = активен всё время, пока включён чекбокс;
    -- назначенная привязка = переключение по новому нажатию.
    function M.handleActivation()
        if not ui.air[0] then
            M.reset()
            return
        end

        if not keys.air or #keys.air == 0 then
            if not M.active then
                M.active = true
                M.capturePosition()
            end
        elseif keybindJustPressed('air') then
            M.active = not M.active
            if M.active then
                M.capturePosition()
            else
                M.position = nil
            end
        end
    end

    -- [LOGIC / MOVEMENT] Исходные формулы WASD и стрелок без изменения.
    function M.move()
        local position = M.position
        if not M.active or not position then return end

        local car = currentCar()
        local heading = car and getCarHeading(car) or getCharHeading(PLAYER_PED)
        local camX, camY, camZ = getActiveCameraCoordinates()
        local targetX, targetY, targetZ = getActiveCameraPointAt()
        local angle = getHeadingFromVector2d(targetX - camX, targetY - camY)
        local speed = ui.airSpeed[0]

        if car then
            setCharCoordinates(PLAYER_PED, position[1], position[2], position[3] - 0.79)
        else
            setCharCoordinates(PLAYER_PED, position[1], position[2], position[3] - 1.0)
        end

        if isKeyDown(0x57) then -- W
            position[1] = position[1] + speed * math.sin(-math.rad(angle))
            position[2] = position[2] + speed * math.cos(-math.rad(angle))
            if car then setCarHeading(car, angle) else setCharHeading(PLAYER_PED, angle) end
        elseif isKeyDown(0x53) then -- S
            position[1] = position[1] - speed * math.sin(-math.rad(heading))
            position[2] = position[2] - speed * math.cos(-math.rad(heading))
        end

        if isKeyDown(0x41) then -- A
            position[1] = position[1] - speed * math.sin(-math.rad(heading - 90))
            position[2] = position[2] - speed * math.cos(-math.rad(heading - 90))
        elseif isKeyDown(0x44) then -- D
            position[1] = position[1] - speed * math.sin(-math.rad(heading + 90))
            position[2] = position[2] - speed * math.cos(-math.rad(heading + 90))
        end

        if isKeyDown(0x26) then position[3] = position[3] + speed / 2 end -- Up
        if isKeyDown(0x28) and position[3] > -95 then
            position[3] = position[3] - speed / 2
        end -- Down
    end

    -- [UPDATE] Единая точка покадрового обновления AirBrake.
    function M.update()
        M.handleActivation()
        M.move()
    end

    return M
end)()

-- SpeedHack: оригинальный автор — автор предоставленного пользователем исходника (имя в коде не указано).
-- [VEHICLE / SPEEDHACK / LOGIC] Ускорение транспорта при разрешённой активации.
local function updateSpeedHack(car)
    if not car or not ui.speedHack[0] then return end
    -- При пустом бинде SpeedHack включается/выключается галочкой меню.
    if keys.speedHack and #keys.speedHack > 0 and not keybindActivationDown("speedHack") and not ui.mainSpeedHackActive then return end

    -- Реализация SpeedHack из предоставленного исходного кода.
    if getCarSpeed(car) * 2.01 <= ui.speedHackMax[0] then
        local cVecX, cVecY, cVecZ = getCarSpeedVector(car)
        local heading = getCarHeading(car)
        local turbo = representIntAsFloat(readMemory(0xB7CB5C, 4, false)) / 85
        local xforce, yforce, zforce = turbo, turbo, turbo
        local sinHeading, cosHeading = math.sin(-math.rad(heading)), math.cos(-math.rad(heading))

        if cVecX > -0.01 and cVecX < 0.01 then xforce = 0.0 end
        if cVecY > -0.01 and cVecY < 0.01 then yforce = 0.0 end
        if cVecZ < 0 then zforce = -zforce end
        if cVecZ > -2 and cVecZ < 15 then zforce = 0.0 end
        if sinHeading > 0 and cVecX < 0 then xforce = -xforce end
        if sinHeading < 0 and cVecX > 0 then xforce = -xforce end
        if cosHeading > 0 and cVecY < 0 then yforce = -yforce end
        if cosHeading < 0 and cVecY > 0 then yforce = -yforce end

        applyForceToCar(car, xforce * sinHeading, yforce * cosHeading, zforce / 2, 0.0, 0.0, 0.0)
    end
end

-- Jump/Ramp: при пустом бинда действие запускается однократно
-- при включении соответствующей галочки в меню.
local menuOnlyJumpWasEnabled = ui.jump[0]
local menuOnlyRampWasEnabled = ui.ramp[0]

-- Jump Car: автор исходного фрагмента в предыдущем скрипте не указан.
-- [VEHICLE / JUMP + RAMP + GM + SPEEDHACK / UPDATE]
-- Общая точка обновления этих транспортных функций; отдельные алгоритмы выше.
local function updateVehicleFunctions(car)
    car = car or currentCar()
    local jumpRequested = false

    -- Menu-only mode: trigger Jump Car once when its checkbox is enabled.
    if not keys.jump or #keys.jump == 0 then
        jumpRequested = ui.jump[0] and not menuOnlyJumpWasEnabled and car ~= nil
        menuOnlyJumpWasEnabled = ui.jump[0]
    end

    -- Menu-only mode: place one ramp when its checkbox is enabled.
    if not keys.ramp or #keys.ramp == 0 then
        if ui.ramp[0] and not menuOnlyRampWasEnabled and car then placeRamp(car) end
        menuOnlyRampWasEnabled = ui.ramp[0]
    end

    if car then
        applyVehicleGodMode(car)
        updateSpeedHack(car)

        -- Key mode: request the same jump action on a fresh key press.
        if keys.jump and #keys.jump > 0 and ui.jump[0] and keybindJustPressed("jump") then
            jumpRequested = true
        end

        if jumpRequested then
            local _, _, verticalSpeed = getCarSpeedVector(car)
            if verticalSpeed < 7.0 then
                applyForceToCar(car, 0.0, 0.0, 0.1 + ui.jumpHeight[0], 0.0, 0.0, 0.0)
            end
        end

        if keys.ramp and #keys.ramp > 0 and ui.ramp[0] and keybindJustPressed("ramp") then
            placeRamp(car)
        end
    end
end

-- [VEHICLE / HELI AUTOPILOT] Совместимая интеграция оригинального Heli Auto-Pilot.
-- ВАЖНО: heliGotoCoords() и activateHeliSpeedCheat() — штатные функции среды;
-- не объявляем их локально и не подменяем собственной физикой/heading.
local heliAutopilot = (function()
    local active = false
    local savedMarkCoords = {nil, nil, nil}
    local vehicle = nil
    local cheatSpeed = tonumber(cfg.main.heliSpeed) or 0
    local lastUiSpeed = ui.heliSpeed[0]
    local font = renderCreateFont('Tahoma', 10, 5)

    -- Оригинальная команда запуска: получить GPS-метку и один раз передать
    -- управление штатной heliGotoCoords(), как в отдельном рабочем скрипте.
    local function start()
        if not isCharInAnyHeli(PLAYER_PED) then
            sampAddChatMessage(cp('[UberTools] Ты не в вертолёте!'), -1)
            return
        end

        local result, x, y, z = getTargetBlipCoordinates()
        if result then
            savedMarkCoords[1] = x
            savedMarkCoords[2] = y
            savedMarkCoords[3] = z
            vehicle = storeCarCharIsInNoSave(PLAYER_PED)
            local groundZ = getGroundZFor3dCoord(x, y, z)

            -- Штатная игровая функция (opcode 04A2), а не самописная навигация.
            heliGotoCoords(vehicle, x, y, z, groundZ + 1, groundZ + 100)

            printStringNow('~y~AutoPilot: going to: ' .. x .. ' ' .. y .. ' ' .. z, 1500)
            active = true
        else
            sampAddChatMessage(cp('[UberTools] Метка не найдена!'), -1)
        end
    end

    -- Поведение оригинальной остановки по Space: вернуть персонажа в вертолёт
    -- и снять только флаг процесса; скорость принудительно не менять.
    local function stop()
        if active and isCharInAnyHeli(PLAYER_PED) and vehicle then
            warpCharIntoCar(PLAYER_PED, vehicle)
        end
        active = false
    end

    -- Покадровая часть повторяет исходный цикл: сначала speed cheat,
    -- затем обновление handle транспорта, дистанция, прибытие, линии и Space.
    local function update()
        if not active then return end

        -- Как и в оригинале, пока персонаж не в вертолёте, процесс просто ждёт.
        if isCharInAnyHeli(PLAYER_PED) then
            if ui.heliSpeed[0] ~= lastUiSpeed then
                cheatSpeed = ui.heliSpeed[0]
                lastUiSpeed = ui.heliSpeed[0]
            end
            activateHeliSpeedCheat(vehicle, cheatSpeed)
            vehicle = storeCarCharIsInNoSave(PLAYER_PED)
            local x, y, z = getCarCoordinates(vehicle)

            local distance = getDistanceBetweenCoords3d(
                x, y, z,
                savedMarkCoords[1], savedMarkCoords[2], savedMarkCoords[3]
            )
            printStringNow(
                'Distance left: ' .. ('%.0f'):format(distance) .. ' \n Press ~g~SPACE ~w~to stop',
                500
            )

            if distance <= 100 then
                addOneOffSound(0, 0, 0, 1138)
                printStringNow('~y~AutoPilot: on mark! turning off...', 1500)
                warpCharIntoCar(PLAYER_PED, vehicle)
                setCarForwardSpeed(vehicle, 0)
                active = false
            end

            if ui.heliDrawLines[0] and isPointOnScreen(savedMarkCoords[1], savedMarkCoords[2], savedMarkCoords[3], 10) then
                local heliSX, heliSY = convert3DCoordsToScreen(x, y, z)
                local markSX, markSY = convert3DCoordsToScreen(savedMarkCoords[1], savedMarkCoords[2], savedMarkCoords[3])
                renderDrawLine(heliSX, heliSY, markSX, markSY, 3, 0xFFFF0000)
                renderDrawPolygon(heliSX, heliSY, 10, 10, 10, 0, 0xFFFF0000)
                renderDrawPolygon(markSX, markSY, 10, 10, 10, 0, 0xFFFF0000)
                renderFontDrawText(
                    font,
                    'Distance: ' .. ('%.0f'):format(getDistanceBetweenCoords3d(
                        x, y, z, savedMarkCoords[1], savedMarkCoords[2], savedMarkCoords[3]
                    )),
                    markSX, markSY, 0xFFFFFFFF, 0x90000000
                )
            end

            -- Важно использовать wasKeyPressed, как в оригинальном скрипте,
            -- а не isKeyDown: остановка должна срабатывать однократно.
            if active and wasKeyPressed(32) then
                warpCharIntoCar(PLAYER_PED, vehicle)
                active = false
                sampAddChatMessage(cp('[UberTools] Автопилот остановлен.'), 0xFF8BE9FD)
            end
        end
    end

    local function setSpeed(value)
        local speed = tonumber(value)
        if speed == nil then
            sampAddChatMessage(cp('[UberTools] Введи числовую скорость.'), -1)
            return
        end
        cheatSpeed = speed
        ui.heliSpeed[0] = math.floor(speed)
        lastUiSpeed = ui.heliSpeed[0]
        cfg.main.heliSpeed = speed
        save()
        sampAddChatMessage(cp('[UberTools] Скорость установлена на: ' .. tostring(cheatSpeed)), -1)
    end

    local function toggleLines()
        ui.heliDrawLines[0] = not ui.heliDrawLines[0]
        cfg.main.heliDrawLines = ui.heliDrawLines[0]
        save()
        sampAddChatMessage(
            cp(ui.heliDrawLines[0] and '[UberTools] Отрисовка линий включена.' or '[UberTools] Отрисовка линий выключена.'),
            -1
        )
    end

    -- Выгрузка скрипта лишь деактивирует обновление; не телепортирует игрока.
    local function shutdown()
        active = false
        vehicle = nil
        if font then pcall(renderReleaseFont, font); font = nil end
    end

    return {
        start = start,
        stop = stop,
        isActive = function() return active end,
        update = update,
        setSpeed = setSpeed,
        toggleLines = toggleLines,
        shutdown = shutdown
    }
end)()

-- ============================================================================
-- ПОМОЩНИК ПО СТРЕЛЬБЕ (перенос функций из предоставленного BHP-кода)
-- Автообновление, загрузка обновлений и отдельное окно ImGui удалены.
-- Все настройки хранятся в отдельном ini-файле UberTools_Shooting.ini.
-- ============================================================================
local shootingDefaults = {
    settings = {
        aim = false, auto = false, time = 1, radius = 0.0,
        trigger = false, reverse = false, lockEnabled = false, lockMode = 0,
        skipOut = false, skipFar = false, skipNPCs = false,
        skipDead = false, skipPaused = false,
        checkBuildings = false, checkVehicles = false, checkActors = false,
        checkObjects = false, checkParticles = false,
        trigger_checkSolid = false, trigger_car = false, trigger_ped = false,
        trigger_object = false, trigger_particle = false,
        trigger_seeThrough = false, trigger_ignoreSomeObjects = false,
        trigger_shotThrough = false,
        checkProtected = false, checkDrive = false, checkClist = false,
        checkSkin = false, checkStun = false,
        findbone = false, findbone_inversion = false,
        findcolor = false, findcolor_inversion = false,
        findmodel = false, findmodel_inversion = false,
        findweapon = false, findweapon_inversion = false,
        fieldofvisible = false, fieldofvisible_visible = false,
        trigger_radius = 0.0,
        fieldofvisible_border_red = 0, fieldofvisible_border_green = 0,
        fieldofvisible_border_blue = 0, fieldofvisible_border_alpha = 0,
        fieldofvisible_bcolor_red = 0, fieldofvisible_bcolor_green = 0,
        fieldofvisible_bcolor_blue = 0, fieldofvisible_bcolor_alpha = 0,
        fieldofvisible_radians = 0.0,
        showStatus = true, maxLockDistance = 150.0
    }
}
local shootingCfg = inicfg.load(shootingDefaults, 'UberTools_Shooting.ini')
local ss = shootingCfg.settings
local shooting = {
    aim = imgui.new.bool(ss.aim), auto = imgui.new.bool(ss.auto),
    time = imgui.new.int(ss.time), radius = imgui.new.float(ss.radius),
    trigger = imgui.new.bool(ss.trigger), reverse = imgui.new.bool(ss.reverse),
    lockEnabled = imgui.new.bool(ss.lockEnabled), lockMode = imgui.new.int(ss.lockMode or 0),
    skipOut = imgui.new.bool(ss.skipOut), skipFar = imgui.new.bool(ss.skipFar),
    skipNPCs = imgui.new.bool(ss.skipNPCs), skipDead = imgui.new.bool(ss.skipDead),
    skipPaused = imgui.new.bool(ss.skipPaused),
    checkBuildings = imgui.new.bool(ss.checkBuildings), checkVehicles = imgui.new.bool(ss.checkVehicles),
    checkActors = imgui.new.bool(ss.checkActors), checkObjects = imgui.new.bool(ss.checkObjects),
    checkParticles = imgui.new.bool(ss.checkParticles),
    trigger_checkSolid = imgui.new.bool(ss.trigger_checkSolid),
    trigger_car = imgui.new.bool(ss.trigger_car), trigger_ped = imgui.new.bool(ss.trigger_ped),
    trigger_object = imgui.new.bool(ss.trigger_object), trigger_particle = imgui.new.bool(ss.trigger_particle),
    trigger_seeThrough = imgui.new.bool(ss.trigger_seeThrough),
    trigger_ignoreSomeObjects = imgui.new.bool(ss.trigger_ignoreSomeObjects),
    trigger_shotThrough = imgui.new.bool(ss.trigger_shotThrough),
    checkProtected = imgui.new.bool(ss.checkProtected), checkDrive = imgui.new.bool(ss.checkDrive),
    checkClist = imgui.new.bool(ss.checkClist), checkSkin = imgui.new.bool(ss.checkSkin),
    checkStun = imgui.new.bool(ss.checkStun),
    findbone = imgui.new.bool(ss.findbone), findbone_inversion = imgui.new.bool(ss.findbone_inversion),
    findcolor = imgui.new.bool(ss.findcolor), findcolor_inversion = imgui.new.bool(ss.findcolor_inversion),
    findmodel = imgui.new.bool(ss.findmodel), findmodel_inversion = imgui.new.bool(ss.findmodel_inversion),
    findweapon = imgui.new.bool(ss.findweapon), findweapon_inversion = imgui.new.bool(ss.findweapon_inversion),
    fieldofvisible = imgui.new.bool(ss.fieldofvisible),
    fieldofvisible_visible = imgui.new.bool(ss.fieldofvisible_visible),
    trigger_radius = imgui.new.float(ss.trigger_radius),
    fieldofvisible_border_red = imgui.new.int(ss.fieldofvisible_border_red),
    fieldofvisible_border_green = imgui.new.int(ss.fieldofvisible_border_green),
    fieldofvisible_border_blue = imgui.new.int(ss.fieldofvisible_border_blue),
    fieldofvisible_border_alpha = imgui.new.int(ss.fieldofvisible_border_alpha),
    fieldofvisible_bcolor_red = imgui.new.int(ss.fieldofvisible_bcolor_red),
    fieldofvisible_bcolor_green = imgui.new.int(ss.fieldofvisible_bcolor_green),
    fieldofvisible_bcolor_blue = imgui.new.int(ss.fieldofvisible_bcolor_blue),
    fieldofvisible_bcolor_alpha = imgui.new.int(ss.fieldofvisible_bcolor_alpha),
    fieldofvisible_radians = imgui.new.float(ss.fieldofvisible_radians),
    showStatus = imgui.new.bool(ss.showStatus),
    maxLockDistance = imgui.new.float(tonumber(ss.maxLockDistance) or 150.0)
}
local shootingBuffers = {
    bone = imgui.new.char[32](), color = imgui.new.char[32](),
    model = imgui.new.char[32](), weapon = imgui.new.char[32]()
}
local shootingConfigDir = getWorkingDirectory() .. '\\config'
if not doesDirectoryExist(shootingConfigDir) then createDirectory(shootingConfigDir) end
local shootingFiles = {
    bones = shootingConfigDir .. '\\UberTools_bones.txt',
    colors = shootingConfigDir .. '\\UberTools_colors.txt',
    models = shootingConfigDir .. '\\UberTools_models.txt',
    weapons = shootingConfigDir .. '\\UberTools_weapons.txt'
}
local shootingLists = { bones = {}, colors = {}, models = {}, weapons = {} }
-- [COMBAT / SHOOTING HELPER / CONFIG] Настройки и списки помощника стрельбы.
local function shootingSave()
    for k, v in pairs(shooting) do
        if type(v) == 'cdata' then
            local value = v[0]
            if type(value) == 'number' and (k:find('border_') or k:find('bcolor_')) then value = math.floor(value) end
            ss[k] = value
        end
    end
    inicfg.save(shootingCfg, 'UberTools_Shooting.ini')
end
local function shootingFileExists(path)
    local f = io.open(path, 'r')
    if f then f:close(); return true end
    return false
end
local function shootingReadLines(path)
    local result = {}
    if not shootingFileExists(path) then
        local f = io.open(path, 'w')
        if f then f:close() end
        return result
    end
    for line in io.lines(path) do result[#result + 1] = line end
    return result
end
local function shootingWriteLines(path, values)
    local f = io.open(path, 'w')
    if not f then return false end
    local seen = {}
    for _, value in ipairs(values) do
        local n = tonumber(value)
        if n and not seen[n] then f:write(tostring(math.floor(n)) .. '\n'); seen[n] = true end
    end
    f:close()
    return true
end
local function shootingHasValue(list, value)
    value = tonumber(value)
    for _, item in ipairs(list or {}) do if tonumber(item) == value then return true end end
    return false
end
local function shootingAddValue(kind, value)
    value = tonumber(value)
    if not value then return end
    local path = shootingFiles[kind]
    local list = shootingReadLines(path)
    if not shootingHasValue(list, value) then list[#list + 1] = value end
    shootingWriteLines(path, list)
    shootingLists[kind] = shootingReadLines(path)
end
local function shootingRemoveValue(kind, value)
    value = tonumber(value)
    if not value then return end
    local list, result = shootingReadLines(shootingFiles[kind]), {}
    for _, item in ipairs(list) do if tonumber(item) ~= value then result[#result + 1] = item end end
    shootingWriteLines(shootingFiles[kind], result)
    shootingLists[kind] = shootingReadLines(shootingFiles[kind])
end
local function shootingRefreshLists()
    for kind, path in pairs(shootingFiles) do shootingLists[kind] = shootingReadLines(path) end

    -- При первом запуске заполняем TXT всеми поддерживаемыми костями.
    -- Существующий список пользователя не перезаписывается.
    if #shootingLists.bones == 0 then
        local defaultBones = {
            1, 2, 3, 4, 5, 6, 7, 8,
            21, 22, 23, 24, 25, 26,
            31, 32, 33, 34, 35, 36,
            41, 42, 43, 44,
            51, 52, 53, 54
        }
        shootingWriteLines(shootingFiles.bones, defaultBones)
        shootingLists.bones = shootingReadLines(shootingFiles.bones)
    end
end
local shootingAnimations = {
    'DAM_armL_frmBK', 'DAM_armL_frmFT', 'DAM_armL_frmLT',
    'DAM_armR_frmBK', 'DAM_armR_frmFT', 'DAM_armR_frmRT',
    'DAM_LegL_frmBK', 'DAM_LegL_frmFT', 'DAM_LegL_frmLT',
    'DAM_LegR_frmBK', 'DAM_LegR_frmFT', 'DAM_LegR_frmRT',
    'DAM_stomach_frmBK', 'DAM_stomach_frmFT', 'DAM_stomach_frmLT', 'DAM_stomach_frmRT'
}
local shootingBoneFn = ffi.cast('int (__thiscall*)(void*, float*, int, bool)', 0x5E4280)
local shootingBodyParts = {
    BONE_PELVIS1={i=1}, BONE_PELVIS={i=2}, BONE_SPINE1={i=3}, BONE_UPPERTORSO={i=4},
    BONE_NECK={i=5}, BONE_HEAD2={i=6}, BONE_HEAD1={i=7}, BONE_HEAD={i=8},
    BONE_RIGHTUPPERTORSO={i=21}, BONE_RIGHTSHOULDER={i=22}, BONE_RIGHTELBOW={i=23},
    BONE_RIGHTWRIST={i=24}, BONE_RIGHTHAND={i=25}, BONE_RIGHTTHUMB={i=26},
    BONE_LEFTUPPERTORSO={i=31}, BONE_LEFTSHOULDER={i=32}, BONE_LEFTELBOW={i=33},
    BONE_LEFTWRIST={i=34}, BONE_LEFTHAND={i=35}, BONE_LEFTTHUMB={i=36},
    BONE_LEFTHIP={i=41}, BONE_LEFTKNEE={i=42}, BONE_LEFTANKLE={i=43}, BONE_LEFTFOOT={i=44},
    BONE_RIGHTHIP={i=51}, BONE_RIGHTKNEE={i=52}, BONE_RIGHTANKLE={i=53}, BONE_RIGHTFOOT={i=54}
}
local shootingBoneNames = {
    [1]='Таз (верхняя точка)', [2]='Таз', [3]='Позвоночник', [4]='Верхняя часть туловища',
    [5]='Шея', [6]='Голова (верхняя точка)', [7]='Голова (средняя точка)', [8]='Голова',
    [21]='Правая сторона туловища', [22]='Правое плечо', [23]='Правый локоть',
    [24]='Правое запястье', [25]='Правая кисть', [26]='Большой палец правой руки',
    [31]='Левая сторона туловища', [32]='Левое плечо', [33]='Левый локоть',
    [34]='Левое запястье', [35]='Левая кисть', [36]='Большой палец левой руки',
    [41]='Левое бедро', [42]='Левое колено', [43]='Левая лодыжка', [44]='Левая стопа',
    [51]='Правое бедро', [52]='Правое колено', [53]='Правая лодыжка', [54]='Правая стопа'
}
local shootingBoneIds = {1,2,3,4,5,6,7,8,21,22,23,24,25,26,31,32,33,34,35,36,41,42,43,44,51,52,53,54}
local function shootingFix(angle)
    while angle > math.pi do angle = angle - math.pi * 2 end
    while angle < -math.pi do angle = angle + math.pi * 2 end
    return angle
end
local function shootingGetBodyPartCoordinates(id, ped)
    if not ped or not doesCharExist(ped) then return 0, 0, 0 end
    local ptr = getCharPointer(ped)
    if not ptr or ptr == 0 then return 0, 0, 0 end
    local vec = ffi.new('float[3]')
    shootingBoneFn(ffi.cast('void*', ptr), vec, id, true)
    return tonumber(vec[0]), tonumber(vec[1]), tonumber(vec[2])
end
local function shootingIsStunned(ped)
    for _, anim in ipairs(shootingAnimations) do
        if isCharPlayingAnim(ped or PLAYER_PED, anim) then return true end
    end
    return false
end
local function shootingARGBToHex(values)
    local out = '0X'
    for _, value in ipairs(values) do
        local n = math.max(0, math.min(255, math.floor(tonumber(value) or 0)))
        out = out .. string.format('%02X', n)
    end
    return out
end
local shootingExtra = { notice = '', noticeUntil = 0, playerList = {}, friendBuffer = imgui.new.char[32](), friendsPath = shootingConfigDir .. '\\UberTools_friends.txt', friends = {}, lastPlayerScan = 0, windowOpen = imgui.new.bool(false) }
local function shootingTargetAllowed(ped, playerId, myId, weapon)
    if playerId then
        local nick = sampGetPlayerNickname(playerId)
        if shootingExtra.isFriend and shootingExtra.isFriend(nick) then return false end
    end
    if not ped or ped == PLAYER_PED or not doesCharExist(ped) or isCharDead(ped) then return false end
    if shooting.lockEnabled[0] then
        local ax, ay, az = getCharCoordinates(PLAYER_PED)
        local tx, ty, tz = getCharCoordinates(ped)
        if getDistanceBetweenCoords3d(ax, ay, az, tx, ty, tz) > (tonumber(shooting.maxLockDistance[0]) or 150.0) then return false end
    end
    if shooting.checkSkin[0] and getCharModel(ped) == getCharModel(PLAYER_PED) then return false end
    if shooting.findmodel[0] then
        local match = shootingHasValue(shootingLists.models, getCharModel(ped))
        if shooting.findmodel_inversion[0] ~= match then return false end
    end
    if shooting.checkClist[0] and playerId and myId
        and sampGetPlayerColor(playerId) == sampGetPlayerColor(myId) then return false end
    if shooting.findcolor[0] and playerId then
        local match = shootingHasValue(shootingLists.colors, sampGetPlayerColor(playerId))
        if shooting.findcolor_inversion[0] ~= match then return false end
    end
    if shooting.skipNPCs[0] and playerId and sampIsPlayerNpc(playerId) then return false end
    if shooting.skipPaused[0] and playerId and sampIsPlayerPaused(playerId) then return false end
    return true
end
local shootingAimActive = false
local shootingLastAimAt = 0
local shootingLockedPed = nil
shootingExtra.loadFriends = function()
    shootingExtra.friends = {}
    local f = io.open(shootingExtra.friendsPath, 'r')
    if not f then
        f = io.open(shootingExtra.friendsPath, 'w')
        if f then f:close() end
        return
    end
    for line in f:lines() do
        local nick = line:gsub('^%s+', ''):gsub('%s+$', '')
        if nick ~= '' then shootingExtra.friends[nick:lower()] = true end
    end
    f:close()
end
shootingExtra.saveFriends = function()
    local f = io.open(shootingExtra.friendsPath, 'w')
    if not f then return end
    local names = {}
    for nick in pairs(shootingExtra.friends) do names[#names + 1] = nick end
    table.sort(names)
    for _, nick in ipairs(names) do f:write(nick .. '\n') end
    f:close()
end
shootingExtra.isFriend = function(nick)
    if not nick then return false end
    nick = tostring(nick):gsub('^%s+', ''):gsub('%s+$', ''):lower()
    return shootingExtra.friends[nick] == true
end
shootingExtra.notify = function(text)
    shootingExtra.notice = text
    shootingExtra.noticeUntil = os.clock() + 2.5
end
shootingExtra.refreshPlayerList = function()
    local now = os.clock()
    if now - shootingExtra.lastPlayerScan < 0.20 then return end
    shootingExtra.lastPlayerScan = now
    local list = {}
    if not isSampAvailable() or not isPlayerPlaying(PLAYER_HANDLE) then
        shootingExtra.playerList = list
        return
    end
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    for _, ped in ipairs(getAllChars()) do
        if ped ~= PLAYER_PED and doesCharExist(ped) and not isCharDead(ped) then
            local found, id = sampGetPlayerIdByCharHandle(ped)
            if found and id ~= nil and sampIsPlayerConnected(id) then
                local nick = sampGetPlayerNickname(id) or ('ID ' .. tostring(id))
                local x, y, z = getCharCoordinates(ped)
                local distance = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
                if distance <= math.max(1.0, tonumber(shooting.maxLockDistance[0]) or 150.0)
                    and not shootingExtra.isFriend(nick) then
                    list[#list + 1] = { ped = ped, id = id, nick = nick, distance = distance }
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.distance < b.distance end)
    shootingExtra.playerList = list
    if shootingLockedPed then
        local stillValid = false
        for _, item in ipairs(list) do if item.ped == shootingLockedPed then stillValid = true break end end
        if not stillValid then
            shootingLockedPed = nil
            shootingExtra.notify('Фиксация снята: цель вне радиуса или недоступна')
        end
    end
end
shootingExtra.findCrosshairPlayer = function()
    local sw, sh = getScreenResolution()
    local centerX, centerY = sw * 0.5, sh * 0.5
    -- Ищем по свежему списку педов, а не по кэшу playerList:
    -- клавиша может быть нажата раньше очередного обновления списка.
    local best, bestScore = nil, 110 * 110
    if not isSampAvailable() then return nil end
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    for _, ped in ipairs(getAllChars()) do
        if ped ~= PLAYER_PED and doesCharExist(ped) and not isCharDead(ped) then
            local found, playerId = sampGetPlayerIdByCharHandle(ped)
            if found and playerId ~= nil and sampIsPlayerConnected(playerId) then
                local nick = sampGetPlayerNickname(playerId) or ('ID ' .. tostring(playerId))
                local tx, ty, tz = getCharCoordinates(ped)
                local distance = getDistanceBetweenCoords3d(px, py, pz, tx, ty, tz)
                local maxDistance = math.max(1.0, tonumber(shooting.maxLockDistance[0]) or 150.0)
                if distance <= maxDistance and not shootingExtra.isFriend(nick) then
                    -- Проверяем несколько высот: прицел может быть на корпусе,
                    -- а не строго на одной точке около головы.
                    local sampleHeights = { 0.45, 0.85, 1.15 }
                    for _, height in ipairs(sampleHeights) do
                        local sx, sy, visible = nil, nil, false
                        if isPointOnScreen(tx, ty, tz + height, 0.0) then
                            sx, sy = convert3DCoordsToScreen(tx, ty, tz + height)
                            visible = sx ~= nil and sy ~= nil
                        end
                        if visible then
                            local dx, dy = sx - centerX, sy - centerY
                            local score = dx * dx + dy * dy
                            if score < bestScore then
                                bestScore = score
                                best = { ped = ped, id = playerId, nick = nick, distance = distance }
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

shootingExtra.drawLockNotice = function()
    if os.clock() > shootingExtra.noticeUntil or shootingExtra.notice == '' then return end
    local sw, sh = getScreenResolution()
    local label = cp(shootingExtra.notice)
    local width = renderGetFontDrawTextLength(statusFont, label)
    renderFontDrawText(statusFont, label, (sw - width) / 2, sh * 0.70, 0xFFFFFFFF, 0xC0000000)
end
local function shootingUpdateAim()
    shootingAimActive = false
    if not shooting.aim[0] then return end
    if shooting.lockEnabled[0] and not shootingLockedPed then return end
    local fireKey = shooting.auto[0] and vkeys.VK_RBUTTON or vkeys.VK_LBUTTON
    local requestLock = false
    local lockedAimHeld = shooting.lockEnabled[0] and shootingLockedPed ~= nil and isKeyDown(vkeys.VK_RBUTTON)
    if not isKeyDown(fireKey) and not requestLock and not lockedAimHeld then return end
    if sampIsChatInputActive() or sampIsDialogActive() or sampIsCursorActive() then return end
    if not isPlayerPlaying(PLAYER_HANDLE) then return end
    if shooting.checkDrive[0] and isCharInAnyCar(PLAYER_PED) then return end
    if shooting.checkStun[0] and shootingIsStunned(PLAYER_PED) then return end
    local weapon = getCurrentCharWeapon(PLAYER_PED)
    if shooting.findweapon[0] then
        local match = shootingHasValue(shootingLists.weapons, weapon)
        if shooting.findweapon_inversion[0] ~= match then return end
    end
    local camX, camY, camZ = getActiveCameraCoordinates()
    local candidates = {}
    if shooting.lockEnabled[0] and shootingLockedPed and doesCharExist(shootingLockedPed) and not isCharDead(shootingLockedPed) then
        -- При ручной фиксации обрабатываем именно выбранный ped, не полагаясь на
        -- findAllRandomCharsInSphere (он может не вернуть выбранного SAMP-игрока).
        candidates[1] = shootingLockedPed
    else
        local found, candidatePed = findAllRandomCharsInSphere(camX, camY, camZ,
            math.max(shooting.radius[0], shooting.lockEnabled[0] and shooting.maxLockDistance[0] or 0), false, shooting.skipDead[0])
        while found do
            candidates[#candidates + 1] = candidatePed
            found, candidatePed = findAllRandomCharsInSphere(camX, camY, camZ,
                math.max(shooting.radius[0], shooting.lockEnabled[0] and shooting.maxLockDistance[0] or 0), true, shooting.skipDead[0])
        end
    end
    if #candidates == 0 then return end
    local srcPitch = shootingFix(representIntAsFloat(readMemory(0xB6F248, 4, false)))
    local srcYaw = shootingFix(representIntAsFloat(readMemory(0xB6F258, 4, false)))
    local pitchCoeff, yawCoeff = 0.0, 0.0
    if (weapon >= 22 and weapon <= 29) or weapon == 32 then pitchCoeff, yawCoeff = -0.0778, 0.04253
    elseif weapon == 30 or weapon == 31 then pitchCoeff, yawCoeff = -0.052, 0.028
    elseif weapon == 33 then pitchCoeff, yawCoeff = -0.0357, 0.01897 end
    local myFound, myId = sampGetPlayerIdByCharHandle(PLAYER_PED)
    local bestYaw, bestPitch, bestScore = 0.0, 0.0, math.huge
    local bestDistance, bestProtection = math.huge, math.huge
    local bestPed, bestPlayerPed, lockedPedSeen = nil, nil, false
    for _, ped in ipairs(candidates) do
        local pidFound, playerId = sampGetPlayerIdByCharHandle(ped)
        local protection = math.huge
        if pidFound and playerId then
            protection = (tonumber(sampGetPlayerHealth(playerId)) or 0) + (tonumber(sampGetPlayerArmor(playerId)) or 0)
        end
        local allowed = shootingTargetAllowed(ped, pidFound and playerId or nil, myFound and myId or nil, weapon)
        if shooting.lockEnabled[0] and shootingLockedPed then
            if ped == shootingLockedPed then lockedPedSeen = true else allowed = false end
        end
        if shooting.checkProtected[0] then
            if not pidFound or not playerId or protection > bestProtection then
                allowed = false
            elseif protection < bestProtection then
                bestProtection = protection
                bestScore = math.huge
            end
        end
        if allowed then
            for _, part in pairs(shootingBodyParts) do
                local boneId = part.i
                local boneAllowed = true
                if shooting.findbone[0] then
                    local match = shootingHasValue(shootingLists.bones, boneId)
                    -- Обычный режим: разрешены только кости, отмеченные в TXT/списке.
                    -- Инверсия: разрешены все кости, кроме отмеченных.
                    if shooting.findbone_inversion[0] then
                        boneAllowed = not match
                    else
                        boneAllowed = match
                    end
                end
                if boneAllowed then
                    local x, y, z = shootingGetBodyPartCoordinates(boneId, ped)
                    if (not shooting.skipOut[0] or isPointOnScreen(x, y, z, 0.0))
                        and isLineOfSightClear(camX, camY, camZ, x, y, z,
                            shooting.checkBuildings[0], shooting.checkVehicles[0], shooting.checkActors[0],
                            shooting.checkObjects[0], shooting.checkParticles[0]) then
                        local distance = getDistanceBetweenCoords3d(camX, camY, camZ, x, y, z)
                        local yaw = shootingFix(math.rad(getHeadingFromVector2d(x - camX, y - camY) - 90.0) + yawCoeff)
                        local pitch = shootingFix(math.atan2(z - camZ, math.sqrt((x-camX)^2 + (y-camY)^2)) + pitchCoeff)
                        local dyaw = shootingFix(yaw - srcYaw)
                        local dpitch = shootingFix(pitch - srcPitch)
                        if shooting.reverse[0] then dyaw, dpitch = -dyaw, -dpitch end
                        local inFov = not shooting.fieldofvisible[0]
                            or (math.abs(dyaw) < shooting.fieldofvisible_radians[0]
                            and math.abs(dpitch) < shooting.fieldofvisible_radians[0])
                        if inFov then
                            local score = math.abs(dyaw) + math.abs(dpitch)
                            if shooting.skipFar[0] then score = distance end
                            if score < bestScore then
                                bestScore, bestDistance = score, distance
                                bestYaw, bestPitch = dyaw, dpitch
                                bestPed = ped
                                if pidFound and playerId then bestPlayerPed = ped end
                            end
                        end
                    end
                end
            end
        end
    end
    if shooting.lockEnabled[0] then
        if shootingLockedPed and not lockedPedSeen then
            -- Список игроков проверяет дистанцию и доступность отдельно от режима наведения.
            -- Не сбрасываем цель только из-за того, что она временно вне радиуса поиска костей.
        end
    else
        shootingLockedPed = nil
    end
    if bestScore < math.huge then
        local smooth = math.max(1, shooting.time[0])
        setCameraPositionUnfixed(srcPitch + bestPitch / smooth, srcYaw + bestYaw / smooth)
        shootingAimActive = true
    end
end
local function shootingUpdateTrigger()
    if not shooting.trigger[0] or not isKeyDown(vkeys.VK_RBUTTON)
        or sampIsChatInputActive() or sampIsDialogActive() or sampIsCursorActive() then return end
    local camX, camY, camZ = getActiveCameraCoordinates()
    local crossX, crossY = convertGameScreenCoordsToWindowScreenCoords(339.1, 179.1)
    local aimX, aimY, aimZ = convertScreenCoordsToWorld3D(crossX, crossY, shooting.trigger_radius[0])
    local hit, col = processLineOfSight(camX, camY, camZ, aimX, aimY, aimZ,
        shooting.trigger_checkSolid[0], shooting.trigger_car[0], shooting.trigger_ped[0],
        shooting.trigger_object[0], shooting.trigger_particle[0], shooting.trigger_seeThrough[0],
        shooting.trigger_ignoreSomeObjects[0], shooting.trigger_shotThrough[0])
    if hit and col and col.pos then
        local clear = isLineOfSightClear(camX, camY, camZ, col.pos[1], col.pos[2], col.pos[3],
            not shooting.trigger_checkSolid[0], not shooting.trigger_car[0], not shooting.trigger_ped[0],
            not shooting.trigger_object[0], not shooting.trigger_particle[0])
        if clear then
            local continue = true
            if col.entityType == 2 and isCharInCar(PLAYER_PED, getVehiclePointerHandle(col.entity)) then continue = false end
            if col.entityType == 3 and PLAYER_PED == getCharPointerHandle(col.entity) then continue = false end
            if continue then writeMemory(0xB7347A, 4, 255, 0) end
        end
    end
end
local function shootingDrawFov()
    if not shooting.aim[0] or not shooting.fieldofvisible[0] or not shooting.fieldofvisible_visible[0] then return end
    local width, height = getScreenResolution()
    local fov = getCameraFov() * 0.0174533
    local coef = width / math.max(0.001, fov)
    local distance = shooting.fieldofvisible_radians[0] * coef
    local cx, cy = convertGameScreenCoordsToWindowScreenCoords(339.1, 179.1)
    local border = shootingARGBToHex({shooting.fieldofvisible_border_alpha[0], shooting.fieldofvisible_border_red[0], shooting.fieldofvisible_border_green[0], shooting.fieldofvisible_border_blue[0]})
    local fill = shootingARGBToHex({shooting.fieldofvisible_bcolor_alpha[0], shooting.fieldofvisible_bcolor_red[0], shooting.fieldofvisible_bcolor_green[0], shooting.fieldofvisible_bcolor_blue[0]})
    renderDrawBoxWithBorder(cx - distance/2, cy - distance/2, distance, distance, fill, 1, border)
end
local function shootingDrawStatus()
    if not shooting.showStatus[0] or (not shooting.aim[0] and not shooting.trigger[0]) then return end
    local sw, sh = getScreenResolution()
    local label = 'AIM включён'
    local encoded = cp(label)
    local width = renderGetFontDrawTextLength(statusFont, encoded)
    -- По центру экрана, немного ниже прицела — примерно на уровне персонажа.
    renderFontDrawText(statusFont, encoded, (sw - width) / 2, sh * 0.54, 0xFF65E6A5, 0x90000000)
end
local function shootingUpdate()
    local now = os.clock()
    if (now - shootingLastAimAt) * 1000 >= math.max(1, shooting.time[0]) then
        shootingLastAimAt = now
        shootingUpdateAim()
    end
    shootingUpdateTrigger()
    shootingDrawFov()
end

-- Skeletal WallHack: скелет игроков, режимы bones / names / all.
-- [COMBAT / SKELETAL WALLHACK / MODULE] Скелет, ники, режимы и статус.
skeletalWH = (function()
local mode = 'all'
local nameTagSaved = nil
local getBonePosition = ffi.cast('int (__thiscall*)(void*, float*, int, bool)', 0x5E4280)
local bonePairs = {
    {2, 3}, {3, 4}, {4, 5},
    {4, 41}, {41, 42}, {42, 43},
    {4, 51}, {51, 52}, {52, 53},
    {2, 21}, {21, 22}, {22, 23},
    {2, 31}, {31, 32}, {32, 33}
}

-- Один временный буфер переиспользуется между всеми кадрами и игроками.
-- Указатель персонажа и FFI-cast создаются один раз на игрока.
local boneBuffer = ffi.new('float[3]')

local function invokeBonePosition(pedPtr, vec, boneId)
    return getBonePosition(pedPtr, vec, boneId, true)
end

local function skeletalBoneCoords(pedPtr, vec, boneId)
    local ok = pcall(invokeBonePosition, pedPtr, vec, boneId)
    if not ok then return nil end
    return tonumber(vec[0]), tonumber(vec[1]), tonumber(vec[2])
end

local function setNames(enable)
    local settings = sampGetServerSettingsPtr()

    if enable then
        if not settings or settings == 0 then return end
        if nameTagSaved == nil then
            local ok, saved = pcall(function()
                return {
                    distance = memory.getfloat(settings + 39),
                    walls = memory.getint8(settings + 47),
                    show = memory.getint8(settings + 56),
                    ptr = settings
                }
            end)
            if not ok or not saved then return end
            nameTagSaved = saved
        end
        pcall(memory.setfloat, settings + 39, 1488.0)
        pcall(memory.setint8, settings + 47, 0)
        pcall(memory.setint8, settings + 56, 1)
    elseif nameTagSaved ~= nil then
        local saved = nameTagSaved
        local restorePtr = saved.ptr or settings
        if restorePtr and restorePtr ~= 0 then
            pcall(memory.setfloat, restorePtr + 39, saved.distance)
            pcall(memory.setint8, restorePtr + 47, saved.walls)
            pcall(memory.setint8, restorePtr + 56, saved.show)
            nameTagSaved = nil
        end
    end
end

local function drawBones()
    if not wallhackEnabled or mode == 'names' or not isSampAvailable() then return end
    if isPauseMenuActive() or isKeyDown(0x77) then return end -- F8

    for playerId = 0, sampGetMaxPlayerId() do
        if sampIsPlayerConnected(playerId) then
            local found, ped = sampGetCharHandleBySampPlayerId(playerId)
            if found and ped and doesCharExist(ped) and isCharOnScreen(ped) then
                local pedPtr = getCharPointer(ped)
                if pedPtr and pedPtr ~= 0 then
                    pedPtr = ffi.cast('void*', pedPtr)
                    local rawColor = sampGetPlayerColor(playerId) or 0xFFFFFFFF
                    local red, green, blue = bit.band(bit.rshift(rawColor, 16), 0xFF),
                        bit.band(bit.rshift(rawColor, 8), 0xFF), bit.band(rawColor, 0xFF)
                    local lineColor = bit.bor(bit.lshift(0xFF, 24), bit.lshift(red, 16), bit.lshift(green, 8), blue)

                    for _, pair in ipairs(bonePairs) do
                        local x1, y1, z1 = skeletalBoneCoords(pedPtr, boneBuffer, pair[1])
                        local x2, y2, z2 = skeletalBoneCoords(pedPtr, boneBuffer, pair[2])
                        if x1 and x2 and isPointOnScreen(x1, y1, z1, 0.0)
                            and isPointOnScreen(x2, y2, z2, 0.0) then
                            local sx1, sy1 = convert3DCoordsToScreen(x1, y1, z1)
                            local sx2, sy2 = convert3DCoordsToScreen(x2, y2, z2)
                            if sx1 and sy1 and sx2 and sy2 then
                                renderDrawLine(sx1, sy1, sx2, sy2, 1.5, lineColor)
                            end
                        end
                    end
                end
            end
        end
    end
end

local function drawStatus()
    if not wallhackEnabled or not ui.wallhackText[0] then return end
    local screenW, screenH = getScreenResolution()
    local label = 'Skeletal WallHack: ON [' .. mode .. ']'
    local width = renderGetFontDrawTextLength(statusFont, label)
    renderFontDrawText(statusFont, label, (screenW - width) / 2, screenH - 42, 0xFF55FF75, 0x90000000)
end

return { setNames = setNames, drawBones = drawBones, drawStatus = drawStatus, getMode = function() return mode end, setMode = function(value) mode = value end }
end)()

-- ============================================================================
-- АВТОКЛИКЕР ДЛЯ МИНИ-ИГРЫ ВЗЛОМА / СБОРА ШАРА
-- Автор исходного фрагмента в сообщении не указан.
-- ============================================================================

-- [MINIGAME / CLICKER]

local function sendClickerPacket()
    local ok, bs = pcall(raknetNewBitStream)
    if not ok or not bs then return end

    local command = 'clickMinigame'

    local built = pcall(function()
        raknetBitStreamWriteInt8(bs, 220)
        raknetBitStreamWriteInt8(bs, 18)
        raknetBitStreamWriteInt16(bs, #command)
        raknetBitStreamWriteString(bs, command)
        raknetBitStreamWriteInt32(bs, 0)
    end)

    if built then
        pcall(raknetSendBitStream, bs)
    end

    pcall(raknetDeleteBitStream, bs)
end

local function updateClicker()
    if not ui.clicker[0] then
        clickerActive = false
        return
    end

    if clickerActive then
        sendClickerPacket()
    end
end

function onReceivePacket(packetId, bs)
    if packetId ~= 220 then return end

    pcall(function()
        raknetBitStreamIgnoreBits(bs, 8)

        local packetType = raknetBitStreamReadInt8(bs)
        if packetType ~= 17 then return end

        raknetBitStreamIgnoreBits(bs, 32)

        local length = raknetBitStreamReadInt16(bs)
        local encodingFlag = raknetBitStreamReadInt8(bs)

        if not length or length <= 0 then return end

        local command = (encodingFlag ~= 0)
            and raknetBitStreamDecodeString(bs, length + encodingFlag)
            or raknetBitStreamReadString(bs, length)

        if type(command) ~= 'string' then return end

        -- AutoBreak: независимая обработка
        pcall(function()
            if addons and addons.autoBreak
                and addons.autoBreak.onPacketCommand then
                addons.autoBreak.onPacketCommand(command)
            end
        end)

        -- Clicker: обработка состояния интерфейса
        local eventName, eventData = command:match(
            "^window%.executeEvent%('(.-)', [`'](%b[])[`']%);$"
        )

        if eventName ~= 'event.setActiveView' then return end

        clickerActive = false

        local okJson, data = pcall(decodeJson, eventData)

        if not okJson or type(data) ~= 'table' then return end

        for _, view in ipairs(data) do
            if view == 'Clicker' then
                clickerActive = true
                break
            end
        end
    end)
end


-- ============================================================================
-- NOFUCKINGPROPS
-- Автор исходного фрагмента в сообщении не указан.
-- ============================================================================
local noCollisionProps = {
    [716]=true,[733]=true,[737]=true,[792]=true,[1211]=true,[1216]=true,[1220]=true,
    [1223]=true,[1224]=true,[1226]=true,[1229]=true,[1230]=true,[1231]=true,[1232]=true,
    [1233]=true,[1257]=true,[1258]=true,[1280]=true,[1283]=true,[1284]=true,[1285]=true,
    [1286]=true,[1287]=true,[1288]=true,[1289]=true,[1290]=true,[1291]=true,[1293]=true,
    [1294]=true,[1297]=true,[1300]=true,[1315]=true,[1350]=true,[1351]=true,[1352]=true,
    [1373]=true,[1374]=true,[1375]=true,[1408]=true,[1411]=true,[1412]=true,[1413]=true,
    [1418]=true,[1438]=true,[1440]=true,[1447]=true,[1460]=true,[1461]=true,[1468]=true,
    [1478]=true,[1568]=true,[3276]=true,[3460]=true,[3516]=true,[3853]=true,[3855]=true
}

-- [VEHICLE / ADDITIONAL ACTIONS] NoProps, SoftFlip, Trailer и NoCollision.
-- Функции расположены последовательными блоками и используют общие проверки транспорта.
-- [VEHICLE / NO FUCKING PROPS / LOGIC] Удаление визуальных предметов из рук.
local function updateNoFuckingProps(car, now)
    if not ui.noProps[0] then return end
    now = now or os.clock()
    if now - noPropsLastAt < 0.15 then return end
    noPropsLastAt = now
    if not car or not doesVehicleExist(car) or getDriverOfCar(car) ~= PLAYER_PED or getCarSpeed(car) < 10 then return end
    for _, object in pairs(getAllObjects()) do
        if object and doesObjectExist(object) then
            local model = getObjectModel(object)
            if noCollisionProps[model] then
                sortOutObjectCollisionWithCar(object, car)
                if isVehicleTouchingObject(car, object) then
                    breakObject(object, 0)
                    break
                end
            end
        end
    end
end

-- ============================================================================
-- НЕЗАМЕТНЫЙ ПЕРЕВОРОТ АВТО
-- Автор исходного фрагмента в сообщении не указан.
-- ============================================================================
-- [VEHICLE / SOFT FLIP / LOGIC] Неприметное выравнивание автомобиля.
local function updateSoftCarFlip(car)
    if not ui.carFlip[0] or not car then return end
    if not isCharOnAnyBike(PLAYER_PED)
        and not isCharInAnyPlane(PLAYER_PED) and not isCharInAnyHeli(PLAYER_PED) then
        if doesVehicleExist(car) then
            local roll = getCarRoll(car)
            if roll > 60 then
                addToCarRotationVelocity(car, 0.0, 0.03, 0.0)
            elseif roll < -60 then
                addToCarRotationVelocity(car, 0.0, -0.03, 0.0)
            end
        end
    end
end

-- ============================================================================
-- ATTACH TRAILER
-- Исходный автор: Yuriy Code. Клавиша J, команда /atr.
-- ============================================================================
local TRAILER_AIM_RADIUS = 150

local function findTrailerTarget(cab)
    if not cab or getDriverOfCar(cab) ~= PLAYER_PED then return nil end
    local sw, sh = getScreenResolution()
    local left, top = sw / 2 - TRAILER_AIM_RADIUS / 2, sh / 3.3 - TRAILER_AIM_RADIUS / 2
    local right, bottom = left + TRAILER_AIM_RADIUS, top + TRAILER_AIM_RADIUS
    renderDrawLine(left, top, right, top, 3, -1)
    renderDrawLine(left, top, left, bottom + 3, 3, -1)
    renderDrawLine(left, bottom, right, bottom, 3, -1)
    renderDrawLine(right, top, right, bottom, 3, -1)

    local px, py, pz = getCharCoordinates(PLAYER_PED)
    for _, veh in ipairs(getAllVehicles()) do
        if veh ~= cab and doesVehicleExist(veh) then
            local x, y, z = getCarCoordinates(veh)
            local sx, sy = convert3DCoordsToScreen(x, y, z)
            if sx and sy and sx >= left and sx <= right and sy >= top and sy <= bottom
                and isCarOnScreen(veh)
                and getDistanceBetweenCoords3d(px, py, pz, x, y, z) <= 20.0 then
                renderDrawLine(sx, sy, left + TRAILER_AIM_RADIUS / 2, top + TRAILER_AIM_RADIUS / 2, 3, -1)
                return veh
            end
        end
    end
    return nil
end

-- [VEHICLE / ATTACH TRAILER / INPUT + LOGIC] Прицеп и назначенная клавиша.
local function updateAttachTrailer(cab)
    if not ui.attachTrailer[0] or not attachTrailerActive then
        attachTrailerTarget = nil
        attachTrailerKeyWasDown = false
        return
    end
    local down = keybindActivationDown("attachTrailer")
    if down and cab and getDriverOfCar(cab) == PLAYER_PED then
        attachTrailerTarget = findTrailerTarget(cab)
    end
    if attachTrailerKeyWasDown and not down then
        local target = attachTrailerTarget
        cab = cab or currentCar()
        if target and cab and doesVehicleExist(target) and doesVehicleExist(cab) then
            if isTrailerAttachedToCab(target, cab) then
                detachTrailerFromCab(target, cab)
            else
                attachTrailerToCab(target, cab)
            end
        end
        attachTrailerTarget = nil
    end
    attachTrailerKeyWasDown = down
end

-- ============================================================================
-- NO COLLISION CAR
-- Оригинальный автор исходника: MyVehicleMenu. Удерживать N.
-- ============================================================================
local function getNearestOtherVehicle(radius, own, x, y, z)
    -- Автомобиль и координаты игрока передаются из текущего обновления,
    -- чтобы не запрашивать их повторно в одном кадре.
    if not own or not doesVehicleExist(own) then return nil end
    if x == nil or y == nil or z == nil then
        x, y, z = getCharCoordinates(PLAYER_PED)
    end
    local best, bestDist = nil, radius or 300.0
    for _, veh in ipairs(getAllVehicles()) do
        if veh ~= own and doesVehicleExist(veh) then
            local vx, vy, vz = getCarCoordinates(veh)
            local dist = getDistanceBetweenCoords3d(x, y, z, vx, vy, vz)
            if dist < bestDist then best, bestDist = veh, dist end
        end
    end
    return best
end

-- [VEHICLE / NO COLLISION CAR / INPUT + LOGIC] Управление отсутствием коллизии.
local function updateNoCollisionCar(car)
    -- Всегда обновляем состояние клавиши: иначе нажатие во время меню/диалога
    -- может оставить устаревшее состояние и сломать следующее переключение.
    local keyPressed = keybindJustPressed('noCollisionCar')
    if ui.noCollisionCar[0] and keyPressed then
        if (cfg.main.noCollisionCarMode or 0) == 1 then
            noCollisionToggleActive = not noCollisionToggleActive
        end
    end
    if not ui.noCollisionCar[0] then noCollisionToggleActive = false; ui.mainNoCollisionActive = false end
    local noCollisionHasKey = keys.noCollisionCar and #keys.noCollisionCar > 0
    local active = ui.noCollisionCar[0] and car ~= nil and
        (ui.mainNoCollisionActive or
         (not noCollisionHasKey) or
         (((cfg.main.noCollisionCarMode or 0) == 1 and noCollisionToggleActive) or
          ((cfg.main.noCollisionCarMode or 0) == 0 and keybindActivationDown('noCollisionCar'))))
    ui.noCollisionActiveNow = active
    if active then
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local nearest = getNearestOtherVehicle(300.0, car, px, py, pz)
        if nearest and nearest ~= noCollisionTarget then
            if noCollisionTarget and doesVehicleExist(noCollisionTarget) then
                setCarCollision(noCollisionTarget, true)
            end
            noCollisionTarget = nearest
            setCarCollision(noCollisionTarget, false)
        end
    elseif noCollisionTarget then
        if doesVehicleExist(noCollisionTarget) then setCarCollision(noCollisionTarget, true) end
        noCollisionTarget = nil
    end
end

-- [UI / VEHICLE STATUS DRAW] Статусы транспортных функций, общие координаты/шрифт.
function ui.drawAirBrakeStatus()
    if not airBrake.active then return end
    local sw, sh = getScreenResolution()
    local label = cp('AIRBRAKE  |  АКТИВИРОВАН')
    local width = renderGetFontDrawTextLength(statusFont, label)
    renderFontDrawText(statusFont, label, (sw - width) / 2, sh * 0.56, 0xFF65E6A5, 0xC0000000)
end

function ui.drawFlatTiresStatus()
    if not flatTiresNoticeText or os.clock() >= flatTiresNoticeUntil then return end
    local sw, sh = getScreenResolution()
    local label = cp(flatTiresNoticeText)
    local color = flatTiresNoticeText:find('АКТИВИРОВАНА', 1, true) and 0xFF65E6A5 or 0xFFFF7777
    local width = renderGetFontDrawTextLength(statusFont, label)
    renderFontDrawText(statusFont, label, (sw - width) / 2, sh * 0.64, color, 0xC0000000)
end

function ui.drawNoCollisionStatus()
    if not ui.noCollisionActiveNow then return end
    local sw, sh = getScreenResolution()
    local label = cp('NO COLLISION CAR  |  ВКЛЮЧЕН')
    local width = renderGetFontDrawTextLength(statusFont, label)
    -- Отдельная нижняя линия: не пересекается с уведомлением AIM и другими статусами.
    renderFontDrawText(statusFont, label, (sw - width) / 2, sh * 0.60, 0xFF65E6A5, 0xC0000000)
end

function ui.drawGodCarStatus()
    ui.godStatusActiveNow = ui.god[0] and godActive
    if not ui.godStatusActiveNow or cfg.main.showGodStatus == false then return end
    local sw, sh = getScreenResolution()
    local custom = ffi.string(ui.godStatusBuffer)
    if custom == '' then custom = 'GM CAR ВКЛЮЧЕН' end
    local label = cp(custom)
    local width = renderGetFontDrawTextLength(statusFont, label)
    renderFontDrawText(statusFont, label, (sw - width) / 2, sh * 0.68, 0xFF65E6A5, 0xC0000000)
end

-- ============================================================================
-- CUT BRAKE / ACTIVE FLIP / QUICK EXIT / EXPLOSION INVERT
-- Оригинальный источник: MyVehicleMenu.
-- ============================================================================
-- [VEHICLE / EXTRA ACTIONS]
-- Отдельные обработчики дополнительных действий автомобиля.
-- Порядок вызовов в update() соответствует исходному обработчику.
local extraVehicleActions = {}

-- CutBrake: одноразово сбрасывает продольную скорость.
function extraVehicleActions.cutBrake(car, inCar, blocked)
    -- Опрос клавиши выполняется до дополнительных блокировок, чтобы нажатие
    -- при активном курсоре не сработало позже после его закрытия.
    local keyPressed = keybindJustPressed("cutBrake")
    -- Не оставляем фоновый цикл, который мог постоянно задавать скорость автомобилю.
    if ui.cutBrake[0] and inCar and not isSampfuncsConsoleActive() and keyPressed then
        cutBrakeActive = false
        pcall(setCarForwardSpeed, car, 0.0)
    end
end

-- ActiveFlip: выравнивает автомобиль по вертикали.
function extraVehicleActions.activeFlip(car, inCar, blocked)
    local keyPressed = keybindJustPressed("activeFlip")
    if inCar and not isSampfuncsConsoleActive() and ui.activeFlip[0] and keyPressed
        and not isCharOnAnyBike(PLAYER_PED) and not isCharInAnyPlane(PLAYER_PED)
        and not isCharInAnyHeli(PLAYER_PED) then
        local x, y, z = getOffsetFromCarInWorldCoords(car, 0.0, 0.0, 0.0)
        setCarCoordinates(car, x, y, z)
        -- Поддержка разных сборок MoonLoader: если функция доступна, выровнять roll.
        if type(setCarRoll) == 'function' then pcall(setCarRoll, car, 0.0) end
    end
end

-- QuickExit: высаживает персонажа сбоку от машины.
function extraVehicleActions.quickExit(car, inCar)
    local keyPressed = keybindJustPressed("quickExit")
    if inCar and not isSampfuncsConsoleActive() and ui.quickExit[0] and keyPressed then
        -- Высаживаем сбоку от машины, а не в её центре (центр мог блокировать выход).
        local x, y, z = getOffsetFromCarInWorldCoords(car, 1.8, 0.0, 0.0)
        -- В разных сборках доступны разные варианты выхода из транспорта.
        if type(warpCharFromCarToCoord) == 'function' then
            pcall(warpCharFromCarToCoord, PLAYER_PED, x, y, z)
        end
        if isCharInAnyCar(PLAYER_PED) and type(taskLeaveAnyCar) == 'function' then
            pcall(taskLeaveAnyCar, PLAYER_PED)
        end
        if isCharInAnyCar(PLAYER_PED) and type(warpCharFromCarToCoord) == 'function' then
            pcall(warpCharFromCarToCoord, PLAYER_PED, x, y, z)
        end
    end
end

-- ExplosionInvert: восстанавливает здоровье перевёрнутого автомобиля.
function extraVehicleActions.explosionInvert(car, inCar, blocked)
    if inCar and ui.explosionInvert[0] and not blocked and isCarUpsidedown(car) then
        setCarHealth(car, 1000.0)
    end
end

-- Общая точка обновления дополнительных действий автомобиля.
function extraVehicleActions.update(car)
    car = car or currentCar()
    local inCar = car ~= nil
    local blocked = sampIsChatInputActive() or sampIsDialogActive()
        or sampIsCursorActive() or isSampfuncsConsoleActive()

    extraVehicleActions.cutBrake(car, inCar, blocked)
    extraVehicleActions.activeFlip(car, inCar, blocked)
    extraVehicleActions.quickExit(car, inCar)
    extraVehicleActions.explosionInvert(car, inCar, blocked)
end

-- ============================================================================
-- CAR CAMERA LOCK
-- Оригинальный автор: Kingleonide.
-- ============================================================================
-- [VEHICLE / CAMERA LOCK / LOGIC] Блокировка камеры относительно автомобиля.
local function updateCarCameraLock()
    if not ui.cameraLock[0] then
        if cameraLockMode ~= 0 then restoreCamera() end
        cameraLockMode, cameraLockVehicle = 0, nil
        return
    end
    if keybindJustPressed("cameraLock") then
        if not isCharInAnyCar(PLAYER_PED) then
            cameraLockMode, cameraLockVehicle = 0, nil
            restoreCamera()
            return
        end
        cameraLockVehicle = storeCarCharIsInNoSave(PLAYER_PED)
        cameraLockMode = (cameraLockMode + 1) % 3
        if cameraLockMode == 0 then
            restoreCamera()
        elseif cameraLockMode == 1 then
            setCameraBehindPlayer()
        elseif cameraLockMode == 2 and cameraLockVehicle and doesVehicleExist(cameraLockVehicle) then
            attachCameraToVehicle(cameraLockVehicle, 0.0, -27.0, 8.0)
        end
    end
    if cameraLockMode ~= 0 and (not cameraLockVehicle or not doesVehicleExist(cameraLockVehicle)
        or not isCharInAnyCar(PLAYER_PED) or storeCarCharIsInNoSave(PLAYER_PED) ~= cameraLockVehicle) then
        cameraLockMode, cameraLockVehicle = 0, nil
        restoreCamera()
    end
end

-- ============================================================================
-- ONE HIT OBJECT DESTROYED
-- Оригинальный автор исходного фрагмента не указан.
-- Патч адресный для конкретной версии GTA SA; применяется только по кнопке.
-- ============================================================================
-- [WORLD / ONE HIT PATCH / LOGIC] Одноразовое применение адресного патча.
local function applyOneHitObjectPatch()
    if oneHitApplied then return end
    local ok, mem = pcall(require, 'memory')
    if not ok or not mem then
        sampAddChatMessage(cp('[UberTools] Не удалось загрузить memory для OneHitObjectDestroyed.'), 0xFFFF7777)
        return
    end
    local patched, err = pcall(function() mem.fill(0x5A0E1E, 0x90, 2, true) end)
    if patched then
        oneHitApplied = true
        sampAddChatMessage(cp('[UberTools] OneHitObjectDestroyed применён. Для отмены перезапусти игру.'), 0xFF8BE9FD)
    else
        sampAddChatMessage(cp('[UberTools] Ошибка патча OneHitObjectDestroyed: ' .. tostring(err)), 0xFFFF7777)
    end
end

-- ============================================================================
-- FISHEYE EFFECT+ (замена старой реализации кодом J-H)
-- ============================================================================
local fishEyeEnabled = false
local currentFov = 90.0
local fishEyeConfigPath = getWorkingDirectory() .. '\\fish_eye.cfg'

local function msg(text)
    sampAddChatMessage(string.format('[FishEyeEffect+] {ffffff}%s', tostring(text)), 0xFFCD5C5C)
end

-- [CAMERA / FISHEYE / SETTINGS + LOGIC] Загрузка, сохранение и управление FOV.
local function loadFishEyeConfig()
    local file = io.open(fishEyeConfigPath, 'r')
    if file then
        local content = file:read('*a')
        file:close()
        local savedEnabled, savedFov = content:match('(%a+)|([%d%.]+)')
        fishEyeEnabled = savedEnabled == 'true'
        local fov = tonumber(savedFov)
        if fov and fov >= 20 and fov <= 150 then
            currentFov = fov
        end
    else
        fishEyeEnabled = cfg.main.fishEye == true
        local fov = tonumber(cfg.main.fishEyeFov)
        if fov and fov >= 20 and fov <= 150 then currentFov = fov end
    end
    ui.fishEye[0] = fishEyeEnabled
    ui.fishEyeFov[0] = currentFov
end

local function saveFishEyeConfig()
    local file = io.open(fishEyeConfigPath, 'w')
    if file then
        file:write(tostring(fishEyeEnabled) .. '|' .. tostring(currentFov))
        file:close()
    end
    cfg.main.fishEye = fishEyeEnabled
    cfg.main.fishEyeFov = currentFov
    save()
end

local function setFishEyeEnabled(state)
    fishEyeEnabled = not not state
    ui.fishEye[0] = fishEyeEnabled
    saveFishEyeConfig()
    msg(fishEyeEnabled and 'Vkluchen' or 'Vykluchen')
end

-- [CAMERA / FISHEYE / UPDATE + DRAW] Применение FOV каждый кадр.
local function updateFishEye()
    if ui.fishEye[0] ~= fishEyeEnabled then
        fishEyeEnabled = ui.fishEye[0]
        saveFishEyeConfig()
    end
    local uiFov = tonumber(ui.fishEyeFov[0]) or currentFov
    uiFov = math.max(20, math.min(150, uiFov))
    if uiFov ~= currentFov then
        currentFov = uiFov
        saveFishEyeConfig()
    end
    if fishEyeEnabled then
        cameraSetLerpFov(currentFov, currentFov, 100, 1)
    end
end

local function showFishEyeHelp()
    sampShowDialog(1337, '{CD5C5C}FishEyeEffect+',
        '{ffffff}Avtor: {CD5C5C}[J-H]\n\n{ffffff}Komandy:\n{CD5C5C}/camm {ffffff}-- Vkluchit/vykluchit effekt\n{CD5C5C}/fov [20-150] {ffffff}-- Izmenit FOV kamery\n{CD5C5C}/fee_help {ffffff}-- Pokazat eto menu',
        'Zakryt', '', 0)
end

-- [UI / KEY PICKER] Общий виджет назначения/сброса клавиш для страниц меню.
local function keyButton(label, id)
    local names = {}
    for _, key in ipairs(keys[id] or {}) do names[#names + 1] = keyName(key) end
    local current = #names == 0 and 'Только через меню' or table.concat(names, '+')
    local shown = capture == id and 'Нажми клавишу/сочетание...' or current

    -- Клавиша открытия меню: без кнопки «Сброс», только назначение клавиши.
    if id == 'menu' then
        if imgui.Button(label .. ': ' .. shown, imgui.ImVec2(-1, 30))
            and keyPressedState.captureClickAllowed() then
            capture = id
            captureKeys, captureSawKey = {}, false
            captureIgnoreUntilRelease = true
        end
        return
    end

    -- Назначение и очистка разделены на разные кнопки. Так очистка не зависит
    -- от того, сможет ли глобальный опрос клавиш поймать нажатие ЛКМ.
    if imgui.Button(label .. ': ' .. shown, imgui.ImVec2(-100, 30))
        and keyPressedState.captureClickAllowed() then
        capture = id
        captureKeys, captureSawKey = {}, false
        captureIgnoreUntilRelease = true
    end
    imgui.SameLine()
    if imgui.Button('Сброс##' .. id, imgui.ImVec2(92, 30)) then
        keys[id] = {}
        keyPressedState[id] = false
        syncConfig()
        if capture == id then
            capture, captureKeys, captureSawKey = nil, {}, false
            captureIgnoreUntilRelease = false
        end
    end
end

-- [UI / KEY PICKER / ACTIVATION CONDITIONS] Индивидуальные условия для клавиши функции.
function drawKeyActivationConditions(id)
    local conditions = keyActivationConditions and keyActivationConditions[id]
    if not conditions then return end
    imgui.Separator()
    imgui.Text('Условия активации по клавише')
    if imgui.Checkbox('Не запускать при открытом чате##' .. id, conditions.chat) then
        cfg.main['keyActivation_' .. id .. '_chat'] = conditions.chat[0]
    end
    if imgui.Checkbox('Не запускать при открытом диалоге##' .. id, conditions.dialog) then
        cfg.main['keyActivation_' .. id .. '_dialog'] = conditions.dialog[0]
    end
    if imgui.Checkbox('Не запускать в машине##' .. id, conditions.vehicle) then
        cfg.main['keyActivation_' .. id .. '_vehicle'] = conditions.vehicle[0]
    end
    if imgui.Checkbox('Не запускать пешком##' .. id, conditions.onFoot) then
        cfg.main['keyActivation_' .. id .. '_onFoot'] = conditions.onFoot[0]
    end
    if imgui.Checkbox('Не запускать при активном курсоре##' .. id, conditions.cursor) then
        cfg.main['keyActivation_' .. id .. '_cursor'] = conditions.cursor[0]
    end
end

-- ============================================================================
-- AUTCLICKER PLUS (integrated into UberTools; uses the existing mimgui window)
-- ============================================================================
local ac = {
    running = false, cursor = false, selected = imgui.new.int(1),
    minMs = imgui.new.int(125), maxMs = imgui.new.int(260),
    stagePause = imgui.new.int(500), rmbCursor = imgui.new.bool(true),
    rmbDouble = imgui.new.bool(true), showLog = imgui.new.bool(true),
    alpha = imgui.new.float(0.75),
    limitType = {}, limitCount = {}, limitSeconds = {},
    stages = {
        {name='Масло', clicks=imgui.new.int(10), enabled=imgui.new.bool(true)},
        {name='Состояние движка', clicks=imgui.new.int(10), enabled=imgui.new.bool(true)}
    },
    logs = {}, sum = 0, count = 0, min = nil, total = 0, active = 0,
    stage = 1, stageDone = 0, last = 0, pendingStop = false, pendingCursor = false,
    lastRmb = 0, thread = nil
}
for i=2,5 do ac.limitType[i]=imgui.new.int(0); ac.limitCount[i]=imgui.new.int(100); ac.limitSeconds[i]=imgui.new.int(60) end
local AC_LBUTTON, AC_ALT, AC_ENTER, AC_N, AC_Y, AC_RCTRL, AC_F6, AC_F7 = 1,18,13,78,89,163,117,118
-- [AUTCLICKER PLUS / LOGIC] Состояние, обработка ввода, цикл и журнал автокликера.
local function acLog(label, ms)
    ac.sum=ac.sum+ms; ac.count=ac.count+1; if not ac.min or ms<ac.min then ac.min=ms end
    ac.logs[#ac.logs+1]=label..': '..ms..' мс'; while #ac.logs>5 do table.remove(ac.logs,1) end
end
local function acRelease()
    for _,vk in ipairs({AC_LBUTTON,AC_ALT,AC_ENTER,AC_N,AC_Y}) do pcall(setVirtualKeyDown,vk,false) end
end
local function acStop(message)
    if not ac.running then return end
    ac.running=false; ac.cursor=false; ac.pendingStop=false; ac.pendingCursor=false; pcall(sampToggleCursor,false); acRelease()
    sampAddChatMessage(cp('{E5336B}[Clicker] {FFFFFF}'..(message or 'Деактивирован!')),0xFFE5336B) 
end
local function acProcessInput()
    if ac.pendingCursor then ac.pendingCursor=false; if ac.running then ac.cursor=not ac.cursor; sampToggleCursor(ac.cursor) end end
    if ac.pendingStop then ac.pendingStop=false; acStop(); return end
    local stopVk = ac.selected[0]==4 and AC_F6 or AC_RCTRL
    if ac.running and isKeyJustPressed(stopVk) then acStop() end
end
local function acWindowMessage(msg,wparam,lparam)
    if not ac.running then return end
    if msg==0x100 then
        if bit.band(lparam,0x40000000)~=0 then return end
        if wparam==AC_F7 then ac.pendingCursor=true
        elseif (ac.selected[0]==4 and wparam==AC_F6) or (ac.selected[0]~=4 and wparam==17 and bit.band(lparam,0x01000000)~=0) then ac.pendingStop=true end
    elseif msg==0x204 then
        local now=os.clock()
        if ac.rmbDouble[0] and now-ac.lastRmb<0.4 then ac.pendingStop=true; ac.lastRmb=0
        else if ac.rmbCursor[0] then ac.pendingCursor=true end; ac.lastRmb=now end
    end
end
local function acSleep(ms)
    local start=os.clock()
    repeat wait(0); acProcessInput() until not ac.running or (os.clock()-start)*1000>=ms
end
local function acPress(vk,label,ms)
    if not ac.running then return end
    setVirtualKeyDown(vk,true); local start=os.clock(); acSleep(ms); setVirtualKeyDown(vk,false)
    acLog(label,math.floor((os.clock()-start)*1000+0.5))
end
local function acRandom(vk,label)
    local total=math.random(ac.minMs[0],ac.maxMs[0]); local hmin=math.max(40,math.min(80,total-40)); local hmax=math.max(hmin,math.min(200,total-20))
    local hold=math.random(hmin,hmax); acPress(vk,label,hold); acSleep(total-hold)
end
local acModes={
    {title='1. Автокликер С.Т.О (ALT)',unit='кликов',stop='Right CTRL'},
    {title='2. Автокликер ЛКМ',unit='кликов',stop='Right CTRL'},
    {title='3. Автокликер ALT + ENTER',unit='циклов',stop='Right CTRL'},
    {title='4. Автокликер рулетки (ENTER, Y, ENTER)',unit='циклов',stop='F6'},
    {title='5. Автокликер N + ENTER + ENTER',unit='циклов',stop='Right CTRL'}
}
local function acUnit(mode)
    if mode==1 then acRandom(AC_ALT,'ALT')
    elseif mode==2 then acRandom(AC_LBUTTON,'ЛКМ')
    elseif mode==3 then acRandom(AC_ALT,'ALT'); acRandom(AC_ENTER,'ENTER')
    elseif mode==4 then acPress(AC_ENTER,'ENTER',30); acSleep(50); acPress(AC_Y,'Y',30); acSleep(200); acPress(AC_ENTER,'ENTER',30); acSleep(500)
    else acRandom(AC_N,'N'); acRandom(AC_ENTER,'ENTER'); acRandom(AC_ENTER,'ENTER') end
end
local function acNextStage(from)
    for i=from,#ac.stages do if ac.stages[i].enabled[0] and ac.stages[i].clicks[0]>0 then return i end end
end
local function acStart()
    local mode=math.max(1,math.min(5,ac.selected[0])); ac.selected[0]=mode
    if ac.maxMs[0]<ac.minMs[0] then ac.maxMs[0]=ac.minMs[0] end
    if mode==1 and not acNextStage(1) then sampAddChatMessage(cp('[Clicker] Нет включённых этапов с количеством кликов больше нуля.'),0xFFE5336B); return end
    ac.logs={}; ac.sum=0; ac.count=0; ac.min=nil; ac.total=0; ac.active=0; ac.stage=1; ac.stageDone=0; ac.last=os.clock(); ac.running=true; ac.cursor=false; ac.lastRmb=0
    ui.show[0]=false
    sampAddChatMessage(cp('{E5336B}[Clicker] {FFFFFF}Активирован. Стоп: '..acModes[mode].stop..', 2xПКМ или /clicker. Курсор: F7 / ПКМ.'),0xFFE5336B)
    ac.thread=lua_thread.create(function()
        while ac.running do
            wait(0); acProcessInput()
            if ac.running then
                local blocked=sampIsChatInputActive() or ac.cursor
                if (mode==4 or mode==5) and sampIsDialogActive() then blocked=true end
                local now=os.clock(); if not blocked then ac.active=ac.active+(now-ac.last) end; ac.last=now
                if not blocked then
                    if mode==1 then
                        local idx=acNextStage(ac.stage)
                        if not idx then acStop('Готово! Выполнено: '..ac.total); break end
                        if idx~=ac.stage then ac.stage=idx; ac.stageDone=0 end
                        if ac.stageDone==0 and ac.total>0 then acSleep(ac.stagePause[0]) end
                        if ac.running then acUnit(mode); if ac.running then ac.stageDone=ac.stageDone+1; ac.total=ac.total+1; if ac.stageDone>=ac.stages[idx].clicks[0] then ac.stage=idx+1; ac.stageDone=0 end end end
                    else
                        local lt=ac.limitType[mode][0]
                        if (lt==1 and ac.total>=ac.limitCount[mode][0]) or (lt==2 and ac.active>=ac.limitSeconds[mode][0]) then acStop('Готово! Выполнено: '..ac.total..', время: '..string.format('%.1f',ac.active)..' с.'); break end
                        acUnit(mode); if ac.running then ac.total=ac.total+1 end
                    end
                end
            end
        end
        acRelease()
    end)
end

-- ============================================================================
-- COPCHASE 2.1 (HUD, цветные тексты, защита выхода, HP машин + SpeedFX)
-- Завёрнут в функцию, чтобы не упереться в лимит локальных переменных Lua.
-- SpeedFX (красные линии, пламя нитро, ореол, FOV, тряска, блюр) вынесен
-- во вложенную функцию `fx` и открывается на вкладке "Скорость".
-- ============================================================================
local cc = (function(show)
    local vk = vkeys
    local new = imgui.new
    local T = cp

    -- ================= НАСТРОЙКИ =================
    local defaults = {
        main = {
            chaseMode = false,
            rememberMode = true
        },
        hud = {
            x = 50.0,
            y = 98.0,
            align = 2, -- 1 слева, 2 по центру, 3 справа
            font = 'Arial',
            size = 10,
            warnSize = 13,
            bold = true,
            italic = false,
            border = true,
            shadow = false,
            spacing = 4,
            alpha = 255,
            showEngine = true,
            showDoors = true,
            showHp = false,
            showSpeed = false,
            blinkLowHp = true,
            lowHp = 400
        },
        hp = {
            enabled = true,
            onlyChase = false,
            hideOwn = false,
            wallCheck = false,
            font = 'Arial Black',
            size = 9,
            bold = true,
            italic = false,
            border = false,
            shadow = true,
            outline = true,
            distance = 30.0,
            offsetZ = 0.0,
            decimals = 1,
            maxHp = 1000
        },
        exit = {
            protect = true,
            onlyChase = true,
            useEnter = true,
            graceMs = 3000,
            doubleMs = 600,
            autoUnlock = true,
            lockCmd = '/lock',
            leaveDelay = 400
        },
        fx = {
            enabled = true,
            onlyChase = false,
            blur = true,
            nitroMode = 0,          -- 0 по клавише, 1 по резкому ускорению, 2 клавиша или ускорение
            nitroKey = 1,           -- VK код клавиши нитро (1 = ЛКМ)
            accelThr = 55,
            others = true,
            otherRange = 50,
            otherNitroSpeed = 110,
            hkAllMod = 0, hkAllKey = 0,
            hkShakeMod = 0, hkShakeKey = 0,
            -- красные линии
            lines = true,
            linesNitroOnly = true,
            lineColor = { 1.0, 0.10, 0.05 },
            lineWidth = 2.0,
            lineViewDist = 100,
            lineByLen = false,
            lineLength = 40,
            lineLife = 0.9,
            lineGlow = true,
            occlude = true,
            occObjects = true,
            -- пламя
            flame = true,
            flameColor = { 0.31, 0.63, 1.0 },
            flameSize = 0.45,
            coronaType = 0,
            -- ореол
            edge = true,
            edgeColor = { 0.15, 0.45, 1.0 },
            edgePower = 1.0,
            -- FOV
            fov = true,
            fovBase = 70,
            fovAdd = 12,
            fovSpeedAdd = 0,
            fovKick = 8,
            fovSpeed = 0.06,
            -- тряска
            shake = true,
            shakeMode = 0,          -- 0 только при нитро, 1 всегда при езде, 2 от скорости
            shakeFrom = 72,
            shakePower = 1
        },
        text = {
            engineOn = '{E6E6E6}Двигатель: {8FD694}ЗАВЕДЁН',
            engineOff = '{E6E6E6}Двигатель: {FF0000}ЗАГЛУШЕН',
            doorsOpen = '{E6E6E6}Двери авто: {8FD694}ОТКРЫТЫ',
            doorsClosed = '{E6E6E6}Двери авто: {FF0000}ЗАКРЫТЫ',
            ownHp = '{E6E6E6}HP авто: {hpcolor}{hp}',
            speed = '{E6E6E6}Скорость: {FFD27F}{speed} км/ч',
            warnGrace = '{E6E6E6}Выход заблокирован: {FFD27F}{sec} сек',
            warnSingle = '{E6E6E6}Выход заблокирован при единоразовом нажатии',
            worldHp = '{FFFFFF}{hp}'
        }
    }

    local configDir = getWorkingDirectory() .. '\\config'
    local configPath = configDir .. '\\UberTools_CopChase.json'
    local standalonePath = configDir .. '\\CopChase.json'

    -- [COPCHASE / CONFIG + HUD] Настройки, сохранение, HUD, HP, выход и SpeedFX.
    -- Внутренние функции CopChase собраны в замкнутом модуле cc.
    local function copy(t)
        if type(t) ~= 'table' then return t end
        local r = {}
        for k, v in pairs(t) do r[k] = copy(v) end
        return r
    end

    -- накладываем сохранённые значения на стандартные (с проверкой типа)
    local function merge(dst, src)
        for k, v in pairs(dst) do
            if type(v) == 'table' then
                if type(src[k]) == 'table' then merge(v, src[k]) end
            elseif type(src[k]) == type(v) then
                dst[k] = src[k]
            end
        end
    end

    local cfg = copy(defaults)
    local dirtyAt = nil

    local function saveNow()
        if not doesDirectoryExist(configDir) then createDirectory(configDir) end
        local f = io.open(configPath, 'w')
        if f then
            f:write(encodeJson(cfg))
            f:close()
        end
        dirtyAt = nil
    end

    local function nowMs()
        return os.clock() * 1000
    end

    local function markDirty()
        dirtyAt = nowMs()
    end

    local function readJson(path)
        local f = io.open(path, 'r')
        if not f then return nil end
        local ok, data = pcall(decodeJson, f:read('*a'))
        f:close()
        return ok and type(data) == 'table' and data or nil
    end

    local function loadConfig()
        local data = readJson(configPath)
        if data then
            merge(cfg, data)
            return
        end

        -- перенос настроек из отдельного CopChase 2.0 или старого блока UberTools
        data = readJson(standalonePath)
        if data then
            merge(cfg, data)
        else
            local old = inicfg.load({ main = { doorX = 50, doorY = 98, doorSize = 10 } }, 'UberTools_CopChase.ini')
            if old and old.main then
                cfg.hud.x = tonumber(old.main.doorX) or cfg.hud.x
                cfg.hud.y = tonumber(old.main.doorY) or cfg.hud.y
                cfg.hud.size = tonumber(old.main.doorSize) or cfg.hud.size
            end
        end
        saveNow()
    end

    loadConfig()
    if not cfg.main.rememberMode then cfg.main.chaseMode = false end

    -- ================= СОСТОЯНИЕ =================
    local lockedStates = { [2] = true, [3] = true, [4] = true }
    local chatKeys = { [vk.VK_T] = true, [vk.VK_F6] = true }

    local activeTab = 1
    local editMode = false
    local debugMode = false

    local lastUiTime = 0
    local lastTapTime = 0
    local hintUntil = 0
    local hintGrace = false
    local busyUntil = 0
    local swallowUp = false
    local cefChat = false
    local cefChatSince = 0

    local fonts = {}
    local fontsDirty = true
    local hudBox = nil
    local drag = nil
    local mouseWasDown = false
    local errShown = {}

    local function msg(text, color)
        sampAddChatMessage(T('[CopChase] ' .. text), color or 0xFFFF9966)
    end

    local function toggleChase()
        cfg.main.chaseMode = not cfg.main.chaseMode
        lastTapTime = 0
        markDirty()
        msg('режим погони ' .. (cfg.main.chaseMode and 'ВКЛ' or 'ВЫКЛ'))
    end

    -- ================= ШРИФТЫ =================
    local function fontFlags(s)
        local f = require('moonloader').font_flag
        local r = 0
        if s.bold then r = r + f.BOLD end
        if s.italic then r = r + f.ITALICS end
        if s.border then r = r + f.BORDER end
        if s.shadow then r = r + f.SHADOW end
        return r
    end

    local function rebuildFonts()
        for _, f in pairs(fonts) do renderReleaseFont(f) end
        fonts = {
            hud = renderCreateFont(cfg.hud.font, cfg.hud.size, fontFlags(cfg.hud)),
            warn = renderCreateFont(cfg.hud.font, cfg.hud.warnSize, fontFlags(cfg.hud)),
            hp = renderCreateFont(cfg.hp.font, cfg.hp.size, fontFlags(cfg.hp))
        }
        fontsDirty = false
    end

    -- ================= ЦВЕТНОЙ ТЕКСТ =================
    -- разбор строки с тегами {RRGGBB} на куски
    local function parseColors(text)
        local segs, color, pos = {}, nil, 1
        while true do
            local s, e, hex = text:find('{(%x%x%x%x%x%x)}', pos)
            local part = text:sub(pos, s and s - 1 or #text)
            if part ~= '' then segs[#segs + 1] = { text = part, color = color } end
            if not s then break end
            color = hex
            pos = e + 1
        end
        return segs
    end

    local function textWidth(font, s)
        -- добавляем символ в конец, чтобы учитывались пробелы
        return renderGetFontDrawTextLength(font, s .. '|') - renderGetFontDrawTextLength(font, '|')
    end

    local function measure(font, text)
        local w = 0
        for _, seg in ipairs(parseColors(text)) do
            w = w + textWidth(font, T(seg.text))
        end
        return w
    end

    local function argb(alpha, hex)
        return alpha * 0x1000000 + (tonumber(hex or 'FFFFFF', 16) or 0xFFFFFF)
    end

    local function drawColored(font, text, x, y, alpha, outline)
        for _, seg in ipairs(parseColors(text)) do
            local s = T(seg.text)
            if outline then
                local black = argb(alpha, '000000')
                renderFontDrawText(font, s, x - 1, y, black)
                renderFontDrawText(font, s, x + 1, y, black)
                renderFontDrawText(font, s, x, y - 1, black)
                renderFontDrawText(font, s, x, y + 1, black)
            end
            renderFontDrawText(font, s, x, y, argb(alpha, seg.color))
            x = x + textWidth(font, s)
        end
    end

    local function healthColor(hp, maxHp)
        local k = math.max(0, math.min(1, (hp - 250) / math.max(1, maxHp - 250)))
        local r = math.floor(255 * math.min(1, 2 * (1 - k)))
        local g = math.floor(255 * math.min(1, 2 * k))
        return string.format('%02X%02X00', r, g)
    end

    local function fill(template, values)
        return (template:gsub('{(%a+)}', function(name)
            if name == 'hpcolor' then
                return '{' .. (values.hpcolor or 'FFFFFF') .. '}'
            end
            if values[name] ~= nil then return tostring(values[name]) end
        end))
    end

    -- ================= АВТОМОБИЛЬ =================
    local function getCarHealthPrecise(car)
        local ptr = getCarPointer(car)
        if ptr ~= 0 then
            return representIntAsFloat(readMemory(ptr + 0x4C0, 4, false))
        end
        return getCarHealth(car)
    end

    local function isLocked(car)
        return lockedStates[getCarDoorLockStatus(car)] == true
    end

    local function hpValues(hp)
        return {
            hp = string.format('%.' .. cfg.hp.decimals .. 'f', hp),
            hpcolor = healthColor(hp, cfg.hp.maxHp)
        }
    end

    -- ================= ИНТЕРФЕЙС ИГРЫ =================
    local function uiActive()
        if cefChat and nowMs() - cefChatSince > 20000 then cefChat = false end
        return show[0]
            or cefChat
            or sampIsChatInputActive()
            or sampIsDialogActive()
            or sampIsCursorActive()
    end

    -- ================= HUD =================
    local function alignX(x, w)
        if cfg.hud.align == 2 then return x - w / 2 end
        if cfg.hud.align == 3 then return x - w end
        return x
    end

    local function hudLines(car)
        local h, t = cfg.hud, cfg.text
        local lines = {}
        local engineOn, locked, hp, speed = true, true, 875.5, 96
        if car then
            engineOn = isCarEngineOn(car)
            locked = isLocked(car)
            hp = getCarHealthPrecise(car)
            speed = math.floor(getCarSpeed(car) * 3.6)
        end

        if h.showSpeed then
            lines[#lines + 1] = fill(t.speed, { speed = speed })
        end
        if h.showHp then
            local blink = car and h.blinkLowHp and hp < h.lowHp and math.floor(nowMs() / 350) % 2 == 0
            lines[#lines + 1] = blink and '' or fill(t.ownHp, hpValues(hp))
        end
        if h.showEngine then
            lines[#lines + 1] = engineOn and t.engineOn or t.engineOff
        end
        if h.showDoors then
            lines[#lines + 1] = locked and t.doorsClosed or t.doorsOpen
        end
        return lines
    end

    local function drawHud(car)
        local h = cfg.hud
        local sx, sy = getScreenResolution()
        local x, y = sx * h.x / 100, sy * h.y / 100
        local t = nowMs()

        -- предупреждение заменяет весь HUD
        if car and t < hintUntil then
            local text = cfg.text.warnSingle
            if hintGrace then
                local left = math.max(0, math.ceil((lastUiTime + cfg.exit.graceMs - t) / 1000))
                text = fill(cfg.text.warnGrace, { sec = left })
            end
            local height = renderGetFontDrawHeight(fonts.warn)
            local wy = math.min(y - height / 2, sy - height)
            drawColored(fonts.warn, text, alignX(x, measure(fonts.warn, text)), wy, h.alpha)
            return
        end

        -- вне погони возможно только предупреждение о выходе, сам HUD не рисуется
        if car and not cfg.main.chaseMode then return end

        local lines = hudLines(car)
        if #lines == 0 then
            hudBox = nil
            return
        end

        local height = renderGetFontDrawHeight(fonts.hud)
        local bottom = math.min(y, sy - height)
        local minX, maxX = sx, 0
        local top = bottom - (#lines - 1) * (height + h.spacing)

        for i, text in ipairs(lines) do
            local w = measure(fonts.hud, text)
            local lx = alignX(x, w)
            drawColored(fonts.hud, text, lx, top + (i - 1) * (height + h.spacing), h.alpha)
            if w > 0 then
                minX, maxX = math.min(minX, lx), math.max(maxX, lx + w)
            end
        end

        hudBox = { minX - 8, top - 6, maxX + 8, bottom + height + 6 }
    end

    -- перетаскивание HUD мышью в режиме настройки
    local function updateDrag()
        local down = isKeyDown(vk.VK_LBUTTON)
        local mx, my = getCursorPos()
        local sx, sy = getScreenResolution()

        if down and not mouseWasDown and hudBox and not imgui.GetIO().WantCaptureMouse then
            if mx >= hudBox[1] and mx <= hudBox[3] and my >= hudBox[2] and my <= hudBox[4] then
                drag = { dx = mx - sx * cfg.hud.x / 100, dy = my - sy * cfg.hud.y / 100 }
            end
        end

        if drag then
            if down then
                cfg.hud.x = math.max(0, math.min(100, (mx - drag.dx) / sx * 100))
                cfg.hud.y = math.max(2, math.min(100, (my - drag.dy) / sy * 100))
                markDirty()
            else
                drag = nil
            end
        end

        mouseWasDown = down

        if hudBox then
            local x1, y1, x2, y2 = hudBox[1], hudBox[2], hudBox[3], hudBox[4]
            local c = drag and 0xFF8FD694 or 0xFF9BC2B0
            renderDrawLine(x1, y1, x2, y1, 1, c)
            renderDrawLine(x2, y1, x2, y2, 1, c)
            renderDrawLine(x2, y2, x1, y2, 1, c)
            renderDrawLine(x1, y2, x1, y1, 1, c)
        end
    end

    -- ================= HP АВТОМОБИЛЕЙ =================
    local function drawVehicleHP()
        local s = cfg.hp
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local own = isCharInAnyCar(PLAYER_PED) and storeCarCharIsInNoSave(PLAYER_PED) or nil

        for _, car in ipairs(getAllVehicles()) do
            if doesVehicleExist(car) and not (s.hideOwn and car == own) and isCarOnScreen(car) then
                local cx, cy, cz = getCarCoordinates(car)
                local dist = getDistanceBetweenCoords3d(px, py, pz, cx, cy, cz)
                local visible = dist <= s.distance

                if visible and s.wallCheck then
                    local ax, ay, az = getActiveCameraCoordinates()
                    visible = isLineOfSightClear(ax, ay, az, cx, cy, cz, true, false, false, true, false)
                end

                if visible then
                    local x, y = convert3DCoordsToScreen(cx, cy, cz + s.offsetZ)
                    if x and y then
                        local text = fill(cfg.text.worldHp, hpValues(getCarHealthPrecise(car)))
                        drawColored(fonts.hp, text, x, y, 255, s.outline)
                    end
                end
            end
        end
    end

    -- ================= ВЫХОД ИЗ МАШИНЫ =================
    local function block()
        swallowUp = true
        consumeWindowMessage(true, false)
    end

    local function unlockAndLeave()
        if nowMs() < busyUntil then return end
        busyUntil = nowMs() + cfg.exit.leaveDelay + 400

        sampSendChat(T(cfg.exit.lockCmd))

        lua_thread.create(function()
            wait(cfg.exit.leaveDelay)
            if isCharInAnyCar(PLAYER_PED) then
                taskLeaveCar(PLAYER_PED, storeCarCharIsInNoSave(PLAYER_PED))
            end
        end)
    end

    -- ================= КЛАВИШИ =================
    local function onKey(m, key, lparam)
        local down = m == 0x100 or m == 0x104 -- WM_KEYDOWN / WM_SYSKEYDOWN
        local up = m == 0x101 or m == 0x105
        if not down and not up then return end

        local repeated = bit.band(lparam, 0x40000000) ~= 0

        -- CEF-чат
        if m == 0x100 then
            if chatKeys[key] and not cefChat and not show[0]
                and not sampIsChatInputActive() and not sampIsDialogActive() then
                cefChat = true
                cefChatSince = nowMs()
            elseif cefChat and (key == vk.VK_RETURN or key == vk.VK_ESCAPE) then
                cefChat = false
                lastUiTime = nowMs()
                lastTapTime = 0
                return
            end
        end

        if key ~= vk.VK_F and not (key == vk.VK_RETURN and cfg.exit.useEnter) then return end
        if m ~= 0x100 and m ~= 0x101 then return end

        if debugMode and m == 0x100 then
            sampAddChatMessage(('[CopChase] key=%d ui=%s car=%s'):format(
                key, tostring(uiActive()), tostring(isCharInAnyCar(PLAYER_PED))), 0xFFCCCCCC)
        end

        if m == 0x101 then
            if swallowUp then
                swallowUp = false
                consumeWindowMessage(true, false)
            end
            return
        end

        if not cfg.exit.protect or (cfg.exit.onlyChase and not cfg.main.chaseMode) or not isSampAvailable() then return end
        if not isCharInAnyCar(PLAYER_PED) then return end

        if uiActive() then
            lastUiTime = nowMs()
            lastTapTime = 0
            return
        end

        if repeated then
            if swallowUp then consumeWindowMessage(true, false) end
            return
        end

        swallowUp = false
        local car = storeCarCharIsInNoSave(PLAYER_PED)
        local t = nowMs()

        -- запрет сразу после чата / диалога
        if t - lastUiTime < cfg.exit.graceMs then
            hintGrace = true
            hintUntil = t + 700
            lastTapTime = 0
            block()
            return
        end

        -- первое нажатие
        if t - lastTapTime >= cfg.exit.doubleMs then
            lastTapTime = t
            hintGrace = false
            hintUntil = t + 700
            block()
            return
        end

        -- второе нажатие
        lastTapTime = 0
        hintUntil = 0
        if cfg.exit.autoUnlock and isLocked(car) then
            block()
            unlockAndLeave()
        end
    end

    -- ================= ОКНО НАСТРОЕК =================
    local fontList = { 'Arial', 'Arial Black', 'Tahoma', 'Verdana', 'Segoe UI', 'Trebuchet MS',
        'Calibri', 'Consolas', 'Courier New', 'Impact', 'Georgia', 'Comic Sans MS', 'Times New Roman' }

    local textList = {
        { 'engineOn', 'Двигатель заведён' },
        { 'engineOff', 'Двигатель заглушен' },
        { 'doorsOpen', 'Двери открыты' },
        { 'doorsClosed', 'Двери закрыты' },
        { 'ownHp', 'HP своего авто' },
        { 'speed', 'Скорость' },
        { 'warnGrace', 'Блокировка после чата' },
        { 'warnSingle', 'Блокировка одиночного нажатия' },
        { 'worldHp', 'HP над машинами' }
    }

    local selectedText = 'engineOn'
    local brush = new.float[3](1.0, 0.94, 0.0)
    local gradFrom = new.float[3](1.0, 0.2, 0.2)
    local gradTo = new.float[3](1.0, 0.9, 0.2)
    local buffers = {}

    local function checkbox(label, tbl, key, isFont)
        local v = new.bool(tbl[key])
        if imgui.Checkbox(label, v) then
            tbl[key] = v[0]
            if isFont then fontsDirty = true end
            markDirty()
        end
    end

    local function sliderInt(label, tbl, key, min, max, isFont)
        local v = new.int(math.floor(tbl[key]))
        if imgui.SliderInt(label, v, min, max) then
            tbl[key] = math.max(min, math.min(max, v[0]))
            if isFont then fontsDirty = true end
            markDirty()
        end
    end

    local function sliderFloat(label, tbl, key, min, max, fmt)
        local v = new.float(tbl[key])
        if imgui.SliderFloat(label, v, min, max, fmt or '%.1f') then
            tbl[key] = math.max(min, math.min(max, v[0]))
            markDirty()
        end
    end

    local function inputText(label, tbl, key, size, isFont)
        local b = buffers[label]
        if not b then
            b = { data = new.char[size]() }
            buffers[label] = b
        end
        if b.last ~= tbl[key] then
            ffi.fill(b.data, size)
            ffi.copy(b.data, tbl[key], math.min(#tbl[key], size - 1))
            b.last = tbl[key]
        end
        if imgui.InputText(label, b.data, size) then
            tbl[key] = ffi.string(b.data)
            b.last = tbl[key]
            if isFont then fontsDirty = true end
            markDirty()
        end
    end

    local function fontPicker(id, tbl)
        if imgui.BeginCombo('Шрифт##' .. id, tbl.font) then
            for _, name in ipairs(fontList) do
                if imgui.Selectable(name .. '##' .. id, tbl.font == name) then
                    tbl.font = name
                    fontsDirty = true
                    markDirty()
                end
            end
            imgui.EndCombo()
        end
        inputText('Свой шрифт##' .. id, tbl, 'font', 64, true)
        checkbox('Жирный##' .. id, tbl, 'bold', true)
        imgui.SameLine()
        checkbox('Курсив##' .. id, tbl, 'italic', true)
        imgui.SameLine()
        checkbox('Обводка##' .. id, tbl, 'border', true)
        imgui.SameLine()
        checkbox('Тень##' .. id, tbl, 'shadow', true)
    end

    local function hexToVec(hex)
        local n = tonumber(hex, 16) or 0xFFFFFF
        return imgui.ImVec4(math.floor(n / 65536) / 255, math.floor(n / 256) % 256 / 255, n % 256 / 255, 1)
    end

    local function rgbHex(r, g, b)
        return string.format('%02X%02X%02X',
            math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
    end

    -- шаблон -> список символов с цветами ({hp}, {sec}, {speed} считаются одним символом)
    local function toUnits(template)
        local units, color, i = {}, nil, 1
        while i <= #template do
            local tag = template:match('^{%x%x%x%x%x%x}', i)
            local var = template:match('^{%a+}', i)
            if tag then
                color = tag:sub(2, 7)
                i = i + #tag
            elseif var == '{hpcolor}' then
                color = 'hpcolor'
                i = i + #var
            else
                local ch = var
                    or template:match('^[\194-\244][\128-\191]*', i)
                    or template:sub(i, i)
                units[#units + 1] = { ch = ch, color = color }
                i = i + #ch
            end
        end
        return units
    end

    local function fromUnits(units)
        local out, current = {}, nil
        for _, u in ipairs(units) do
            local color = u.color or (current and 'FFFFFF')
            if u.ch ~= ' ' and color ~= current then
                out[#out + 1] = '{' .. color .. '}'
                current = color
            end
            out[#out + 1] = u.ch
        end
        return table.concat(out)
    end

    local function applyGradient(template)
        local units = toUnits(template)
        local total = 0
        for _, u in ipairs(units) do
            if u.ch ~= ' ' then total = total + 1 end
        end
        local n = 0
        for _, u in ipairs(units) do
            if u.ch ~= ' ' then
                local k = total > 1 and n / (total - 1) or 0
                u.color = rgbHex(
                    gradFrom[0] + (gradTo[0] - gradFrom[0]) * k,
                    gradFrom[1] + (gradTo[1] - gradFrom[1]) * k,
                    gradFrom[2] + (gradTo[2] - gradFrom[2]) * k)
                n = n + 1
            end
        end
        return fromUnits(units)
    end

    local function previewText(template)
        local text = fill(template, { hp = '875.5', sec = 3, speed = 96, hpcolor = healthColor(875.5, cfg.hp.maxHp) })
        local first = true
        for _, seg in ipairs(parseColors(text)) do
            if not first then imgui.SameLine(0, 0) end
            first = false
            imgui.TextColored(hexToVec(seg.color or 'FFFFFF'), (seg.text:gsub('%%', '%%%%')))
        end
        if first then imgui.TextDisabled('(пусто)') end
    end

    -- строка таблицы функций: слева вкл/выкл, справа ограничение погоней
    local function featureRow(label, id, tbl, key)
        checkbox(label .. '##main_' .. id, tbl, key)
        imgui.SameLine(270)
        checkbox('Только в погоне##main_' .. id, tbl, 'onlyChase')
    end

    local function tabMain()
        imgui.Text('РЕЖИМ ПОГОНИ')
        local chase = new.bool(cfg.main.chaseMode)
        if imgui.Checkbox('Режим погони включён', chase) then toggleChase() end
        keyButton('Клавиша вкл/выкл', 'copchase')
        if imgui.CollapsingHeader('Условия для клавиши##copchase') then
            drawKeyActivationConditions('copchase')
        end
        checkbox('Запоминать режим после перезахода', cfg.main, 'rememberMode')
        imgui.Separator()
        imgui.Text('ФУНКЦИИ')
        featureRow('HP над машинами', 'hp', cfg.hp, 'enabled')
        featureRow('Защита от выхода', 'exit', cfg.exit, 'protect')
        featureRow('Эффекты скорости', 'fx', cfg.fx, 'enabled')
        imgui.TextDisabled('HUD дверей / двигателя работает только в погоне.')
        imgui.TextDisabled('Подробные настройки - на вкладках сверху.')
        imgui.Separator()
        imgui.TextWrapped('Команды: /copchase, /hpc, /hpcf [шрифт], /chasetext X Y SIZE | reset, /spfx, /ccdebug')
        imgui.Separator()
        if imgui.Button('Сбросить настройки CopChase', imgui.ImVec2(-1, 30)) then imgui.OpenPopup('reset_all') end
        if imgui.BeginPopup('reset_all') then
            imgui.TextUnformatted('Сбросить всё в CopChase, включая тексты и SpeedFX?')
            if imgui.Button('Да, сбросить') then
                cfg = copy(defaults)
                buffers = {}
                fontsDirty = true
                saveNow()
                imgui.CloseCurrentPopup()
            end
            imgui.EndPopup()
        end
    end

    local function tabHud()
        local h = cfg.hud
        checkbox('Двигатель', h, 'showEngine')
        imgui.SameLine()
        checkbox('Двери', h, 'showDoors')
        checkbox('HP моего авто', h, 'showHp')
        imgui.SameLine()
        checkbox('Скорость', h, 'showSpeed')
        checkbox('Мигать при низком HP', h, 'blinkLowHp')
        sliderInt('Порог низкого HP', h, 'lowHp', 250, 1000)
        imgui.Separator()
        sliderFloat('Положение X, %', h, 'x', 0, 100)
        sliderFloat('Положение Y, %', h, 'y', 2, 100)
        for i, name in ipairs({ 'Слева', 'По центру', 'Справа' }) do
            if imgui.RadioButtonBool(name, h.align == i) then
                h.align = i
                markDirty()
            end
            if i < 3 then imgui.SameLine() end
        end
        sliderInt('Размер текста', h, 'size', 6, 40, true)
        sliderInt('Размер предупреждения', h, 'warnSize', 6, 48, true)
        sliderInt('Отступ между строками', h, 'spacing', -5, 30)
        sliderInt('Непрозрачность', h, 'alpha', 40, 255)
        imgui.Separator()
        fontPicker('hud', h)
    end

    local function tabTexts()
        local v = new.bool(editMode)
        if imgui.Checkbox('Режим настройки текста (предпросмотр на экране)', v) then
            editMode = v[0]
            drag = nil
        end
        if not editMode then
            imgui.TextWrapped('Включите режим, чтобы редактировать и двигать текст мышью.')
            return
        end
        imgui.TextWrapped('Текст в рамке на экране можно перетаскивать мышью.')

        local title = ''
        for _, item in ipairs(textList) do
            if item[1] == selectedText then title = item[2] end
        end
        if imgui.BeginCombo('Какой текст', title) then
            for _, item in ipairs(textList) do
                if imgui.Selectable(item[2], item[1] == selectedText) then selectedText = item[1] end
            end
            imgui.EndCombo()
        end

        inputText('##template_' .. selectedText, cfg.text, selectedText, 2048)
        imgui.TextUnformatted('Предпросмотр:')
        previewText(cfg.text[selectedText])
        imgui.TextWrapped('Теги: {RRGGBB} - цвет. Переменные: {hp} {hpcolor} {sec} {speed}')

        imgui.Separator()
        imgui.ColorEdit3('Цвет кисти', brush)
        local hex = rgbHex(brush[0], brush[1], brush[2])
        if imgui.Button('Копировать тег {' .. hex .. '}') then
            imgui.SetClipboardText('{' .. hex .. '}')
        end
        imgui.SameLine()
        if imgui.Button('Покрасить всё') then
            local units = toUnits(cfg.text[selectedText])
            for _, u in ipairs(units) do u.color = hex end
            cfg.text[selectedText] = fromUnits(units)
            markDirty()
        end

        imgui.TextUnformatted('Нажмите на символ, чтобы покрасить его:')
        local units = toUnits(cfg.text[selectedText])
        local avail = imgui.GetContentRegionAvail().x - 20
        local used = 0
        imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, imgui.ImVec2(0, 0))
        for i, u in ipairs(units) do
            local w = (#u.ch > 2 and u.ch:sub(1, 1) == '{') and 58 or 22
            if used > 0 and used + w + 3 <= avail then
                imgui.SameLine(0, 3)
            else
                used = 0
            end
            used = used + w + 3
            local color = u.color
            if color == 'hpcolor' then color = healthColor(875.5, cfg.hp.maxHp) end
            imgui.PushStyleColor(imgui.Col.Text, hexToVec(color or 'FFFFFF'))
            local clicked = imgui.Button((u.ch == ' ' and '_' or u.ch) .. '##unit' .. i, imgui.ImVec2(w, 22))
            imgui.PopStyleColor(1)
            if clicked and u.ch ~= ' ' then
                u.color = hex
                cfg.text[selectedText] = fromUnits(units)
                markDirty()
            end
        end
        imgui.PopStyleVar(1)

        imgui.Separator()
        imgui.ColorEdit3('Градиент: начало', gradFrom)
        imgui.ColorEdit3('Градиент: конец', gradTo)
        if imgui.Button('Применить градиент') then
            cfg.text[selectedText] = applyGradient(cfg.text[selectedText])
            markDirty()
        end
        imgui.SameLine()
        if imgui.Button('Вернуть стандартный текст') then
            cfg.text[selectedText] = defaults.text[selectedText]
            markDirty()
        end
    end

    local function tabHp()
        local s = cfg.hp
        checkbox('Показывать HP над машинами', s, 'enabled')
        checkbox('Только во время погони##hp', s, 'onlyChase')
        checkbox('Не показывать на моей машине', s, 'hideOwn')
        checkbox('Не показывать сквозь стены', s, 'wallCheck')
        sliderFloat('Дальность, м', s, 'distance', 5, 150)
        sliderFloat('Высота надписи', s, 'offsetZ', -2, 3)
        sliderInt('Знаков после точки', s, 'decimals', 0, 2)
        sliderInt('Макс. HP (для цвета)', s, 'maxHp', 500, 3000)
        sliderInt('Размер##hp', s, 'size', 6, 30, true)
        checkbox('Чёрный контур', s, 'outline')
        fontPicker('hp', s)
        imgui.TextWrapped('Цвет и вид надписи меняются на вкладке "Тексты".')
    end

    local function tabExit()
        local e = cfg.exit
        checkbox('Защита от случайного выхода (двойное нажатие)', e, 'protect')
        checkbox('Только во время погони##exit', e, 'onlyChase')
        checkbox('Учитывать также Enter', e, 'useEnter')
        sliderInt('Блокировка после чата, мс', e, 'graceMs', 0, 10000)
        sliderInt('Окно двойного нажатия, мс', e, 'doubleMs', 200, 1500)
        imgui.Separator()
        checkbox('Открывать закрытые двери при выходе', e, 'autoUnlock')
        inputText('Команда замка', e, 'lockCmd', 64)
        sliderInt('Задержка перед выходом, мс', e, 'leaveDelay', 100, 2000)
    end

    -- ================= SPEEDFX =================
    -- Красные линии (NFS), пламя нитро, цветной ореол, FOV, тряска, родной блюр.
    -- Всё живёт в cfg.fx. Вложенная функция - чтобы не раздувать число локальных.
    local fx = (function(H)
        local memory = require 'memory'
        local S = H.S
        local F = {}
        local status = { kmh = 0, accel = 0, nitro = false }

        local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
        local function c255(v) return math.floor(clamp(v, 0, 1) * 255 + 0.5) end
        local function argbN(a, r, g, b) return a * 0x1000000 + r * 0x10000 + g * 0x100 + b end

        -- ---------- Родной блюр GTA SA (SAMP его вырезает) ----------
        local blurApplied = nil
        local blurBytes = { 0xE8, 0x11, 0xE2, 0xFF, 0xFF }
        local function applyBlur(on)
            if blurApplied == on then return end
            blurApplied = on
            for i = 1, 5 do
                memory.fill(0x704E8A + i - 1, on and blurBytes[i] or 0x90, 1, true)
            end
        end

        -- ---------- Клавиши ----------
        local keyNames = { [1] = 'LMB', [2] = 'RMB', [4] = 'MMB', [5] = 'X1', [6] = 'X2', [8] = 'Backspace', [9] = 'Tab',
            [13] = 'Enter', [16] = 'Shift', [17] = 'Ctrl', [18] = 'Alt', [20] = 'Caps', [27] = 'Esc', [32] = 'Space',
            [33] = 'PgUp', [34] = 'PgDn', [35] = 'End', [36] = 'Home', [37] = 'Left', [38] = 'Up', [39] = 'Right',
            [40] = 'Down', [45] = 'Ins', [46] = 'Del', [160] = 'LShift', [161] = 'RShift', [162] = 'LCtrl',
            [163] = 'RCtrl', [164] = 'LAlt', [165] = 'RAlt' }
        local function keyName(code)
            if code == 0 then return '---' end
            if keyNames[code] then return keyNames[code] end
            if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) then return string.char(code) end
            if code >= 112 and code <= 123 then return 'F' .. (code - 111) end
            if code >= 96 and code <= 105 then return 'Num' .. (code - 96) end
            return 'VK' .. code
        end

        local binding, bindArmed = nil, false

        local function updateBinding()
            if not binding then return end
            local anyDown, pressed = false, nil
            for code = 1, 254 do
                if isKeyDown(code) then
                    anyDown = true
                    if not pressed then pressed = code end
                end
            end
            if not bindArmed then
                if not anyDown then bindArmed = true end -- ждём отпускания кликнутой кнопки
            elseif pressed then
                if pressed ~= 0x1B then S()[binding] = pressed; H.markDirty() end
                binding = nil
            end
        end

        -- ---------- Размеры моделей (кэш) ----------
        local dimCache = {}
        local function geom(car)
            local model = getCarModel(car)
            local g = dimCache[model]
            if not g then
                local minx, miny, minz, maxx, maxy, maxz = getModelDimensions(model)
                if not minx then return nil end
                g = { lx = maxx * 0.72, ly = miny + 0.05, gz = minz + 0.1,
                      ex = maxx * 0.45, ey = miny - 0.1, ez = minz + 0.25 }
                dimCache[model] = g
            end
            return g
        end

        -- ---------- Красные линии ----------
        local camX, camY, camZ = 0, 0, 0

        local function checkVisible(x, y, z)
            local dx, dy, dz = camX - x, camY - y, camZ - z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d < 1 then return true end
            local k = 0.8 / d -- конец луча чуть ближе к камере, чтобы не ловить землю
            local ex, ey, ez = x + dx * k, y + dy * k, z + 0.35 + dz * k
            local hit = processLineOfSight(camX, camY, camZ, ex, ey, ez, true, false, false, S().occObjects, false, false, false, false)
            return not hit
        end

        local function drawTrail(pts, now, cx, cy, cz, occlude)
            local s = S()
            local life, byLen, len, viewD = s.lineLife, s.lineByLen, s.lineLength, s.lineViewDist
            local fadeStart = viewD * 0.7 -- последние 30% дальности: плавное угасание
            local col = s.lineColor
            local r, g, b = c255(col[1]), c255(col[2]), c255(col[3])
            local px, py, pvis
            local n = #pts
            local lastVis = true
            for i = 1, n + (cx and 1 or 0) do
                local p = pts[i] or { x = cx, y = cy, z = cz, t = now, dist = 0 }
                local dx, dy, dz = p.x - camX, p.y - camY, p.z - camZ
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                local vis = dist < viewD and isPointOnScreen(p.x, p.y, p.z, 0)
                if vis and occlude then
                    if i > n then
                        vis = checkVisible(p.x, p.y, p.z) -- текущая точка: каждый кадр
                        lastVis = vis
                    elseif i % 3 == 1 then -- каждая 3-я точка, с кэшем 0.15 с
                        if p.vis == nil or now - p.vt > 0.15 then
                            p.vis = checkVisible(p.x, p.y, p.z)
                            p.vt = now
                        end
                        vis = p.vis
                        lastVis = vis
                    else
                        vis = lastVis
                    end
                end
                local sx, sy
                if vis then sx, sy = convert3DCoordsToScreen(p.x, p.y, p.z) end
                if vis and pvis and sx and px then
                    local k
                    if byLen then
                        k = 1 - math.min(1, (p.dist or 0) / len) -- угасание по длине следа
                    else
                        k = 1 - math.min(1, (now - p.t) / life) -- угасание по времени
                    end
                    if dist > fadeStart then -- угасание по дальности
                        k = k * clamp((viewD - dist) / (viewD - fadeStart), 0, 1)
                    end
                    local a = math.floor(255 * k)
                    if a > 3 then
                        local w = s.lineWidth * clamp(12 / math.max(4, dist), 0.6, 3.0)
                        if s.lineGlow then renderDrawLine(px, py, sx, sy, w * 3, argbN(math.floor(a / 4), r, g, b)) end
                        renderDrawLine(px, py, sx, sy, w, argbN(a, r, g, b))
                    end
                end
                px, py, pvis = sx, sy, vis
            end
        end

        local function pushPoint(pts, x, y, z, now)
            local s = S()
            local step, maxPts = 0.3, 90
            if s.lineByLen then
                step = clamp(s.lineLength / 120, 0.3, 2.5) -- длинный след: точки реже, чтобы не грузить FPS
                maxPts = math.ceil(s.lineLength / step) + 10
            end
            local last = pts[#pts]
            if not last or (x - last.x) ^ 2 + (y - last.y) ^ 2 > step * step then
                pts[#pts + 1] = { x = x, y = y, z = z, t = now, vt = now - math.random() * 0.15 }
                while #pts > maxPts do table.remove(pts, 1) end
            end
        end

        -- hx,hy,hz - текущая позиция машины (голова следа), если след активен
        local function prune(pts, now, active, hx, hy, hz)
            local s = S()
            local byLen = s.lineByLen
            -- в режиме "в метрах" след живёт пока едем; остановились - быстро гаснет
            local maxAge = (byLen and active) and 15 or s.lineLife
            while #pts > 0 and now - pts[1].t > maxAge do table.remove(pts, 1) end
            if byLen then
                local total, cut = 0, 0
                local px, py, pz = hx, hy, hz
                for i = #pts, 1, -1 do
                    local p = pts[i]
                    if px then
                        local dx, dy, dz = p.x - px, p.y - py, p.z - pz
                        total = total + math.sqrt(dx * dx + dy * dy + dz * dz)
                    end
                    px, py, pz = p.x, p.y, p.z
                    p.dist = total
                    if total > s.lineLength and cut == 0 then cut = i end
                end
                for _ = 1, cut do table.remove(pts, 1) end
            end
        end

        -- ---------- Обработка машины ----------
        local states = {}

        local function processCar(car, isOwn, nitroIn, now, pdist)
            local s = S()
            local g = geom(car)
            if not g then return end
            local st = states[car]
            if not st then st = { L = {}, R = {} }; states[car] = st end
            st.seen = now

            local kmh = getCarSpeed(car) * 3.6
            local nitroOn = nitroIn
            if nitroOn == nil then nitroOn = kmh > s.otherNitroSpeed end

            -- пламя нитро (у чужих машин только в радиусе otherRange)
            if s.flame and nitroOn and (isOwn or (pdist or 0) <= s.otherRange) then
                local pulse = s.flameSize * (0.75 + math.random() * 0.5)
                local c = s.flameColor
                local r, gg, b = c255(c[1]), c255(c[2]), c255(c[3])
                local ct = s.coronaType
                for _, side in ipairs({ -1, 1 }) do
                    local x1, y1, z1 = getOffsetFromCarInWorldCoords(car, side * g.ex, g.ey, g.ez)
                    drawCorona(x1, y1, z1, pulse, ct, 0, r, gg, b)
                    local x2, y2, z2 = getOffsetFromCarInWorldCoords(car, side * g.ex, g.ey - 0.5, g.ez)
                    drawCorona(x2, y2, z2, pulse * 0.7, ct, 0, r, gg, b)
                end
                local x3, y3, z3 = getOffsetFromCarInWorldCoords(car, 0, g.ey - 0.9, g.ez)
                drawCorona(x3, y3, z3, pulse * 0.5, ct, 0, math.min(255, r + 60), math.min(255, gg + 40), 255)
            end

            -- красные линии
            if s.lines then
                local active = (nitroOn or not s.linesNitroOnly) and kmh > 20
                local ax, ay, az = getOffsetFromCarInWorldCoords(car, -g.lx, g.ly, g.gz)
                local bx, by, bz = getOffsetFromCarInWorldCoords(car, g.lx, g.ly, g.gz)
                if active then
                    pushPoint(st.L, ax, ay, az, now)
                    pushPoint(st.R, bx, by, bz, now)
                    prune(st.L, now, true, ax, ay, az); prune(st.R, now, true, bx, by, bz)
                else
                    prune(st.L, now, false); prune(st.R, now, false)
                end
                local occ = s.occlude and not isOwn
                if active then
                    drawTrail(st.L, now, ax, ay, az, occ)
                    drawTrail(st.R, now, bx, by, bz, occ)
                else
                    drawTrail(st.L, now, nil, nil, nil, occ); drawTrail(st.R, now, nil, nil, nil, occ)
                end
            end
        end

        -- ---------- Экранные эффекты ----------
        local edgeLevel, fovCur, fovKick, fovActive, prevNitro = 0, 0, 0, false, false

        local function drawEdges(k, r, g, b, power, widthFrac)
            if k <= 0.01 or power <= 0.01 then return end
            local sw, sh = getScreenResolution()
            local layers = 14
            local maxA = math.floor(120 * k * power)
            local wL = math.floor(sw * widthFrac * k / layers) + 1
            local hL = math.floor(sh * widthFrac * k / layers) + 1
            for i = 0, layers - 1 do
                local f = 1 - i / layers
                local col = argbN(math.min(255, math.floor(maxA * f * f)), r, g, b)
                renderDrawBox(i * wL, 0, wL, sh, col)
                renderDrawBox(sw - (i + 1) * wL, 0, wL, sh, col)
                renderDrawBox(0, i * hL, sw, hL, col)
                renderDrawBox(0, sh - (i + 1) * hL, sw, hL, col)
            end
        end

        local function shakeActive(nitroOn, kmh, driving)
            if not driving then return false end
            local s = S()
            if s.shakeMode == 0 then return nitroOn
            elseif s.shakeMode == 1 then return kmh > 5 end
            return kmh >= s.shakeFrom
        end

        local function updateScreen(kmh, nitroOn, driving, dt)
            local s = S()
            -- цветной ореол при нитро
            local et = (s.edge and nitroOn and driving) and 1 or 0
            edgeLevel = edgeLevel + (et - edgeLevel) * math.min(1, dt * 5)
            local ec = s.edgeColor
            drawEdges(edgeLevel, c255(ec[1]), c255(ec[2]), c255(ec[3]), s.edgePower, 0.12)

            -- FOV
            if nitroOn and not prevNitro and s.fov and driving then fovKick = s.fovKick end
            prevNitro = nitroOn
            fovKick = fovKick * (1 - math.min(1, dt * 3))
            local ft = 0
            if s.fov and driving then
                if nitroOn then ft = ft + s.fovAdd end
                ft = ft + s.fovSpeedAdd * math.min(1, kmh / 200)
            end
            fovCur = fovCur + (ft - fovCur) * math.min(1, s.fovSpeed * dt * 60)
            local total = fovCur + (s.fov and fovKick or 0)
            if total > 0.1 then
                fovActive = true
                local f = s.fovBase + total
                cameraSetLerpFov(f, f, 1000, true)
            elseif fovActive then
                fovActive = false
                fovCur, fovKick = 0, 0
                cameraSetLerpFov(s.fovBase, s.fovBase, 1000, true)
            end

            -- тряска
            if s.shake and shakeActive(nitroOn, kmh, driving) then
                shakeCam(s.shakePower)
            end
        end

        -- ---------- Определение нитро ----------
        local det = { prev = nil, accel = 0 }

        local function nitroKeyDown()
            local code = S().nitroKey
            if code == 0 then return false end
            if code == 1 and H.menuOpen() then return false end -- не ловим клик по меню
            return isKeyDown(code)
        end

        local function detectNitro(kmh, dt)
            local s = S()
            if det.prev == nil then det.prev = kmh end
            det.accel = det.accel + (((kmh - det.prev) / dt) - det.accel) * math.min(1, dt * 5)
            det.prev = kmh
            local byKey = kmh > 30 and not sampIsChatInputActive() and nitroKeyDown()
            local byAcc = kmh > 40 and det.accel > s.accelThr
            if s.nitroMode == 0 then return byKey elseif s.nitroMode == 1 then return byAcc end
            return byKey or byAcc
        end

        -- ---------- Основной кадр ----------
        local last = os.clock()

        function F.update()
            local s = S()
            local now = os.clock()
            local dt = clamp(now - last, 0.001, 0.1)
            last = now

            updateBinding()

            local on = s.enabled and (not s.onlyChase or H.chase())
            applyBlur(on and s.blur or false)

            local kmh, nitroOn, driving, own = 0, false, false, nil

            if on then
                if isCharInAnyCar(PLAYER_PED) then
                    local car = storeCarCharIsInNoSave(PLAYER_PED)
                    if car and doesVehicleExist(car) then
                        own, driving = car, true
                        kmh = getCarSpeed(car) * 3.6
                        nitroOn = detectNitro(kmh, dt)
                    end
                end
                if not own then det.prev = nil; det.accel = 0 end
            end
            status.kmh, status.accel, status.nitro = kmh, det.accel, nitroOn

            updateScreen(kmh, nitroOn, driving, dt)

            if on then
                camX, camY, camZ = getActiveCameraCoordinates()
                if own then processCar(own, true, nitroOn, now, 0) end

                if s.others then
                    local px, py, pz = getCharCoordinates(PLAYER_PED)
                    -- обрабатываем машины до самой дальней дальности из (пламя / линии)
                    local range, count = s.otherRange, 0
                    if s.lines then range = math.max(range, s.lineViewDist + 20) end
                    for _, car in ipairs(getAllVehicles()) do
                        if car ~= own and doesVehicleExist(car) and count < 30 then
                            local x, y, z = getCarCoordinates(car)
                            local pdist = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
                            if pdist < range then
                                local d = getDriverOfCar(car)
                                if d and d ~= -1 then
                                    count = count + 1
                                    processCar(car, false, nil, now, pdist)
                                end
                            end
                        end
                    end
                end
            end

            for car, st in pairs(states) do
                if now - st.seen > 2 or not doesVehicleExist(car) then states[car] = nil end
            end
        end

        function F.shutdown()
            local s = S()
            if fovActive and s.fovBase then pcall(cameraSetLerpFov, s.fovBase, s.fovBase, 1000, true) end
            pcall(applyBlur, false)
        end

        -- ---------- Интерфейс вкладки ----------

        local function combo(label, key, names)
            local s = S()
            if imgui.BeginCombo(label, names[s[key] + 1] or '?') then
                for i, n in ipairs(names) do
                    if imgui.Selectable(n .. '##' .. key .. i, s[key] == i - 1) then
                        s[key] = i - 1
                        H.markDirty()
                    end
                end
                imgui.EndCombo()
            end
        end

        local function colorEdit(label, key)
            local c = S()[key]
            local v = imgui.new.float[3](c[1], c[2], c[3])
            if imgui.ColorEdit3(label, v) then
                S()[key] = { v[0], v[1], v[2] }
                H.markDirty()
            end
        end

        local function bindButton(key, id)
            local label = (binding == key) and 'Нажмите клавишу...' or keyName(S()[key])
            if imgui.Button(label .. '##' .. id, imgui.ImVec2(150, 0)) then
                binding = key
                bindArmed = false
            end
        end

        function F.page()
            local s = S()
            local cb, si, sf = H.checkbox, H.sliderInt, H.sliderFloat

            cb('SpeedFX включён', s, 'enabled')
            imgui.SameLine()
            cb('Только во время погони##fx', s, 'onlyChase')
            imgui.TextDisabled(string.format('Скорость: %d км/ч | Ускорение: %d | Нитро: %s',
                math.floor(status.kmh), math.floor(status.accel), status.nitro and 'ДА' or 'НЕТ'))

            if imgui.CollapsingHeader('Общее##fx') then
                combo('Как определять нитро', 'nitroMode', { 'По клавише', 'По резкому ускорению', 'Клавиша или ускорение' })
                imgui.TextUnformatted('Клавиша нитро')
                imgui.SameLine()
                bindButton('nitroKey', 'nitro')
                si('Порог ускорения для авто-нитро', s, 'accelThr', 20, 200)
                cb('Эффекты на чужих машинах (NPC и игроки)', s, 'others')
                si('Радиус пламени чужих машин, м', s, 'otherRange', 10, 300)
                si('Чужая машина "на нитро" от, км/ч', s, 'otherNitroSpeed', 60, 250)
                cb('Родной блюр игры от скорости', s, 'blur')
            end

            if imgui.CollapsingHeader('1. Красные линии') then
                cb('Красные линии', s, 'lines')
                imgui.SameLine()
                cb('Только при нитро', s, 'linesNitroOnly')
                colorEdit('Цвет линий', 'lineColor')
                sf('Толщина линий', s, 'lineWidth', 0.5, 6.0, '%.2f')
                si('Дальность видимости линий, м', s, 'lineViewDist', 10, 300)
                cb('Длина следа в метрах (вместо времени)', s, 'lineByLen')
                if s.lineByLen then
                    si('Длина следа, м', s, 'lineLength', 5, 300)
                else
                    sf('Время жизни следа, сек', s, 'lineLife', 0.2, 2.5, '%.2f')
                end
                cb('Мягкое свечение вокруг линий', s, 'lineGlow')
                cb('Скрывать линии чужих машин за зданиями', s, 'occlude')
                cb('Учитывать также объекты', s, 'occObjects')
            end

            if imgui.CollapsingHeader('2. Пламя нитро') then
                cb('Пламя', s, 'flame')
                colorEdit('Цвет пламени', 'flameColor')
                sf('Размер пламени', s, 'flameSize', 0.1, 1.5, '%.2f')
                si('Тип короны (0-6)', s, 'coronaType', 0, 6)
            end

            if imgui.CollapsingHeader('3. Цветной ореол по краям экрана') then
                cb('Ореол', s, 'edge')
                colorEdit('Цвет ореола', 'edgeColor')
                sf('Сила ореола', s, 'edgePower', 0.2, 2.0, '%.2f')
            end

            if imgui.CollapsingHeader('4. FOV') then
                cb('Изменение FOV', s, 'fov')
                si('Обычный FOV', s, 'fovBase', 50, 110)
                si('Добавка FOV при нитро', s, 'fovAdd', 0, 40)
                si('Добавка FOV от скорости (на 200 км/ч)', s, 'fovSpeedAdd', 0, 30)
                si('Рывок FOV при включении нитро', s, 'fovKick', 0, 25)
                sf('Плавность изменения', s, 'fovSpeed', 0.01, 0.30, '%.2f')
            end

            if imgui.CollapsingHeader('5. Тряска камеры') then
                cb('Тряска', s, 'shake')
                combo('Когда трясти', 'shakeMode', { 'Только при нитро', 'Всегда при езде', 'От скорости' })
                si('Тряска от скорости, км/ч', s, 'shakeFrom', 20, 250)
                si('Сила тряски', s, 'shakePower', 1, 30)
            end
        end

        return F
    end)({
        S = function() return cfg.fx end,
        chase = function() return cfg.main.chaseMode end,
        menuOpen = function() return show[0] end,
        markDirty = markDirty,
        msg = msg,
        checkbox = checkbox,
        sliderInt = sliderInt,
        sliderFloat = sliderFloat
    })

    local tabs = {
        { 'Главное', tabMain },
        { 'HUD', tabHud },
        { 'Тексты', tabTexts },
        { 'HP авто', tabHp },
        { 'Выход', tabExit },
        { 'Скорость', fx.page }
    }

    local M = {}

    function M.page()
        local width = (imgui.GetContentRegionAvail().x - (#tabs - 1) * imgui.GetStyle().ItemSpacing.x) / #tabs
        for i, tab in ipairs(tabs) do
            local active = activeTab == i
            if active then imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.27, 0.36, 0.31, 1.0)) end
            if imgui.Button(tab[1], imgui.ImVec2(width, 30)) then activeTab = i end
            if active then imgui.PopStyleColor(1) end
            if i < #tabs then imgui.SameLine() end
        end
        imgui.Separator()
        imgui.PushItemWidth(230)
        tabs[activeTab][2]()
        imgui.PopItemWidth()
    end

    -- ================= КОМАНДЫ =================
    local function registerCommands()
        sampRegisterChatCommand('copchase', toggleChase)

        sampRegisterChatCommand('chasetext', function(params)
            params = params or ''
            if params == 'reset' then
                cfg.hud.x, cfg.hud.y, cfg.hud.size = 50, 98, 10
            else
                local x, y, size = params:match('^([%d%.]+)%s+([%d%.]+)%s+(%d+)$')
                x, y, size = tonumber(x), tonumber(y), tonumber(size)
                if not (x and y and size) then
                    msg('Использование: /chasetext X Y SIZE или reset. Настройки: F10 - CopChase', 0xFFFFD27F)
                    return
                end
                cfg.hud.x = math.max(0, math.min(100, x))
                cfg.hud.y = math.max(2, math.min(100, y))
                cfg.hud.size = math.max(6, math.min(40, size))
            end
            fontsDirty = true
            saveNow()
            msg('положение и размер текста сохранены', 0xFF8FD694)
        end)

        sampRegisterChatCommand('hpc', function()
            cfg.hp.enabled = not cfg.hp.enabled
            markDirty()
            msg('HP машин: ' .. (cfg.hp.enabled and 'ВКЛ' or 'ВЫКЛ'))
        end)

        sampRegisterChatCommand('hpcf', function(arg)
            if arg and #arg > 0 then
                cfg.hp.font = u8(arg)
                fontsDirty = true
                markDirty()
                msg('шрифт HP изменён', 0xFF8FD694)
            else
                msg('Используйте: /hpcf [шрифт]', 0xFFFFD27F)
            end
        end)

        sampRegisterChatCommand('spfx', function()
            cfg.fx.enabled = not cfg.fx.enabled
            markDirty()
            msg('SpeedFX: ' .. (cfg.fx.enabled and 'ВКЛ' or 'ВЫКЛ'))
        end)

        sampRegisterChatCommand('ccdebug', function()
            debugMode = not debugMode
            sampAddChatMessage('[CopChase] debug ' .. tostring(debugMode), 0xFFCCCCCC)
        end)
    end

    local function safe(name, fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok and not errShown[name] then
            errShown[name] = true
            sampAddChatMessage('[CopChase] ' .. name .. ' error: ' .. tostring(err), 0xFFFF6B6B)
            print(err)
        end
    end

    function M.init()
        registerCommands()
        addEventHandler('onWindowMessage', onKey)
        rebuildFonts()
    end

    function M.tick()
        if fontsDirty then rebuildFonts() end
        if keybindJustPressed('copchase') then toggleChase() end
        if uiActive() then lastUiTime = nowMs() end
    end

    function M.draw(pageOpen)
        if not pageOpen then drag = nil end

        if not isPauseMenuActive() then
            local car = isCharInAnyCar(PLAYER_PED) and storeCarCharIsInNoSave(PLAYER_PED) or nil
            local preview = pageOpen and editMode and activeTab == 3
            hudBox = nil

            if preview or (car and (cfg.main.chaseMode or nowMs() < hintUntil)) then
                safe('HUD', drawHud, not preview and car or nil)
            end
            if preview then safe('drag', updateDrag) end

            if cfg.hp.enabled and (cfg.main.chaseMode or not cfg.hp.onlyChase) then
                safe('HP', drawVehicleHP)
            end

            safe('SpeedFX', fx.update)
        end

        if dirtyAt and nowMs() - dirtyAt > 1500 and not drag then saveNow() end
    end

    M.save = saveNow

    function M.shutdown()
        if dirtyAt then saveNow() end
        pcall(fx.shutdown)
        for _, f in pairs(fonts) do pcall(renderReleaseFont, f) end
        fonts = {}
    end

    M.toggleChase = toggleChase
    function M.isChase() return cfg.main.chaseMode end

    return M
end)(ui.show)

-- ============================================================================
-- НОРМ ЕЗДА С ПРОБИТЫМИ ШИНАМИ
-- Автор исходника: KepchiK. Команда /w.
-- БЫСТРАЯ СМЕНА ОРУЖИЯ (туда и обратно)
-- ============================================================================
local extra = (function()
    local M = {}
    local sites = { 0x6A55FE, 0x6A5ACC }
    local patches = {}
    local failed = false
    local stub, flag -- машинный код перехватчика и байт «включено»

    local function address(cdata)
        return tonumber(ffi.cast('intptr_t', ffi.cast('void*', cdata)))
    end

    -- Перехватчик написан машинным кодом: игра не должна вызывать Lua из своего
    -- кода, пока скрипт стоит в wait() - это ломает выполнение main().
    --   если flag ~= 0 -> вернуть 0, иначе перейти в оригинал 0x6C21B0
    local function buildStub()
        pcall(ffi.cdef, 'void* VirtualAlloc(void*, size_t, unsigned long, unsigned long);')
        local block = ffi.C.VirtualAlloc(nil, 64, 0x3000, 0x40)
        if block == nil then return false end
        local code = ffi.cast('uint8_t*', block)
        ffi.copy(code, string.char(
            0x80, 0x3D, 0, 0, 0, 0, 0x00, -- cmp byte [flag], 0
            0x74, 0x05,                   -- je  оригинал
            0x31, 0xC0,                   -- xor eax, eax
            0xC2, 0x04, 0x00,             -- ret 4
            0xE9, 0, 0, 0, 0              -- jmp 0x6C21B0
        ), 19)
        flag = code + 32
        flag[0] = 0
        ffi.cast('uint32_t*', code + 2)[0] = ffi.cast('uintptr_t', flag)
        ffi.cast('int32_t*', code + 15)[0] = bit.tobit(0x6C21B0 - (address(code) + 19))
        stub = code
        return true
    end

    local function install()
        -- на обоих адресах должна быть инструкция CALL, иначе версия игры не та
        for _, site in ipairs(sites) do
            if memory.getuint8(site, true) ~= 0xE8 then return false end
        end
        if not stub and not buildStub() then return false end
        for _, site in ipairs(sites) do
            local backup, code = ffi.new('uint8_t[5]'), ffi.new('uint8_t[5]')
            memory.copy(address(backup), site, 5, true)
            code[0] = 0xE8
            ffi.cast('int32_t*', code + 1)[0] = bit.tobit(address(stub) - site - 5)
            memory.copy(site, address(code), 5, true)
            patches[#patches + 1] = { site = site, backup = backup }
        end
        return true
    end

    -- хук ставится только при первом включении
    function M.setTires(enabled)
        if enabled and #patches == 0 and not failed and not install() then
            failed = true
            sampAddChatMessage(cp('[UberTools] Езда с пробитыми шинами: не удалось поставить хук.'), 0xFFFF6B6B)
        end
        if flag then flag[0] = enabled and 1 or 0 end
    end

    local swapping = false
    local DEAGLE = 24
    -- если в руках уже дигл, переключаемся на первое найденное из этих
    local longGuns = { 31, 30, 29, 33, 34, 27, 25, 32, 28 }

    local function canSwap()
        return isPlayerPlaying(PLAYER_HANDLE) and isCharOnFoot(PLAYER_PED)
            and not sampIsCursorActive() and not sampIsChatInputActive()
            and not sampIsDialogActive() and not isPauseMenuActive()
    end

    local function helperWeapon(current)
        if current ~= DEAGLE then
            return hasCharGotWeapon(PLAYER_PED, DEAGLE) and DEAGLE or 0
        end
        for _, id in ipairs(longGuns) do
            if hasCharGotWeapon(PLAYER_PED, id) then return id end
        end
        return 0
    end

    local function thereAndBack(current, target, delay)
        swapping = true
        setCurrentCharWeapon(PLAYER_PED, target)
        lua_thread.create(function()
            wait(delay)
            if isPlayerPlaying(PLAYER_HANDLE) and hasCharGotWeapon(PLAYER_PED, current) then
                setCurrentCharWeapon(PLAYER_PED, current)
            end
            swapping = false
        end)
    end

    function M.swap(delay)
        if swapping or not canSwap() then return end
        local current = getCurrentCharWeapon(PLAYER_PED)
        if current == 0 then return end -- в руках ничего нет
        thereAndBack(current, helperWeapon(current), delay)
    end

    local weaponNames = {
        [22] = 'Colt 45', [23] = 'Silenced Pistol', [24] = 'Desert Eagle', [25] = 'Shotgun',
        [26] = 'Sawn-Off', [27] = 'Combat Shotgun', [28] = 'Micro Uzi', [29] = 'MP5',
        [30] = 'AK-47', [31] = 'M4', [32] = 'Tec-9', [33] = 'Country Rifle', [34] = 'Sniper Rifle'
    }
    local handled = {} -- по каким оружиям смена уже сработала

    function M.weaponCombo(label, value, zeroName)
        if imgui.BeginCombo(label, weaponNames[value[0]] or zeroName) then
            if imgui.Selectable(zeroName, value[0] == 0) then value[0] = 0 end
            for id = 22, 34 do
                if imgui.Selectable(weaponNames[id], value[0] == id) then value[0] = id end
            end
            imgui.EndCombo()
        end
    end

    -- from = 0: любое оружие из списка, to = 0: пустые руки
    function M.autoSwap(from, to, threshold, delay)
        if swapping or not canSwap() then return end
        local current = getCurrentCharWeapon(PLAYER_PED)
        if not weaponNames[current] or (from ~= 0 and current ~= from) then return end

        local ped = getCharPointer(PLAYER_PED)
        local slot = readMemory(ped + 1816, 1, false)
        local base = ped + 1440 + slot * 28
        local clip = readMemory(base + 8, 4, false)
        local total = readMemory(base + 12, 4, false)

        if clip > threshold then
            handled[current] = nil
            return
        end
        -- обойма пуста (уже перезарядка), нет запаса патронов или уже срабатывали
        if clip == 0 or total <= clip or handled[current] then return end

        handled[current] = true
        local target = to
        if target == current or (target ~= 0 and not hasCharGotWeapon(PLAYER_PED, target)) then target = 0 end
        thereAndBack(current, target, delay)
    end

    -- при выгрузке скрипта возвращаем оригинальные байты, чтобы игра не упала
    function M.shutdown()
        if flag then flag[0] = 0 end
        for _, p in ipairs(patches) do
            memory.copy(p.site, address(p.backup), 5, true)
        end
        patches = {}
    end

    return M
end)()

-- ============================================================================
-- АНТИ-ЛОМКА
-- Скрывает сообщение о ломке, гасит эффект опьянения и (по выбору)
-- ставит погоду по номеру либо запрещает серверу её менять.
-- Завёрнут в функцию, чтобы не упереться в лимит локальных переменных Lua.
-- ============================================================================
-- [ADDON / ANTI-LOMKA / MODULE] Фильтрация сообщений, состояния ломки и погоды.
local antiLomka = (function()
    local M = {}
    local lomkaUntil = 0
    local triggerStart = 'У вас началась сильная ломка'
    local triggerNeed = 'Вашему персонажу нужно принять'

    local function inWindow()
        return os.clock() < lomkaUntil
    end

    -- Эмуляция входящего RPC от сервера (как будто сервер сам прислал значение).
    local function emulRpc(rpcId, writer)
        local bs = raknetNewBitStream()
        writer(bs)
        raknetEmulRpcReceiveBitStream(rpcId, bs)
        raknetDeleteBitStream(bs)
    end

    local function clearDrunk()
        emulRpc(35, function(bs) raknetBitStreamWriteInt32(bs, 0) end)
    end

    local function setWeatherById(id)
        emulRpc(152, function(bs) raknetBitStreamWriteInt8(bs, id) end)
    end

    function M.onMessage(color, text)
        if not ui.antiLomka[0] then return end
        local plain = u8(text)
        if not plain:find(triggerStart, 1, true)
            and not plain:find(triggerNeed, 1, true) then
            return
        end

        lomkaUntil = os.clock() + ui.antiLomkaTime[0]

        -- Убираем опьянение, если оно пришло раньше текста; затем применяем погоду.
        lua_thread.create(function()
            wait(100)
            if ui.antiLomkaClear[0] then pcall(clearDrunk) end
            if ui.antiLomkaWeatherMode[0] == 1 then
                pcall(setWeatherById, ui.antiLomkaWeatherId[0])
            end
        end)

        if ui.antiLomkaHideMsg[0] then return false end
    end

    function M.onDrunk(level)
        if ui.antiLomka[0] and ui.antiLomkaBlockDrunk[0] and inWindow() then
            return {0}
        end
    end

    function M.onWeather(weatherId)
        if ui.antiLomka[0] and ui.antiLomkaWeatherMode[0] ~= 0 and inWindow() then
            return false
        end
    end

    function M.tick()
        -- Радар принудительно показываем только пока действует окно ломки, а не постоянно.
        if ui.antiLomka[0] and ui.antiLomkaRadar[0] and inWindow() then displayRadar(true) end
    end

    return M
end)()

-- ============================================================================
-- СУИЦИД
-- Автор исходника: KepchiK.
-- Убивает персонажа (или взрывает машину, если игрок в ней).
-- Режим 0: удержание сочетания (логика и текст как в оригинале).
-- Режим 1: одно нажатие.
-- Завёрнут в функцию, чтобы не упереться в лимит локальных переменных Lua.
-- ============================================================================
-- [ADDON / SUICIDE / MODULE] Управление режимом и задержкой функции.
local suicide = (function()
    local M = {}
    local timer = 0

    local function controlAvailable()
        return not ui.show[0] and not capture and not isSampfuncsConsoleActive()
    end

    local function kill()
        if not isCharInAnyCar(PLAYER_PED) then
            setCharHealth(PLAYER_PED, 0)
        else
            explodeCar(storeCarCharIsInNoSave(PLAYER_PED))
        end
        if ui.suicideText[0] then printString('zemlya puhom!', 1500) end
    end

    function M.tick()
        local pressed = keybindJustPressed('suicide')
        if not (ui.suicide[0] and controlAvailable() and keybindActivationDown('suicide') and not isCharDead(PLAYER_PED)) then
            timer = 0
            return
        end

        if ui.suicideMode[0] == 1 then
            if pressed then kill() end
            return
        end

        local now = os.clock()
        if timer == 0 then timer = now end
        local elapsed = now - timer
        local delay = ui.suicideDelay[0]
        if elapsed < (delay / 1000) then
            if ui.suicideText[0] then
                printString('smert\': ' .. math.floor(elapsed / delay * 1e5) .. '%', 100)
            end
        else
            kill()
        end
    end

    return M
end)()

-- ============================================================================
-- ПОГОДА И ВРЕМЯ
-- Смена времени/погоды и запрет серверу их менять.
-- Команды: /st [0-23|off], /sw [0-45|off], /bt (блок времени), /bw (блок погоды).
-- Завёрнут в функцию, чтобы не упереться в лимит локальных переменных Lua.
-- ============================================================================
-- [ADDON / CLIMATE / MODULE] Погода/время: команды, события и восстановление.
local climate = (function()
    local M = {}
    -- Последние значения, которые прислал сервер (нужны для режима OFF).
    local actual = {
        time = memory.getint8(0xB70153),
        weather = memory.getint16(0xC81320)
    }

    local function chat(text)
        sampAddChatMessage(cp('[UberTools] ' .. text), 0xFF8BE9FD)
    end

    -- Эмуляция RPC от сервера: 94 — время, 152 — погода.
    local function emulRpc(rpcId, value)
        local bs = raknetNewBitStream()
        raknetBitStreamWriteInt8(bs, value)
        raknetEmulRpcReceiveBitStream(rpcId, bs)
        raknetDeleteBitStream(bs)
    end

    local function validHour(v) return v ~= nil and v >= 0 and v <= 23 end
    local function validWeather(v) return v ~= nil and v >= 0 and v <= 45 end

    function M.setTime(hour)
        hour = tonumber(hour)
        if not validHour(hour) then return false end
        emulRpc(94, math.floor(hour))
        return true
    end

    function M.setWeather(id)
        id = tonumber(id)
        if not validWeather(id) then return false end
        emulRpc(152, math.floor(id))
        return true
    end

    function M.resetTime() M.setTime(actual.time) end
    function M.resetWeather() M.setWeather(actual.weather) end

    -- Адрес Vice City: там «основной мир» — интерьер 20, на остальных — 0.
    local function isPlayerInWorld(interiorId)
        local ip, port = sampGetCurrentServerAddress()
        if ('%s:%s'):format(ip, port) == '80.66.82.147:7777' then
            return interiorId == 20
        end
        return interiorId == 0
    end

    -- ---- события SA-MP ----
    function M.onWeather(id)
        actual.weather = id
        if ui.climateWeatherLock[0] then return false end
    end

    function M.onTime(hour)
        actual.time = hour
        if ui.climateTimeLock[0] then return false end
    end

    function M.onInterior(id)
        local result = isPlayerInWorld(id)
        if ui.climateTimeLock[0] then
            M.setTime(result and ui.climateTime[0] or actual.time)
        end
        if ui.climateWeatherLock[0] then
            M.setWeather(result and ui.climateWeather[0] or actual.weather)
        end
    end

    -- ---- чат-команды ----
    function M.cmdTime(arg)
        local hour = arg
        if tostring(arg):lower() == 'off' then hour = actual.time end
        hour = tonumber(hour)
        if validHour(hour) then
            hour = math.floor(hour)
            M.setTime(hour)
            ui.climateTime[0] = hour
            cfg.main.climateTimeValue = hour
            save()
        else
            chat('Используйте: {EEEEEE}/st [0 - 23 или OFF]')
        end
    end

    function M.cmdWeather(arg)
        local id = arg
        if tostring(arg):lower() == 'off' then id = actual.weather end
        id = tonumber(id)
        if validWeather(id) then
            id = math.floor(id)
            M.setWeather(id)
            ui.climateWeather[0] = id
            cfg.main.climateWeatherValue = id
            save()
        else
            chat('Используйте: {EEEEEE}/sw [0 - 45 или OFF]')
        end
    end

    function M.cmdToggleTime()
        ui.climateTimeLock[0] = not ui.climateTimeLock[0]
        cfg.main.climateTimeLock = ui.climateTimeLock[0]
        save()
        chat('Теперь сервер ' .. (ui.climateTimeLock[0] and 'не сможет' or 'снова может') .. ' изменять время!')
    end

    function M.cmdToggleWeather()
        ui.climateWeatherLock[0] = not ui.climateWeatherLock[0]
        cfg.main.climateWeatherLock = ui.climateWeatherLock[0]
        save()
        chat('Теперь сервер ' .. (ui.climateWeatherLock[0] and 'не сможет' or 'снова может') .. ' изменять погоду!')
    end

    return M
end)()

-- menuPage объявлена выше, до модуля PlayerWatch.
local functionSearchBuffer = imgui.new.char[128]()
local function searchLower(text)
    local upper = {'А','Б','В','Г','Д','Е','Ё','Ж','З','И','Й','К','Л','М','Н','О','П','Р','С','Т','У','Ф','Х','Ц','Ч','Ш','Щ','Ъ','Ы','Ь','Э','Ю','Я'}
    local lower = {'а','б','в','г','д','е','ё','ж','з','и','й','к','л','м','н','о','п','р','с','т','у','ф','х','ц','ч','ш','щ','ъ','ы','ь','э','ю','я'}
    text = string.lower(text)
    for i = 1, #upper do text = text:gsub(upper[i], lower[i]) end
    return text
end
-- ============================================================================
-- МАКРОСЫ МЫШИ
-- Автор исходника: vespan.
-- Запись кликов мыши (ЛКМ/ПКМ + позиция + паузы) и воспроизведение по горячей клавише.
-- Макросы хранятся в config\UberTools_mouse_macros.json.
-- Завёрнут в функцию, чтобы не упереться в лимит локальных переменных Lua.
-- ============================================================================
-- [ADDON / MOUSE MACROS / MODULE] Запись, воспроизведение, бинды и меню.
local mouseMacros = (function()
    local M = {}
    local configDir = getWorkingDirectory() .. '\\config'
    if not doesDirectoryExist(configDir) then createDirectory(configDir) end
    local path = configDir .. '\\UberTools_mouse_macros.json'

    local data = { nextUid = 1, macros = {} }
    local sel = 1               -- выбранный макрос в списке
    local moveFrom = nil        -- шаг, выбранный для переноса
    local deleteConfirm = nil   -- uid макроса, ожидающего подтверждения удаления
    local running = false
    local dirty, dirtyAt = false, 0
    local rec = { on = false, steps = {}, last = 0, target = nil }
    local RECORD_KEYS = { 1, 2 }
    local lastBindRefs = {}

    pcall(ffi.cdef, 'bool SetCursorPos(int X, int Y);')
    pcall(ffi.cdef, 'void mouse_event(unsigned long dwFlags, unsigned long dx, unsigned long dy, unsigned long dwData, unsigned long dwExtraInfo);')

    local function chat(text)
        sampAddChatMessage(cp('[UberTools] ' .. text), 0xFF8BE9FD)
    end

    local function keyId(m) return 'mm' .. m.uid end
    local function bindOf(m)
        if m.hk == nil or m.hk == '' then return {} end
        return parseKeybind(m.hk, 0)
    end
    local function register(m)
        local id = keyId(m)
        local bind = bindOf(m)
        keys[id], lastBindRefs[id] = bind, bind
    end

    local function saveNow()
        dirty = false
        local ok, encoded = pcall(encodeJson, data)
        if not ok or not encoded then return end
        local file = io.open(path, 'w')
        if file then file:write(encoded); file:close() end
    end
    local function markDirty() dirty, dirtyAt = true, os.clock() end

    local function load()
        local file = io.open(path, 'r')
        if not file then return end
        local raw = file:read('*a')
        file:close()
        local ok, decoded = pcall(decodeJson, raw)
        if not ok or type(decoded) ~= 'table' or type(decoded.macros) ~= 'table' then return end
        data = decoded
        local maxUid = 0
        for _, m in ipairs(data.macros) do
            m.uid = tonumber(m.uid)
            if m.uid and m.uid > maxUid then maxUid = m.uid end
        end
        data.nextUid = math.max(tonumber(data.nextUid) or 1, maxUid + 1)
        for _, m in ipairs(data.macros) do
            if not m.uid then m.uid = data.nextUid; data.nextUid = data.nextUid + 1 end
            m.name = tostring(m.name or 'macro')
            m.hk = tostring(m.hk or '')
            if type(m.steps) ~= 'table' then m.steps = {} end
            register(m)
        end
    end
    load()

    local function setCursorPos(x, y)
        ffi.C.SetCursorPos(math.floor(x), math.floor(y))
    end

    -- Нажатие/отпускание кнопки мыши: виртуально (как в оригинале) или настоящим вводом Windows.
    local function mouseButton(vk, down)
        if ui.mouseMacrosRealClick[0] then
            local flag
            if vk == 2 then flag = down and 0x0008 or 0x0010 else flag = down and 0x0002 or 0x0004 end
            pcall(function() ffi.C.mouse_event(flag, 0, 0, 0, 0) end)
        else
            setVirtualKeyDown(vk == 2 and 2 or 1, down)
        end
    end

    local function play(m)
        if running then return end
        running = true
        lua_thread.create(function()
            pcall(function()
                for _, step in ipairs(m.steps) do
                    if step.type == 'clicked' then
                        setCursorPos(step.x or 0, step.y or 0)
                        mouseButton(step.key == 2 and 2 or 1, true)
                        wait(1)
                        mouseButton(step.key == 2 and 2 or 1, false)
                    elseif step.type == 'wait' then
                        wait(math.max(0, step.ml or 0))
                    end
                end
            end)
            running = false
        end)
    end

    -- ---- запись ----
    local function startRecord(m)
        rec.on, rec.steps, rec.last, rec.target = true, {}, os.clock(), m
        ui.show[0] = false
        chat('Запись макроса: ЛКМ/ПКМ — записать клик, Enter — сохранить, ESC — отмена.')
    end

    local function stopRecord(saveResult)
        rec.on = false
        pcall(showCursor, false, false)
        if saveResult and rec.target then
            for _, step in ipairs(rec.steps) do table.insert(rec.target.steps, step) end
            markDirty()
            chat('Макрос записан. Шагов добавлено: ' .. #rec.steps)
        else
            chat('Запись отменена.')
        end
        rec.steps, rec.target = {}, nil
        ui.show[0] = true
        menuPage = 'mousemacros'
    end

    -- ESC / Enter во время записи не должны попадать в игру.
    function M.onWindowMessage(msg, wparam, lparam)
        if not rec.on then return end
        if wparam ~= 0x1B and wparam ~= 0x0D then return end
        if msg == 0x100 or msg == 0x101 or msg == 0x102 then
            consumeWindowMessage(true, true)
            if msg == 0x100 then stopRecord(wparam == 0x0D) end
        end
    end

    function M.tick()
        if dirty and os.clock() - dirtyAt > 0.5 then saveNow() end

        if rec.on then
            ui.show[0] = false
            showCursor(true, false)
            for _, vk in ipairs(RECORD_KEYS) do
                if isKeyJustPressed(vk) then
                    local clickNow = os.clock()
                    if #rec.steps > 0 then
                        rec.steps[#rec.steps + 1] = { type = 'wait', ml = math.max(1, math.floor((clickNow - rec.last) * 1000 + 0.5)) }
                    end
                    local x, y = getCursorPos()
                    rec.steps[#rec.steps + 1] = { type = 'clicked', key = vk, x = math.floor(x), y = math.floor(y) }
                    rec.last = clickNow
                end
            end
            return
        end

        local canRun = ui.mouseMacros[0] and not ui.show[0] and not capture and not running
            and not sampIsChatInputActive()
        for _, m in ipairs(data.macros) do
            local id = keyId(m)
            local bind = keys[id]
            if bind then
                -- Сериализуем сочетание только когда таблица бинда действительно заменена.
                -- Опрос нажатия при этом по-прежнему выполняется каждый кадр.
                if lastBindRefs[id] ~= bind then
                    lastBindRefs[id] = bind
                    local stored = saveKeybind(bind)
                    if stored ~= m.hk then m.hk = stored; markDirty() end
                end
                if keybindJustPressed(id) and #bind > 0 and canRun then
                    if #m.steps == 0 then
                        chat('Макрос "' .. m.name .. '" пуст: в нём нет шагов.')
                    else
                        play(m)
                    end
                end
            end
        end
    end

    function M.shutdown()
        if rec.on then rec.on = false; pcall(showCursor, false, false) end
        if dirty then saveNow() end
        running = false
    end

    -- ---- страница меню ----
    function M.page()
        local macros = data.macros
        if sel > #macros then sel = #macros end
        if sel < 1 and #macros > 0 then sel = 1 end
        local m = macros[sel]

        if imgui.BeginCombo('Макрос', m and m.name or 'нет макросов') then
            for i, item in ipairs(macros) do
                if imgui.Selectable(item.name .. '##mmsel' .. item.uid, i == sel) then
                    sel, moveFrom, deleteConfirm = i, nil, nil
                end
            end
            imgui.EndCombo()
        end

        if imgui.Button('Добавить макрос', imgui.ImVec2(-1, 30)) then
            local created = { uid = data.nextUid, name = 'Новый макрос', hk = '', steps = {} }
            data.nextUid = data.nextUid + 1
            table.insert(macros, created)
            register(created)
            sel, moveFrom = #macros, nil
            markDirty()
        end

        if not m then
            imgui.TextDisabled('Создай макрос, затем запиши клики.')
            return
        end

        local confirming = deleteConfirm == m.uid
        if imgui.Button(confirming and 'Нажми ещё раз для удаления' or 'Удалить макрос', imgui.ImVec2(-1, 30)) then
            if confirming then
                keys[keyId(m)], keyPressedState[keyId(m)], lastBindRefs[keyId(m)] = nil, nil, nil
                table.remove(macros, sel)
                deleteConfirm, moveFrom = nil, nil
                markDirty()
                return
            else
                deleteConfirm = m.uid
            end
        end

        imgui.Separator()
        local nameBuf = imgui.new.char[256](m.name:sub(1, 255))
        if imgui.InputText('Название', nameBuf, 256) then
            m.name = ffi.string(nameBuf)
            markDirty()
        end

        local id = keyId(m)
        local names = {}
        for _, key in ipairs(keys[id] or {}) do names[#names + 1] = keyName(key) end
        local shown = capture == id and 'Нажми сочетание...' or (#names > 0 and table.concat(names, '+') or 'не назначена')
        if imgui.Button('Клавиша макроса: ' .. shown, imgui.ImVec2(-1, 30))
            and keyPressedState.captureClickAllowed() then
            capture = id
            captureKeys, captureSawKey = {}, false
        end

        if imgui.Button('Записать макрос', imgui.ImVec2(-1, 30)) then startRecord(m) end
        imgui.TextDisabled('Запись: ESC — отмена, Enter — сохранить.')
        if imgui.Button('Добавить паузу', imgui.ImVec2(-1, 28)) then
            table.insert(m.steps, { type = 'wait', ml = 100 })
            markDirty()
        end
        if imgui.Button('Добавить клик', imgui.ImVec2(-1, 28)) then
            local sw, sh = getScreenResolution()
            table.insert(m.steps, { type = 'clicked', key = 1, x = math.floor(sw / 2), y = math.floor(sh / 2) })
            markDirty()
        end
        imgui.TextDisabled('Пауза — задержка перед следующим кликом, в мс.')

        imgui.Separator()
        imgui.Columns(5, 'mmsteps', true)
        imgui.SetColumnWidth(0, 34)
        imgui.SetColumnWidth(1, 56)
        imgui.SetColumnWidth(2, 70)
        imgui.SetColumnWidth(3, 170)
        local pendingDelete, pendingMove
        for i, step in ipairs(m.steps) do
            if imgui.RadioButtonBool('##mmmove' .. i, moveFrom == i) then
                if moveFrom then pendingMove = { moveFrom, i }; moveFrom = nil else moveFrom = i end
            end
            imgui.NextColumn()
            if step.type == 'clicked' then
                imgui.Text('click')
                imgui.NextColumn()
                imgui.PushItemWidth(-1)
                if imgui.BeginCombo('##mmkey' .. i, step.key == 2 and 'RMB' or 'LMB') then
                    if imgui.Selectable('LMB', step.key ~= 2) then step.key = 1; markDirty() end
                    if imgui.Selectable('RMB', step.key == 2) then step.key = 2; markDirty() end
                    imgui.EndCombo()
                end
                imgui.PopItemWidth()
                imgui.NextColumn()
                imgui.PushItemWidth(-1)
                local pos = imgui.new.int[2](math.floor(step.x or 0), math.floor(step.y or 0))
                if imgui.DragInt2('##mmpos' .. i, pos, 1.0, 0, 65535) then
                    step.x, step.y = pos[0], pos[1]
                    markDirty()
                end
                imgui.PopItemWidth()
                imgui.NextColumn()
            else
                imgui.Text('wait')
                imgui.NextColumn()
                imgui.PushItemWidth(-1)
                local ml = imgui.new.int(math.floor(step.ml or 0))
                if imgui.InputInt('##mmwait' .. i, ml, 0, 0) then
                    step.ml = math.max(0, ml[0])
                    markDirty()
                end
                imgui.PopItemWidth()
                imgui.NextColumn()
                imgui.NextColumn()
            end
            if imgui.Button('Удалить##mmdel' .. i) then pendingDelete = i end
            imgui.NextColumn()
        end
        imgui.Columns(1)

        -- Изменения списка применяем после цикла, чтобы не ломать обход.
        if pendingMove and pendingMove[1] ~= pendingMove[2] then
            table.insert(m.steps, pendingMove[2], table.remove(m.steps, pendingMove[1]))
            markDirty()
        elseif pendingDelete then
            table.remove(m.steps, pendingDelete)
            moveFrom = nil
            markDirty()
        end
    end

    return M
end)()

-- ============================================================================
-- DAMAGER
-- Серия ударов по выбранному игроку (sampSendGiveDamage).
-- Команда: /admg [ID], остановка: /admg stop.
-- Завёрнут в функцию, чтобы не упереться в лимит локальных переменных Lua.
-- ============================================================================
-- [COMBAT / DAMAGER / MODULE] Выбор цели, запуск, остановка и статус.
local damager = (function()
    local M = {}
    local running = false

    local function chat(text)
        sampAddChatMessage(cp('[UberTools] ' .. text), 0xFF8BE9FD)
    end

    function M.isRunning() return running end
    function M.stop() running = false end

    function M.start(target)
        if not ui.damager[0] then chat('Damager выключен. Включи его в меню.'); return end
        if running then chat('Damager уже работает. Остановка: /admg stop'); return end
        local id = tonumber(target)
        if not id or id ~= math.floor(id) or id < 0 or id > 1003 then
            chat('Использование: /admg [ID игрока]. Остановка: /admg stop')
            return
        end
        if not sampIsPlayerConnected(id) then chat('Игрок с таким ID не найден.'); return end

        -- Настройки фиксируем на момент запуска.
        local damage = ui.damagerDamage[0]
        local weapon = ui.damagerWeapon[0]
        local count = ui.damagerCount[0]
        local delay = ui.damagerDelay[0]
        running = true
        lua_thread.create(function()
            pcall(function()
                local total = 0
                for i = 0, count - 1 do
                    if not running then break end
                    total = total + damage
                    local part = ui.damagerRandomPart[0] and math.random(3, 9) or ui.damagerPart[0]
                    if ui.damagerText[0] then
                        printStringNow(string.format('~Y~iTarget: ~S~%d~n~~Y~iDamage: ~S~%.2f~n~~Y~iCount: ~S~%d', id, total, i), 1500)
                    end
                    sampSendGiveDamage(id, damage, weapon, part)
                    wait(delay)
                end
            end)
            running = false
        end)
    end

    function M.command(param)
        param = tostring(param or ''):gsub('^%s+', ''):gsub('%s+$', '')
        local lowered = param:lower()
        if lowered == 'stop' or lowered == 'off' then
            running = false
            chat('Damager остановлен.')
        else
            M.start(param)
        end
    end

    function M.shutdown() running = false end

    return M
end)()

-- ============================================================================
-- ДОПОЛНИТЕЛЬНЫЕ ФУНКЦИИ (addons): база транспорта, Car Info, Тест-драйв.
-- Все модули лежат в одной таблице addons, чтобы не упереться в лимит локальных
-- переменных Lua (200). Новые интеграции добавляй сюда же:
-- addons.имя = (function() ... end)()
-- ============================================================================
local addons = {}

-- ============================================================================
-- [ADDON / AUTOBREAK] Автоматический /break при сковывании.
-- Встроено из AutoBreak 1.8; настройки хранятся в общем UberTools.ini.
-- ============================================================================
addons.autoBreak = (function()
    local M = {}
    local state = {
        enabled = cfg.main.autoBreakEnabled ~= false,
        debugMessages = cfg.main.autoBreakDebugMessages ~= false,
        running = false,
        waiting = false,
        finishDetected = false,
        pendingFinalization = false,
        binding = false,
        lastBreak = 0,
        nick = '',
        status = cfg.main.autoBreakEnabled == false and 'Выключен' or 'Ожидание',
        delay = imgui.new.int(tonumber(cfg.main.autoBreakDelay) or 1000),
        stopKey = imgui.new.int(tonumber(cfg.main.autoBreakStopKey) or 32),
        response = imgui.new.char[256]()
    }
    local debugToggle = imgui.new.bool(state.debugMessages)
    local menuToggle = imgui.new.bool(state.enabled)
    M.menuToggle = menuToggle
    ffi.copy(state.response, tostring(cfg.main.autoBreakResponse or 'Fucking this police'))

    local function notify(text)
        if state.debugMessages and isSampAvailable() then
            sampAddChatMessage(cp('{66CCFF}[AutoBreak]{FFFFFF} ' .. text), -1)
        end
    end

    local function saveConfig()
        cfg.main.autoBreakDelay = math.max(100, tonumber(state.delay[0]) or 1000)
        cfg.main.autoBreakStopKey = tonumber(state.stopKey[0]) or 32
        cfg.main.autoBreakResponse = ffi.string(state.response)
        cfg.main.autoBreakEnabled = state.enabled
        cfg.main.autoBreakDebugMessages = state.debugMessages
        save()
    end

    local function getMyNick()
        if not isSampAvailable() then return nil end
        local ok, found, id = pcall(sampGetPlayerIdByCharHandle, PLAYER_PED)
        if not ok or not found or id == nil then return nil end
        local okNick, nick = pcall(sampGetPlayerNickname, id)
        if okNick and type(nick) == 'string' and nick ~= '' then return nick end
        return nil
    end

    local function stop(reason)
        state.running = false
        state.waiting = false
        state.finishDetected = false
        state.pendingFinalization = false
        state.status = reason or 'Остановлено'
    end

    local function start(nick)
        nick = nick or getMyNick()
        if not nick or nick == '' then
            state.status = 'Не удалось определить ник'
            notify('Не удалось определить ваш ник — автоматизация не запущена.')
            return false
        end
        state.nick = nick
        state.running = true
        state.waiting = true
        state.finishDetected = false
        state.pendingFinalization = false
        state.lastBreak = 0
        state.status = 'Обнаружено начало сковывания — отправляю /break'
        notify('Обнаружено начало сковывания вашего персонажа. Начинаю отправлять /break.')
        return true
    end

    local function containsText(text, fragment)
        return type(text) == 'string' and type(fragment) == 'string'
            and text:lower():find(fragment:lower(), 1, true) ~= nil
    end

    function M.processChatText(text)
        if not state.enabled or type(text) ~= 'string' or text == '' then return end
        local candidates = { text }
        local ok, utf8Text = pcall(function() return u8(text) end)
        if ok and type(utf8Text) == 'string' and utf8Text ~= text then
            candidates[#candidates + 1] = utf8Text
        end
        local nick = getMyNick()
        if not nick then return end
        state.nick = nick
        local nickVariants = { nick }
        local okNickUtf8, nickUtf8 = pcall(function() return u8(nick) end)
        if okNickUtf8 and type(nickUtf8) == 'string' and nickUtf8 ~= nick then
            nickVariants[#nickVariants + 1] = nickUtf8
        end
        local function containsInAny(phrase)
            local fragments = {}
            for _, nickVariant in ipairs(nickVariants) do
                fragments[#fragments + 1] = phrase .. nickVariant
                local okCp, cpPhrase = pcall(cp, phrase)
                if okCp and type(cpPhrase) == 'string' then
                    fragments[#fragments + 1] = cpPhrase .. nickVariant
                end
            end
            for _, candidate in ipairs(candidates) do
                for _, fragment in ipairs(fragments) do
                    if containsText(candidate, fragment) then return true end
                end
            end
            return false
        end
        if not state.running and containsInAny('сковывать ') then
            start(nick)
            return
        end
        if state.running and state.waiting and not state.finishDetected
            and containsInAny('сковал(а) ') then
            state.finishDetected = true
            state.status = 'Сковал(а) — жду открытия CEF Clicker'
            notify('Сковывание завершено. Продолжаю /break и ожидаю CEF Clicker.')
        end
    end

    function M.onPacketCommand(command)
        if not state.enabled or not state.running or not state.finishDetected or type(command) ~= 'string' then return end
        local eventName, eventData = command:match("^window%.executeEvent%('(.-)', [`'](%b[])[`']%);$")
        if eventName ~= 'event.setActiveView' or not eventData then return end
        local okJson, data = pcall(decodeJson, eventData)
        if not okJson or type(data) ~= 'table' then return end
        for _, view in ipairs(data) do
            if view == 'Clicker' then
                if not state.pendingFinalization then
                    state.pendingFinalization = true
                    state.status = 'CEF Clicker обнаружен — отправляю ответ'
                end
                break
            end
        end
    end

    function M.setEnabled(enabled)
        enabled = not not enabled
        if state.enabled == enabled then return end
        state.enabled = enabled
        menuToggle[0] = state.enabled
        if not state.enabled then
            stop('Скрипт выключен')
        else
            state.status = 'Включён — ожидаю сообщения'
        end
        saveConfig()
        notify(state.enabled and 'Скрипт включён. Ожидаю сообщения для запуска процесса.'
            or 'Скрипт выключен. Сообщения больше не запускают процесс.')
    end

    function M.toggle()
        M.setEnabled(not state.enabled)
    end

    function M.isEnabled() return state.enabled end

    function M.commandBreak()
        if state.running then
            stop('Текущий процесс остановлен командой /break')
            notify('Текущий процесс остановлен командой /break. Отслеживание чата продолжается.')
        end
        sampSendChat('/break')
    end

    function M.tick()
        if not state.enabled then state.pendingFinalization = false end
        if state.pendingFinalization and state.enabled then
            state.pendingFinalization = false
            state.status = 'CEF Clicker обнаружен — отправляю ответ'
            notify('CEF Clicker ОБНАРУЖЕН. Отправляю заданный текст.')
            local response = ffi.string(state.response)
            if response ~= '' and isSampAvailable() then sampSendChat(response) end
            stop('Готово: CEF Clicker обнаружен, ответ отправлен')
            notify('Процесс завершён. CEF Clicker обнаружен.')
        end
        if state.enabled and state.running and state.waiting then
            local now = getGameTimer()
            local delay = math.max(100, tonumber(state.delay[0]) or 1000)
            if state.lastBreak == 0 or now - state.lastBreak >= delay then
                sampSendChat('/break')
                state.lastBreak = now
            end
        end
        if state.binding then
            for key = 1, 255 do
                if isKeyJustPressed(key) then
                    state.stopKey[0] = key
                    state.binding = false
                    saveConfig()
                    break
                end
            end
        elseif state.enabled and state.running and not sampIsChatInputActive() and not sampIsDialogActive()
            and isKeyJustPressed(state.stopKey[0]) then
            stop('Текущий процесс остановлен клавишей')
            notify('Текущий процесс остановлен клавишей. Отслеживание чата продолжается.')
        end
    end

    function M.drawSettingsPage()
        local currentNick = state.nick ~= '' and state.nick or (getMyNick() or 'не определён')
        imgui.Text('AUTOBREAK')
        imgui.Text('Текущий ник: ' .. currentNick)
        imgui.Text('Статус: ' .. state.status)
        imgui.Separator()
        imgui.Text('Автоматизация: ' .. (state.enabled and 'ВКЛЮЧЕНА' or 'ВЫКЛЮЧЕНА'))
        if imgui.Button(state.enabled and 'Выключить скрипт' or 'Включить скрипт', imgui.ImVec2(180, 28)) then
            M.toggle()
        end
        imgui.SameLine()
        if imgui.Button('Остановить текущий процесс', imgui.ImVec2(210, 28)) then
            if state.running then
                stop('Текущий процесс остановлен вручную')
                notify('Текущий процесс остановлен вручную.')
            end
        end
        imgui.Separator()
        imgui.TextWrapped('«сковывать [мой ник]» → /break; «сковал(а) [мой ник]» → ожидание CEF Clicker → ответ.')
        imgui.Text('Задержка флуда /break: ' .. tostring(state.delay[0]) .. ' мс')
        if imgui.SliderInt('##autobreakdelay', state.delay, 100, 5000) then saveConfig() end
        imgui.Text('Клавиша остановки')
        imgui.SameLine()
        local keyName = nil
        if not state.binding then
            local ok, name = pcall(vkeys.id_to_name, state.stopKey[0])
            if ok and type(name) == 'string' and name ~= '' then keyName = name end
        end
        local keyLabel = state.binding and 'Нажмите клавишу...' or (keyName or ('VK ' .. tostring(state.stopKey[0])))
        if imgui.Button(keyLabel, imgui.ImVec2(180, 0)) then state.binding = true end
        imgui.Text('Текст после успешного сковывания')
        if imgui.InputText('##autobreakresponse', state.response, ffi.sizeof(state.response)) then saveConfig() end
        if imgui.Checkbox('Отладочные сообщения в локальный чат', debugToggle) then
            state.debugMessages = debugToggle[0]
            saveConfig()
        end
        imgui.TextDisabled('/abreak — включить/выключить; /abreakset — открыть настройки; /break — остановить текущий процесс и отправить команду.')
    end

    function M.registerCommands()
        sampRegisterChatCommand('abreakset', function()
            ui.show[0] = true
            menuPage = 'autobreak'
        end)
        sampRegisterChatCommand('abreak', M.toggle)
        sampRegisterChatCommand('break', M.commandBreak)
    end

    return M
end)()

-- ----------------------------------------------------------------------------
-- БАЗА ТРАНСПОРТА
-- Общая для Car Info и Тест-драйва: названия дефолтных авто, список моделей из
-- data\vehicles.ide и названия лаунчерских авто (api.arztools.tech, кэш в config).
-- Лаунчерским считается транспорт с ID модели вне стандартного диапазона 400-611.
-- ----------------------------------------------------------------------------
-- [ADDON / VEHICLE DATABASE / MODULE] Загрузка и поиск названий моделей.
addons.vehicles = (function()
    local M = {}
    local DB_URL = 'https://api.arztools.tech/tools/arizona/vehicles.json'
    local DB_PATH = getWorkingDirectory() .. '\\config\\Arizona_UberTools_vehicles.json'
    local IDE_PATH = getGameDirectory() .. '\\data\\vehicles.ide'
    local okMl, ml = pcall(require, 'moonloader')
    local DS = (okMl and type(ml) == 'table' and ml.download_status) or _G.download_status or {}
    local DOWNLOAD_END = DS.STATUSEX_ENDDOWNLOAD or 58

    local state, count, version, loadingSince = 'none', 0, 0, 0
    local names = {}
    local ide, ideList, ideError = nil, {}, nil

    local VANILLA = {
        [400] = "Landstalker", [401] = "Bravura", [402] = "Buffalo", [403] = "Linerunner",
        [404] = "Perennial", [405] = "Sentinel", [406] = "Dumper", [407] = "Firetruck",
        [408] = "Trashmaster", [409] = "Stretch", [410] = "Manana", [411] = "Infernus",
        [412] = "Voodoo", [413] = "Pony", [414] = "Mule", [415] = "Cheetah",
        [416] = "Ambulance", [417] = "Leviathan", [418] = "Moonbeam", [419] = "Esperanto",
        [420] = "Taxi", [421] = "Washington", [422] = "Bobcat", [423] = "Mr Whoopee",
        [424] = "BF Injection", [425] = "Hunter", [426] = "Premier", [427] = "Enforcer",
        [428] = "Securicar", [429] = "Banshee", [430] = "Predator", [431] = "Bus",
        [432] = "Rhino", [433] = "Barracks", [434] = "Hotknife", [435] = "Article Trailer",
        [436] = "Previon", [437] = "Coach", [438] = "Cabbie", [439] = "Stallion",
        [440] = "Rumpo", [441] = "RC Bandit", [442] = "Romero", [443] = "Packer",
        [444] = "Monster", [445] = "Admiral", [446] = "Squalo", [447] = "Seasparrow",
        [448] = "Pizzaboy", [449] = "Tram", [450] = "Article Trailer 2", [451] = "Turismo",
        [452] = "Speeder", [453] = "Reefer", [454] = "Tropic", [455] = "Flatbed",
        [456] = "Yankee", [457] = "Caddy", [458] = "Solair", [459] = "Berkley's RC Van",
        [460] = "Skimmer", [461] = "PCJ-600", [462] = "Faggio", [463] = "Freeway",
        [464] = "RC Baron", [465] = "RC Raider", [466] = "Glendale", [467] = "Oceanic",
        [468] = "Sanchez", [469] = "Sparrow", [470] = "Patriot", [471] = "Quad",
        [472] = "Coastguard", [473] = "Dinghy", [474] = "Hermes", [475] = "Sabre",
        [476] = "Rustler", [477] = "ZR-350", [478] = "Walton", [479] = "Regina",
        [480] = "Comet", [481] = "BMX", [482] = "Burrito", [483] = "Camper",
        [484] = "Marquis", [485] = "Baggage", [486] = "Dozer", [487] = "Maverick",
        [488] = "SAN News Maverick", [489] = "Rancher", [490] = "FBI Rancher", [491] = "Virgo",
        [492] = "Greenwood", [493] = "Jetmax", [494] = "Hotring Racer", [495] = "Sandking",
        [496] = "Blista Compact", [497] = "Police Maverick", [498] = "Boxville", [499] = "Benson",
        [500] = "Mesa", [501] = "RC Goblin", [502] = "Hotring Racer A", [503] = "Hotring Racer B",
        [504] = "Bloodring Banger", [505] = "Rancher", [506] = "Super GT", [507] = "Elegant",
        [508] = "Journey", [509] = "Bike", [510] = "Mountain Bike", [511] = "Beagle",
        [512] = "Cropduster", [513] = "Stuntplane", [514] = "Petrol Tanker", [515] = "Roadtrain",
        [516] = "Nebula", [517] = "Majestic", [518] = "Buccaneer", [519] = "Shamal",
        [520] = "Hydra", [521] = "FCR-900", [522] = "NRG-500", [523] = "HPV1000",
        [524] = "Cement Truck", [525] = "Towtruck", [526] = "Fortune", [527] = "Cadrona",
        [528] = "FBI Truck", [529] = "Willard", [530] = "Forklift", [531] = "Tractor",
        [532] = "Combine Harvester", [533] = "Feltzer", [534] = "Remington", [535] = "Slamvan",
        [536] = "Blade", [537] = "Freight", [538] = "Streak", [539] = "Vortex",
        [540] = "Vincent", [541] = "Bullet", [542] = "Clover", [543] = "Sadler",
        [544] = "Firetruck LA", [545] = "Hustler", [546] = "Intruder", [547] = "Primo",
        [548] = "Cargobob", [549] = "Tampa", [550] = "Sunrise", [551] = "Merit",
        [552] = "Utility Van", [553] = "Nevada", [554] = "Yosemite", [555] = "Windsor",
        [556] = "Monster A", [557] = "Monster B", [558] = "Uranus", [559] = "Jester",
        [560] = "Sultan", [561] = "Stratum", [562] = "Elegy", [563] = "Raindance",
        [564] = "RC Tiger", [565] = "Flash", [566] = "Tahoma", [567] = "Savanna",
        [568] = "Bandito", [569] = "Freight Flat Trailer", [570] = "Streak Trailer", [571] = "Kart",
        [572] = "Mower", [573] = "Dune", [574] = "Sweeper", [575] = "Broadway",
        [576] = "Tornado", [577] = "AT400", [578] = "DFT-30", [579] = "Huntley",
        [580] = "Stafford", [581] = "BF-400", [582] = "Newsvan", [583] = "Tug",
        [584] = "Petrol Trailer", [585] = "Emperor", [586] = "Wayfarer", [587] = "Euros",
        [588] = "Hotdog", [589] = "Club", [590] = "Freight Box Trailer", [591] = "Article Trailer 3",
        [592] = "Andromada", [593] = "Dodo", [594] = "RC Cam", [595] = "Launch",
        [596] = "Police Car (LSPD)", [597] = "Police Car (SFPD)", [598] = "Police Car (LVPD)", [599] = "Police Ranger",
        [600] = "Picador", [601] = "S.W.A.T.", [602] = "Alpha", [603] = "Phoenix",
        [604] = "Glendale Shit", [605] = "Sadler Shit", [606] = "Baggage Trailer A", [607] = "Baggage Trailer B",
        [608] = "Tug Stairs Trailer", [609] = "Boxville", [610] = "Farm Trailer", [611] = "Utility Trailer"
    }

    local function readFile(path)
        local file = io.open(path, 'r')
        if not file then return nil end
        local content = file:read('*a')
        file:close()
        return content
    end

    -- Поддерживаем несколько вариантов структуры JSON: массив записей,
    -- объект с data/vehicles/items, либо словарь "ID": "название".
    local function parseNames(content)
        if type(content) ~= 'string' or content == '' then return false end
        local ok, result = pcall(decodeJson, content)
        if not ok or type(result) ~= 'table' then return false end
        local db, n, visited = {}, 0, {}
        local function add(id, name)
            id = tonumber(id)
            if not id or type(name) ~= 'string' then return end
            name = name:gsub('^%s+', ''):gsub('%s+$', '')
            if name == '' or name:lower() == 'unknown' then return end
            db[id] = name
        end
        local function walk(tbl, depth)
            if type(tbl) ~= 'table' or depth > 5 or visited[tbl] then return end
            visited[tbl] = true
            for k, v in pairs(tbl) do
                if type(v) == 'string' and tonumber(k) then
                    add(k, v)
                elseif type(v) == 'table' then
                    local id = v.model_id or v.modelId or v.vehicle_id or v.vehicleId or v.vehicle_model_id
                        or v.vehicleModelId or v.game_id or v.gameId or v.id
                    local name = v.name or v.model_name or v.modelName or v.vehicle_name or v.vehicleName
                        or v.car_name or v.carName or v.display_name or v.displayName or v.label or v.title
                    if id and name then add(id, name)
                    elseif tonumber(k) and name then add(k, name) end
                    -- Иногда API оборачивает список в data/vehicles/items/result.
                    walk(v, depth + 1)
                end
            end
        end
        walk(result, 0)
        for _ in pairs(db) do n = n + 1 end
        if n == 0 then return false end
        names, count = db, n
        version = version + 1
        return true
    end

    -- Названия лаунчерских авто: сначала кэш из config, иначе скачиваем с сервера.
    function M.reloadNames(force)
        if state == 'loading' and os.clock() - loadingSince < 30 then return end
        if not force and parseNames(readFile(DB_PATH)) then
            state = 'ready'
            return
        end
        state, loadingSince = 'loading', os.clock()
        local ok = pcall(downloadUrlToFile, DB_URL, DB_PATH, function(id, status)
            if status == DOWNLOAD_END then
                state = parseNames(readFile(DB_PATH)) and 'ready' or 'error'
            end
        end)
        if not ok then state = 'error' end
    end

    function M.ensureNames()
        if state == 'none' or (state == 'error' and os.clock() - loadingSince > 15) then
            M.reloadNames(false)
        end
    end

    -- Список моделей из data\vehicles.ide: id, внутреннее имя модели и класс.
    local function loadIde()
        if ide then return ide end
        ide, ideList = {}, {}
        local ok, err = pcall(function()
            for line in io.lines(IDE_PATH) do
                if not line:find('^%s*#') then
                    local id, model, _, class = line:match('^%s*(%d+)%s*,%s*([%w_]+)%s*,%s*([%w_]+)%s*,%s*([%w_]+)')
                    id = tonumber(id)
                    if id and not ide[id] then
                        local entry = { id = id, model = model, class = class:lower() }
                        ide[id] = entry
                        ideList[#ideList + 1] = entry
                    end
                end
            end
        end)
        if not ok then ideError = tostring(err) end
        return ide
    end

    function M.list() loadIde(); return ideList end
    function M.get(modelId) return loadIde()[modelId] end
    function M.status() return state, count, ideError end
    function M.version() return version end
    function M.vanillaName(modelId) return VANILLA[modelId] end

    function M.isLauncher(modelId)
        return modelId < 400 or modelId > 611
    end

    -- Удаляет мусорный префикс Unknown, который иногда попадает в имя
    -- лаунчерской модели из источника/сборки (например, Unknownpolice).
    local function cleanVehicleName(value)
        if type(value) ~= 'string' then return nil end
        local name = value:gsub('^%s+', ''):gsub('%s+$', '')
        if name == '' then return nil end
        if name:lower() == 'unknown' then return nil end
        name = name:gsub('^[Uu][Nn][Kk][Nn][Oo][Ww][Nn]%s*', '')
        name = name:gsub('^%s+', ''):gsub('%s+$', '')
        if name == '' or name:lower() == 'unknown' then return nil end
        return name
    end

    -- Возвращает одно очищенное название (UTF-8) и признак лаунчерского авто.
    function M.getName(modelId)
        modelId = tonumber(modelId) or 0
        local launcher = M.isLauncher(modelId)
        -- База лаунчера приоритетнее vehicles.ide и стандартного имени GTA:
        -- лаунчер может подменять модель даже в стандартном диапазоне ID.
        local dbName = cleanVehicleName(names[modelId])
        if dbName then
            if VANILLA[modelId] and dbName ~= VANILLA[modelId] then launcher = true end
            return dbName, launcher
        end
        local entry = loadIde()[modelId]
        local ideName = entry and cleanVehicleName(entry.model) or nil
        if ideName then return ideName, launcher end
        if VANILLA[modelId] then return VANILLA[modelId], false end
        return 'Model_' .. tostring(modelId), launcher
    end

    return M
end)()

-- ----------------------------------------------------------------------------
-- CAR INFO
-- Над машинами в зоне видимости: серверный ID, ID модели и название.
-- Лаунчерские авто определяются по базе транспорта (см. выше).
-- Включение/выключение показа: назначенная клавиша (по умолчанию не задана), настройте кнопку в меню.
-- ----------------------------------------------------------------------------
-- [VEHICLE / CAR INFO / MODULE] Переключение, получение данных и отрисовка меток.
addons.carInfo = (function()
    local M = {}
    local vehicles = addons.vehicles
    local shown = false -- при заходе в игру и при выключении всегда скрыт
    local font = renderCreateFont('Arial', 12, 5)
    local nameCache, cacheVersion, cacheLauncher = {}, -1, nil

    local function chat(text)
        sampAddChatMessage(cp('[UberTools] ' .. text), 0xFF8BE9FD)
    end

    local function safeCp(text)
        local ok, result = pcall(cp, text)
        return ok and result or text
    end

    local function controlAvailable()
        return not ui.show[0] and not capture and not isSampfuncsConsoleActive()
    end

    -- Вырезает «Unknown» в любом месте названия и в любом регистре.
    -- Если после очистки ничего не осталось, возвращает nil.
    local function stripUnknown(text)
        if type(text) ~= 'string' then return nil end
        text = text:gsub('[Uu][Nn][Kk][Nn][Oo][Ww][Nn]', '')
        text = text:gsub('%s+', ' ')
        text = text:gsub('^[%s_%-]+', ''):gsub('[%s_%-]+$', '')
        if #text < 2 then return nil end
        return text
    end

    -- Строки с названием кэшируются по ID модели (сбрасываются при смене базы/настройки).
    local function nameLines(modelId)
        local launcherOn = ui.carInfoLauncher[0]
        local currentVersion = vehicles.version()
        if cacheVersion ~= currentVersion or cacheLauncher ~= launcherOn then
            nameCache, cacheVersion, cacheLauncher = {}, currentVersion, launcherOn
        end
        local entry = nameCache[modelId]
        if not entry then
            local name, launcher
            if launcherOn then
                name, launcher = vehicles.getName(modelId)
            else
                name, launcher = vehicles.vanillaName(modelId) or ('Model_' .. modelId), false
            end
            name = stripUnknown(name) or vehicles.vanillaName(modelId) or ('Model_' .. tostring(modelId))
            entry = {
                plain = safeCp(name .. (launcher and ' [лаунчер]' or '')),
                colored = safeCp(launcher and ('{FFC857}' .. name .. ' {A0A0A0}[лаунчер]') or ('{FFFFFF}' .. name))
            }
            nameCache[modelId] = entry
        end
        return entry
    end

    function M.isShown() return shown end

    function M.setShown(state)
        state = not not state
        if shown ~= state then M.toggle() end
    end

    function M.toggle()
        if not ui.carInfo[0] then
            chat('Car Info выключен. Включи его в меню.')
            return
        end
        shown = not shown
        addOneOffSound(0, 0, 0, 1149)
        printStringNow('Car Info ' .. (shown and '~g~ON' or '~r~OFF'), 1000)
        if shown and ui.carInfoLauncher[0] then vehicles.ensureNames() end
    end

    local function draw()
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local maxDist = ui.carInfoDistance[0]
        local showDist = ui.carInfoShowDistance[0]
        local launcherOn = ui.carInfoLauncher[0]
        for _, car in ipairs(getAllVehicles()) do
            if isCarOnScreen(car) then
                local modelId = getCarModel(car)
                -- Лаунчерские авто не рендерятся, пока не включено их определение.
                if launcherOn or not vehicles.isLauncher(modelId) then
                    local cx, cy, cz = getCarCoordinates(car)
                    local dist = getDistanceBetweenCoords3d(px, py, pz, cx, cy, cz)
                    if dist <= maxDist then
                        local result, serverId = sampGetVehicleIdByCarHandle(car)
                        if result then
                            local sx, sy = convert3DCoordsToScreen(cx, cy, cz)
                            local lines = nameLines(modelId)
                            local colored = string.format('{80BCFF}Server ID: {FFFFFF}%d\n{80BCFF}Model ID: {FFFFFF}%d\n%s',
                                serverId, modelId, lines.colored)
                            local plain = string.format('Server ID: %d\nModel ID: %d\n%s', serverId, modelId, lines.plain)
                            if showDist then
                                colored = colored .. string.format('\n{80BCFF}Dist: {FFFFFF}%.0f m', dist)
                                plain = plain .. string.format('\nDist: %.0f m', dist)
                            end
                            -- Тень для читаемости, затем основной цветной текст.
                            renderFontDrawText(font, plain, sx - 19, sy - 24, 0xFF000000)
                            renderFontDrawText(font, colored, sx - 20, sy - 25, 0xFFFFFFFF)
                        end
                    end
                end
            end
        end
    end

    function M.tick()
        local hasKey = keys.carInfo and #keys.carInfo > 0
        local pressed = hasKey and keybindJustPressed('carInfo') or false
        if not ui.carInfo[0] then shown = false; return end
        if pressed and controlAvailable() then M.toggle() end
        if shown then
            if ui.carInfoLauncher[0] then vehicles.ensureNames() end
            draw()
        end
    end

    function M.shutdown()
        shown = false
        if font then pcall(renderReleaseFont, font); font = nil end
    end

    function M.page()
        local state, count = vehicles.status()
        local text = ({
            none = 'База названий лаунчерских авто: не загружена',
            loading = 'База названий лаунчерских авто: загрузка...',
            ready = 'База названий лаунчерских авто: загружена (' .. tostring(count) .. ' авто)',
            error = 'База названий: ошибка загрузки, названия берутся из vehicles.ide'
        })[state] or ''
        imgui.TextDisabled(text)
        if imgui.Button(shown and 'Скрыть Car Info сейчас' or 'Показать Car Info сейчас', imgui.ImVec2(-1, 30)) then M.toggle() end
        if imgui.Button('Обновить базу названий', imgui.ImVec2(-1, 30)) then vehicles.reloadNames(true) end
    end

    return M
end)()

-- ----------------------------------------------------------------------------
-- ТЕСТ-ДРАЙВ
-- Создаёт ЛОКАЛЬНУЮ копию выбранного транспорта рядом с игроком и пересаживает в неё.
-- Пока тест-драйв активен, синхронизация серверу не отправляется (пакеты 200-212),
-- авто неуязвимо (опционально). Завершение: клавиша (по умолчанию F), /tdstop или
-- кнопка в окошке. После завершения игрок возвращается на прежнее место.
-- Идея и логика: TestDrive by chapo (blast.hk/threads/109617).
-- ----------------------------------------------------------------------------
-- [VEHICLE / TEST DRIVE / MODULE] Список моделей, запуск, HUD, завершение и очистка.
addons.testDrive = (function()
    local M = {}
    local vehicles = addons.vehicles

    local GROUPS = {
        { key = 'car', label = 'Машины' }, { key = 'mtruck', label = 'Большие' },
        { key = 'bike', label = 'Мотоциклы' }, { key = 'bmx', label = 'Велосипеды' },
        { key = 'heli', label = 'Вертолёты' }, { key = 'plane', label = 'Самолёты' },
        { key = 'boat', label = 'Лодки' }
    }
    -- Прицепы, поезда и RC-транспорт сюда не попадают: на них нельзя нормально ездить.
    local CLASS_GROUP = {
        car = 'car', mtruck = 'mtruck', quad = 'bike', bike = 'bike',
        bmx = 'bmx', heli = 'heli', plane = 'plane', boat = 'boat'
    }
    local NOT_DRIVABLE = { [441] = true, [464] = true, [465] = true, [501] = true, [564] = true, [594] = true }
    local MAX_ROWS = 250

    local filters = {}
    for _, group in ipairs(GROUPS) do filters[group.key] = imgui.new.bool(true) end
    local onlyLauncher = imgui.new.bool(false)
    local search = imgui.new.char[64]('')

    local active, carHandle, startedAt = false, nil, 0
    local saved = { x = 0, y = 0, z = 0, heading = 0 }
    local info, speed, engineOn = '', 0, true
    local pendingStart, pendingStop, pendingEngine = nil, false, false
    local selectedId = nil
    local filtered, cacheKey = {}, ''

    local function chat(text)
        sampAddChatMessage(cp('[UberTools] ' .. text), 0xFF8BE9FD)
    end

    local function groupOf(entry)
        if NOT_DRIVABLE[entry.id] then return nil end
        return CLASS_GROUP[entry.class]
    end

    local function bindName()
        local parts = {}
        for _, key in ipairs(keys.testDriveExit) do parts[#parts + 1] = keyName(key) end
        return table.concat(parts, '+')
    end

    function M.isActive() return active end

    local function start(model)
        if not ui.testDrive[0] then chat('Тест-драйв выключен. Включи его в меню.'); return end
        if active then chat('Завершите текущий тест-драйв!'); return end
        if inVehicle() then chat('Покиньте транспорт перед тест-драйвом!'); return end
        if isCharDead(PLAYER_PED) then return end
        if not hasModelLoaded(model) then
            requestModel(model)
            loadAllModelsNow()
        end
        if not hasModelLoaded(model) then chat('Не удалось загрузить модель #' .. model .. '.'); return end

        local x, y, z = getCharCoordinates(PLAYER_PED)
        local heading = getCharHeading(PLAYER_PED)
        active = true -- с этого момента серверу не уходит синхронизация
        local ok, car = pcall(createCar, model, x, y, z + 0.5)
        if not ok or not car or not doesVehicleExist(car) then
            active = false
            markModelAsNoLongerNeeded(model)
            chat('Ошибка при создании транспорта!')
            return
        end
        carHandle = car
        saved = { x = x, y = y, z = z, heading = heading }
        setCarHeading(car, heading)
        changeCarColour(car, ui.testDriveColor1[0], ui.testDriveColor2[0])
        setCarEngineOn(car, true)
        warpCharIntoCar(PLAYER_PED, car)
        markModelAsNoLongerNeeded(model)
        startedAt = os.clock()
        engineOn = true
        info = string.format('#%d %s', model, (vehicles.getName(model)))
        ui.show[0] = false
        chat('Вы начали тест-драйв ' .. info .. '. Завершить: ' .. bindName() .. ' или /tdstop')
    end

    local function stop(silent)
        if not active then return end
        local car = carHandle
        if car and doesVehicleExist(car) then
            if not isCharDead(PLAYER_PED) then
                if isCharInCar(PLAYER_PED, car) then
                    warpCharFromCarToCoord(PLAYER_PED, saved.x, saved.y, saved.z)
                else
                    setCharCoordinates(PLAYER_PED, saved.x, saved.y, saved.z)
                end
                setCharHeading(PLAYER_PED, saved.heading)
            end
            deleteCar(car)
        end
        carHandle, active = nil, false
        pendingStop, pendingEngine = false, false
        if not silent then
            chat('Вы завершили тест-драйв!')
            if ui.testDriveOpenMenu[0] then
                ui.show[0] = true
                menuPage = 'testdrive'
            end
        end
    end

    -- Запрос на запуск/остановку выполняется в основном потоке (из tick), а не из imgui-кадра.
    function M.request(model)
        local entry = vehicles.get(model)
        if not entry or not groupOf(entry) then
            chat('Модель #' .. tostring(model) .. ' недоступна для тест-драйва.')
            return
        end
        pendingStart = model
    end

    function M.stopCommand()
        if active then pendingStop = true else chat('Тест-драйв не запущен.') end
    end

    -- /testdrive — открыть страницу меню; /testdrive [ID или название] — запустить.
    function M.command(param)
        param = tostring(param or ''):gsub('^%s+', ''):gsub('%s+$', '')
        if param == '' then
            ui.show[0] = true
            menuPage = 'testdrive'
            return
        end
        local id = tonumber(param)
        if not id then
            local query = u8(param):lower()
            for _, entry in ipairs(vehicles.list()) do
                if groupOf(entry) then
                    local name = vehicles.getName(entry.id)
                    if (entry.model .. ' ' .. name):lower():find(query, 1, true) then
                        id = entry.id
                        break
                    end
                end
            end
            if not id then chat('По запросу "' .. param .. '" ничего не найдено.'); return end
        end
        M.request(math.floor(id))
    end

    function M.tick()
        if pendingStart then
            local model = pendingStart
            pendingStart = nil
            start(model)
        end
        if not active then pendingStop = false; return end
        if pendingStop or not ui.testDrive[0] or not carHandle or not doesVehicleExist(carHandle)
            or isCharDead(PLAYER_PED)
            or (os.clock() - startedAt > 0.7 and not isCharInCar(PLAYER_PED, carHandle)) then
            stop()
            return
        end
        if pendingEngine then
            pendingEngine = false
            setCarEngineOn(carHandle, not isCarEngineOn(carHandle))
        end
        engineOn = isCarEngineOn(carHandle)
        speed = getCarSpeed(carHandle) * 3.6
        if ui.testDriveProofs[0] then
            setCarProofs(carHandle, true, true, true, true, true)
            setCarHealth(carHandle, 1500)
        end
    end

    local function exitPressed(param)
        local bind = keys.testDriveExit
        if param ~= bind[#bind] then return false end
        for i = 1, #bind - 1 do
            if not isKeyDown(bind[i]) then return false end
        end
        return true
    end

    function M.onWindowMessage(msgId, param)
        if active and msgId == 0x100 and not capture and exitPressed(param)
            and keyActivationAllowed('testDriveExit') then
            pendingStop = true
            consumeWindowMessage(true, true)
        end
    end

    function M.init()
        addEventHandler('onWindowMessage', M.onWindowMessage)
        -- Пока идёт тест-драйв, серверу не отправляем синхронизацию игрока/транспорта.
        addEventHandler('onSendPacket', function(id)
            if active and id >= 200 and id <= 212 then return false end
        end)
    end

    function M.shutdown()
        pcall(stop, true)
    end

    -- Окошко во время тест-драйва. Зажатый SHIFT показывает курсор и кнопки.
    function M.hud(frame)
        frame.HideCursor = not ui.show[0] and not isKeyDown(0x10)
        local sx, sy = getScreenResolution()
        imgui.SetNextWindowPos(imgui.ImVec2(sx / 2, sy / 7), imgui.Cond.Always, imgui.ImVec2(0.5, 0))
        imgui.Begin('##testdrive_hud', nil, imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.AlwaysAutoResize
            + imgui.WindowFlags.NoMove + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoSavedSettings)
        imgui.TextColored(imgui.ImVec4(0.62, 0.78, 0.69, 1.0), 'ТЕСТ-ДРАЙВ')
        imgui.Text(info)
        imgui.Text(string.format('Скорость: %d км/ч', math.floor(speed)))
        imgui.TextDisabled('[' .. bindName() .. '] завершить  |  SHIFT — курсор')
        if not frame.HideCursor then
            if imgui.Button('Завершить', imgui.ImVec2(-1, 28)) then pendingStop = true end
            if imgui.Button(engineOn and 'Заглушить двигатель' or 'Завести двигатель', imgui.ImVec2(-1, 28)) then
                pendingEngine = true
            end
        end
        imgui.End()
    end

    -- Отфильтрованный список пересобирается только при изменении поиска/фильтров/базы.
    local function rebuild()
        local query = ffi.string(search):lower()
        local list = vehicles.list()
        local key = { query, tostring(onlyLauncher[0]), tostring(vehicles.version()), tostring(#list) }
        for _, group in ipairs(GROUPS) do key[#key + 1] = tostring(filters[group.key][0]) end
        key = table.concat(key, '|')
        if key == cacheKey then return end
        cacheKey, filtered = key, {}
        for _, entry in ipairs(list) do
            local group = groupOf(entry)
            if group and filters[group][0] then
                local name, launcher = vehicles.getName(entry.id)
                if not onlyLauncher[0] or launcher then
                    local haystack = (tostring(entry.id) .. ' ' .. entry.model .. ' ' .. name):lower()
                    if query == '' or haystack:find(query, 1, true) then
                        filtered[#filtered + 1] = { id = entry.id, model = entry.model, name = name, launcher = launcher }
                    end
                end
            end
        end
    end

    function M.page()
        imgui.Checkbox('Включить Тест-драйв', ui.testDrive)
        keyButton('Клавиша завершения тест-драйва', 'testDriveExit')
        drawKeyActivationConditions('testDriveExit')
        imgui.SliderInt('Цвет #1', ui.testDriveColor1, 0, 255)
        imgui.SliderInt('Цвет #2', ui.testDriveColor2, 0, 255)
        imgui.Checkbox('Неуязвимый тестовый транспорт', ui.testDriveProofs)
        imgui.Checkbox('Открывать меню после завершения', ui.testDriveOpenMenu)
        imgui.Separator()

        if active then
            imgui.TextColored(imgui.ImVec4(0.62, 0.78, 0.69, 1.0), 'Тест-драйв активен: ' .. info)
            if imgui.Button('Завершить тест-драйв', imgui.ImVec2(-1, 34)) then pendingStop = true end
            return
        end

        local list = vehicles.list()
        if #list == 0 then
            imgui.TextWrapped('Список транспорта не загружен. Файл: data\\vehicles.ide')
            local _, _, ideError = vehicles.status()
            if ideError then imgui.TextDisabled(ideError) end
            return
        end

        vehicles.ensureNames()
        imgui.InputText('Поиск', search, ffi.sizeof(search))
        if imgui.CollapsingHeader('Фильтры') then
            for i, group in ipairs(GROUPS) do
                imgui.Checkbox(group.label, filters[group.key])
                if i % 2 == 1 and i < #GROUPS then imgui.SameLine(250) end
            end
            imgui.Checkbox('Только лаунчерские', onlyLauncher)
        end
        rebuild()

        imgui.TextDisabled(string.format('Найдено: %d (показано не более %d)', #filtered, MAX_ROWS))
        imgui.BeginChild('##testDriveList', imgui.ImVec2(0, 190), true)
        for i = 1, math.min(#filtered, MAX_ROWS) do
            local entry = filtered[i]
            local label = string.format('%s#%d  %s  (%s)##td%d', entry.launcher and '[L] ' or '', entry.id, entry.name, entry.model, entry.id)
            if imgui.Selectable(label, selectedId == entry.id) then selectedId = entry.id end
        end
        imgui.EndChild()

        if selectedId then
            if imgui.Button('Запустить тест-драйв #' .. selectedId, imgui.ImVec2(-1, 34)) then M.request(selectedId) end
        else
            imgui.TextDisabled('Выбери транспорт из списка.')
        end
    end

    return M
end)()

-- ----------------------------------------------------------------------------
-- УДАЛЕНИЕ ИЗ СТРИМА (объекты / авто / NPC / игроки / 3D-тексты)
-- Скрытие ОБРАТИМОЕ и без удаления сущностей: у игрока/авто/объекта/NPC сбрасывается
-- флаг видимости (у авто и объектов ещё и коллизия), сама сущность остаётся в пуле
-- игры. Поэтому нет крашей из-за «удалённого» транспорта, а при выключении всё
-- возвращается на место. Что скрывать (каждый пункт включается отдельно):
--  * объекты (серверные с ID и клиентские), авто, NPC/боты, скины игроков;
--  * метки — 3D-тексты SA-MP (запоминаются, удаляются и пересоздаются при возврате);
--  * РПС игроков — полное удаление игрока через RPC, как в DelStream (необратимо
--    до следующего появления игрока в зоне стрима; пропадает и ник над головой).
-- Скрытие работает в радиусе 1-200 м, а также по ID (игрок, авто, объект, модель).
-- ID над сущностями (ESP) включаются отдельно для игроков, авто, объектов и NPC.
-- Занятый транспорт скрывается вместе с пассажирами. Свой транспорт не трогаем.
-- ----------------------------------------------------------------------------
-- [WORLD / DELSTREAM / MODULE] Настройки, сканирование, скрытие, ESP и восстановление.
addons.delStream = (function()
    local M = {}
    local FLAGS = 0x1C            -- CEntity::m_nFlags: бит 0 = коллизия, бит 7 = видимость
    local OBJECT_INTERVAL = 0.1   -- как часто сканировать объекты, сек
    local LABEL_INTERVAL = 0.25   -- как часто сканировать 3D-тексты, сек
    local MAX_LABEL_ID = 2047
    local NO_ENTITY = 65535       -- «не привязан» в данных 3D-текста
    local HARD_PER_TICK = 2       -- сколько игроков убирать через RPC за один кадр
    local ESP_OBJECTS = 40        -- сколько ближайших объектов подписывать
    local OBJECT_RPC_PER_TICK = 25   -- сколько объектов удалять через RPC за один скан
    local MAX_OBJECT_ATTEMPTS = 2    -- после стольких неудачных RPC объект просто прячем
    local SUPPORT_RADIUS = 1.25      -- объект ближе этого по горизонтали считаем опорой под ногами
    local ATTACH_KEYS = { 'attachToVehicleId', 'attachToObjectId', 'attachToPlayerId', 'attachedVehicleId', 'attachedPlayerId' }
    -- Лавки и ларьки: группы моделей (список из FPS Helper). Номер группы хранится в конфиге.
    local LAVKI = {
        { name = 'Переносной ларёк', models = { 1342, 2369 } },
        { name = 'Элитная лавка', models = { 6726 } },
        { name = 'Магическая лавка', models = { 16876 } },
        { name = 'Лавка Чубрика', models = { 15766, 18659 } },
        { name = 'Лавка Друида', models = { 12581 } },
        { name = 'Лавка Гатса', models = { 12580 } },
        { name = 'Мусорная лавка', models = { 15353 } },
        { name = 'Ларёк Рика', models = { 6275 } },
        { name = 'Космо рюкзак', models = { 15545 } },
        { name = 'Рыбацкий рюкзак', models = { 14044 } },
        { name = 'Таблички лавок', models = { 18066, 18663 } }
    }
    local font = renderCreateFont('Tahoma', 9, 5)
    local COLOR_PLAYER, COLOR_CAR, COLOR_OBJECT, COLOR_NPC, COLOR_HIDDEN = 0xFF55FF55, 0xFF80BCFF, 0xFFFFC857, 0xFFE0A0FF, 0xFFFF5555

    local TYPES = { 'player', 'car', 'obj', 'model' }
    local TYPE_NAMES = { 'Игрок', 'Транспорт', 'Объект (серверный ID)', 'Объекты по ID модели' }
    local TYPE_LABELS = { player = 'игрок', car = 'транспорт', obj = 'объект', model = 'модель объектов' }
    local ALIAS = {
        p = 'player', player = 'player',
        c = 'car', car = 'car', v = 'car',
        o = 'obj', obj = 'obj', object = 'obj',
        m = 'model', model = 'model'
    }

    local manual = { player = {}, car = {}, obj = {}, model = {} }
    local applied = { player = {}, car = {}, obj = {} }   -- handle -> { ptr, saved }
    local labelsHidden = {}                                -- id 3D-текста -> сохранённые данные
    local espPlayers, espCars, espObjects, espNpcs = {}, {}, {}, {}
    -- Переиспользуем рабочие таблицы между тиками: DelStream вызывается часто,
    -- поэтому нет смысла создавать одинаковые контейнеры заново каждый кадр.
    local wantPlayers, wantCars, wantObjects = {}, {}, {}
    local lastObjectScan, lastLabelScan = 0, 0

    local function clearTable(t)
        for k in pairs(t) do t[k] = nil end
    end
    local objectAttempts = {}                              -- серверный ID объекта -> сколько раз слали RPC удаления
    local emulating = false                                -- true, пока сами эмулируем RPC (хуки это игнорируют)
    local stats = { removed = 0 }                          -- удалено объектов за сессию
    local bulkBuffer = imgui.new.char[256]()
    local groupsOn = {}                                    -- включённые группы лавок: номер -> imgui bool
    local lavkiExtraText = tostring(cfg.main.delStreamLavkiExtra or '')
    local lavkiExtraBuffer = imgui.new.char[256](lavkiExtraText)
    local lavkiSet, lavkiDirty = {}, true                  -- кэш: ID модели -> true
    do
        local on = {}
        for n in tostring(cfg.main.delStreamLavkiGroups or ''):gmatch('%d+') do on[tonumber(n)] = true end
        for i = 1, #LAVKI do groupsOn[i] = imgui.new.bool(on[i] == true) end
    end

    local EXISTS = { player = doesCharExist, car = doesVehicleExist, obj = doesObjectExist }
    local POINTER = { player = getCharPointer, car = getCarPointer, obj = getObjectPointer }

    local function chat(text)
        sampAddChatMessage(cp('[DelStream] ' .. text), 0xFF8BE9FD)
    end

    local function radius()
        return math.max(1, math.min(200, ui.delStreamRadius[0]))
    end

    local function controlAvailable()
        return not ui.show[0] and not capture and not isSampfuncsConsoleActive()
    end

    local function countOf(set)
        local n = 0
        for _ in pairs(set) do n = n + 1 end
        return n
    end

    local function summary()
        return string.format('игроков: %d, авто: %d, объектов: %d, моделей: %d',
            countOf(manual.player), countOf(manual.car), countOf(manual.obj), countOf(manual.model))
    end

    local function listText(set)
        local ids = {}
        for id in pairs(set) do ids[#ids + 1] = id end
        table.sort(ids)
        local shown = {}
        for i = 1, math.min(#ids, 30) do shown[i] = tostring(ids[i]) end
        return table.concat(shown, ', ') .. (#ids > 30 and ' ...' or '')
    end

    local function anyEsp()
        return ui.delStreamEspPlayers[0] or ui.delStreamEspVehicles[0]
            or ui.delStreamEspObjects[0] or ui.delStreamEspNpc[0]
    end

    -- ---- скрытие / возврат сущностей ----------------------------------------
    -- Указатель берём только после doesXExist, чтобы не читать память чужой/удалённой сущности.
    local function entityPtr(kind, handle)
        if not EXISTS[kind](handle) then return nil end
        local ptr = POINTER[kind](handle)
        if type(ptr) == 'number' and ptr ~= 0 then return ptr end
        return nil
    end

    local function hideEntity(kind, handle)
        local ptr = entityPtr(kind, handle)
        if not ptr then return end
        local flags = memory.getuint8(ptr + FLAGS)
        local rec = applied[kind][handle]
        if not rec or rec.ptr ~= ptr then
            rec = { ptr = ptr, saved = flags }   -- запоминаем исходные флаги для возврата
            applied[kind][handle] = rec
        end
        local keep = (kind == 'player') and 0x7F or 0x7E   -- у педов коллизию не трогаем
        local new = bit.band(flags, keep)
        if new ~= flags then memory.setuint8(ptr + FLAGS, new) end
    end

    local function showEntity(kind, handle)
        local rec = applied[kind][handle]
        applied[kind][handle] = nil
        if not rec then return end
        local ptr = entityPtr(kind, handle)
        if ptr and ptr == rec.ptr then
            local mask = (kind == 'player') and 0x80 or 0x81
            local current = memory.getuint8(ptr + FLAGS)
            memory.setuint8(ptr + FLAGS, bit.bor(bit.band(current, bit.bnot(mask)), bit.band(rec.saved, mask)))
        end
    end

    -- Всё, что нужно скрыть сейчас, скрываем; всё, что скрыли раньше, а теперь не нужно — возвращаем.
    local function applySet(kind, want)
        for handle in pairs(want) do hideEntity(kind, handle) end
        for handle in pairs(applied[kind]) do
            if not want[handle] then showEntity(kind, handle) end
        end
    end

    local function hardRemovePlayer(id)
        local bs = raknetNewBitStream()
        local ok = pcall(function()
            raknetBitStreamWriteInt16(bs, id)
            raknetEmulRpcReceiveBitStream(163, bs)   -- RPC_WorldPlayerRemove
        end)
        raknetDeleteBitStream(bs)
        return ok
    end

    local function objectSampId(handle)
        local ok, a, b = pcall(sampGetObjectSampIdByHandle, handle)
        if not ok then return nil end
        local id = (type(a) == 'number') and a or ((a == true and type(b) == 'number') and b or nil)
        if id and id >= 0 then return id end
        return nil
    end

    -- «10 15, 20-30» -> {10, 15, 20, ..., 30}. Диапазон и общее число ограничены.
    local function parseIdList(text)
        local ids = {}
        for a, b in tostring(text or ''):gmatch('(%d+)%-?(%d*)') do
            local first = tonumber(a)
            local last = tonumber(b) or first
            if last < first then first, last = last, first end
            last = math.min(last, first + 1000)
            for id = first, last do
                if #ids >= 2000 then return ids end
                ids[#ids + 1] = id
            end
        end
        return ids
    end

    local function serializeGroups()
        local parts = {}
        for i = 1, #LAVKI do
            if groupsOn[i][0] then parts[#parts + 1] = tostring(i) end
        end
        return #parts > 0 and table.concat(parts, ',') or '0'
    end

    -- Набор моделей лавок: отмеченные группы плюс свои ID. Пересобираем только после изменений.
    local function lavkiModels()
        if lavkiDirty then
            lavkiSet = {}
            for i, group in ipairs(LAVKI) do
                if groupsOn[i][0] then
                    for _, model in ipairs(group.models) do lavkiSet[model] = true end
                end
            end
            for _, model in ipairs(parseIdList(lavkiExtraText)) do lavkiSet[model] = true end
            lavkiDirty = false
        end
        return lavkiSet
    end

    -- Кастомные модели лаунчера: ID вне диапазона стандартных моделей SA.
    local function isCustomModel(model)
        return model < 320 or model > 19999
    end

    -- Объект под ногами (пол, ступень, мост): его нельзя трогать, иначе провалимся.
    local function isSupportUnderPlayer(x, y, z, px, py, pz)
        -- В некоторых пакетах создания объекта position может содержать не координаты,
        -- а флаги boolean. Такие данные не считаем опорой и не передаём в арифметику.
        if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number'
            or type(px) ~= 'number' or type(py) ~= 'number' or type(pz) ~= 'number' then
            return false
        end
        local dx, dy = x - px, y - py
        return dx * dx + dy * dy <= SUPPORT_RADIUS * SUPPORT_RADIUS and z <= pz + 0.8 and z >= pz - 2.2
    end

    local function createDataAttached(data)
        for _, key in ipairs(ATTACH_KEYS) do
            local v = tonumber(data[key])
            if v and v >= 0 and v ~= NO_ENTITY then return true end
        end
        return false
    end

    -- Полное удаление серверного объекта: эмулируем RPC_DestroyObject (47).
    local function destroyObject(id)
        objectAttempts[id] = (objectAttempts[id] or 0) + 1
        emulating = true
        local bs = raknetNewBitStream()
        local ok = pcall(function()
            raknetBitStreamWriteInt16(bs, id)
            raknetEmulRpcReceiveBitStream(47, bs)
        end)
        raknetDeleteBitStream(bs)
        emulating = false
        if ok and objectAttempts[id] == 1 then stats.removed = stats.removed + 1 end
        return ok
    end

    -- Пассажиры скрытого авто прячутся вместе с ним, чтобы не висеть в воздухе.
    local function collectOccupants(car, set)
        local driver = getDriverOfCar(car)
        if driver and driver ~= -1 and driver ~= PLAYER_PED and doesCharExist(driver) then set[driver] = true end
        local ok, seats = pcall(getMaximumNumberOfPassengers, car)
        if ok and type(seats) == 'number' then
            for seat = 0, seats - 1 do
                if not isCarPassengerSeatFree(car, seat) then
                    local okPed, ped = pcall(getCharInCarPassengerSeat, car, seat)
                    if okPed and ped and ped ~= -1 and ped ~= PLAYER_PED and doesCharExist(ped) then set[ped] = true end
                end
            end
        end
    end

    -- ---- 3D-тексты (метки) ---------------------------------------------------
    -- Скрытие: запоминаем данные метки и удаляем её из пула SA-MP; возврат: создаём заново
    -- с тем же ID. Если сервер сам создал/удалил метку с этим ID — забываем сохранённую копию.
    local function readLabel(id)
        local ok, text, color, x, y, z, distance, ignoreWalls, playerId, vehicleId = pcall(sampGet3dTextInfoById, id)
        if not ok or text == nil then return nil end
        return { text = text, color = color, x = x, y = y, z = z, distance = distance,
                 ignoreWalls = ignoreWalls, playerId = playerId, vehicleId = vehicleId }
    end

    local function restoreLabel(id)
        local label = labelsHidden[id]
        labelsHidden[id] = nil
        if not label then return end
        if sampIs3dTextDefined(id) then return end
        pcall(sampCreate3dTextEx, id, label.text, label.color, label.x, label.y, label.z,
            label.distance, label.ignoreWalls, label.playerId, label.vehicleId)
    end

    local function restoreAllLabels()
        for id in pairs(labelsHidden) do pcall(restoreLabel, id) end
    end

    -- Координаты метки: у привязанной — координаты игрока/авто; nil — пропускаем (свой игрок/авто, не в стриме).
    local function labelWorldPos(label, myId, myCar)
        local pid, vid = label.playerId, label.vehicleId
        if pid and pid ~= NO_ENTITY and pid >= 0 then
            if pid == myId then return nil end
            local found, ped = sampGetCharHandleBySampPlayerId(pid)
            if not found then return nil end
            return getCharCoordinates(ped)
        end
        if vid and vid ~= NO_ENTITY and vid >= 0 then
            local found, car = sampGetCarHandleBySampVehicleId(vid)
            if not found or car == myCar then return nil end
            return getCarCoordinates(car)
        end
        return label.x, label.y, label.z
    end

    local function labelWanted(label, wantRadius, wantManual, px, py, pz, limit, myId, myCar)
        if wantManual then
            local pid, vid = label.playerId, label.vehicleId
            if pid and pid ~= NO_ENTITY and manual.player[pid] then return true end
            if vid and vid ~= NO_ENTITY and manual.car[vid] then return true end
        end
        if wantRadius then
            local x, y, z = labelWorldPos(label, myId, myCar)
            if x and getDistanceBetweenCoords3d(px, py, pz, x, y, z) <= limit then return true end
        end
        return false
    end

    local function updateLabels()
        local now = os.clock()
        if now - lastLabelScan < LABEL_INTERVAL then return end
        lastLabelScan = now

        local labelsOn = ui.delStreamLabels[0]
        local wantRadius = labelsOn and ui.delStream[0]
        local wantManual = labelsOn and (next(manual.player) ~= nil or next(manual.car) ~= nil)
        if not (wantRadius or wantManual) then
            if next(labelsHidden) then restoreAllLabels() end
            return
        end

        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local limit = radius()
        local _, myId = sampGetPlayerIdByCharHandle(PLAYER_PED)
        local myCar = currentCar()

        for id = 0, MAX_LABEL_ID do
            if labelsHidden[id] == nil and sampIs3dTextDefined(id) then
                local label = readLabel(id)
                if label and labelWanted(label, wantRadius, wantManual, px, py, pz, limit, myId, myCar) then
                    labelsHidden[id] = label
                    sampDestroy3dText(id)
                end
            end
        end

        -- Возврат меток, которые больше не попадают под условия (метки непрогруженных авто/игроков не трогаем).
        for id, label in pairs(labelsHidden) do
            local x = labelWorldPos(label, myId, myCar)
            if x and not labelWanted(label, wantRadius, wantManual, px, py, pz, limit, myId, myCar) then
                restoreLabel(id)
            end
        end
    end

    function M.onCreateLabel(id)
        labelsHidden[id] = nil
    end

    function M.onRemoveLabel(id)
        labelsHidden[id] = nil
    end

    -- ---- сканирование мира ---------------------------------------------------
    local function hasWork()
        if ui.delStream[0] or ui.delStreamLavki[0] or anyEsp() or next(labelsHidden) then return true end
        for _, set in pairs(manual) do if next(set) then return true end end
        for _, set in pairs(applied) do if next(set) then return true end end
        return false
    end

    local function updateWorld()
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local limit = radius()
        local master = ui.delStream[0]
        local myCar = currentCar()
        clearTable(wantPlayers)
        clearTable(wantCars)
        clearTable(espPlayers)
        clearTable(espCars)
        clearTable(espNpcs)

        for _, car in ipairs(getAllVehicles()) do
            if car ~= myCar then
                local found, id = sampGetVehicleIdByCarHandle(car)
                if found then
                    local x, y, z = getCarCoordinates(car)
                    local dist = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
                    local should = manual.car[id] or (master and ui.delStreamVehicles[0] and dist <= limit)
                    if should then
                        wantCars[car] = true
                        collectOccupants(car, wantPlayers)
                    end
                    if ui.delStreamEspVehicles[0] and dist <= limit then
                        espCars[#espCars + 1] = { x = x, y = y, z = z, id = id, model = getCarModel(car), hidden = should and true or false }
                    end
                end
            end
        end

        local hardLeft = HARD_PER_TICK
        for _, ped in ipairs(getAllChars()) do
            if ped ~= PLAYER_PED then
                local x, y, z = getCharCoordinates(ped)
                local dist = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
                local carried = wantPlayers[ped]
                local inRange = master and dist <= limit
                local found, id = sampGetPlayerIdByCharHandle(ped)
                if found then
                    -- Игрок: «скин» (скрытие флагом) и/или «РПС» (полное удаление через RPC).
                    local softWanted = carried or manual.player[id] or (inRange and ui.delStreamPlayers[0])
                    local hardWanted = ui.delStreamHard[0] and (manual.player[id] or inRange)
                    local removed = false
                    -- RPC только для игроков пешком: убирать пассажиров/водителей рискованно.
                    if hardWanted and hardLeft > 0 and not carried and not isCharInAnyCar(ped) then
                        removed = hardRemovePlayer(id)
                        if removed then hardLeft = hardLeft - 1 end
                    end
                    if not removed and (softWanted or hardWanted) then wantPlayers[ped] = true end
                    if ui.delStreamEspPlayers[0] and not removed and dist <= limit then
                        espPlayers[#espPlayers + 1] = { x = x, y = y, z = z, id = id, hidden = (softWanted or hardWanted) and true or false }
                    end
                else
                    -- Пед без игрока SAMP: клиентский NPC/бот. Только скрываем визуально.
                    local should = carried or (inRange and ui.delStreamNpc[0])
                    if should then wantPlayers[ped] = true end
                    if ui.delStreamEspNpc[0] and dist <= limit then
                        espNpcs[#espNpcs + 1] = { x = x, y = y, z = z, model = getCharModel(ped), hidden = should and true or false }
                    end
                end
            end
        end

        applySet('player', wantPlayers)
        applySet('car', wantCars)
    end

    local function updateObjects()
        local now = os.clock()
        if now - lastObjectScan < OBJECT_INTERVAL then return end
        lastObjectScan = now

        local massMode = ui.delStream[0] and ui.delStreamObjects[0]
        local espWanted = ui.delStreamEspObjects[0]
        local lavkiOn = ui.delStreamLavki[0]
        if not (massMode or espWanted or lavkiOn or next(manual.obj) or next(manual.model)) then
            clearTable(espObjects)
            if next(applied.obj) then applySet('obj', {}) end
            return
        end

        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local limit = radius()
        local deleteMode = ui.delStreamObjDelete[0]
        local rpcLeft = OBJECT_RPC_PER_TICK
        local lavki = lavkiOn and lavkiModels() or nil
        clearTable(wantObjects)
        clearTable(espObjects)
        local want, list = wantObjects, espObjects
        for _, obj in ipairs(getAllObjects()) do
            -- Серверные объекты имеют ID; клиентские (рынок, декор лаунчера) — только модель.
            local id = objectSampId(obj)
            -- Объекты, прикреплённые к педам (аксессуары), не трогаем.
            local okAttached, attached = pcall(isObjectAttached, obj)
            if not (okAttached and attached) then
                local x, y, z = getObjectCoordinates(obj)
                local dist = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
                local model = getObjectModel(obj)
                local byLavki = (lavki and lavki[model]) and true or false
                -- Клиентские объекты вплотную к игроку — скорее всего аксессуары, пропускаем (лавки — нет).
                if id or dist > 1.5 or byLavki then
                    local inRadius = dist <= limit
                    -- Выбранные вручную (по ID / по модели) обрабатываем всегда.
                    local byId = (id and manual.obj[id]) or manual.model[model]
                    -- Массовый режим: весь стрим или радиус, с фильтрами.
                    local byMass = false
                    if massMode and (ui.delStreamObjAll[0] or inRadius) then
                        local category
                        if id then category = ui.delStreamObjServer[0] else category = ui.delStreamClientObjects[0] end
                        if category
                            and (not ui.delStreamObjCustomOnly[0] or isCustomModel(model))
                            and not (ui.delStreamObjKeepSupport[0] and isSupportUnderPlayer(x, y, z, px, py, pz)) then
                            byMass = true
                        end
                    end
                    local should = byId or byMass or byLavki
                    local gone = false
                    if should then
                        -- Серверный объект в режиме «удалять» убираем через RPC; клиентский (без ID)
                        -- или тот, что не удалился, просто прячем.
                        if (deleteMode or byLavki) and id and (objectAttempts[id] or 0) < MAX_OBJECT_ATTEMPTS and rpcLeft > 0 then
                            gone = destroyObject(id)
                            if gone then rpcLeft = rpcLeft - 1 end
                        end
                        if not gone then want[obj] = true end
                    end
                    if espWanted and inRadius and not gone then
                        list[#list + 1] = { x = x, y = y, z = z, id = id, model = model, dist = dist, hidden = should and true or false }
                    end
                end
            end
        end
        applySet('obj', want)

        table.sort(list, function(a, b) return a.dist < b.dist end)
        while #list > ESP_OBJECTS do list[#list] = nil end
    end

    -- ---- ESP-метки с ID ------------------------------------------------------
    local function drawEntries(list, color, formatter)
        for i = 1, #list do
            local e = list[i]
            if isPointOnScreen(e.x, e.y, e.z, 0.0) then
                local sx, sy = convert3DCoordsToScreen(e.x, e.y, e.z)
                local text = formatter(e)
                if e.hidden then text = text .. ' [hidden]' end
                renderFontDrawText(font, text, sx, sy, e.hidden and COLOR_HIDDEN or color)
            end
        end
    end

    local function fmtPlayer(e) return string.format('Player %d', e.id) end
    local function fmtCar(e) return string.format('Car %d (m%d)', e.id, e.model) end
    local function fmtObject(e)
        if e.id then return string.format('Obj %d (m%d) %.0fm', e.id, e.model, e.dist) end
        return string.format('Obj (m%d) %.0fm', e.model, e.dist)
    end
    local function fmtNpc(e) return string.format('NPC (m%d)', e.model) end

    local function drawEsp()
        drawEntries(espPlayers, COLOR_PLAYER, fmtPlayer)
        drawEntries(espCars, COLOR_CAR, fmtCar)
        drawEntries(espObjects, COLOR_OBJECT, fmtObject)
        drawEntries(espNpcs, COLOR_NPC, fmtNpc)
    end

    -- ---- управление ----------------------------------------------------------
    function M.restoreAll()
        for _, set in pairs(manual) do
            for key in pairs(set) do set[key] = nil end
        end
        ui.delStream[0] = false
        cfg.main.delStream = false
        ui.delStreamLavki[0] = false
        cfg.main.delStreamLavki = false
        for kind, set in pairs(applied) do
            for handle in pairs(set) do pcall(showEntity, kind, handle) end
        end
        restoreAllLabels()
        for id in pairs(objectAttempts) do objectAttempts[id] = nil end
    end

    function M.toggle()
        ui.delStream[0] = not ui.delStream[0]
        cfg.main.delStream = ui.delStream[0]
        save()
        addOneOffSound(0, 0, 0, 1149)
        printStringNow('DelStream ' .. (ui.delStream[0] and '~g~ON' or '~r~OFF'), 1000)
        chat(ui.delStream[0] and 'Включен.' or 'Выключен. Скрытое в радиусе возвращено.')
        if not ui.delStream[0] and ui.delStreamObjDelete[0] and stats.removed > 0 then
            chat('Удалённые объекты вернутся после перестрима (отойди и вернись или перезайди в зону).')
        end
    end

    local function toggleManual(kind, id)
        if manual[kind][id] then
            manual[kind][id] = nil
            return false
        end
        manual[kind][id] = true
        return true
    end

    function M.toggleCommand()
        M.toggle()
    end

    function M.restoreCommand()
        M.restoreAll()
        chat('Всё возвращено, список ID очищен. Убранные через РПС игроки и удалённые объекты вернутся после перестрима.')
    end

    function M.idCommand(param)
        local word, idText = tostring(param or ''):match('^%s*(%S+)%s+(%d+)%s*$')
        local kind = word and ALIAS[word:lower()]
        local id = tonumber(idText)
        if not kind or not id then
            chat('Использование: /delid [p|c|o|m] [ID] — скрыть или вернуть: p игрок, c транспорт, o объект, m все объекты модели.')
            chat('Сейчас скрыто по ID — ' .. summary() .. '. Вернуть всё: /delback')
            return
        end
        local hidden = toggleManual(kind, id)
        local deleting = ui.delStreamObjDelete[0] and (kind == 'obj' or kind == 'model')
        chat(string.format('%s %d: %s.', TYPE_LABELS[kind], id,
            hidden and (deleting and 'будет удалён' or 'скрыт') or 'возвращён (удалённый появится после перестрима)'))
    end

    -- Массовый режим «удалять»: подходит ли новый объект под условия (радиус / весь стрим, фильтры).
    local function massBlocksCreate(model, pos)
        if not (ui.delStream[0] and ui.delStreamObjects[0] and ui.delStreamObjServer[0]) then return false end
        if ui.delStreamObjCustomOnly[0] and not isCustomModel(model) then return false end
        if type(pos) ~= 'table' or not doesCharExist(PLAYER_PED) then return false end
        -- Не все варианты пакета создания содержат числовую позицию объекта.
        -- При некорректных координатах не блокируем создание и не вызываем distance/support.
        local ox, oy, oz = tonumber(pos.x), tonumber(pos.y), tonumber(pos.z)
        if not ox or not oy or not oz then return false end
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        if not ui.delStreamObjAll[0] and getDistanceBetweenCoords3d(px, py, pz, ox, oy, oz) > radius() then return false end
        if ui.delStreamObjKeepSupport[0] and isSupportUnderPlayer(ox, oy, oz, px, py, pz) then return false end
        return true
    end

    -- Не даём серверу создать объект, который мы убираем: лавки (всегда) и выбранное в режиме «удалять».
    function M.onCreateObject(id, data)
        if emulating then return nil end
        objectAttempts[id] = nil
        if type(data) ~= 'table' or not data.modelId then return nil end
        if createDataAttached(data) then return nil end
        local model = data.modelId
        local blocked = ui.delStreamLavki[0] and lavkiModels()[model]
        if not blocked and ui.delStreamObjDelete[0] then
            blocked = manual.obj[id] or manual.model[model] or massBlocksCreate(model, data.position)
        end
        if not blocked then return nil end
        stats.removed = stats.removed + 1
        return false
    end

    function M.onDestroyObject(id)
        if emulating then return end
        objectAttempts[id] = nil
    end

    -- РПС-режим: не даём серверу заново «создать» игрока, которого мы убрали.
    function M.onPlayerStreamIn(playerId, position)
        if not ui.delStreamHard[0] then return nil end
        if manual.player[playerId] then return false end
        if ui.delStream[0] and position then
            local px, py, pz = getCharCoordinates(PLAYER_PED)
            if getDistanceBetweenCoords3d(px, py, pz, position.x, position.y, position.z) <= radius() then
                return false
            end
        end
        return nil
    end

    function M.tick()
        local pressed = keybindJustPressed('delStream')
        if pressed and controlAvailable() then M.toggle() end
        if not hasWork() then return end
        local ok, err = pcall(function()
            updateWorld()
            updateObjects()
            updateLabels()
            drawEsp()
        end)
        if not ok then
            print('[UberTools] DelStream: ' .. tostring(err))
            pcall(M.restoreAll)
            applied = { player = {}, car = {}, obj = {} }
            labelsHidden = {}
            espPlayers, espCars, espObjects, espNpcs = {}, {}, {}, {}
            ui.delStreamLabels[0] = false
            ui.delStreamEspPlayers[0], ui.delStreamEspVehicles[0] = false, false
            ui.delStreamEspObjects[0], ui.delStreamEspNpc[0] = false, false
            chat('Ошибка, функция остановлена, всё возвращено. Подробности в консоли MoonLoader.')
        end
    end

    -- Возвращаем всё при выгрузке скрипта, чтобы после перезагрузки ничего не осталось скрытым.
    function M.shutdown()
        for kind, set in pairs(applied) do
            for handle in pairs(set) do pcall(showEntity, kind, handle) end
        end
        restoreAllLabels()
        if font then pcall(renderReleaseFont, font); font = nil end
    end

    function M.page()
        imgui.Checkbox('Включить скрытие в радиусе', ui.delStream)
        keyButton('Клавиша включения', 'delStream')
        imgui.SliderInt('Радиус, м', ui.delStreamRadius, 1, 200)
        imgui.Separator()

        imgui.Text('ЛАВКИ')
        imgui.Checkbox('Удалять лавки (весь стрим)', ui.delStreamLavki)
        if ui.delStreamLavki[0] then
            imgui.Indent()
            for i, group in ipairs(LAVKI) do
                if imgui.Checkbox(group.name, groupsOn[i]) then
                    lavkiDirty = true
                    cfg.main.delStreamLavkiGroups = serializeGroups()
                end
            end
            if imgui.InputText('Свои ID моделей', lavkiExtraBuffer, ffi.sizeof(lavkiExtraBuffer)) then
                lavkiExtraText = ffi.string(lavkiExtraBuffer)
                cfg.main.delStreamLavkiExtra = lavkiExtraText
                lavkiDirty = true
            end
            imgui.TextWrapped('Работает сам по себе: не зависит от радиуса, режима объектов и главного переключателя. Лавки удаляются из игры и не создаются заново; после выключения вернутся после перестрима. Нужную модель можно узнать через «Показывать ID над объектами».')
            imgui.TextDisabled('Удалено объектов за сессию: ' .. stats.removed)
            imgui.Unindent()
        end
        imgui.Separator()

        imgui.Text('ЧТО СКРЫВАТЬ')
        imgui.Checkbox('Объекты', ui.delStreamObjects)
        if ui.delStreamObjects[0] then
            imgui.Indent()
            local modeText = ui.delStreamObjDelete[0] and 'Режим: удалять (RPC, до перестрима)' or 'Режим: скрывать (обратимо)'
            if imgui.Button(modeText, imgui.ImVec2(-1, 28)) then ui.delStreamObjDelete[0] = not ui.delStreamObjDelete[0] end
            imgui.Checkbox('Весь стрим (без радиуса)', ui.delStreamObjAll)
            imgui.Checkbox('Серверные (с ID)', ui.delStreamObjServer)
            imgui.Checkbox('Клиентские / лаунчер (без ID)', ui.delStreamClientObjects)
            imgui.Checkbox('Только кастомные модели лаунчера', ui.delStreamObjCustomOnly)
            imgui.Checkbox('Не трогать опору под ногами', ui.delStreamObjKeepSupport)
            imgui.TextWrapped('Удаление работает только для серверных объектов: они убираются из игры и не создаются заново. Клиентские (без ID) можно лишь скрыть. Удалённое вернётся после перестрима. Кастомные модели: ID меньше 320 или больше 19999. Крупные полы и мосты, центр которых далеко от вас, защита опоры не видит.')
            imgui.TextDisabled('Удалено объектов за сессию: ' .. stats.removed)
            imgui.Unindent()
        end
        imgui.Checkbox('Авто', ui.delStreamVehicles)
        imgui.Checkbox('NPC / боты', ui.delStreamNpc)
        imgui.Checkbox('Скины игроков', ui.delStreamPlayers)
        imgui.Checkbox('Метки (3D-тексты)', ui.delStreamLabels)
        imgui.Checkbox('РПС игроков (убрать полностью)', ui.delStreamHard)
        imgui.TextDisabled('РПС необратим до перестрима, убирает и ник над головой. Только игроки пешком.')
        imgui.Separator()

        imgui.Text('ПОКАЗЫВАТЬ ID НАД')
        imgui.Checkbox('Игроками', ui.delStreamEspPlayers)
        imgui.Checkbox('Авто', ui.delStreamEspVehicles)
        imgui.Checkbox('Объектами', ui.delStreamEspObjects)
        imgui.Checkbox('NPC', ui.delStreamEspNpc)
        imgui.Separator()

        imgui.Text('СКРЫТЬ / ВЕРНУТЬ ПО ID')
        if imgui.Button('Тип: ' .. TYPE_NAMES[ui.delStreamType[0] + 1], imgui.ImVec2(-1, 28)) then
            ui.delStreamType[0] = (ui.delStreamType[0] + 1) % #TYPES
        end
        imgui.InputInt('ID', ui.delStreamTargetId)
        if ui.delStreamTargetId[0] < 0 then ui.delStreamTargetId[0] = 0 end
        if imgui.Button('Скрыть / вернуть по ID', imgui.ImVec2(-1, 30)) then
            toggleManual(TYPES[ui.delStreamType[0] + 1], ui.delStreamTargetId[0])
        end
        imgui.InputText('Список ID', bulkBuffer, ffi.sizeof(bulkBuffer))
        imgui.TextDisabled('Через пробел или запятую, диапазон через дефис: 10 15 20-30')
        if imgui.Button('Добавить список', imgui.ImVec2(-1, 28)) then
            local kind = TYPES[ui.delStreamType[0] + 1]
            for _, id in ipairs(parseIdList(ffi.string(bulkBuffer))) do manual[kind][id] = true end
        end
        if imgui.Button('Вернуть список', imgui.ImVec2(-1, 28)) then
            local kind = TYPES[ui.delStreamType[0] + 1]
            for _, id in ipairs(parseIdList(ffi.string(bulkBuffer))) do manual[kind][id] = nil end
        end
        imgui.TextDisabled('Скрыто по ID — ' .. summary())
        for i, kind in ipairs(TYPES) do
            if next(manual[kind]) then
                imgui.TextWrapped(TYPE_NAMES[i] .. ': ' .. listText(manual[kind]))
            end
        end
        if imgui.Button('Вернуть всё и выключить', imgui.ImVec2(-1, 30)) then M.restoreAll() end
    end

    return M
end)()

-- [UI / MAIN MENU / LIVE ACTIVATION]
-- Галочка в главном меню:
--  * клавиша не назначена («только через меню») — переключает функцию напрямую;
--  * клавиша назначена, но функция не разрешена в настройках — переключать нельзя;
--  * клавиша назначена и функция разрешена — переключает её состояние.
function isMainFunctionAllowed(id)
    -- {разрешающая галочка настроек, имя бинда}
    local locks = {
        air = {ui.air, 'air'}, wall = {ui.wallhack, 'wallhack'},
        clickwarp = {ui.clickWarp, 'clickWarp'}, collision = {ui.noCollisionCar, 'noCollisionCar'},
        protection = {ui.god, 'god'}, engine = {ui.engineOff, 'engineOff'},
        flattires = {ui.flatTires, 'flatTires'}, flip = {ui.activeFlip, 'activeFlip'},
        jump = {ui.jump, 'jump'}, ramp = {ui.ramp, 'ramp'},
        quickexit = {ui.quickExit, 'quickExit'}, cutbrake = {ui.cutBrake, 'cutBrake'},
        camera = {ui.cameraLock, 'cameraLock'}, carinfo = {ui.carInfo, 'carInfo'},
        reload = {ui.reloadWeapon, 'reload'}, scoreboard = {ui.scoreboardEnabled, 'scoreboard'},
        clearstand = {ui.clearStand, 'clearStand'}, clearvehicle = {ui.clearVehicle, 'clearVehicle'}
    }
    local lock = locks[id]
    if not lock or lock[1][0] then return true end
    -- У Scoreboard способ управления выбирается отдельным списком режимов.
    if id == 'scoreboard' then return ui.scoreboardMode[0] ~= 1 end
    local bind = keys[lock[2]]
    return not bind or #bind == 0
end

function getMainFunctionActive(id)
    if not isMainFunctionAllowed(id) then return false end
    if id == 'air' then return airBrake.active
    elseif id == 'wall' then return wallhackEnabled
    elseif id == 'clickwarp' then return clickWarp.isActive()
    elseif id == 'collision' then
        -- Пешком коллизию отключать не у чего, поэтому показываем саму настройку.
        if not currentCar() then
            return ui.mainNoCollisionActive or (ui.noCollisionCar[0] and (not keys.noCollisionCar or #keys.noCollisionCar == 0))
        end
        return ui.noCollisionActiveNow
    elseif id == 'protection' then return godActive
    elseif id == 'engine' then return engineOffActive
    elseif id == 'flattires' then return flatTiresActive
    elseif id == 'softflip' then return ui.carFlip[0]
    elseif id == 'carinfo' then return addons.carInfo.isShown()
    elseif id == 'noprops' then return ui.noProps[0]
    elseif id == 'fisheye' then return fishEyeEnabled
    elseif id == 'autobreak' then return addons.autoBreak.isEnabled()
    elseif id == 'camera' then return cameraLockMode ~= 0
    elseif id == 'autopilot' then return heliAutopilot.isActive()
    elseif id == 'copchase' then return cc.isChase()
    elseif id == 'delstream' then return ui.delStream[0]
    elseif id == 'scoreboard' then return scoreboard.isOpen()
    elseif id == 'minigameclicker' then return ui.clicker[0]
    elseif id == 'shooting' then return shooting.aim[0]
    elseif id == 'rapidfire' then return ui.rapidFire[0]
    elseif id == 'reload' then return ui.reloadWeapon[0] and not ui.reloadPaused
    end
    -- Разовые действия (флип, прыжок и т. п.) отмеченными не остаются.
    return false
end

local function mainFunctionDenied()
    sampAddChatMessage(cp('[UberTools] Сначала разрешите функцию в её настройках.'), 0xFF8BE9FD)
end

function setMainFunctionActive(id, active)
    active = not not active
    -- Clear Anim: пешком и в транспорте у него разные настройки и клавиши.
    if id == 'clearanim' then
        local part = isCharInAnyCar(PLAYER_PED) and 'clearvehicle' or 'clearstand'
        if not isMainFunctionAllowed(part) then return mainFunctionDenied() end
        clearCharTasksImmediately(PLAYER_PED)
        setPlayerControl(PLAYER_HANDLE, true)
        freezeCharPosition(PLAYER_PED, false)
        restoreCameraJumpcut()
        clearFreezeToggle = false
        return
    end
    if not isMainFunctionAllowed(id) then return mainFunctionDenied() end
    local car = currentCar()
    if id == 'air' then
        if active or not keys.air or #keys.air == 0 then ui.air[0] = active end
        airBrake.setActive(active)
    elseif id == 'wall' then
        if active or not keys.wallhack or #keys.wallhack == 0 then ui.wallhack[0] = active end
        ui.mainWallHackActive = active
        wallhackEnabled = active
        skeletalWH.setNames(active and skeletalWH.getMode() ~= 'bones')
    elseif id == 'clickwarp' then
        if active or not keys.clickWarp or #keys.clickWarp == 0 then ui.clickWarp[0] = active end
        clickWarp.setActive(active)
    elseif id == 'collision' then
        if active or not keys.noCollisionCar or #keys.noCollisionCar == 0 then ui.noCollisionCar[0] = active end
        ui.mainNoCollisionActive = active
        if not active then noCollisionToggleActive = false end
        if not active and noCollisionTarget then
            if doesVehicleExist(noCollisionTarget) then setCarCollision(noCollisionTarget, true) end
            noCollisionTarget = nil
        end
    elseif id == 'protection' then
        if active or not keys.god or #keys.god == 0 then ui.god[0] = active end
        godActive = active
        if inVehicle() then applyVehicleGodMode(car) end
    elseif id == 'engine' then
        if active or not keys.engineOff or #keys.engineOff == 0 then ui.engineOff[0] = active end
        engineOffActive = active
    elseif id == 'flattires' then
        if active or not keys.flatTires or #keys.flatTires == 0 then ui.flatTires[0] = active end
        flatTiresActive = active
    elseif id == 'flip' then
        if active and car and not isCharOnAnyBike(PLAYER_PED) and not isCharInAnyPlane(PLAYER_PED) and not isCharInAnyHeli(PLAYER_PED) then
            local x, y, z = getOffsetFromCarInWorldCoords(car, 0.0, 0.0, 0.0)
            setCarCoordinates(car, x, y, z)
            if type(setCarRoll) == 'function' then pcall(setCarRoll, car, 0.0) end
        end
    elseif id == 'softflip' then
        ui.carFlip[0] = active
    elseif id == 'jump' then
        if active and car then
            local _, _, vz = getCarSpeedVector(car)
            if vz < 7.0 then applyForceToCar(car, 0.0, 0.0, 0.1 + ui.jumpHeight[0], 0.0, 0.0, 0.0) end
        end
    elseif id == 'ramp' then
        if active and car then placeRamp(car) end
    elseif id == 'quickexit' then
        if active and car and not isSampfuncsConsoleActive() then
            local x, y, z = getOffsetFromCarInWorldCoords(car, 1.8, 0.0, 0.0)
            if type(warpCharFromCarToCoord) == 'function' then pcall(warpCharFromCarToCoord, PLAYER_PED, x, y, z) end
            if isCharInAnyCar(PLAYER_PED) and type(taskLeaveAnyCar) == 'function' then pcall(taskLeaveAnyCar, PLAYER_PED) end
        end
    elseif id == 'cutbrake' then
        if active and car then cutBrakeActive = false; pcall(setCarForwardSpeed, car, 0.0) end
    elseif id == 'carinfo' then
        if active then ui.carInfo[0] = true end
        addons.carInfo.setShown(active)
    elseif id == 'noprops' then
        ui.noProps[0] = active
    elseif id == 'fisheye' then
        setFishEyeEnabled(active)
    elseif id == 'autobreak' then
        addons.autoBreak.setEnabled(active)
    elseif id == 'camera' then
        if active and not car then
            sampAddChatMessage(cp('[UberTools] Камера Lock работает только в транспорте.'), 0xFF8BE9FD)
        elseif active then
            ui.cameraLock[0] = true
            cameraLockVehicle, cameraLockMode = car, 2
            attachCameraToVehicle(car, 0.0, -27.0, 8.0)
        else
            if cameraLockMode ~= 0 then restoreCamera() end
            cameraLockMode, cameraLockVehicle = 0, nil
        end
    elseif id == 'autopilot' then
        if active then heliAutopilot.start() else heliAutopilot.stop() end
    elseif id == 'onehit' then
        applyOneHitObjectPatch()
    elseif id == 'copchase' then
        if cc.isChase() ~= active then cc.toggleChase() end
    elseif id == 'delstream' then
        if ui.delStream[0] ~= active then addons.delStream.toggle() end
    elseif id == 'scoreboard' then
        if active then ui.scoreboardEnabled[0] = true end
        if not active then
            scoreboard.close()
        elseif not scoreboard.toggle(true) then
            sampAddChatMessage(cp('[UberTools] Новый таб отключён командой /sbtab.'), 0xFF8BE9FD)
        end
    elseif id == 'ikick' then
        addons.intentionalKick.trigger()
    elseif id == 'crashme' then
        addons.crashMe.crash()
    elseif id == 'minigameclicker' then
        ui.clicker[0] = active
        if not active then clickerActive = false end
    elseif id == 'shooting' then
        shooting.aim[0] = active
        shootingSave()
    elseif id == 'rapidfire' then
        ui.rapidFire[0] = active
    elseif id == 'reload' then
        -- С клавишей разрешение остаётся в настройках, галочка только ставит паузу.
        if active or not keys.reload or #keys.reload == 0 then ui.reloadWeapon[0] = active end
        ui.reloadPaused = not active
    end
    syncConfig()
    save()
end

-- [UI / MAIN MENU] Навигация, сохранение, тема и страницы всех функций.
local function pageButton(label, page)
    if imgui.Button(label .. '  >', imgui.ImVec2(-1, 34)) then menuPage = page end
end
local function saveAndNotify()
    syncConfig()
    cc.save()
    sampAddChatMessage(cp('[UberTools] Настройки сохранены.'), 0xFF8BE9FD)
end
-- [UI / SHARED] Общий футер страниц: сохранение и возврат.
local function pageFooter()
    imgui.Spacing()
    if imgui.Button('Сохранить настройки', imgui.ImVec2(-1, 34)) then saveAndNotify() end
    if imgui.Button('Назад к функциям', imgui.ImVec2(-1, 32)) then menuPage = 'home' end
end

-- Dark matte theme. Colors are applied once and do not depend on optional widgets.
-- [UI / THEME] Общая тема главного окна и дочерних окон.
local function applyDarkTheme()
    local style = imgui.GetStyle()
    style.WindowRounding = 9.0
    style.ChildRounding = 7.0
    style.FrameRounding = 6.0
    style.PopupRounding = 7.0
    style.ScrollbarRounding = 8.0
    style.GrabRounding = 6.0
    style.WindowPadding = imgui.ImVec2(15, 14)
    style.FramePadding = imgui.ImVec2(10, 7)
    style.ItemSpacing = imgui.ImVec2(9, 8)
    style.ItemInnerSpacing = imgui.ImVec2(7, 6)
    style.WindowBorderSize = 1.0
    style.FrameBorderSize = 0.0
    local c = imgui.Col
    local colors = style.Colors
    colors[c.Text] = imgui.ImVec4(0.91, 0.92, 0.94, 1.00)
    colors[c.TextDisabled] = imgui.ImVec4(0.48, 0.50, 0.54, 1.00)
    colors[c.WindowBg] = imgui.ImVec4(0.075, 0.080, 0.090, 0.98)
    colors[c.ChildBg] = imgui.ImVec4(0.095, 0.102, 0.115, 1.00)
    colors[c.PopupBg] = imgui.ImVec4(0.085, 0.090, 0.102, 0.98)
    colors[c.Border] = imgui.ImVec4(0.19, 0.20, 0.22, 0.85)
    colors[c.FrameBg] = imgui.ImVec4(0.14, 0.15, 0.17, 1.00)
    colors[c.FrameBgHovered] = imgui.ImVec4(0.21, 0.23, 0.26, 1.00)
    colors[c.FrameBgActive] = imgui.ImVec4(0.25, 0.27, 0.30, 1.00)
    colors[c.TitleBg] = imgui.ImVec4(0.055, 0.060, 0.068, 1.00)
    colors[c.TitleBgActive] = imgui.ImVec4(0.085, 0.092, 0.105, 1.00)
    colors[c.TitleBgCollapsed] = imgui.ImVec4(0.055, 0.060, 0.068, 1.00)
    colors[c.MenuBarBg] = imgui.ImVec4(0.10, 0.105, 0.12, 1.00)
    colors[c.ScrollbarBg] = imgui.ImVec4(0.055, 0.060, 0.068, 1.00)
    colors[c.ScrollbarGrab] = imgui.ImVec4(0.25, 0.27, 0.30, 1.00)
    colors[c.ScrollbarGrabHovered] = imgui.ImVec4(0.34, 0.37, 0.41, 1.00)
    colors[c.ScrollbarGrabActive] = imgui.ImVec4(0.42, 0.45, 0.50, 1.00)
    colors[c.CheckMark] = imgui.ImVec4(0.60, 0.76, 0.69, 1.00)
    colors[c.SliderGrab] = imgui.ImVec4(0.42, 0.61, 0.53, 1.00)
    colors[c.SliderGrabActive] = imgui.ImVec4(0.53, 0.73, 0.63, 1.00)
    colors[c.Button] = imgui.ImVec4(0.15, 0.17, 0.18, 1.00)
    colors[c.ButtonHovered] = imgui.ImVec4(0.22, 0.26, 0.24, 1.00)
    colors[c.ButtonActive] = imgui.ImVec4(0.27, 0.34, 0.30, 1.00)
    colors[c.Header] = imgui.ImVec4(0.16, 0.20, 0.18, 1.00)
    colors[c.HeaderHovered] = imgui.ImVec4(0.22, 0.29, 0.25, 1.00)
    colors[c.HeaderActive] = imgui.ImVec4(0.27, 0.36, 0.31, 1.00)
    colors[c.Separator] = imgui.ImVec4(0.22, 0.23, 0.25, 1.00)
    colors[c.SeparatorHovered] = imgui.ImVec4(0.38, 0.49, 0.43, 1.00)
    colors[c.SeparatorActive] = imgui.ImVec4(0.46, 0.61, 0.52, 1.00)
end
local themeApplied = false
-- [UI / MAIN MENU / CATEGORY FILTER] Разделы главного меню.
-- По умолчанию открывается Misc; отдельного раздела «Все» нет.
ui.mainFunctionCategory = 'Misc'
ui.mainFunctionCategoryMap = {
    -- Misc
    air = 'Misc', wall = 'Misc', clickwarp = 'Misc', fisheye = 'Misc',
    mousemacros = 'Misc', climate = 'Misc', delstream = 'Misc',
    scoreboard = 'Misc', ikick = 'Misc', crashme = 'Misc',
    -- InCar
    engine = 'InCar', flattires = 'InCar', protection = 'InCar',
    collision = 'InCar', speed = 'InCar', flip = 'InCar',
    softflip = 'InCar', jump = 'InCar', ramp = 'InCar',
    quickexit = 'InCar', cutbrake = 'InCar', camera = 'InCar',
    autopilot = 'InCar', trailer = 'InCar', antifine = 'InCar',
    noprops = 'InCar', onehit = 'InCar', copchase = 'InCar',
    carinfo = 'InCar', testdrive = 'InCar',
    -- OnFoot
    suicide = 'OnFoot', movement = 'OnFoot', autoclicker = 'OnFoot',
    clearanim = 'OnFoot', antilomka = 'OnFoot', playerwatch = 'OnFoot',
    minigameclicker = 'OnFoot', autobreak = 'OnFoot',
    -- Weapon
    shooting = 'Weapon', rapidfire = 'Weapon', reload = 'Weapon',
    damager = 'Weapon'
}
ui.mainFunctionCategories = {'Misc', 'InCar', 'OnFoot', 'Weapon'}
-- [UI / MAIN MENU / DRAW] Центральное меню и настройки каждой функции.
imgui.OnFrame(
    function() return ui.show[0] end,
    function()
        if not themeApplied then
            applyDarkTheme()
            themeApplied = true
        end
        imgui.SetNextWindowSize(imgui.ImVec2(500, 640), imgui.Cond.FirstUseEver)
        imgui.Begin('UberTools  |  v4.0', ui.show)
        imgui.TextColored(imgui.ImVec4(0.62, 0.78, 0.69, 1.0), 'UBER TOOLS')
        imgui.SameLine()
        imgui.TextDisabled('     by Claude AI / ChatGPT & kentuha')
        imgui.Separator()

        if menuPage == 'home' then
            -- Четыре плитки разделов с векторными иконками, без стороннего icon-font.
            local categoryTiles = {
                {name = 'Misc', icon = 'gear'},
                {name = 'InCar', icon = 'car'},
                {name = 'OnFoot', icon = 'person'},
                {name = 'Weapon', icon = 'crosshair'}
            }
            local categorySpacing = imgui.GetStyle().ItemSpacing.x
            local categoryWidth = (imgui.GetContentRegionAvail().x - categorySpacing * 3) / 4
            local drawList = imgui.GetWindowDrawList()
            local iconColor = 0xFFF2F5F3
            for index, category in ipairs(categoryTiles) do
                local isSelected = ui.mainFunctionCategory == category.name
                if isSelected then
                    imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.24, 0.38, 0.31, 1.00))
                    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.29, 0.45, 0.36, 1.00))
                    imgui.PushStyleColor(imgui.Col.ButtonActive, imgui.ImVec4(0.20, 0.33, 0.27, 1.00))
                end
                if imgui.Button('##category_' .. category.name, imgui.ImVec2(categoryWidth, 52)) then
                    ui.mainFunctionCategory = category.name
                end
                local tileMin = imgui.GetItemRectMin()
                local tileMax = imgui.GetItemRectMax()
                local cx = (tileMin.x + tileMax.x) * 0.5
                local iconY = tileMin.y + 14
                local labelSize = imgui.CalcTextSize(category.name)
                drawList:AddText(imgui.ImVec2(cx - labelSize.x * 0.5, tileMax.y - labelSize.y - 5), iconColor, category.name)

                if category.icon == 'gear' then
                    drawList:AddCircle(imgui.ImVec2(cx, iconY), 5.5, iconColor, 12, 1.6)
                    drawList:AddCircle(imgui.ImVec2(cx, iconY), 2.0, iconColor, 8, 1.3)
                    for a = 0, 7 do
                        local angle = a * math.pi / 4
                        drawList:AddLine(imgui.ImVec2(cx + math.cos(angle) * 7, iconY + math.sin(angle) * 7),
                            imgui.ImVec2(cx + math.cos(angle) * 10, iconY + math.sin(angle) * 10), iconColor, 1.8)
                    end
                elseif category.icon == 'car' then
                    drawList:AddRect(imgui.ImVec2(cx - 10, iconY - 3), imgui.ImVec2(cx + 10, iconY + 4), iconColor, 2, 0, 1.6)
                    drawList:AddLine(imgui.ImVec2(cx - 7, iconY - 3), imgui.ImVec2(cx - 4, iconY - 7), iconColor, 1.6)
                    drawList:AddLine(imgui.ImVec2(cx - 4, iconY - 7), imgui.ImVec2(cx + 5, iconY - 7), iconColor, 1.6)
                    drawList:AddLine(imgui.ImVec2(cx + 5, iconY - 7), imgui.ImVec2(cx + 8, iconY - 3), iconColor, 1.6)
                    drawList:AddCircleFilled(imgui.ImVec2(cx - 6, iconY + 5), 2.2, iconColor, 10)
                    drawList:AddCircleFilled(imgui.ImVec2(cx + 6, iconY + 5), 2.2, iconColor, 10)
                elseif category.icon == 'person' then
                    drawList:AddCircle(imgui.ImVec2(cx, iconY - 5), 3.2, iconColor, 12, 1.6)
                    drawList:AddLine(imgui.ImVec2(cx, iconY - 1), imgui.ImVec2(cx, iconY + 7), iconColor, 1.8)
                    drawList:AddLine(imgui.ImVec2(cx, iconY + 1), imgui.ImVec2(cx - 6, iconY + 5), iconColor, 1.8)
                    drawList:AddLine(imgui.ImVec2(cx, iconY + 1), imgui.ImVec2(cx + 6, iconY + 5), iconColor, 1.8)
                    drawList:AddLine(imgui.ImVec2(cx, iconY + 7), imgui.ImVec2(cx - 5, iconY + 12), iconColor, 1.8)
                    drawList:AddLine(imgui.ImVec2(cx, iconY + 7), imgui.ImVec2(cx + 5, iconY + 12), iconColor, 1.8)
                else
                    drawList:AddCircle(imgui.ImVec2(cx, iconY), 6, iconColor, 16, 1.5)
                    drawList:AddCircle(imgui.ImVec2(cx, iconY), 2, iconColor, 10, 1.3)
                    drawList:AddLine(imgui.ImVec2(cx - 11, iconY), imgui.ImVec2(cx - 4, iconY), iconColor, 1.5)
                    drawList:AddLine(imgui.ImVec2(cx + 4, iconY), imgui.ImVec2(cx + 11, iconY), iconColor, 1.5)
                    drawList:AddLine(imgui.ImVec2(cx, iconY - 11), imgui.ImVec2(cx, iconY - 4), iconColor, 1.5)
                    drawList:AddLine(imgui.ImVec2(cx, iconY + 4), imgui.ImVec2(cx, iconY + 11), iconColor, 1.5)
                end
                if isSelected then imgui.PopStyleColor(3) end
                if index < #categoryTiles then imgui.SameLine() end
            end

            -- Поиск выровнен по ширине кнопок функций (после колонки чекбоксов).
            -- Когда запрос не пустой, поиск выполняется сразу по всем разделам.
            local searchLabel = 'Поиск функции'
            -- Поле поиска занимает всю внутреннюю ширину главного окна,
            -- не резервируя место под чекбоксы строк функций.
            local searchStyle = imgui.GetStyle()
            local searchStartX = searchStyle.WindowPadding.x
            local searchWidth = imgui.GetWindowWidth() - searchStyle.WindowPadding.x * 2
            local searchLabelWidth = imgui.CalcTextSize(searchLabel).x
            imgui.SetCursorPosX(searchStartX + math.max(0, (searchWidth - searchLabelWidth) * 0.5))
            imgui.TextDisabled(searchLabel)
            imgui.SetCursorPosX(searchStartX)
            imgui.SetNextItemWidth(-1)
            imgui.InputText('##functionSearch', functionSearchBuffer, ffi.sizeof(functionSearchBuffer))
            local functionQuery = searchLower(ffi.string(functionSearchBuffer))
            -- Порядок элементов соответствует спискам категорий пользователя.
            local functionEntries = {
                -- Misc
                {'AirBrake', 'air', ui.air},
                {'WallHack', 'wall', ui.wallhack},
                {'ClickWarp', 'clickwarp', ui.clickWarp},
                {'FishEye Effect', 'fisheye', ui.fishEye},
                {'Макросы мыши', 'mousemacros'},
                {'Погода и время', 'climate'},
                {'Удаление из стрима', 'delstream', true},
                {'Scoreboard', 'scoreboard', true},
                {'Intentional Kick', 'ikick', true},
                {'CrashMe', 'crashme', true},
                -- InCar
                {'Езда с выключенным двигателем', 'engine', ui.engineOff},
                {'Езда с пробитыми шинами', 'flattires', ui.flatTires},
                {'GM Car', 'protection', ui.god},
                {'NoCollision Car', 'collision', ui.noCollisionCar},
                {'SpeedHack', 'speed'},
                {'Флип Car', 'flip', ui.activeFlip},
                {'Беспалевный флип', 'softflip', ui.carFlip},
                {'Jump Car', 'jump', ui.jump},
                {'Ramp Car', 'ramp', ui.ramp},
                {'Быстрый выход из авто', 'quickexit', ui.quickExit},
                {'Fast тормоз в авто', 'cutbrake', ui.cutBrake},
                {'Камера Lock', 'camera', true},
                {'Авиа пилот', 'autopilot', true},
                {'Attach Trailer', 'trailer'},
                {'Анти-штраф / Анти-CarSkill', 'antifine'},
                {'No Fucking Props', 'noprops', ui.noProps},
                {'OneHit Patch', 'onehit', true},
                {'Car Uber Utility (CopChase)', 'copchase', true},
                {'Car Info', 'carinfo', ui.carInfo},
                {'Тест-драйв авто', 'testdrive'},
                -- OnFoot
                {'Суицид', 'suicide'},
                {'Персонаж / Движение', 'movement'},
                {'Автокликер Плюс', 'autoclicker'},
                {'Clear Anim / Anti-Freeze / Freeze', 'clearanim', true},
                {'Анти-ломка', 'antilomka'},
                {'Слежка + Bubble Chat', 'playerwatch'},
                {'Автошар / Автовзлом авто', 'minigameclicker', true},
                {'AutoBreak — авторазрыв наручников', 'autobreak', addons.autoBreak.menuToggle},
                -- Weapon
                {'Smooth / Trigger AimBot', 'shooting', true},
                {'RapidFire', 'rapidfire', true},
                {'Быстрая смена оружия', 'reload', true},
                {'Damager', 'damager'}
            }
            imgui.BeginChild('##mainFunctions', imgui.ImVec2(0, 490), true)
            local foundFunction = false
            -- Общий пустой переключатель для функций, у которых нет поддержки
            -- дополнительной активации. Он всегда возвращается в false.
            if not ui.mainUnavailableToggle then
                ui.mainUnavailableToggle = imgui.new.bool(false)
            end
            for _, entry in ipairs(functionEntries) do
                -- Без запроса показываем выбранную категорию; с запросом ищем глобально.
                local categoryMatches = functionQuery ~= ''
                    or ui.mainFunctionCategory == nil
                    or ui.mainFunctionCategoryMap[entry[2]] == ui.mainFunctionCategory
                if categoryMatches and (functionQuery == '' or string.find(searchLower(entry[1]), functionQuery, 1, true)) then
                    if entry[3] then
                        -- Отдельная галочка отражает фактическое состояние процесса,
                        -- а не cfg-переменную разрешения/настройки функции.
                        if not ui.mainFunctionToggles then ui.mainFunctionToggles = {} end
                        if not ui.mainFunctionToggles[entry[2]] then
                            ui.mainFunctionToggles[entry[2]] = imgui.new.bool(false)
                        end
                        local toggle = ui.mainFunctionToggles[entry[2]]
                        toggle[0] = getMainFunctionActive(entry[2])
                        if imgui.Checkbox('##mainToggle_' .. entry[2], toggle) then
                            setMainFunctionActive(entry[2], toggle[0])
                            -- Одноразовые действия не остаются отмеченными.
                            if entry[2] == 'flip' or entry[2] == 'jump' or entry[2] == 'ramp'
                                or entry[2] == 'quickexit' or entry[2] == 'cutbrake' then
                                toggle[0] = false
                            end
                        end
                    else
                        -- Для неподдерживаемых функций рисуем такой же квадрат,
                        -- но не сохраняем и не меняем состояние при нажатии.
                        ui.mainUnavailableToggle[0] = false
                        if imgui.Checkbox('##mainToggle_' .. entry[2], ui.mainUnavailableToggle) then
                            ui.mainUnavailableToggle[0] = false
                            sampAddChatMessage(cp('[UberTools] Данную функцию нельзя переключить через дополнительную активацию.'), 0xFF8BE9FD)
                        end
                    end
                    imgui.SameLine()
                    pageButton(entry[1], entry[2])
                    foundFunction = true
                end
            end
            if not foundFunction then
                imgui.TextDisabled('Функции не найдены')
            end
            imgui.EndChild()
            keyButton('Клавиша меню', 'menu')
            if imgui.Button('Сохранить настройки', imgui.ImVec2(-1, 34)) then saveAndNotify() end

        -- [UI PAGE / AIRBRAKE]
        elseif menuPage == 'air' then
            imgui.Text('AIRBRAKE')
            imgui.TextWrapped('Фиксирует позицию и позволяет перемещаться в воздухе.')
            imgui.Checkbox('Включить AirBrake', ui.air)
            imgui.SliderFloat('Скорость', ui.airSpeed, 0.0, 30.0, '%.1f')
            keyButton('Клавиша AirBrake', 'air')
            drawKeyActivationConditions('air')
            pageFooter()

        -- [UI PAGE / SPEEDHACK]
        elseif menuPage == 'speed' then
            imgui.Text('SPEEDHACK')
            imgui.TextWrapped('Ускорение автомобиля при удержании назначенного сочетания.')
            imgui.Checkbox('Включить SpeedHack', ui.speedHack)
            imgui.SliderInt('Максимальная скорость', ui.speedHackMax, 100, 800)
            keyButton('Клавиша SpeedHack', 'speedHack')
            drawKeyActivationConditions('speedHack')
            pageFooter()


        -- [UI PAGE / WALLHACK + ANTI-MASK]
        elseif menuPage == 'wall' then
            imgui.Text('WALLHACK')
            imgui.Checkbox('Разрешить WallHack', ui.wallhack)
            keyButton('Клавиша WallHack', 'wallhack')
            drawKeyActivationConditions('wallhack')
            if imgui.Button(ui.wallhackMode[0] == 0 and 'Режим: удержание' or 'Режим: переключение', imgui.ImVec2(-1, 30)) then ui.wallhackMode[0] = 1 - ui.wallhackMode[0] end
            imgui.Checkbox('Статус WallHack на экране', ui.wallhackText)
            imgui.TextWrapped('Ники отображаются автоматически при включении WH. Режимы: /skeletal bones, /skeletal names, /skeletal all')
            imgui.Separator()
            imgui.Text('ANTI-MASK')
            imgui.TextWrapped('Возвращает видимый цвет игроков в маске на мини-карте. Пустая клавиша = только меню. Команда: /mmap')
            imgui.Checkbox('Включить Anti-Mask', ui.antiMask)
            keyButton('Клавиша Anti-Mask', 'antiMask')
            drawKeyActivationConditions('antiMask')
            pageFooter()
			

        -- [UI PAGE / PLAYER WATCH + BUBBLE CHAT]
        elseif menuPage == 'scoreboard' then
            imgui.Text('SCOREBOARD')
            imgui.TextWrapped('Пользовательская таблица игроков с темами, поиском, фильтрами, группами, маркерами и журналом подключений.')
            if imgui.Checkbox('Разрешить Scoreboard', ui.scoreboardEnabled) then
                if not ui.scoreboardEnabled[0] then scoreboard.close() end
                syncConfig()
            end
            imgui.Separator()
            imgui.Text('Режим активации:')
            local scoreboardModeNames = {'Только через меню', 'По клавише'}
            local scoreboardCurrentMode = math.max(0, math.min(1, ui.scoreboardMode[0]))
            if imgui.BeginCombo('##scoreboardMode', scoreboardModeNames[scoreboardCurrentMode + 1]) then
                for modeIndex, modeName in ipairs(scoreboardModeNames) do
                    if imgui.Selectable(modeName, scoreboardCurrentMode == modeIndex - 1) then
                        ui.scoreboardMode[0] = modeIndex - 1
                        syncConfig()
                    end
                end
                imgui.EndCombo()
            end
            if ui.scoreboardMode[0] == 1 then
                keyButton('Клавиша Scoreboard', 'scoreboard')
                drawKeyActivationConditions('scoreboard')
                imgui.TextDisabled('Клавиша открывает/закрывает таблицу. Она работает только при включённом разрешении выше.')
            else
                imgui.TextDisabled('Горячая клавиша отключена. Открытие доступно только кнопкой ниже.')
            end
            if imgui.Button(scoreboard.isOpen() and 'Закрыть Scoreboard' or 'Открыть Scoreboard', imgui.ImVec2(-1, 34)) then
                if ui.scoreboardEnabled[0] then scoreboard.toggle() end
            end
            imgui.Separator()
            imgui.TextWrapped('Внутренние настройки таблицы открываются кнопкой «Настройки» внутри Scoreboard. Команда /sbtab из исходника сохранена.')
            pageFooter()

        elseif menuPage == 'autobreak' then
            addons.autoBreak.drawSettingsPage()
            pageFooter()

        elseif menuPage == 'playerwatch' then
            playerWatch.drawSettingsPage()

        -- [UI PAGE / INTENTIONAL KICK]
        elseif menuPage == 'ikick' then
            imgui.Text('INTENTIONAL KICK')
            imgui.TextWrapped('Случайно телепортирует в космос, разгоняет машину или выдаёт оружие, как при подозрении в читах. Вызов: назначенная клавиша, команда /ikick или кнопка ниже.')
            keyButton('Клавиша Intentional Kick', 'intentionalKick')
            drawKeyActivationConditions('intentionalKick')
            if imgui.Button('Вызвать сейчас', imgui.ImVec2(-1, 34)) then addons.intentionalKick.trigger() end
            pageFooter()	

        -- [UI PAGE / CRASHME]
        elseif menuPage == 'crashme' then
            imgui.Text('CRASHME')
            imgui.TextWrapped('Принудительно закрывает игру крашем. Вызов: назначенная клавиша, команда /crashme или кнопка ниже. Перед крашем настройки сохраняются.')
            keyButton('Клавиша CrashMe', 'crashMe')
            drawKeyActivationConditions('crashMe')
            if imgui.Button('Вызвать краш сейчас', imgui.ImVec2(-1, 34)) then addons.crashMe.crash() end
            pageFooter()

        -- [UI PAGE / SHOOTING HELPER]
        elseif menuPage == 'shooting' then
            imgui.Text('ПОМОЩНИК ПО СТРЕЛЬБЕ')
            imgui.TextWrapped('Перенесены режим плавного наведения, триггер, фильтры целей, списки костей/цветов/моделей/оружия и настройка поля видимости.')
            imgui.Separator()
            if imgui.Checkbox('Включить плавное наведение', shooting.aim) then shootingSave() end
            if shooting.aim[0] then
                if imgui.Checkbox('Автоматический режим (ПКМ вместо ЛКМ)', shooting.auto) then shootingSave() end
                if imgui.Checkbox('Обратное направление наведения', shooting.reverse) then shootingSave() end
                if imgui.SliderInt('Плавность / интервал (мс)', shooting.time, 1, 50) then shootingSave() end
                if imgui.SliderFloat('Дальность поиска цели', shooting.radius, 0.0, 3600.0, '%.1f') then shootingSave() end
                imgui.Separator()
                imgui.Text('ФИКСАЦИЯ ОДНОЙ ЦЕЛИ')
                if imgui.Checkbox('Включить фиксацию цели', shooting.lockEnabled) then
                    shootingLockedPed = nil
                    shootingSave()
                end
                if shooting.lockEnabled[0] then
                    keyButton('Клавиша фиксации ближайшей цели', 'shootingLock')
                    drawKeyActivationConditions('shootingLock')
                    local lockModeNames = {
                        'ПКМ + клавиша — ближайшая к прицелу',
                        'Игровой прицел на игроке + клавиша',
                        'Только клавиша — ближайшая цель'
                    }
                    local currentLockMode = math.max(0, math.min(2, shooting.lockMode[0]))
                    if imgui.BeginCombo('Событие выбора цели', lockModeNames[currentLockMode + 1]) then
                        for modeIndex, modeName in ipairs(lockModeNames) do
                            if imgui.Selectable(modeName, currentLockMode == modeIndex - 1) then
                                shooting.lockMode[0] = modeIndex - 1
                                shootingLockedPed = nil
                                shootingSave()
                            end
                        end
                        imgui.EndCombo()
                    end
                    imgui.Text('Повторное нажатие назначенной клавиши снимает фиксацию.')
                    keyButton('Клавиша списка ближайших игроков', 'shootingPlayers')
                    drawKeyActivationConditions('shootingPlayers')
                    imgui.Text('Окно списка работает независимо от главного меню; выбор — ЛКМ по нику.')
                    if imgui.SliderFloat('Максимальная дистанция фиксации (м)', shooting.maxLockDistance, 10.0, 1000.0, '%.0f м') then
                        shootingLockedPed = nil
                        shootingSave()
                    end
                    imgui.Separator()
                    imgui.Text('БЛИЖАЙШИЕ ИГРОКИ')
                    if #shootingExtra.playerList == 0 then
                        imgui.TextDisabled('В радиусе нет доступных игроков или все они в вайт-листе.')
                    else
                        for i, item in ipairs(shootingExtra.playerList) do
                            if i > 9 then break end
                            imgui.Text(string.format('%d. %s — %.1f м', i, item.nick, item.distance))
                        end
                    end
                    imgui.Separator()
                    imgui.Text('ВАЙТ-ЛИСТ ДРУЗЕЙ (по нику)')
                    imgui.InputText('Ник друга', shootingExtra.friendBuffer, 32)
                    if imgui.Button('Добавить в вайт-лист') then
                        local nick = ffi.string(shootingExtra.friendBuffer):gsub('^%s+', ''):gsub('%s+$', '')
                        if nick ~= '' then
                            shootingExtra.friends[nick:lower()] = true
                            shootingExtra.saveFriends()
                            ffi.fill(shootingExtra.friendBuffer, 32)
                            if shootingLockedPed then
                                local ok, pid = sampGetPlayerIdByCharHandle(shootingLockedPed)
                                if ok and pid and (sampGetPlayerNickname(pid) or ''):lower() == nick:lower() then shootingLockedPed = nil end
                            end
                            shootingExtra.notify('Друг добавлен в вайт-лист: ' .. nick)
                        end
                    end
                    local friendNames = {}
                    for nick in pairs(shootingExtra.friends) do friendNames[#friendNames + 1] = nick end
                    table.sort(friendNames)
                    for _, nick in ipairs(friendNames) do
                        imgui.Text(nick)
                        imgui.SameLine()
                        if imgui.SmallButton('Удалить##friend_' .. nick) then
                            shootingExtra.friends[nick] = nil
                            shootingExtra.saveFriends()
                        end
                    end
                    if shooting.lockMode[0] == 0 then
                        imgui.Text('Клавиша фиксации выбирает ближайшего игрока из списка.')
                    elseif shooting.lockMode[0] == 1 then
                        imgui.Text('Для точного выбора открой список игроков и нажми ЛКМ по нику.')
                    else
                        imgui.Text('Клавиша выбирает ближайшего игрока в пределах заданной дистанции.')
                    end
                end
                imgui.Separator()
                imgui.Text('ФИЛЬТРЫ ЦЕЛЕЙ')
                if imgui.Checkbox('Только цели на экране', shooting.skipOut) then shootingSave() end
                if imgui.Checkbox('Выбирать ближайшую точку', shooting.skipFar) then shootingSave() end
                if imgui.Checkbox('Пропускать NPC-ботов', shooting.skipNPCs) then shootingSave() end
                if imgui.Checkbox('Пропускать мёртвых', shooting.skipDead) then shootingSave() end
                if imgui.Checkbox('Пропускать AFK', shooting.skipPaused) then shootingSave() end
                if imgui.Checkbox('Пропускать цели при езде в авто', shooting.checkDrive) then shootingSave() end
                if imgui.Checkbox('Не работать при оглушении', shooting.checkStun) then shootingSave() end
                if imgui.Checkbox('Пропускать свой цвет (clist)', shooting.checkClist) then shootingSave() end
                if imgui.Checkbox('Пропускать свой скин', shooting.checkSkin) then shootingSave() end
                if imgui.Checkbox('Выбирать игрока с наименьшей защитой', shooting.checkProtected) then shootingSave() end
                imgui.Separator()
                imgui.Text('ПРОВЕРКА ПРЕПЯТСТВИЙ')
                if imgui.Checkbox('Учитывать здания', shooting.checkBuildings) then shootingSave() end
                if imgui.Checkbox('Учитывать транспорт', shooting.checkVehicles) then shootingSave() end
                if imgui.Checkbox('Учитывать персонажей', shooting.checkActors) then shootingSave() end
                if imgui.Checkbox('Учитывать объекты', shooting.checkObjects) then shootingSave() end
                if imgui.Checkbox('Учитывать частицы', shooting.checkParticles) then shootingSave() end
                imgui.Separator()
                imgui.Text('ОГРАНИЧЕНИЕ ПОЛЯ ВИДИМОСТИ')
                if imgui.Checkbox('Ограничить поле видимости', shooting.fieldofvisible) then shootingSave() end
                if shooting.fieldofvisible[0] then
                    if imgui.SliderFloat('Угол поля видимости', shooting.fieldofvisible_radians, 0.0, 3.14159, '%.3f') then shootingSave() end
                    if imgui.Checkbox('Показывать рамку поля видимости', shooting.fieldofvisible_visible) then shootingSave() end
                    if shooting.fieldofvisible_visible[0] then
                        if imgui.SliderInt('Цвет рамки: красный', shooting.fieldofvisible_border_red, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Цвет рамки: зелёный', shooting.fieldofvisible_border_green, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Цвет рамки: синий', shooting.fieldofvisible_border_blue, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Прозрачность рамки', shooting.fieldofvisible_border_alpha, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Заливка: красный', shooting.fieldofvisible_bcolor_red, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Заливка: зелёный', shooting.fieldofvisible_bcolor_green, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Заливка: синий', shooting.fieldofvisible_bcolor_blue, 0, 255) then shootingSave() end
                        if imgui.SliderInt('Прозрачность заливки', shooting.fieldofvisible_bcolor_alpha, 0, 255) then shootingSave() end
                    end
                end
                imgui.Separator()
                imgui.Text('СПИСКИ ФИЛЬТРАЦИИ')
                if imgui.Checkbox('Использовать список костей', shooting.findbone) then shootingSave(); shootingLists.bones = shootingReadLines(shootingFiles.bones) end
                if shooting.findbone[0] then
                    if imgui.Checkbox('Инвертировать список костей', shooting.findbone_inversion) then shootingSave() end
                    imgui.Text('Выбери одну или несколько частей тела:')
                    for _, boneId in ipairs(shootingBoneIds) do
                        local selected = imgui.new.bool(shootingHasValue(shootingLists.bones, boneId))
                        if imgui.Checkbox(shootingBoneNames[boneId] .. '##bone_' .. boneId, selected) then
                            if selected[0] then shootingAddValue('bones', boneId)
                            else shootingRemoveValue('bones', boneId) end
                        end
                    end
                end
                if imgui.Checkbox('Использовать список цветов игроков', shooting.findcolor) then shootingSave(); shootingLists.colors = shootingReadLines(shootingFiles.colors) end
                if shooting.findcolor[0] then
                    if imgui.Checkbox('Инвертировать список цветов', shooting.findcolor_inversion) then shootingSave() end
                    imgui.InputText('ID цвета', shootingBuffers.color, 32)
                    local val = tonumber(ffi.string(shootingBuffers.color))
                    if val and shootingHasValue(shootingLists.colors, val) then
                        if imgui.Button('Удалить цвет') then shootingRemoveValue('colors', val) end
                    elseif val then
                        if imgui.Button('Добавить цвет') then shootingAddValue('colors', val) end
                    end
                end
                if imgui.Checkbox('Использовать список моделей', shooting.findmodel) then shootingSave(); shootingLists.models = shootingReadLines(shootingFiles.models) end
                if shooting.findmodel[0] then
                    if imgui.Checkbox('Инвертировать список моделей', shooting.findmodel_inversion) then shootingSave() end
                    imgui.InputText('ID модели', shootingBuffers.model, 32)
                    local val = tonumber(ffi.string(shootingBuffers.model))
                    if val and shootingHasValue(shootingLists.models, val) then
                        if imgui.Button('Удалить модель') then shootingRemoveValue('models', val) end
                    elseif val then
                        if imgui.Button('Добавить модель') then shootingAddValue('models', val) end
                    end
                end
                if imgui.Checkbox('Использовать список оружия', shooting.findweapon) then shootingSave() end
                if shooting.findweapon[0] then
                    if imgui.Checkbox('Инвертировать список оружия', shooting.findweapon_inversion) then shootingSave() end
                    imgui.InputText('ID оружия', shootingBuffers.weapon, 32)
                    local val = tonumber(ffi.string(shootingBuffers.weapon))
                    if val and shootingHasValue(shootingLists.weapons, val) then
                        if imgui.Button('Удалить оружие') then shootingRemoveValue('weapons', val) end
                    elseif val then
                        if imgui.Button('Добавить оружие') then shootingAddValue('weapons', val) end
                    end
                end
            end
            imgui.Separator()
            if imgui.Checkbox('Включить триггер', shooting.trigger) then shootingSave() end
            if shooting.trigger[0] then
                if imgui.Checkbox('Проверять твёрдые поверхности', shooting.trigger_checkSolid) then shootingSave() end
                if imgui.Checkbox('Проверять транспорт', shooting.trigger_car) then shootingSave() end
                if imgui.Checkbox('Проверять персонажей', shooting.trigger_ped) then shootingSave() end
                if imgui.Checkbox('Проверять объекты', shooting.trigger_object) then shootingSave() end
                if imgui.Checkbox('Проверять частицы', shooting.trigger_particle) then shootingSave() end
                if imgui.Checkbox('Игнорировать прозрачность', shooting.trigger_seeThrough) then shootingSave() end
                if imgui.Checkbox('Игнорировать некоторые объекты', shooting.trigger_ignoreSomeObjects) then shootingSave() end
                if imgui.Checkbox('Учитывать простреливаемые объекты', shooting.trigger_shotThrough) then shootingSave() end
                if imgui.SliderFloat('Дистанция работы триггера', shooting.trigger_radius, 0.0, 3600.0, '%.1f') then shootingSave() end
            end
            imgui.Separator()
            if imgui.Checkbox('Показывать текст «AIM включен»', shooting.showStatus) then shootingSave() end
            pageFooter()


        -- [UI PAGE / NO COLLISION CAR]
        elseif menuPage == 'collision' then
            imgui.Text('NOCOLLISION CAR')
            imgui.TextWrapped('Отключает столкновение с ближайшей машиной.')
            if imgui.Checkbox('Включить NoCollision Car', ui.noCollisionCar) then
                noCollisionToggleActive = false
                syncConfig()
                save()
            end
            keyButton('Клавиша NoCollision', 'noCollisionCar')
            drawKeyActivationConditions('noCollisionCar')
            if imgui.Button((cfg.main.noCollisionCarMode or 0) == 0 and 'Режим: удержание' or 'Режим: переключение', imgui.ImVec2(-1, 30)) then
                cfg.main.noCollisionCarMode = 1 - (cfg.main.noCollisionCarMode or 0)
                noCollisionToggleActive = false
            end
            imgui.TextWrapped('В режиме переключения одно нажатие включает, следующее выключает функцию.')
            pageFooter()

        -- [UI PAGE / GM CAR + VEHICLE PROTECTION]
        elseif menuPage == 'protection' then
            imgui.Text('GM CAR')
            imgui.TextWrapped('Настройки защиты автомобиля.')
            if imgui.Checkbox('Включить Vehicle GodMode', ui.god) then
                if not ui.god[0] then godActive = false end
                syncConfig()
                save()
                if inVehicle() then applyVehicleGodMode(currentCar()) end
            end
            keyButton('Клавиша вкл/выкл GM Car', 'god')
            drawKeyActivationConditions('god')
            if imgui.Checkbox('Показывать статус GM Car', ui.godShowStatus) then
                cfg.main.showGodStatus = ui.godShowStatus[0]
                save()
            end
            imgui.Text('Текст статуса (пустое поле = GM CAR ВКЛЮЧЕН):')
            if imgui.InputText('##godStatusText', ui.godStatusBuffer, 128) then
                cfg.main.godStatusText = ffi.string(ui.godStatusBuffer)
                save()
            end
            imgui.Separator()
            imgui.Checkbox('Impact protection', ui.hit)
            imgui.Checkbox('Explosion protection', ui.explosion)
            imgui.Checkbox('Fire protection', ui.fire)
            imgui.Checkbox('No tire punctures', ui.tires)
            imgui.Checkbox('Full protection (server health)', ui.full)
            pageFooter()

        -- [UI PAGE / ENGINE OFF DRIVING]
        elseif menuPage == 'engine' then
            imgui.Text('ЕЗДА С ВЫКЛЮЧЕННЫМ ДВИГАТЕЛЕМ')
            if imgui.Checkbox('Разрешить езду с выключенным двигателем', ui.engineOff) then
                cfg.main.engineOff = ui.engineOff[0]
                if not ui.engineOff[0] then engineOffActive = false end
                save()
            end
            keyButton('Клавиша вкл/выкл функции', 'engineOff')
            drawKeyActivationConditions('engineOff')
            imgui.TextWrapped('Галочка разрешает работу функции. При назначенной клавише она переключает функцию ВКЛ/ВЫКЛ. Если клавиша не назначена — функция работает только через меню.')
            if imgui.Checkbox('Показывать статус двигателя', ui.engineText) then
                cfg.main.engineText = ui.engineText[0]
                save()
            end
            pageFooter()

        -- ClickWarp: элементы управления; сама обработка находится в модуле CLICK WARP.
        -- [UI PAGE / CLICKWARP]
        elseif menuPage == 'clickwarp' then
            imgui.Text('CLICKWARP')
            imgui.TextWrapped('Перемещение к выбранной точке / автомобилю с помощью курсора.')
            imgui.Checkbox('Включить ClickWarp', ui.clickWarp)
            keyButton('Клавиша ClickWarp', 'clickWarp')
            drawKeyActivationConditions('clickWarp')
            pageFooter()

        -- [UI PAGE / ACTIVE FLIP]
        elseif menuPage == 'flip' then
            imgui.Text('ФЛИП CAR')
            imgui.TextWrapped('Выравнивание автомобиля по нажатию клавиши.')
            imgui.Checkbox('Включить Флип Car', ui.activeFlip)
            keyButton('Клавиша флипа', 'activeFlip')
            drawKeyActivationConditions('activeFlip')
            pageFooter()

        -- [UI PAGE / SOFT CAR FLIP]
        elseif menuPage == 'softflip' then
            imgui.Text('БЕСПАЛЕВНЫЙ ФЛИП')
            imgui.TextWrapped('Плавно помогает выровнять автомобиль, когда он завален на бок.')
            imgui.Checkbox('Включить беспалевный флип', ui.carFlip)
            imgui.Checkbox('Восстанавливать здоровье перевёрнутого авто', ui.explosionInvert)
            pageFooter()

        -- [UI PAGE / JUMP CAR]
        elseif menuPage == 'jump' then
            imgui.Text('JUMP CAR')
            imgui.Checkbox('Включить Jump Car', ui.jump)
            imgui.SliderFloat('Высота прыжка', ui.jumpHeight, 0.0, 1.5, '%.2f')
            keyButton('Клавиша Jump Car', 'jump')
            drawKeyActivationConditions('jump')
            pageFooter()

        -- [UI PAGE / RAMP CAR]
        elseif menuPage == 'ramp' then
            imgui.Text('RAMP CAR')
            imgui.Checkbox('Включить Ramp Car', ui.ramp)
            imgui.SliderFloat('Дистанция рампы', ui.rampDistance, 1.0, 20.0, '%.1f m')
            imgui.InputInt('Модель рампы', ui.rampModel)
            keyButton('Клавиша Ramp Car', 'ramp')
            drawKeyActivationConditions('ramp')
            if imgui.Button('Удалить созданную рампу', imgui.ImVec2(-1, 30)) then removeRamp() end
            pageFooter()

        -- [UI PAGE / QUICK EXIT]
        elseif menuPage == 'quickexit' then
            imgui.Text('БЫСТРЫЙ ВЫХОД ИЗ АВТО')
            imgui.Checkbox('Включить быстрый выход', ui.quickExit)
            keyButton('Клавиша быстрого выхода', 'quickExit')
            drawKeyActivationConditions('quickExit')
            pageFooter()

        -- [UI PAGE / CUT BRAKE]
        elseif menuPage == 'cutbrake' then
            imgui.Text('FAST ТОРМОЗ В АВТО')
            imgui.TextWrapped('Одно нажатие мгновенно сбрасывает скорость автомобиля.')
            imgui.Checkbox('Включить Fast тормоз', ui.cutBrake)
            keyButton('Клавиша Fast тормоза', 'cutBrake')
            drawKeyActivationConditions('cutBrake')
            pageFooter()

        -- [UI PAGE / HELICOPTER AUTOPILOT]
        elseif menuPage == 'autopilot' then
            imgui.Text('АВИА ПИЛОТ')
            imgui.TextWrapped('Управление автопилотом вертолёта.')
            if imgui.Button('Запустить автопилот', imgui.ImVec2(-1, 32)) then heliAutopilot.start() end
            if imgui.Button('Остановить автопилот', imgui.ImVec2(-1, 32)) then heliAutopilot.stop() end
            imgui.SliderInt('Скорость вертолёта', ui.heliSpeed, 0, 100)
            imgui.Checkbox('Показывать маршрут', ui.heliDrawLines)
            pageFooter()

        -- [UI PAGE / ATTACH TRAILER]
        elseif menuPage == 'trailer' then
            imgui.Text('ATTACH TRAILER')
            imgui.Checkbox('Включить Attach Trailer', ui.attachTrailer)
            keyButton('Клавиша Attach Trailer', 'attachTrailer')
            drawKeyActivationConditions('attachTrailer')
            pageFooter()

        -- [UI PAGE / NO FUCKING PROPS]
        elseif menuPage == 'noprops' then
            imgui.Text('NO FUCKING PROPS')
            imgui.TextWrapped('Удаление мешающих объектов рядом с автомобилем.')
            imgui.Checkbox('Включить No Fucking Props', ui.noProps)
            pageFooter()

        -- [UI PAGE / ONE HIT PATCH]
        elseif menuPage == 'onehit' then
            imgui.Text('ONEHIT PATCH')
            imgui.TextWrapped('Патч обработки уничтожения объектов одним ударом.')
            if imgui.Button('Применить OneHitObjectDestroyed', imgui.ImVec2(-1, 34)) then applyOneHitObjectPatch() end
            pageFooter()

        -- [UI PAGE / FISHEYE]
        elseif menuPage == 'fisheye' then
            imgui.Text('FISHEYE EFFECT+')
            if imgui.Checkbox('Включить FishEye Effect', ui.fishEye) then setFishEyeEnabled(ui.fishEye[0]) end
            if imgui.SliderFloat('Camera FOV', ui.fishEyeFov, 20.0, 150.0, '%.1f') then currentFov = ui.fishEyeFov[0]; saveFishEyeConfig() end
            if imgui.Button('FishEye помощь', imgui.ImVec2(-1, 30)) then showFishEyeHelp() end
            pageFooter()

        -- [UI PAGE / CLEAR ANIM]
        elseif menuPage == 'clearanim' then
            imgui.Text('CLEAR ANIM / ANTI-FREEZE / FREEZE')
            imgui.Checkbox('Clear animation на ногах', ui.clearStand)
            keyButton('Клавиша Clear Anim', 'clearStand')
            drawKeyActivationConditions('clearStand')
            imgui.Separator()
            imgui.Checkbox('Мгновенный выход из транспорта', ui.clearVehicle)
            keyButton('Клавиша выхода', 'clearVehicle')
            drawKeyActivationConditions('clearVehicle')
            imgui.Separator()
            imgui.Checkbox('Freeze toggle', ui.clearFreeze)
            keyButton('Клавиша Freeze', 'clearFreeze')
            drawKeyActivationConditions('clearFreeze')
            pageFooter()

        -- [UI PAGE / ANTI-FINE + ANTI-CARSKILL]
        elseif menuPage == 'antifine' then
            imgui.Text('АНТИ-ШТРАФ / АНТИ-CARSKILL')
            imgui.Checkbox('Anti-Radar', ui.antiRadar)
            imgui.Checkbox('Anti-Fine', ui.antiFine)
            if imgui.Button('Anti-CarSkill режим: ' .. (antiCarskillMode == -1 and 'OFF' or (antiCarskillMode == 0 and 'MODE 1' or 'MODE 2')), imgui.ImVec2(-1, 32)) then
                antiCarskillMode = antiCarskillMode + 1
                if antiCarskillMode > 1 then antiCarskillMode = -1 end
            end
            pageFooter()

        -- [UI PAGE / CAMERA LOCK]
        elseif menuPage == 'camera' then
            imgui.Text('КАМЕРА LOCK')
            imgui.Checkbox('Включить Car Camera Lock', ui.cameraLock)
            keyButton('Клавиша Camera Lock', 'cameraLock')
            drawKeyActivationConditions('cameraLock')
            pageFooter()
        -- [UI PAGE / AUTOCLICKER PLUS]
        elseif menuPage == 'autoclicker' then
            imgui.BeginChild('##autoclickerSettings',imgui.ImVec2(0,470),false)
            imgui.Text('AUTOCLICKER PLUS')
            imgui.TextWrapped('Выбери один из пяти сценариев автоматических нажатий.')
            for i,m in ipairs(acModes) do
                if imgui.Button((ac.selected[0]==i and '[✓] ' or '')..m.title,imgui.ImVec2(-1,30)) then ac.selected[0]=i end
            end
            imgui.Separator()
            local mode=ac.selected[0]
            if mode==1 then
                imgui.Text('Этапы С.Т.О (название / количество ALT / включено)')
                for i,st in ipairs(ac.stages) do
                    imgui.Text(st.name); imgui.SameLine(); imgui.PushItemWidth(100); imgui.InputInt('##acstage'..i,st.clicks); imgui.PopItemWidth(); imgui.SameLine(); imgui.Checkbox('##acstageon'..i,st.enabled)
                    if st.clicks[0]<0 then st.clicks[0]=0 end
                end
                if imgui.Button('+ Добавить этап',imgui.ImVec2(-1,28)) then ac.stages[#ac.stages+1]={name='Этап '..(#ac.stages+1),clicks=imgui.new.int(10),enabled=imgui.new.bool(true)} end
                imgui.SliderInt('Пауза между этапами (мс)',ac.stagePause,0,5000)
                imgui.TextDisabled('После последнего этапа автокликер остановится.')
            else
                imgui.Text('Автоостановка')
                if imgui.Button('Режим лимита: '..({'Бесконечно','По количеству','По времени'})[ac.limitType[mode][0]+1],imgui.ImVec2(-1,30)) then ac.limitType[mode][0]=(ac.limitType[mode][0]+1)%3 end
                if ac.limitType[mode][0]==1 then imgui.InputInt('Количество '..acModes[mode].unit,ac.limitCount[mode]); if ac.limitCount[mode][0]<1 then ac.limitCount[mode][0]=1 end
                elseif ac.limitType[mode][0]==2 then imgui.InputInt('Секунд',ac.limitSeconds[mode]); if ac.limitSeconds[mode][0]<1 then ac.limitSeconds[mode][0]=1 end end
            end
            imgui.Separator(); imgui.Text('Общие настройки')
            imgui.SliderInt('Интервал мин (мс)',ac.minMs,100,600); imgui.SliderInt('Интервал макс (мс)',ac.maxMs,100,800); if ac.maxMs[0]<ac.minMs[0] then ac.maxMs[0]=ac.minMs[0] end
            imgui.Checkbox('ПКМ — показать/скрыть курсор',ac.rmbCursor); imgui.Checkbox('Двойной ПКМ — остановить',ac.rmbDouble); imgui.Checkbox('Показывать лог',ac.showLog)
            if imgui.Button(ac.running and 'Остановить автокликер' or 'Запустить автокликер',imgui.ImVec2(-1,36)) then if ac.running then acStop() else acStart() end end
            imgui.Text('Остановка: '..acModes[mode].stop..', 2x ПКМ или /clicker. Курсор: F7 / ПКМ.')
            imgui.EndChild()
            pageFooter()

        -- [UI PAGE / MINIGAME CLICKER]
        elseif menuPage == 'minigameclicker' then
            imgui.Text('АВТОШАР / АВТОВЗЛОМ АВТО')
            imgui.TextWrapped('Автоматически нажимает кнопку мини-игры Clicker, пока она активна. Подходит для сбора шара, велосипеда, взлома авто и других действий с таким же круговым интерфейсом.')
            if imgui.Checkbox('Включить автошар / автовзлом авто', ui.clicker) then
                if not ui.clicker[0] then clickerActive = false end
                syncConfig()
                save()
            end
            imgui.Separator()
            imgui.Text('Работа: автоматически, без отдельной клавиши.')
            imgui.Text('Запуск: начни действие, в котором появляется круг Clicker.')
            imgui.Text('Остановка: завершение или закрытие интерфейса Clicker.')
            pageFooter()

        -- [UI PAGE / FLAT TIRES]
        elseif menuPage == 'flattires' then
            imgui.Text('ЕЗДА С ПРОБИТЫМИ ШИНАМИ')
            imgui.TextWrapped('Машина с пробитыми шинами управляется как обычно.')
            if imgui.Checkbox('Разрешить норм езду с пробитыми шинами', ui.flatTires) then
                if not ui.flatTires[0] then flatTiresActive = false end
                syncConfig()
                save()
            end
            keyButton('Клавиша вкл/выкл функции', 'flatTires')
            drawKeyActivationConditions('flatTires')
            imgui.TextWrapped('При назначенной клавише она переключает функцию ВКЛ/ВЫКЛ. Если клавиша не назначена — управление только через меню. Команда: /w. Автор: KepchiK')
            pageFooter()

        -- [UI PAGE / WEAPON RELOAD + SWAP]
        elseif menuPage == 'reload' then
            imgui.Text('БЫСТРАЯ СМЕНА ОРУЖИЯ')
            imgui.TextWrapped('По нажатию клавиши меняет оружие в руках на Desert Eagle и сразу возвращает обратно. Если в руках дигл, переключается на автомат / другое оружие и назад.')
            if imgui.Checkbox('Включить быструю смену оружия', ui.reloadWeapon) then ui.reloadPaused = false end
            keyButton('Клавиша смены', 'reload')
            drawKeyActivationConditions('reload')
            imgui.SliderInt('Задержка возврата, мс', ui.swapDelay, 0, 500)
            imgui.Separator()
            imgui.Checkbox('Авто-смена, когда в обойме мало патронов', ui.autoSwap)
            extra.weaponCombo('Оружие X', ui.autoSwapFrom, 'Любое оружие')
            extra.weaponCombo('Менять на Y', ui.autoSwapTo, 'Пустые руки')
            imgui.SliderInt('Сработать при патронах', ui.autoSwapAmmo, 1, 15)
            imgui.TextWrapped('X -> Y -> X. Задержка возврата общая с ручной сменой.')
            pageFooter()

        -- [UI PAGE / ANTI-LOMKA]
        elseif menuPage == 'antilomka' then
            imgui.Text('АНТИ-ЛОМКА')
            imgui.TextWrapped('Убирает эффект опьянения и сообщение при ломке, может сразу поставить нужную погоду.')
            imgui.Checkbox('Включить Анти-ломку', ui.antiLomka)
            imgui.Checkbox('Скрывать сообщение о ломке', ui.antiLomkaHideMsg)
            imgui.Checkbox('Блокировать опьянение от сервера', ui.antiLomkaBlockDrunk)
            imgui.Checkbox('Сбрасывать опьянение при ломке', ui.antiLomkaClear)
            imgui.Checkbox('Показывать радар во время ломки', ui.antiLomkaRadar)
            imgui.SliderInt('Время защиты после ломки, с', ui.antiLomkaTime, 5, 120)
            imgui.Separator()
            imgui.Text('ПОГОДА ПРИ ЛОМКЕ')
            local weatherModeNames = {
                'Не менять',
                'Поставить погоду по номеру',
                'Запретить серверу менять погоду'
            }
            local currentWeatherMode = math.max(0, math.min(2, ui.antiLomkaWeatherMode[0]))
            if imgui.BeginCombo('Режим погоды', weatherModeNames[currentWeatherMode + 1]) then
                for modeIndex, modeName in ipairs(weatherModeNames) do
                    if imgui.Selectable(modeName, currentWeatherMode == modeIndex - 1) then
                        ui.antiLomkaWeatherMode[0] = modeIndex - 1
                    end
                end
                imgui.EndCombo()
            end
            if currentWeatherMode == 1 then
                imgui.SliderInt('ID погоды', ui.antiLomkaWeatherId, 0, 45)
            end
            imgui.TextWrapped('Не проверял на полную работоспособность функцию. надеюсь воркает')
            pageFooter()

        -- [UI PAGE / SUICIDE]
        elseif menuPage == 'suicide' then
            imgui.Text('СУИЦИД')
            imgui.TextWrapped('Убивает персонажа, а в машине взрывает её по назначенному сочетанию клавиш.')
            imgui.Checkbox('Включить Суицид', ui.suicide)
            keyButton('Клавиша суицида', 'suicide')
            drawKeyActivationConditions('suicide')
            if imgui.Button(ui.suicideMode[0] == 0 and 'Режим: по зажатию' or 'Режим: одно нажатие', imgui.ImVec2(-1, 30)) then
                ui.suicideMode[0] = 1 - ui.suicideMode[0]
            end
            if ui.suicideMode[0] == 0 then
                imgui.SliderInt('Время зажатия, мс (не работает)', ui.suicideDelay, 100, 5000)
            end
            imgui.Checkbox('Показывать текст на экране (процесс до смерти)', ui.suicideText)
            pageFooter()

        -- [UI PAGE / CLIMATE]
        elseif menuPage == 'climate' then
            imgui.Text('ПОГОДА И ВРЕМЯ')
            imgui.TextWrapped('Ползунок меняет значение сразу. Блокировка не даёт серверу сбрасывать выбранное. Команды: /st, /sw, /bt, /bw')
            imgui.Separator()
            imgui.Text('ВРЕМЯ')
            if imgui.SliderInt('Час', ui.climateTime, 0, 23) then climate.setTime(ui.climateTime[0]) end
            imgui.Checkbox('Запретить серверу менять время', ui.climateTimeLock)
            if imgui.Button('Вернуть серверное время', imgui.ImVec2(-1, 30)) then climate.resetTime() end
            imgui.Separator()
            imgui.Text('ПОГОДА')
            if imgui.SliderInt('ID погоды', ui.climateWeather, 0, 45) then climate.setWeather(ui.climateWeather[0]) end
            imgui.Checkbox('Запретить серверу менять погоду', ui.climateWeatherLock)
            if imgui.Button('Вернуть серверную погоду', imgui.ImVec2(-1, 30)) then climate.resetWeather() end
            pageFooter()

        -- [UI PAGE / MOUSE MACROS]
        elseif menuPage == 'mousemacros' then
            imgui.Text('МАКРОСЫ МЫШИ')
            imgui.TextWrapped('Записывает клики мыши и воспроизводит их по горячей клавише. Автор исходника: vespan.')
            imgui.Checkbox('Включить Макросы мыши', ui.mouseMacros)
            imgui.Checkbox('Настоящие клики мыши (если виртуальные не работают)', ui.mouseMacrosRealClick)
            imgui.BeginChild('##mouseMacrosSettings', imgui.ImVec2(0, 340), false)
            mouseMacros.page()
            imgui.EndChild()
            pageFooter()

        -- [UI PAGE / DAMAGER]
        elseif menuPage == 'damager' then
            imgui.Text('DAMAGER')
            imgui.TextWrapped('Отправляет серию ударов по выбранному игроку. Команда: /admg [ID], остановка: /admg stop')
            imgui.Checkbox('Включить Damager', ui.damager)
            imgui.InputInt('ID цели', ui.damagerTarget)
            imgui.SliderFloat('Урон за удар', ui.damagerDamage, 0.1, 100.0, '%.2f')
            imgui.SliderInt('ID оружия', ui.damagerWeapon, 0, 46)
            imgui.SliderInt('Количество ударов', ui.damagerCount, 1, 200)
            imgui.SliderInt('Задержка между ударами, мс', ui.damagerDelay, 50, 1000)
            imgui.Checkbox('Случайная часть тела (3-9)', ui.damagerRandomPart)
            if not ui.damagerRandomPart[0] then
                imgui.SliderInt('ID части тела', ui.damagerPart, 3, 9)
            end
            imgui.Checkbox('Показывать статус на экране', ui.damagerText)
            if imgui.Button(damager.isRunning() and 'Остановить' or 'Запустить', imgui.ImVec2(-1, 34)) then
                if damager.isRunning() then damager.stop() else damager.start(ui.damagerTarget[0]) end
            end
            pageFooter()

        -- [UI PAGE / CAR INFO]
        elseif menuPage == 'carinfo' then
            imgui.Text('CAR INFO')
            imgui.TextWrapped('Показывает над машинами в зоне видимости серверный ID, ID модели и название. Лаунчерские авто определяются по ID модели (вне диапазона 400-611), их названия берутся из базы Arizona. Команда: /carinfo')
            imgui.Checkbox('Включить Car Info', ui.carInfo)
            keyButton('Клавиша показа/скрытия', 'carInfo')
            drawKeyActivationConditions('carInfo')
            imgui.Checkbox('Определять лаунчерские авто', ui.carInfoLauncher)
            imgui.Checkbox('Показывать дистанцию до авто', ui.carInfoShowDistance)
            imgui.SliderInt('Максимальная дистанция, м', ui.carInfoDistance, 10, 500)
            imgui.Separator()
            addons.carInfo.page()
            pageFooter()

        -- [UI PAGE / TEST DRIVE]
        elseif menuPage == 'testdrive' then
            imgui.Text('ТЕСТ-ДРАЙВ АВТО')
            imgui.TextWrapped('Создаёт локальную копию выбранного транспорта рядом с тобой: другие игроки её не видят, пока идёт тест-драйв, синхронизация серверу не отправляется. Команды: /testdrive [ID или название], /tdstop')
            imgui.BeginChild('##testDriveSettings', imgui.ImVec2(0, 400), false)
            addons.testDrive.page()
            imgui.EndChild()
            pageFooter()

        -- [UI PAGE / MOVEMENT EXTRAS]
        elseif menuPage == 'movement' then
            imgui.Text('ПЕРСОНАЖ / ДВИЖЕНИЕ')
            imgui.TextWrapped('Дополнительные функции персонажа из Stop Whining. Каждая функция настраивается отдельно.')
            imgui.Separator()
            if imgui.Checkbox('Fast Anim — ускорение анимаций', ui.fastAnim) then syncConfig(); save() end
            imgui.TextDisabled('Также включает бесконечный бег, как в исходном скрипте.')
            if ui.fastAnim[0] then
                if imgui.SliderFloat('Скорость анимаций', ui.fastAnimSpeed, 1.0, 20.0, '%.1f') then syncConfig(); save() end
            end
            if imgui.Checkbox('All Skills — максимальные навыки', ui.fullSkills) then syncConfig(); save() end
            if imgui.Checkbox('Quick Turn — быстрый поворот', ui.quickTurn) then syncConfig(); save() end
            if ui.quickTurn[0] then
                if imgui.SliderFloat('Скорость поворота', ui.quickTurnSpeed, 7.5, 14.0, '%.1f') then syncConfig(); save() end
            end
            if imgui.Checkbox('Bunny Hop — прыжок без серверного флага', ui.bunnyHop) then syncConfig(); save() end
            imgui.TextWrapped('Можно прыгать с ящиком и другими предметами в руках: прыжок остаётся локальным, а серверу не отправляется флаг прыжка. Поэтому сервер не должен распознавать это как прыжок с предметом в руках.')
            pageFooter()

        -- [UI PAGE / RAPIDFIRE]
        elseif menuPage == 'rapidfire' then
            imgui.Text('RAPIDFIRE')
            imgui.TextWrapped('Ускоряет цикл стрельбы за счёт изменения параметров анимации оружия. Настройки применяются отдельно к трём уровням навыка и восстанавливаются при выключении. Поддерживаются огнестрельные ID из списка ниже.')
            if imgui.Checkbox('Включить RapidFire', ui.rapidFire) then syncConfig(); save() end
            imgui.Separator()
            if imgui.Checkbox('Применить ко всем оружиям из списка сразу', ui.rapidFireAll) then syncConfig(); save() end
            if ui.rapidFireAll[0] then
                if imgui.SliderFloat('Общий множитель', ui.rapidFireAllMultiplier, 1.0, 20.0, 'x%.1f') then syncConfig(); save() end
                imgui.TextDisabled('Общий режим игнорирует индивидуальные галочки и множители ниже.')
            else
                imgui.Text('ИНДИВИДУАЛЬНЫЕ НАСТРОЙКИ')
                imgui.BeginChild('##rapidFireWeaponSettings', imgui.ImVec2(0, 330), true)
                for _, weapon in ipairs(rapidFireWeaponDefs) do
                    if imgui.Checkbox(weapon.name .. ' [' .. weapon.id .. ']', ui.rapidFireWeaponEnabled[weapon.id]) then syncConfig(); save() end
                    imgui.SameLine()
                    imgui.PushItemWidth(150)
                    if imgui.SliderFloat('Множитель##rapid_' .. weapon.id, ui.rapidFireWeaponMultiplier[weapon.id], 1.0, 20.0, 'x%.1f') then syncConfig(); save() end
                    imgui.PopItemWidth()
                end
                imgui.EndChild()
            end
            imgui.TextDisabled('Кастомные модели Arizona будут работать, если они используют стандартный ID оружия GTA SA (22–34).')
            imgui.TextDisabled('Оружия с отдельным нестандартным ID лаунчера эта версия автоматически определить не может.')
            pageFooter()

        -- [UI PAGE / DELSTREAM]
        elseif menuPage == 'delstream' then
            imgui.Text('УДАЛЕНИЕ ИЗ СТРИМА')
            imgui.TextWrapped('Скрывает объекты, авто, NPC, игроков и 3D-тексты в радиусе или по ID. Лавки и ларьки удаляются отдельным блоком «Лавки». Серверные объекты можно удалять полностью (режим «удалять»), остальное скрывается обратимо. В интерьерах осторожно: скрытый пол/стены без коллизии — можно провалиться. Команды: /dels, /delid [p|c|o|m] [ID], /delback')
            keyButton('Клавиша DelStream', 'delStream')
            drawKeyActivationConditions('delStream')
            imgui.BeginChild('##delStreamSettings', imgui.ImVec2(0, 400), false)
            addons.delStream.page()
            imgui.EndChild()
            pageFooter()

        -- [UI PAGE / COPCHASE + SPEEDFX]
        elseif menuPage == 'copchase' then
            imgui.Text('COPCHASE')
            imgui.BeginChild('##copchaseSettings', imgui.ImVec2(0, 450), false)
            cc.page()
            imgui.EndChild()
            pageFooter()
        end
        imgui.End()
    end
)

-- [UI WINDOW / TEST DRIVE HUD] Отдельное окно активного тест-драйва.
imgui.OnFrame(function() return addons.testDrive.isActive() end, function(self)
    addons.testDrive.hud(self)
end)

-- [UI WINDOW / SHOOTING TARGETS] Список ближайших игроков и ручной выбор цели.
imgui.OnFrame(function() return shootingExtra.windowOpen[0] end, function()
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowSize(imgui.ImVec2(340, 420), imgui.Cond.FirstUseEver)
    imgui.SetNextWindowPos(imgui.ImVec2(sw * 0.72, sh * 0.50), imgui.Cond.FirstUseEver)
    imgui.Begin('Ближайшие игроки##shooting_targets', shootingExtra.windowOpen)
    imgui.Text('Дистанция: до ' .. string.format('%.0f м', shooting.maxLockDistance[0]))
    imgui.Text('Нажми ЛКМ по нику, чтобы выбрать цель')
    imgui.Separator()
    if #shootingExtra.playerList == 0 then
        imgui.TextDisabled('Подходящих игроков поблизости нет')
    else
        imgui.BeginChild('##shooting_player_list', imgui.ImVec2(0, 300), true)
        for i, item in ipairs(shootingExtra.playerList) do
            local selected = shootingLockedPed == item.ped
            local caption = string.format('%s  |  %.1f м##target_%d', item.nick, item.distance, item.id)
            if imgui.Selectable(caption, selected) then
                shootingLockedPed = item.ped
                shootingExtra.notify('Цель выбрана: ' .. item.nick)
            end
        end
        imgui.EndChild()
    end
    if shootingLockedPed then
        if imgui.Button('Снять фиксацию', imgui.ImVec2(-1, 28)) then
            shootingLockedPed = nil
            shootingExtra.notify('Фиксация цели снята')
        end
    end
    imgui.End()
end)

-- [UI WINDOW / AUTOCLICKER STATUS] Окно остановки и журнал автокликера.
imgui.OnFrame(function() return ac.running end, function()
    local sx,sy=getScreenResolution()
    imgui.SetNextWindowSize(imgui.ImVec2(220,100),imgui.Cond.Always)
    imgui.SetNextWindowPos(imgui.ImVec2(sx/2,sy/2),imgui.Cond.Always,imgui.ImVec2(0.5,0.5))
    imgui.Begin('Clicker##active',nil,imgui.WindowFlags.NoResize+imgui.WindowFlags.NoMove+imgui.WindowFlags.NoCollapse+imgui.WindowFlags.NoSavedSettings)
    if imgui.Button('Деактивировать',imgui.ImVec2(-1,32)) and ac.cursor then acStop() end
    imgui.Text('ПКМ / F7 — курсор')
    imgui.End()
    if ac.showLog[0] then
        imgui.SetNextWindowPos(imgui.ImVec2(sx/2,sy/2+60),imgui.Cond.Always,imgui.ImVec2(0.5,0))
        imgui.Begin('##aclog',nil,imgui.WindowFlags.NoTitleBar+imgui.WindowFlags.NoResize+imgui.WindowFlags.NoMove+imgui.WindowFlags.NoSavedSettings+imgui.WindowFlags.AlwaysAutoResize)
        imgui.Text('Выполнено: '..ac.total..(ac.cursor and '  [ПАУЗА]' or ''))
        for _,line in ipairs(ac.logs) do imgui.Text(line) end
        if ac.count>0 then imgui.Text(string.format('Средняя: %d мс | Мин: %d мс',math.floor(ac.sum/ac.count+0.5),ac.min)) end
        imgui.End()
    end
end)

-- ============================================================================
-- CLICK WARP
-- Оригинальный автор исходника: FYP / we_sux team.
-- Состояние, обработка, отрисовка и очистка собраны в модуле clickWarp.
-- Внешние точки интеграции: clickWarp.tick(), clickWarp.abortThread(), clickWarp.shutdown().
-- ============================================================================
clickWarp = (function()
    local clickWarpCursor = false
    local clickWarpMarker = nil
    local clickWarpThread = nil
    local clickWarpFont = renderCreateFont('Tahoma', 10, 5)
    local clickWarpFont2 = renderCreateFont('Arial', 8, 5)

    local function removeClickWarpMarker()
        if clickWarpMarker then
            removeUser3dMarker(clickWarpMarker)
            clickWarpMarker = nil
        end
    end

    local function showClickWarpCursor(toggle)
        if toggle then
            sampSetCursorMode(CMODE_LOCKCAM)
        else
            sampToggleCursor(false)
        end
        clickWarpCursor = toggle
    end

    local function setEntityPosition(entityPtr, x, y, z)
        if entityPtr == 0 then return end
        local matrixPtr = readMemory(entityPtr + 0x14, 4, false)
        if matrixPtr ~= 0 then
            local posPtr = matrixPtr + 0x30
            writeMemory(posPtr, 4, representFloatAsInt(x), false)
            writeMemory(posPtr + 4, 4, representFloatAsInt(y), false)
            writeMemory(posPtr + 8, 4, representFloatAsInt(z), false)
        end
    end

    local function clickWarpTeleport(x, y, z)
        if isCharInAnyCar(PLAYER_PED) then
            setCharCoordinates(PLAYER_PED, x, y, z)
        end
        setEntityPosition(getCharPointer(PLAYER_PED), x, y, z)
    end

    local function clickWarpVehicleMatrix(car)
        local entityPtr = getCarPointer(car)
        if entityPtr == 0 then return nil end
        local matrixPtr = readMemory(entityPtr + 0x14, 4, false)
        if matrixPtr == 0 then return nil end
        local function rf(i) return representIntAsFloat(readMemory(matrixPtr + i * 4, 4, false)) end
        return rf(0), rf(1), rf(2), rf(4), rf(5), rf(6), rf(8), rf(9), rf(10)
    end

    local function clickWarpSetVehicleMatrix(car, mat)
        local entityPtr = getCarPointer(car)
        if entityPtr == 0 then return end
        local matrixPtr = readMemory(entityPtr + 0x14, 4, false)
        if matrixPtr == 0 then return end
        local indices = {0, 1, 2, 4, 5, 6, 8, 9, 10}
        for i, idx in ipairs(indices) do
            writeMemory(matrixPtr + idx * 4, 4, representFloatAsInt(mat[i]), false)
        end
    end

    local function clickWarpRotateCar(car, normal)
        local values = {clickWarpVehicleMatrix(car)}
        if #values ~= 9 then return end
        local mat = Matrix3X3(unpack(values))
        local axis = Vector3D(mat.up:get())
        local target = Vector3D(normal[1], normal[2], normal[3])
        target:normalize()
        axis:normalize()
        local dot = math.max(-1, math.min(1, axis:dotProduct(target)))
        local theta = math.acos(dot)
        if theta ~= 0 then
            axis:crossProduct(target)
            axis:normalize()
            axis:zeroNearZero()
            mat = mat:rotate(axis, -theta)
        end
        local rx, ry, rz, fx, fy, fz, ux, uy, uz = mat:get()
        clickWarpSetVehicleMatrix(car, {rx, ry, rz, fx, fy, fz, ux, uy, uz})
    end

    local function clickWarpJumpIntoCar(car)
        if clickWarpThread then
            pcall(function() clickWarpThread:terminate() end)
            clickWarpThread = nil
        end

        local passenger = isKeyDown(0xA2) -- Left Ctrl: выбрать пассажирское место
        local seat = -1
        if passenger then
            for i = 0, getMaximumNumberOfPassengers(car) do
                if isCarPassengerSeatFree(car, i) then
                    seat = i
                    break
                end
            end
            if seat == -1 then return false end
        end

        for vehicleId = 0, 1999 do
            local found, handle = sampGetCarHandleBySampVehicleId(vehicleId)
            if found and handle == car then
                clickWarpThread = lua_thread.create(function()
                    sampSendEnterVehicle(vehicleId, passenger)
                    wait(1000)
                    if doesVehicleExist(car) then
                        if passenger then
                            warpCharIntoCarAsPassenger(PLAYER_PED, car, seat)
                        else
                            warpCharIntoCar(PLAYER_PED, car)
                        end
                    end
                    clickWarpThread = nil
                end)
                return true
            end
        end
        return false
    end

    local function updateClickWarp()
        if not ui.clickWarp[0] then
            if clickWarpCursor then showClickWarpCursor(false) end
            removeClickWarpMarker()
            return
        end

        if not keys.clickWarp or #keys.clickWarp == 0 then
            -- Без горячей клавиши курсор управляется галочкой ClickWarp в меню.
            if not clickWarpCursor then showClickWarpCursor(true) end
        elseif keybindJustPressed("clickWarp") then
            showClickWarpCursor(not clickWarpCursor)
        end
        if not clickWarpCursor then return end

        if isPauseMenuActive() then
            showClickWarpCursor(false)
            return
        end

        local sx, sy = getCursorPos()
        local sw, sh = getScreenResolution()
        if sx < 0 or sy < 0 or sx >= sw or sy >= sh then return end

        local wx, wy, wz = convertScreenCoordsToWorld3D(sx, sy, 700.0)
        local cx, cy, cz = getActiveCameraCoordinates()
        local hit, col = processLineOfSight(cx, cy, cz, wx, wy, wz, true, true, false, true, false, false, false)
        if not hit or col.entity == 0 then
            removeClickWarpMarker()
            return
        end

        local n = col.normal
        local px = col.pos[1] - n[1] * 0.1
        local py = col.pos[2] - n[2] * 0.1
        local pz = col.pos[3] - n[3] * 0.1
        local zOffset = n[3] >= 0.5 and 1 or 300
        local hitGround, ground = processLineOfSight(px, py, pz + zOffset, px, py, pz - 0.3,
            true, true, false, true, false, false, false)
        if not hitGround then return end

        px, py, pz = ground.pos[1], ground.pos[2], ground.pos[3] + 1.0
        local x, y, z = getCharCoordinates(PLAYER_PED)
        local dist = getDistanceBetweenCoords3d(x, y, z, px, py, pz)
        local height = renderGetFontDrawHeight(clickWarpFont)
        renderFontDrawText(clickWarpFont, ('%.2fm'):format(dist), sx, sy - height, 0xEEEEEEEE)

        if clickWarpMarker then removeClickWarpMarker() end
        clickWarpMarker = createUser3dMarker(px, py, pz + 0.3, 4)

        if col.entityType == 2 then
            local car = getVehiclePointerHandle(col.entity)
            if doesVehicleExist(car) and (not isCharInAnyCar(PLAYER_PED) or storeCarCharIsInNoSave(PLAYER_PED) ~= car) then
                if isKeyDown(0x02) then
                    renderFontDrawText(clickWarpFont2, cp('Удерживай ПКМ, чтобы сесть в авто'), sx, sy - height * 2, 0xFFFFFFFF)
                else
                    renderFontDrawText(clickWarpFont2, cp('Удерживай ПКМ, чтобы сесть в авто на вод.место / СTRL+ПКМ на пасажирку'), sx, sy - height * 2, 0xAAFFFFFF)
                end
                if isKeyDown(0x02) and dist <= 20.0 then
                    clickWarpJumpIntoCar(car)
                    showClickWarpCursor(false)
                    removeClickWarpMarker()
                    return
                end
            end
        end

        if isKeyDown(0x01) and dist <= 20.0 then
            if isCharInAnyCar(PLAYER_PED) then
                clickWarpRotateCar(storeCarCharIsInNoSave(PLAYER_PED), ground.normal)
                px = px - n[1] * 1.8
                py = py - n[2] * 1.8
                pz = pz - 0.8
            end
            clickWarpTeleport(px, py, pz)
            showClickWarpCursor(false)
            removeClickWarpMarker()
            while isKeyDown(0x01) do wait(0) end
        end
    end

    local function abortThread()
        if clickWarpThread then
            pcall(function() clickWarpThread:terminate() end)
            clickWarpThread = nil
        end
    end

    local function shutdown()
        abortThread()
        if clickWarpCursor then showClickWarpCursor(false) end
        removeClickWarpMarker()
        if clickWarpFont then pcall(renderReleaseFont, clickWarpFont); clickWarpFont = nil end
        if clickWarpFont2 then pcall(renderReleaseFont, clickWarpFont2); clickWarpFont2 = nil end
    end

    return {
        tick = updateClickWarp,
        abortThread = abortThread,
        shutdown = shutdown,
        setActive = function(active)
            if active then showClickWarpCursor(true) else showClickWarpCursor(false); removeClickWarpMarker(); abortThread() end
        end,
        isActive = function() return clickWarpCursor end
    }
end)()

-- ============================================================================
-- ANTI-RADAR / ANTI-FINE / ANTI-CARSKILL
-- Оригинальный автор исходника: vegas (Comfort drive for ARZ).
-- ============================================================================
local function rightSpeed(x, y, z)
    return math.sqrt(x*x + y*y + z*z) * 180
end

local function addDebuf(value)
    return value > 0 and value - 0.03 or value + 0.03
end

local function antiRadarVehicleSync(data)
    if not ui.antiRadar[0] then
        antiRadarNopSpeed = false
        return
    end
    antiRadarNopSpeed = false
    for _, radar in pairs(radarPoints) do
        local dist = getDistanceBetweenCoords3d(data.position.x, data.position.y, data.position.z,
            radar.pos.x, radar.pos.y, radar.pos.z)
        if dist < 95 then
            antiRadarNopSpeed = true
            if dist < 90 then
                local speed = rightSpeed(data.moveSpeed.x, data.moveSpeed.y, data.moveSpeed.z)
                if speed > 118 then
                    local guard = 0
                    repeat
                        data.moveSpeed.x = addDebuf(data.moveSpeed.x)
                        data.moveSpeed.y = addDebuf(data.moveSpeed.y)
                        speed = rightSpeed(data.moveSpeed.x, data.moveSpeed.y, data.moveSpeed.z)
                        guard = guard + 1
                    until speed < 118 or guard > 500
                end
            end
            break
        end
    end
end

-- ============================================================================
-- [CHARACTER / CLEAR ANIM / INPUT + LOGIC]
-- MOON CLEARANIM
-- Оригинальный автор исходника: ASKIT (Moon ClearAnim).
-- ============================================================================
local function runClearAnim()
    -- Все клавиши опрашиваются постоянно; общая система поглощает нажатия,
    -- сделанные при запрещённых условиях, и требует отпустить клавишу.
    local clearStandPressed = keybindJustPressed("clearStand")
    local clearVehiclePressed = keybindJustPressed("clearVehicle")
    local clearFreezePressed = keybindJustPressed("clearFreeze")
    if clearStandPressed and ui.clearStand[0] and not isCharInAnyCar(PLAYER_PED) then
        clearCharTasksImmediately(PLAYER_PED)
        setPlayerControl(PLAYER_HANDLE, true)
        freezeCharPosition(PLAYER_PED, false)
        restoreCameraJumpcut()
    end
    if clearVehiclePressed and ui.clearVehicle[0] and isCharInAnyCar(PLAYER_PED) then
        clearCharTasksImmediately(PLAYER_PED)
        setPlayerControl(PLAYER_HANDLE, true)
        freezeCharPosition(PLAYER_PED, false)
        restoreCameraJumpcut()
    end
    if clearFreezePressed and ui.clearFreeze[0] and not isCharInAnyCar(PLAYER_PED) then
        clearFreezeToggle = not clearFreezeToggle
        freezeCharPosition(PLAYER_PED, clearFreezeToggle)
    end
end


-- ============================================================================
-- [COMBAT / SKELETAL WALLHACK / INPUT + DRAW]
-- SKELETAL WALLHACK
-- Отрисовка скелета и управление серверными никами.
-- ============================================================================
local function updateWallhack()
    if not ui.wallhack[0] then
        wallhackEnabled = false
        skeletalWH.setNames(false)
        return
    end

    if capture == 'wallhack' then
        wallhackEnabled = false
        skeletalWH.setNames(false)
        return
    end

    if wallhackWaitForRelease then
        if not keybindDown('wallhack') then wallhackWaitForRelease = false end
        wallhackEnabled = false
        skeletalWH.setNames(false)
        return
    end

    -- Клавиатурная активация проходит только через общий keyActivationAllowed().
    -- Состояние, включённое мышкой в главном меню, не зависит от блокировок клавиш.
    local wallhackKeyPressed = keybindJustPressed('wallhack')
    if ui.mainWallHackActive and keys.wallhack and #keys.wallhack > 0
        and wallhackKeyPressed then
        ui.mainWallHackActive = false
        wallhackEnabled = false
    elseif ui.mainWallHackActive then
        wallhackEnabled = true
    else
        if not keys.wallhack or #keys.wallhack == 0 then
            wallhackEnabled = true
        elseif ui.wallhackMode[0] == 0 then
            wallhackEnabled = keybindActivationDown('wallhack')
        elseif wallhackKeyPressed then
            wallhackEnabled = not wallhackEnabled
        end
    end

    -- Ники сервера включаются вместе с WH; в режиме bones остаётся только скелет.
    skeletalWH.setNames(wallhackEnabled and skeletalWH.getMode() ~= 'bones')
end

-- Управление по той же схеме, что и GM Car:
-- галочка меню разрешает функцию, клавиша переключает её активное состояние.
-- Если клавиша не назначена, функция работает напрямую от галочки меню.
function updateEngineOffKey()
    local keyPressed = keybindJustPressed('engineOff')
    if not ui.engineOff[0] then
        engineOffActive = false
        return
    end

    if not keys.engineOff or #keys.engineOff == 0 then
        engineOffActive = true
        return
    end

    if capture == 'engineOff' then return end

    if keyPressed then
        engineOffActive = not engineOffActive
    end
end

function ui.drawEngineOffStatus()
    if not ui.engineOff[0] or not engineOffActive then return end
    local sw, sh = getScreenResolution()
    local label = cp('Езда с выкл. двигателем включена')
    local width = renderGetFontDrawTextLength(statusFont, label)
    renderFontDrawText(statusFont, label, (sw - width) / 2, sh * 0.72, 0xFF65E6A5, 0xC0000000)
end

-- Пустая клавиша Anti-Mask означает управление только галочкой меню.
function updateAntiMaskKey()
    if capture == 'antiMask' then return end
    if not keys.antiMask or #keys.antiMask == 0 then return end

    if keybindJustPressed('antiMask') then
        ui.antiMask[0] = not ui.antiMask[0]
        cfg.main.antiMask = ui.antiMask[0]
        save()
        local state = ui.antiMask[0] and '{00AA00}ВКЛЮЧЕНА' or '{AA0000}ВЫКЛЮЧЕНА'
        sampAddChatMessage(cp('[UberTools] Анти-маска: ' .. state), 0xFF8BE9FD)
    end
end

-- ----------------------------------------------------------------------------
-- [COMBAT / ANTI-MASK / NETWORK EVENTS + RESTORE]
-- ANTI-MASK
-- Игроки в маске (альфа цвета 0-4) скрыты на радаре. Функция возвращает им
-- видимый цвет на мини-карте.
-- Исходный скрипт: anti-mask by ШPEK (blast.hk/threads/36700).
-- Включение/выключение: галочка в меню или /mmap.
-- ----------------------------------------------------------------------------
addons.antiMask = (function()
    local M = {}
    local VISIBLE_ALPHA = 0xAA

    local function explodeRgba(rgba)
        local r = bit.band(bit.rshift(rgba, 24), 0xFF)
        local g = bit.band(bit.rshift(rgba, 16), 0xFF)
        local b = bit.band(bit.rshift(rgba, 8), 0xFF)
        local a = bit.band(rgba, 0xFF)
        return r, g, b, a
    end

    local function joinRgba(r, g, b, a)
        local rgba = a
        rgba = bit.bor(rgba, bit.lshift(b, 8))
        rgba = bit.bor(rgba, bit.lshift(g, 16))
        rgba = bit.bor(rgba, bit.lshift(r, 24))
        return rgba
    end

    local function isMasked(alpha)
        return alpha >= 0 and alpha <= 4
    end

    -- Эмулируем RPC SetPlayerColor (72) с видимым цветом.
    local function setPlayerColor(id, color)
        local bs = raknetNewBitStream()
        raknetBitStreamWriteInt16(bs, id)
        raknetBitStreamWriteInt32(bs, color)
        raknetEmulRpcReceiveBitStream(72, bs)
        raknetDeleteBitStream(bs)
    end

    -- Игрок появился в зоне стрима уже в маске: подменяем цвет в пакете.
    -- Возвращает таблицу параметров для samp.events или nil, если менять нечего.
    function M.onPlayerStreamIn(playerId, team, model, position, rotation, color, fightingStyle)
        if not ui.antiMask[0] then return nil end
        local r, g, b, a = explodeRgba(color)
        if isMasked(a) then
            return {playerId, team, model, position, rotation, joinRgba(r, g, b, VISIBLE_ALPHA), fightingStyle}
        end
        return nil
    end

    -- Игрок надел маску: блокируем исходный цвет и ставим видимый.
    function M.onSetPlayerColor(playerId, color)
        if not ui.antiMask[0] then return nil end
        local r, g, b, a = explodeRgba(color)
        if isMasked(a) then
            setPlayerColor(playerId, joinRgba(r, g, b, VISIBLE_ALPHA))
            return false
        end
        return nil
    end

    function M.toggleCommand()
        ui.antiMask[0] = not ui.antiMask[0]
        cfg.main.antiMask = ui.antiMask[0]
        save()
        local state = ui.antiMask[0] and '{00AA00}ВКЛЮЧЕНА' or '{AA0000}ВЫКЛЮЧЕНА'
        sampAddChatMessage(cp('[UberTools] Анти-маска: ' .. state), 0xFF8BE9FD)
    end

    return M
end)()

-- ----------------------------------------------------------------------------
-- [UTILITY / INTENTIONAL KICK / TRIGGER + COMMAND]
-- INTENTIONAL KICK
-- Выдаёт оружие M4 на 9999 патронов (в машине и пешком).
-- Исходный скрипт: Intentional Kick for arizona rp V1 by BUBN.
-- Вызов: назначенная клавиша (по умолчанию не задана), /ikick или кнопка в меню.
-- ----------------------------------------------------------------------------
addons.intentionalKick = (function()
    local M = {}

    local WEAPON_ID = 31    -- 31 = M4
    local AMMO      = 9999

    function M.trigger()
        local model = getWeapontypeModel(WEAPON_ID)
        requestModel(model)
        loadAllModelsNow()
        giveWeaponToChar(PLAYER_PED, WEAPON_ID, AMMO)
        setCurrentCharWeapon(PLAYER_PED, WEAPON_ID)
        markModelAsNoLongerNeeded(model)
    end

    function M.tick()
        if keybindJustPressed('intentionalKick') then
            local reasons = {}
            if ui.show[0] then reasons[#reasons + 1] = 'ui.show' end
            if isSampfuncsConsoleActive() then reasons[#reasons + 1] = 'sfConsole' end

            if #reasons == 0 then
                M.trigger()
            else
                sampAddChatMessage('[IKick] blocked by: ' .. table.concat(reasons, ', '), 0xFFAAAAAA)
            end
        end
    end

    return M
end)()

-- ----------------------------------------------------------------------------
-- [UTILITY / CRASHME / TRIGGER + CLEANUP]
-- CRASHME
-- Принудительный краш игры (readMemory по нулевому адресу).
-- Вызов: назначенная клавиша (по умолчанию не задана), /crashme или кнопка в меню.
-- ----------------------------------------------------------------------------
addons.crashMe = (function()
    local M = {}

    pcall(ffi.cdef, [[
        void* GetCurrentProcess(void);
        int TerminateProcess(void* hProcess, unsigned int uExitCode);
    ]])

    local function controlAvailable()
        return not ui.show[0] and not capture and not isSampfuncsConsoleActive()
    end

    function M.crash()
        -- Перед крашем сохраняем настройки, чтобы они не потерялись.
        pcall(syncConfig)
        pcall(save)
        -- readMemory(0, 1, 1) из потока скрипта moonloader перехватывает и превращает
        -- в ошибку Lua (скрипт умирает, игра остаётся). Поэтому завершаем процесс игры
        -- напрямую: соединение с сервером обрывается без выхода, как при настоящем краше.
        local ok = pcall(function()
            ffi.C.TerminateProcess(ffi.C.GetCurrentProcess(), 0)
        end)
        if not ok then pcall(readMemory, 0, 1, 1) end -- запасной вариант
    end

    function M.tick()
        if keybindJustPressed('crashMe') and controlAvailable() then M.crash() end
    end

    return M
end)()

-- [EVENTS / REGISTER] Все event-handler'ы регистрируются централизованно.
local function registerUberToolsEvents()
    -- [EVENTS / SHARED] Обработчики событий SA-MP и Windows для подключённых модулей.
-- Обработчики событий для дополнительных функций.
    sampev.onSendPlayerSync = function(data)
        movementExtras.onSendPlayerSync(data)
    end

    sampev.onSendVehicleSync = function(data)
        antiRadarVehicleSync(data)
    end

    sampev.onSendVehicleDestroyed = function(id)
        if ui.antiFine[0] then
            local currentVehicle = getCarCharIsUsing(PLAYER_PED)
            if currentVehicle ~= -1 or ownedVehicles[id] then
                return false
            end
        end
    end

    sampev.onSendVehicleDamaged = function(id, panel, door, light, tires)
        if antiCarskillMode ~= -1 then return false end
    end

    sampev.onSetVehicleVelocity = function(turn, vector)
        if antiRadarNopSpeed then return false end
        if antiCarskillMode == 0 then
            local currentVehicle = getCarCharIsUsing(PLAYER_PED)
            if currentVehicle ~= -1
                and getCarSpeed(currentVehicle) * 3.6 > rightSpeed(vector.x, vector.y, vector.z) then
                return false
            end
        end
    end

    sampev.onCreate3DText = function(id, color, position, dist, testLOS, attachedPlayerId, attachedVehicleId, text)
        addons.delStream.onCreateLabel(id)
        if u8(text):find('Радар%s*Максимальная скорость') then
            table.insert(radarPoints, {id = id, pos = {x = position.x, y = position.y, z = position.z}})
        end
    end

    sampev.onRemove3DTextLabel = function(id)
        addons.delStream.onRemoveLabel(id)
        for i, radar in ipairs(radarPoints) do
            if id == radar.id then table.remove(radarPoints, i); break end
        end
    end

    sampev.onShowDialog = function(id, style, title, button1, button2, text)
        scoreboard.onEvent('onShowDialog', id, style, title, button1, button2, text)
        if title == '{BFBBBA}Мой транспорт' then
            for vehicleId in pairs(ownedVehicles) do
                ownedVehicles[vehicleId] = nil
            end
            for line in text:gmatch('[^\\n]+') do
                local vehicleId = line:gsub('%s+$', ''):match('^.+%((%d+)%)$')
                if vehicleId then ownedVehicles[tonumber(vehicleId)] = true end
            end
        end
    end

    sampev.onPlayerStreamIn = function(playerId, team, model, position, rotation, color, fightingStyle)
        playerWatch.onPlayerStreamIn(playerId)
        local result = addons.delStream.onPlayerStreamIn(playerId, position)
        if result == false then return false end
        return addons.antiMask.onPlayerStreamIn(playerId, team, model, position, rotation, color, fightingStyle)
    end

    sampev.onPlayerStreamOut = function(playerId)
        playerWatch.onPlayerStreamOut(playerId)
    end

    sampev.onPlayerJoin = function(playerId, color, isNpc, nickname)
        scoreboard.onEvent('onPlayerJoin', playerId, color, isNpc, nickname)
    end

    sampev.onRequestClassResponse = function(...)
        scoreboard.onEvent('onRequestClassResponse', ...)
    end

    sampev.onPlayerQuit = function(playerId, reason)
        scoreboard.onEvent('onPlayerQuit', playerId, reason)
        playerWatch.onPlayerQuit(playerId)
    end

    sampev.onPlayerChatBubble = function(playerId, color, distance, duration, text)
        playerWatch.onPlayerChatBubble(playerId, color, distance, duration, text)
    end

    sampev.onSendSpawn = function()
        playerWatch.onSendSpawn()
    end

    sampev.onSetPlayerColor = function(playerId, color)
        return addons.antiMask.onSetPlayerColor(playerId, color)
    end

    sampev.onCreateObject = function(id, data)
        local ok, result = pcall(addons.delStream.onCreateObject, id, data)
        if ok then return result end
    end

    sampev.onDestroyObject = function(id)
        pcall(addons.delStream.onDestroyObject, id)
    end

    -- ClickWarp: отменяем отложенную посадку при очистке анимации игрока.
    sampev.onClearPlayerAnimation = function(id)
        local found, playerId = sampGetPlayerIdByCharHandle(PLAYER_PED)
        if found then clickWarp.abortThread() end
    end


    -- FullProtect: блокировка серверного обновления здоровья транспорта,
    -- как в исходном скрипте.
    sampev.onSetVehicleHealth = function(vehicleId, health)
        if ui.god[0] and godActive and ui.full[0] then
            return false
        end
    end

    sampev.onSendRpc = function(rpcId, bs)
        if rpcId == 154 or rpcId == 26 then
            cameraLockMode, cameraLockVehicle = 0, nil
            restoreCamera()
        end
    end

    sampev.onServerMessage = function(color, text)
        scoreboard.onEvent('onServerMessage', color, text)
        addons.autoBreak.processChatText(text)
        return antiLomka.onMessage(color, text)
    end

    sampev.onChatMessage = function(playerId, text)
        addons.autoBreak.processChatText(text)
    end

    sampev.onSetPlayerDrunk = function(drunkLevel)
        return antiLomka.onDrunk(drunkLevel)
    end

    -- onSetWeather делят Погода/Время и Анти-ломка: блокируем, если любая из функций просит.
    sampev.onSetWeather = function(weatherId)
        local climateResult = climate.onWeather(weatherId)
        local lomkaResult = antiLomka.onWeather(weatherId)
        if climateResult == false or lomkaResult == false then return false end
    end

    sampev.onSetPlayerTime = function(hour, minute)
        return climate.onTime(hour)
    end

    sampev.onSetWorldTime = function(hour)
        return climate.onTime(hour)
    end

    sampev.onSetInterior = function(interiorId)
        climate.onInterior(interiorId)
    end

    addEventHandler('onWindowMessage', acWindowMessage)
    addEventHandler('onWindowMessage', mouseMacros.onWindowMessage)
    cc.init()
    addons.testDrive.init()
    addons.autoBreak.registerCommands()
    sampRegisterChatCommand('w', function()
        ui.flatTires[0] = not ui.flatTires[0]
        if not ui.flatTires[0] then flatTiresActive = false end
        syncConfig()
        save()
    end)
    sampRegisterChatCommand('clicker',function() if ac.running then acStop() else ui.show[0]=true; menuPage='autoclicker' end end)
    sampRegisterChatCommand('ubertools', function()
        ui.show[0] = not ui.show[0]
    end)
    sampRegisterChatCommand('vgo', heliAutopilot.start)
    -- Совместимость с командами оригинального Heli Auto-Pilot.
    sampRegisterChatCommand('h.go', heliAutopilot.start)
    sampRegisterChatCommand('h.speed', heliAutopilot.setSpeed)
    sampRegisterChatCommand('h.drawLines', heliAutopilot.toggleLines)
    sampRegisterChatCommand('admg', damager.command)
    sampRegisterChatCommand('carinfo', addons.carInfo.toggle)
	    sampRegisterChatCommand('mmap', addons.antiMask.toggleCommand)
		sampRegisterChatCommand('ikick', addons.intentionalKick.trigger)
		sampRegisterChatCommand('crashme', addons.crashMe.crash)
    sampRegisterChatCommand('carinfoupd', function()
        addons.vehicles.reloadNames(true)
        sampAddChatMessage(cp('[UberTools] Обновляю базу названий транспорта...'), 0xFF8BE9FD)
    end)
    sampRegisterChatCommand('testdrive', addons.testDrive.command)
    sampRegisterChatCommand('tdstop', addons.testDrive.stopCommand)
    sampRegisterChatCommand('dels', addons.delStream.toggleCommand)
    sampRegisterChatCommand('delid', addons.delStream.idCommand)
    sampRegisterChatCommand('delback', addons.delStream.restoreCommand)
    sampRegisterChatCommand('st', climate.cmdTime)
    sampRegisterChatCommand('sw', climate.cmdWeather)
    sampRegisterChatCommand('bt', climate.cmdToggleTime)
    sampRegisterChatCommand('bw', climate.cmdToggleWeather)
    sampRegisterChatCommand('antilomka', function()
        ui.antiLomka[0] = not ui.antiLomka[0]
        cfg.main.antiLomka = ui.antiLomka[0]
        save()
        sampAddChatMessage(cp('[UberTools] Анти-ломка: ' .. (ui.antiLomka[0] and 'ON' or 'OFF')), 0xFF8BE9FD)
    end)
    loadFishEyeConfig()
    updateWallhack()
    sampRegisterChatCommand('skeletal', function(param)
        param = tostring(param or ''):lower()
        if param ~= 'bones' and param ~= 'names' and param ~= 'all' then
            sampAddChatMessage(cp('[UberTools] Использование: /skeletal bones | names | all'), 0xFF8BE9FD)
            return
        end
        skeletalWH.setMode(param)
        skeletalWH.setNames(wallhackEnabled and param ~= 'bones')
        sampAddChatMessage(cp('[UberTools] Режим Skeletal WH: ' .. param), 0xFF8BE9FD)
    end)
    sampRegisterChatCommand('camm', function()
        setFishEyeEnabled(not fishEyeEnabled)
    end)
    sampRegisterChatCommand('fisheye', function()
        setFishEyeEnabled(not fishEyeEnabled)
    end)
    sampRegisterChatCommand('fov', function(arg)
        local value = tonumber(arg)
        if not value then
            msg('Использование: /fov [20-150]. Сейчас: ' .. tostring(currentFov))
            return
        end
        if value < 20 or value > 150 then
            msg('Znachenie dolzhno byt ot 20 do 150')
            return
        end
        currentFov = value
        ui.fishEyeFov[0] = value
        saveFishEyeConfig()
        msg('FOV izmenen na ' .. tostring(value))
    end)
    sampRegisterChatCommand('fee_help', showFishEyeHelp)
    sampRegisterChatCommand('atr', function()
        attachTrailerActive = not attachTrailerActive
        attachTrailerTarget = nil
        sampAddChatMessage(cp('[UberTools] AttachTrailer: ' .. (attachTrailerActive and 'ON' or 'OFF')), 0xFF8BE9FD)
    end)

    sampAddChatMessage(cp('[UberTools] Загружен. Меню: /ubertools или F10 по умолчанию'), 0xFF8BE9FD)

end

-- ============================================================================
-- ЦИКЛ ОБНОВЛЕНИЯ: отдельные этапы вместо одной большой функции.
-- Порядок вызовов сохранён, чтобы не менять поведение существующих функций.
-- ============================================================================
-- [FRAME SCHEDULER / STAGES] Каждый этап отвечает только за свою группу обновлений.
local frameUpdate = {}

-- ОБЩИЙ ВВОД: меню, захват клавиш и базовые функции движения/транспорта.
function frameUpdate.inputAndMovement()
    cc.tick()
    scoreboard.handleHotkey()
    if keybindJustPressed("menu") then
        ui.show[0] = not ui.show[0]
        if ui.show[0] then menuPage = 'home' end
    end

    if capture then
        -- Пока ЛКМ зажата над меню, ImGui забирает клавиатуру и isKeyDown её не видит.
        -- Только в этом случае дополнительно читаем клавиши напрямую из Windows.
        local lmbHeld = inputKeyDown(0x01)
        local function captureKeyDown(key)
            if inputKeyDown(key) then return true end
            return lmbHeld and key >= 0x08
                and bit.band(tonumber(ffi.C.UT_GetAsyncKeyState(key)) or 0, 0x8000) ~= 0
        end
        local anyDown = false
        for key = 1, 255 do
            local down = captureKeyDown(key)
            if down then anyDown = true end
        end

        -- Не записываем ЛКМ, которой пользователь нажал кнопку назначения.
        -- Сначала ждём полного отпускания мыши/клавиатуры, затем начинаем захват.
        if captureIgnoreUntilRelease then
            if not anyDown then captureIgnoreUntilRelease = false end
        else
            for key = 1, 255 do
                if captureKeyDown(key) then
                    if not captureKeys[key] then
                        captureKeys[key] = true
                        captureSawKey = true
                    end
                end
            end
        end

        if captureSawKey and not anyDown then
            local bind = {}
            -- Правый Alt на раскладках с AltGr (например, украинской) Windows
            -- передаёт вместе с «фантомным» левым Ctrl. Убираем его из сочетания.
            if captureKeys[0xA5] then
                captureKeys[0xA2] = nil
                if not captureKeys[0xA3] then captureKeys[0x11] = nil end
            end
            -- Windows reports generic modifier VKs together with side-specific VKs.
            -- Keep only the side-specific key when both are present (Alt + Left Alt, etc.).
            local hasLeftAlt, hasRightAlt = captureKeys[0xA4], captureKeys[0xA5]
            local hasLeftCtrl, hasRightCtrl = captureKeys[0xA2], captureKeys[0xA3]
            local hasLeftShift, hasRightShift = captureKeys[0xA0], captureKeys[0xA1]
            if captureKeys[0x12] and not hasLeftAlt and not hasRightAlt then bind[#bind + 1] = 0x12 end
            if captureKeys[0x11] and not hasLeftCtrl and not hasRightCtrl then bind[#bind + 1] = 0x11 end
            if captureKeys[0x10] and not hasLeftShift and not hasRightShift then bind[#bind + 1] = 0x10 end
            for _, key in ipairs({0xA4, 0xA5, 0xA2, 0xA3, 0xA0, 0xA1}) do
                if captureKeys[key] then bind[#bind + 1] = key end
            end
            for key = 1, 255 do
                if captureKeys[key] and key ~= 0x12 and key ~= 0x11 and key ~= 0x10
                    and key ~= 0xA4 and key ~= 0xA5 and key ~= 0xA2 and key ~= 0xA3
                    and key ~= 0xA0 and key ~= 0xA1 then bind[#bind + 1] = key end
            end
            if capture == 'wallhack' then wallhackWaitForRelease = true end
            keys[capture] = bind
            -- Щелчок от отпущенной ЛКМ может дойти до меню чуть позже сохранения.
            if captureKeys[0x01] and #bind > 1 then
                keyPressedState.captureClickBlockedUntil = os.clock() + 0.25
            end
            keyPressedState[capture] = false
            keyPressedState.blockedUntilRelease[capture] = nil
            syncConfig()
            capture, captureKeys, captureSawKey = nil, {}, false
            captureIgnoreUntilRelease = false
        end
    end

    local godKeyPressed = keybindJustPressed('god')
    if godKeyPressed and ui.god[0] then
        godActive = not godActive
        if inVehicle() then applyVehicleGodMode(currentCar()) end
    end

    -- Пустой бинд: GM работает, пока стоит галочка.
    if ui.god[0] and (not keys.god or #keys.god == 0) and not godActive then
        godActive = true
        if inVehicle() then applyVehicleGodMode(currentCar()) end
    end

    movementExtras.tick()
    rapidFire.tick()
    airBrake.update()
    ui.drawAirBrakeStatus()
    updateVehicleFunctions()
    -- ClickWarp: один кадр обработки курсора/телепортации.
    clickWarp.tick()
    runClearAnim()
    -- Автокликер мини-игры отправляет нажатие каждый кадр, пока открыт Clicker.
    updateClicker()
    -- Один снимок времени для функций, которым нужен таймер в этой части кадра.
    local frameNow = os.clock()
    -- Один снимок состояния автомобиля используется всеми функциями ниже.
    -- Это убирает повторные isCharInAnyCar/storeCarCharIsInNoSave в одном кадре.
    local vehicleCar = currentCar()
    updateNoFuckingProps(vehicleCar, frameNow)
    updateSoftCarFlip(vehicleCar)
    updateAttachTrailer(vehicleCar)
    updateNoCollisionCar(vehicleCar)
    ui.drawNoCollisionStatus()
    ui.drawFlatTiresStatus()
    ui.drawGodCarStatus()
    extraVehicleActions.update(vehicleCar)
    -- PlayerWatch имеет приоритет над Camera Lock, чтобы ручной режим
    -- не терял установленную камеру на следующем кадре.
    if not playerWatch.isWatching() then updateCarCameraLock() end
    updateFishEye()
    updateWallhack()
end

-- ПОМОЩНИК ПО СТРЕЛЬБЕ: клавиши выбора игроков, фиксация и обновление списка.
function frameUpdate.shooting()
    -- Эти клавиши обрабатываются каждый кадр, а не раз в 200 мс при сканировании списка.
    -- Ограничения для этих клавиш проверяются общей системой активации.
    local shootingPlayersPressed = keybindJustPressed('shootingPlayers')
    local shootingLockPressed = keybindJustPressed('shootingLock')
    -- Клавиши списка игроков и фиксации доступны только при включённом помощнике стрельбы.
    local shootingAssistantEnabled = shooting.aim[0] and shooting.lockEnabled[0]
    if not shootingAssistantEnabled then
        shootingExtra.windowOpen[0] = false
        shootingLockedPed = nil
    end
    if shootingAssistantEnabled and shootingPlayersPressed then
        shootingExtra.windowOpen[0] = not shootingExtra.windowOpen[0]
    end
    if shootingAssistantEnabled and shootingLockPressed then
        local selected
        if isKeyDown(vkeys.VK_RBUTTON) then
            selected = shootingExtra.findCrosshairPlayer()
            if not selected then
                shootingExtra.notify('Под прицелом нет доступного игрока')
            end
        else
            selected = shootingExtra.playerList[1]
        end
        if selected then
            if shootingLockedPed == selected.ped then
                shootingLockedPed = nil
                shootingExtra.notify('Фиксация цели снята')
            else
                shootingLockedPed = selected.ped
                shootingExtra.notify('Цель выбрана: ' .. selected.nick)
            end
        elseif not isKeyDown(vkeys.VK_RBUTTON) then
            shootingExtra.notify('Нет игроков в заданном радиусе')
        end
    end
    shootingExtra.refreshPlayerList()
    shootingUpdate()
end

-- ОСТАЛЬНЫЕ ФУНКЦИИ: двигатель, WallHack, дополнения и игровые переключатели.
function frameUpdate.features()
    addons.autoBreak.tick()
    playerWatch.tick()
    playerWatch.drawChat()
    playerWatch.drawBubbles()
    updateEngineOffKey()
    if ui.engineOff[0] and engineOffActive and inVehicle() then
        switchCarEngine(currentCar(), true)
    end
    ui.drawEngineOffStatus()
    shootingDrawStatus()
    shootingExtra.drawLockNotice()
    skeletalWH.drawBones()
    skeletalWH.drawStatus()
    updateAntiMaskKey()
    heliAutopilot.update()
    antiLomka.tick()
    suicide.tick()
    mouseMacros.tick()
    addons.carInfo.tick()
    addons.testDrive.tick()
    addons.delStream.tick()
    addons.intentionalKick.tick()
    addons.crashMe.tick()
    cc.draw(ui.show[0] and menuPage == 'copchase')

    local flatTiresKeyPressed = keybindJustPressed('flatTires')
    if not ui.flatTires[0] then
        flatTiresActive = false
    elseif keys.flatTires and #keys.flatTires > 0 then
        if flatTiresKeyPressed then
            flatTiresActive = not flatTiresActive
        end
    else
        flatTiresActive = true
    end
    extra.setTires(flatTiresActive)
    if flatTiresActive ~= flatTiresLastReported then
        flatTiresNoticeText = flatTiresActive
            and 'НОРМ ЕЗДА С ПРОБИТЫМИ ШИНАМИ  |  АКТИВИРОВАНА'
            or 'НОРМ ЕЗДА С ПРОБИТЫМИ ШИНАМИ  |  ДЕАКТИВИРОВАНА'
        flatTiresNoticeUntil = os.clock() + 2.0
        flatTiresLastReported = flatTiresActive
    end

    local swapPressed = keybindJustPressed("reload")
    if swapPressed and ui.reloadWeapon[0] and not ui.reloadPaused and not ui.show[0] then extra.swap(ui.swapDelay[0]) end
    if ui.autoSwap[0] and not ui.show[0] then
        extra.autoSwap(ui.autoSwapFrom[0], ui.autoSwapTo[0], ui.autoSwapAmmo[0], ui.swapDelay[0])
    end

    if rampObject and os.clock() >= rampDeleteAt then
        removeRamp()
    end
end

-- СБРОС СОСТОЯНИЯ ПРИ ВЫХОДЕ ИЗ МАШИНЫ.
function frameUpdate.cleanup()
    -- При выходе из машины сбрасываем AirBrake, чтобы не оставить
    -- персонажа/транспорт в некорректном состоянии.
    if airBrake.active and not inVehicle() and lastCar then
        airBrake.reset()
    end
    lastCar = currentCar()
end


-- [EVENTS / SCOREBOARD] Перехват только назначенной клавиши Scoreboard и Escape.
function onWindowMessage(msg, wparam, lparam)
    if scoreboard and scoreboard.onWindowMessage then scoreboard.onWindowMessage(msg, wparam, lparam) end
end

-- [CORE / FRAME SCHEDULER] Общая точка вызова покадровых этапов.
local function updateUberToolsFrame()
    frameUpdate.inputAndMovement()
    frameUpdate.shooting()
    frameUpdate.features()
    frameUpdate.cleanup()
end
-- [CORE / LIFECYCLE] Инициализация, регистрация модулей и главный цикл.
function main()
    repeat wait(100) until isSampAvailable()
    -- Инициализация только один раз: повторный запуск main() не должен заново
    -- регистрировать команды и обработчики.
    if not uberToolsInitialized then
        uberToolsInitialized = true
        math.randomseed(os.time())
        shootingRefreshLists()
        shootingExtra.loadFriends()
        registerUberToolsEvents()
        playerWatch.init()
        scoreboard.start()
    else
        -- Диагностика: записываем в лог, откуда пришёл повторный запуск.
        print('[диагностика] повторный запуск main()\n' .. debug.traceback())
    end
    while true do
        wait(0)
        updateUberToolsFrame()
    end
end


-- [CORE / LIFECYCLE / CLEANUP] Единая очистка модулей при выгрузке скрипта.
function onScriptTerminate(script, quitGame)
    if script == thisScript() then
        if cameraLockMode ~= 0 then pcall(restoreCamera) end
        pcall(movementExtras.shutdown)
        pcall(heliAutopilot.shutdown)
        pcall(rapidFire.shutdown)
        -- ClickWarp: закрыть курсор и удалить временный маркер при выгрузке.
        pcall(clickWarp.shutdown)
        if noCollisionTarget and doesVehicleExist(noCollisionTarget) then pcall(setCarCollision, noCollisionTarget, true) end
        if ac.running then acStop('Скрипт выгружается.') else acRelease() end
        pcall(cc.shutdown)
        pcall(extra.shutdown)
        pcall(mouseMacros.shutdown)
        pcall(skeletalWH.setNames, false)
        pcall(damager.shutdown)
        pcall(addons.testDrive.shutdown)
        pcall(addons.carInfo.shutdown)
        pcall(addons.delStream.shutdown)
        pcall(playerWatch.shutdown)
        pcall(scoreboard.shutdown, script, quitGame)
        noCollisionTarget = nil
        if statusFont then pcall(renderReleaseFont, statusFont); statusFont = nil end
    end
end
