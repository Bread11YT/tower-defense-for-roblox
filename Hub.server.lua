-- Script (обычный Script, не ModuleScript) (НОВЫЙ)
-- Куда положить: ServerScriptService
-- Название скрипта: Hub
-- Киберпанк-хаб: платформа над неоновым городом, портал на арену, табло и витрины.
-- Всё строится кодом, результат виден только после нажатия Play.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Theme = require(ReplicatedStorage:WaitForChild("Theme"))

----------------------------------------------------------------------
-- Настройки
----------------------------------------------------------------------

local ORIGIN = Config.Hub.Position -- центр пола хаба
local RADIUS = 60 -- радиус платформы
local BUILDING_COUNT = 70
local CAR_COUNT = 10

local BLOCK = Enum.PartType.Block
local BALL = Enum.PartType.Ball
local CYLINDER = Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- ставит цилиндр вертикально

local DARK = Color3.fromRGB(20, 18, 40)
local FLOOR_COLOR = Color3.fromRGB(14, 10, 30)
local WHITE = Color3.new(1, 1, 1)
local NEON = { Theme.Cyan, Theme.Magenta, Theme.Yellow, Theme.Purple }

local ENEMY_ORDER = { "Basic", "Fast", "Tank", "Boss" }
local ENEMY_NAMES = { Basic = "Дрон", Fast = "Спринтер", Tank = "Танк", Boss = "Босс" }

----------------------------------------------------------------------
-- Старые точки появления выключаем (первую запоминаем: это вход на арену)
----------------------------------------------------------------------

local arenaSpawn = nil

local function disableOldSpawn(object)
	if object:IsA("SpawnLocation") and object.Name ~= "HubSpawn" then
		arenaSpawn = arenaSpawn or object
		object.Enabled = false
	end
end

for _, object in ipairs(workspace:GetDescendants()) do
	disableOldSpawn(object)
end

----------------------------------------------------------------------
-- Кнопка "В хаб" из интерфейса
----------------------------------------------------------------------

local remotes = Instance.new("Folder")
remotes.Name = "HubRemotes"

local returnRemote = Instance.new("RemoteEvent")
returnRemote.Name = "ReturnToHub"
returnRemote.Parent = remotes

local settingsRemote = Instance.new("RemoteEvent")
settingsRemote.Name = "SetSettings"
settingsRemote.Parent = remotes

workspace:SetAttribute("Difficulty", Config.DefaultDifficulty)
workspace:SetAttribute("Mode", Config.DefaultMode)
workspace:SetAttribute("SettingsLocked", false)
remotes.Parent = ReplicatedStorage

----------------------------------------------------------------------
-- Помощники для постройки
----------------------------------------------------------------------

local hub = Instance.new("Folder")
hub.Name = "Hub"
hub.Parent = workspace

-- Точка относительно центра пола
local function at(x, y, z)
	return ORIGIN + Vector3.new(x, y, z)
end

local function newPart(parent, shape, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function neon(size, cframe, color, shape)
	local part = newPart(hub, shape or BLOCK, size, cframe, color, Enum.Material.Neon)
	part.CastShadow = false
	return part
end

local function addLight(part, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
end

-- Плоскость с интерфейсом на передней грани детали.
-- Текст с TextScaled не бывает выше 100 пикселей, поэтому для крупных надписей pixelsPerStud меньше
local function addSurface(part, pixelsPerStud)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = pixelsPerStud
	surface.LightInfluence = 0
	surface.Parent = part
	return surface
end

local function addText(parent, text, color, position, size)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = Theme.Font
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = parent
	return label
end

-- Детали, которые вращаются и парят
local spinners = {}
local function addSpinner(part, spin, bob)
	table.insert(spinners, {
		Part = part,
		Base = part.CFrame,
		Spin = spin,
		Bob = bob or 0,
		Phase = math.random() * 6.28,
	})
end

----------------------------------------------------------------------
-- Платформа
----------------------------------------------------------------------

local floor = newPart(
	hub,
	CYLINDER,
	Vector3.new(4, RADIUS * 2, RADIUS * 2),
	CFrame.new(at(0, -2, 0)) * UPRIGHT,
	FLOOR_COLOR,
	Enum.Material.SmoothPlastic
)
floor.Name = "Floor"
floor.CanCollide = true

-- неоновая кромка
neon(Vector3.new(0.6, RADIUS * 2 + 2, RADIUS * 2 + 2), CFrame.new(at(0, -0.6, 0)) * UPRIGHT, Theme.Cyan, CYLINDER)

-- днище с "реактором"
newPart(hub, CYLINDER, Vector3.new(6, RADIUS * 1.4, RADIUS * 1.4), CFrame.new(at(0, -7, 0)) * UPRIGHT, DARK, Enum.Material.Metal)
neon(Vector3.new(0.8, RADIUS * 1.45, RADIUS * 1.45), CFrame.new(at(0, -6, 0)) * UPRIGHT, Theme.Magenta, CYLINDER)
local reactor = neon(Vector3.new(16, 16, 16), CFrame.new(at(0, -16, 0)), Theme.Purple, BALL)
addLight(reactor, Theme.Purple, 60, 3)

-- кольца на полу: неоновый диск, а поверх него тёмный диск чуть меньше
local function floorRing(radius, width, color, top)
	neon(Vector3.new(0.1, radius * 2, radius * 2), CFrame.new(at(0, top - 0.05, 0)) * UPRIGHT, color, CYLINDER)
	local inner = (radius - width) * 2
	local cover = newPart(hub, CYLINDER, Vector3.new(0.1, inner, inner), CFrame.new(at(0, top - 0.01, 0)) * UPRIGHT, FLOOR_COLOR)
	cover.CastShadow = false
end

floorRing(RADIUS - 5, 0.5, Theme.Purple, 0.06)
floorRing(20, 0.4, Theme.Magenta, 0.14)

-- лучи от центрального кольца к краю
for i = 0, 7 do
	local angle = math.rad(45 * i + 22.5)
	local inside, outside = 21, RADIUS - 6
	local cframe = CFrame.new(at(0, 0.1, 0))
		* CFrame.Angles(0, angle, 0)
		* CFrame.new(0, 0, -(inside + outside) / 2)
	neon(Vector3.new(0.25, 0.1, outside - inside), cframe, Theme.Purple)
end

-- дорожка со стрелками от точки появления к порталу
for _, side in ipairs({ -1, 1 }) do
	neon(Vector3.new(0.3, 0.1, 62), CFrame.new(at(side * 5, 0.18, -7)), Theme.Cyan)
end
for z = 18, -30, -8 do
	for _, side in ipairs({ -1, 1 }) do
		local cframe = CFrame.new(at(side * 1.2, 0.2, z)) * CFrame.Angles(0, math.rad(-side * 45), 0)
		neon(Vector3.new(3.4, 0.1, 0.5), cframe, Theme.Yellow)
	end
end

-- ограждение: неоновые столбики, перила и невидимая стена, чтобы не падать
local SEGMENTS = 36
local segmentWidth = 2 * math.pi * RADIUS / SEGMENTS
for i = 1, SEGMENTS do
	local turn = CFrame.new(ORIGIN) * CFrame.Angles(0, math.rad(360 / SEGMENTS * i), 0)

	neon(Vector3.new(0.4, 3.2, 0.4), turn * CFrame.new(segmentWidth / 2, 1.6, -(RADIUS - 0.8)), NEON[i % 2 + 1])
	neon(Vector3.new(segmentWidth, 0.2, 0.2), turn * CFrame.new(0, 3.1, -(RADIUS - 0.8)), Theme.Purple)

	local wall = newPart(hub, BLOCK, Vector3.new(segmentWidth + 1, 40, 1), turn * CFrame.new(0, 20, -(RADIUS - 0.5)), DARK)
	wall.Name = "Barrier"
	wall.Transparency = 1
	wall.CanCollide = true
	wall.CanQuery = false
	wall.CastShadow = false
end

----------------------------------------------------------------------
-- Точка появления
----------------------------------------------------------------------

local spawnPad = Instance.new("SpawnLocation")
spawnPad.Name = "HubSpawn"
spawnPad.Size = Vector3.new(12, 0.4, 12)
spawnPad.CFrame = CFrame.new(at(0, 0.2, 32))
spawnPad.Anchored = true
spawnPad.Neutral = true
spawnPad.Duration = 0
spawnPad.Material = Enum.Material.Neon
spawnPad.Color = Color3.fromRGB(0, 110, 130)
spawnPad.TopSurface = Enum.SurfaceType.Smooth
spawnPad.Parent = hub

workspace.DescendantAdded:Connect(disableOldSpawn)

----------------------------------------------------------------------
-- Портал на арену
----------------------------------------------------------------------

local PORTAL_RADIUS = 11
local portalCenter = at(0, PORTAL_RADIUS, -42)

local portalNeon = {} -- эти детали меняют цвет, когда вход закрыт
local PIECES = 24
local pieceLength = 2 * math.pi * PORTAL_RADIUS / PIECES + 0.3

for i = 1, PIECES do
	local turn = CFrame.new(portalCenter) * CFrame.Angles(0, 0, math.rad(360 / PIECES * i))
	newPart(hub, BLOCK, Vector3.new(pieceLength, 1.6, 2.4), turn * CFrame.new(0, PORTAL_RADIUS, 0), DARK, Enum.Material.Metal)
	table.insert(
		portalNeon,
		neon(Vector3.new(pieceLength - 0.4, 0.4, 2.7), turn * CFrame.new(0, PORTAL_RADIUS - 0.9, 0), Theme.Magenta)
	)
end

local disc = neon(
	Vector3.new(0.3, PORTAL_RADIUS * 2 - 2.5, PORTAL_RADIUS * 2 - 2.5),
	CFrame.new(portalCenter) * CFrame.Angles(0, math.rad(90), 0),
	Theme.Purple,
	CYLINDER
)
disc.Transparency = 0.55
addLight(disc, Theme.Magenta, 34, 2.5)
table.insert(portalNeon, disc)

local particles = Instance.new("ParticleEmitter")
particles.Color = ColorSequence.new(Theme.Magenta, Theme.Cyan)
particles.LightEmission = 1
particles.Rate = 40
particles.Lifetime = NumberRange.new(0.8, 1.6)
particles.Speed = NumberRange.new(2, 6)
particles.SpreadAngle = Vector2.new(180, 180)
particles.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.7),
	NumberSequenceKeypoint.new(1, 0),
})
particles.Parent = disc

-- вращающиеся лопасти внутри портала
local blades = {}
for i = 0, 2 do
	-- непрозрачные и толще диска, иначе картинка меняется в зависимости от угла обзора
	local blade = neon(Vector3.new(0.35, PORTAL_RADIUS * 1.6, 0.5), CFrame.new(portalCenter), Theme.Cyan)
	table.insert(blades, { Part = blade, Phase = math.rad(60 * i) })
end

-- табло над порталом
local sign = newPart(hub, BLOCK, Vector3.new(26, 6, 0.6), CFrame.new(at(0, 27, -42)) * CFrame.Angles(0, math.pi, 0), DARK, Enum.Material.Metal)
neon(Vector3.new(26.6, 0.3, 0.8), CFrame.new(at(0, 30.1, -42)), Theme.Cyan)
neon(Vector3.new(26.6, 0.3, 0.8), CFrame.new(at(0, 23.9, -42)), Theme.Magenta)
local signSurface = addSurface(sign, 25)
addText(signSurface, "ВХОД НА АРЕНУ", Theme.Cyan, UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.9, 0.55))
local statusLabel = addText(signSurface, "", Theme.Yellow, UDim2.fromScale(0.05, 0.63), UDim2.fromScale(0.9, 0.3))

-- большая голограмма с названием игры
local title = newPart(hub, BLOCK, Vector3.new(60, 12, 0.2), CFrame.new(at(0, 39, -44)) * CFrame.Angles(0, math.pi, 0), DARK)
title.Transparency = 1
title.CastShadow = false
local titleLabel = addText(addSurface(title, 10), Config.Hub.Title, WHITE, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
local titleStroke = Instance.new("UIStroke")
titleStroke.Color = Theme.Magenta
titleStroke.Thickness = 6
titleStroke.Parent = titleLabel

----------------------------------------------------------------------
-- Информационные табло: башни слева, враги справа
----------------------------------------------------------------------

local function makeBoard(x, heading, headingColor, rows)
	local position = at(x, 13, 0)
	local facing = CFrame.lookAt(position, at(0, 13, 0))
	local board = newPart(hub, BLOCK, Vector3.new(30, 17, 0.6), facing, DARK, Enum.Material.Metal)

	for _, side in ipairs({ -1, 1 }) do
		neon(Vector3.new(30.8, 0.35, 0.8), facing * CFrame.new(0, side * 8.7, 0), headingColor)
		neon(Vector3.new(0.35, 17.4, 0.8), facing * CFrame.new(side * 15.2, 0, 0), headingColor)
		neon(Vector3.new(0.5, 4.6, 0.5), facing * CFrame.new(side * 11, -10.8, 0), headingColor)
	end

	local surface = addSurface(board, 30)
	addText(surface, heading, headingColor, UDim2.fromScale(0.05, 0.03), UDim2.fromScale(0.9, 0.15))

	-- длинный список делим на две колонки, чтобы текст оставался крупным
	local columns = #rows > 4 and 2 or 1
	local perColumn = math.ceil(#rows / columns)
	local rowHeight = 0.76 / perColumn
	local width = 0.9 / columns
	for index, row in ipairs(rows) do
		local left = 0.05 + width * math.floor((index - 1) / perColumn)
		local top = 0.2 + rowHeight * ((index - 1) % perColumn)
		local size = width - 0.02
		addText(surface, row.Title, row.Color, UDim2.fromScale(left, top), UDim2.fromScale(size, rowHeight * 0.5))
		addText(surface, row.Text, WHITE, UDim2.fromScale(left, top + rowHeight * 0.52), UDim2.fromScale(size, rowHeight * 0.34))
	end
end

local towerRows = {}
for _, typeName in ipairs(Config.TowerOrder) do
	local tower = Config.Towers[typeName]
	table.insert(towerRows, {
		Title = string.format("%s — $%d", tower.Name, tower.Cost),
		Text = tower.Short,
		Color = tower.Color,
	})
end

local enemyRows = {}
for _, typeName in ipairs(ENEMY_ORDER) do
	local enemy = Config.Enemies[typeName]
	table.insert(enemyRows, {
		Title = ENEMY_NAMES[typeName],
		Text = string.format("HP %d  |  Скорость %g  |  Награда $%d", enemy.Health, enemy.Speed, enemy.Reward),
		Color = enemy.Color,
	})
end

makeBoard(-45, "АРСЕНАЛ", Theme.Cyan, towerRows)
makeBoard(45, "УГРОЗЫ", Theme.Magenta, enemyRows)

----------------------------------------------------------------------
-- Витрины с голограммами башен и врагов
----------------------------------------------------------------------

local function makePedestal(x, z, color, caption, labelHeight)
	local pedestal = newPart(hub, CYLINDER, Vector3.new(1.6, 6, 6), CFrame.new(at(x, 0.8, z)) * UPRIGHT, DARK, Enum.Material.Metal)
	pedestal.CanCollide = true
	neon(Vector3.new(0.2, 6.4, 6.4), CFrame.new(at(x, 1.3, z)) * UPRIGHT, color, CYLINDER)
	addLight(pedestal, color, 12, 1.5)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(7, 1.4) -- размер в studs: подпись уменьшается с расстоянием
	gui.StudsOffsetWorldSpace = Vector3.new(0, labelHeight, 0)
	gui.MaxDistance = 90
	gui.Parent = pedestal
	local label = addText(gui, caption, color, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	label.TextStrokeTransparency = 0.3
end

for index, typeName in ipairs(Config.TowerOrder) do
	local tower = Config.Towers[typeName]
	local spacing = math.min(12, 60 / math.max(#Config.TowerOrder - 1, 1))
	local x, z = -28, (index - (#Config.TowerOrder + 1) / 2) * spacing
	makePedestal(x, z, tower.Color, tower.Name, 7.5)

	local isSniper = typeName == "Sniper"
	local tilt = isSniper and CFrame.Angles(math.rad(45), 0, math.rad(45)) or CFrame.new()
	local core = neon(Vector3.new(2, 2, 2), CFrame.new(at(x, 4.8, z)) * tilt, tower.Color, isSniper and BLOCK or BALL)
	core.Transparency = 0.15
	addSpinner(core, 1.2, 0.35)

	-- орбитальные пластины вокруг ядра
	for i = 0, 2 do
		local offset = CFrame.Angles(0, math.rad(120 * i), 0) * CFrame.new(0, 0, -2.2)
		local plate = neon(Vector3.new(0.9, 1.4, 0.15), CFrame.new(at(x, 4.8, z)) * offset, tower.Color)
		plate.Transparency = 0.4
		table.insert(spinners, {
			Part = plate,
			Base = CFrame.new(at(x, 4.8, z)),
			Offset = offset,
			Spin = -1.5,
			Bob = 0.35,
			Phase = index,
		})
	end
end

for index, typeName in ipairs(ENEMY_ORDER) do
	local enemy = Config.Enemies[typeName]
	local s = enemy.Size.X
	local x, z = 28, (index - (#ENEMY_ORDER + 1) / 2) * 11
	makePedestal(x, z, enemy.Color, ENEMY_NAMES[typeName], s + 6)

	-- копия дрона: корпус и визор собраны в модель и вращаются вместе
	local model = Instance.new("Model")
	model.Name = "Hologram"
	model.Parent = hub
	local center = CFrame.new(at(x, 2.8 + s / 2, z))
	local body = newPart(model, BLOCK, enemy.Size, center, enemy.Color, Enum.Material.Neon)
	newPart(model, BLOCK, Vector3.new(s * 0.7, s * 0.16, s * 0.1), center * CFrame.new(0, s * 0.12, -s * 0.52), WHITE, Enum.Material.Neon)
	for _, side in ipairs({ -1, 1 }) do
		newPart(model, BLOCK, Vector3.new(s * 0.15, s * 0.7, s * 0.7), center * CFrame.new(side * s * 0.55, 0, 0), DARK, Enum.Material.Metal)
	end
	model.PrimaryPart = body
	table.insert(spinners, { Model = model, Base = center, Spin = 0.8, Bob = 0.3, Phase = index })
end

----------------------------------------------------------------------
-- Неоновый город вокруг платформы
----------------------------------------------------------------------

local rng = Random.new(7331) -- фиксированное зерно: город всегда одинаковый
local SIGN_WORDS = { "СЕКТОР 7", "НЕОН", "КИБЕРНЕТ", "ЭНЕРГИЯ", "ДАННЫЕ", "НОЧЬ" }
local signsLeft = 12

local city = Instance.new("Folder")
city.Name = "City"
city.Parent = hub

local function cityPart(size, cframe, color, material)
	local part = newPart(city, BLOCK, size, cframe, color, material)
	part.CastShadow = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

for i = 1, BUILDING_COUNT do
	-- равномерно по кругу с небольшим разбросом
	local angle = math.rad(360 / BUILDING_COUNT * i + rng:NextNumber(-3, 3))
	local distance = RADIUS + rng:NextNumber(55, 240)
	local width = rng:NextNumber(14, 32)
	local top = rng:NextNumber(-15, 40) + (distance - RADIUS) * rng:NextNumber(0, 0.4)
	local bottom = -150
	local color = NEON[rng:NextInteger(1, #NEON)]

	local x, z = math.cos(angle) * distance, math.sin(angle) * distance
	local facing = CFrame.lookAt(at(x, 0, z), ORIGIN)

	cityPart(
		Vector3.new(width, top - bottom, width),
		facing * CFrame.new(0, (top + bottom) / 2, 0),
		Color3.fromRGB(12, 10, 26),
		Enum.Material.SmoothPlastic
	)

	-- неоновая крыша и этажи-полосы
	cityPart(Vector3.new(width + 0.6, 0.8, width + 0.6), facing * CFrame.new(0, top, 0), color, Enum.Material.Neon)
	for band = 1, rng:NextInteger(3, 6) do
		local strip = cityPart(
			Vector3.new(width * rng:NextNumber(0.5, 0.9), 0.5, 0.2),
			facing * CFrame.new(0, top - band * rng:NextNumber(7, 12), -width / 2 - 0.1),
			color,
			Enum.Material.Neon
		)
		strip.Transparency = 0.15
	end

	if i % 4 == 0 then
		cityPart(Vector3.new(0.8, 16, 0.8), facing * CFrame.new(0, top + 8, 0), DARK, Enum.Material.Metal)
		cityPart(Vector3.new(1.6, 1.6, 1.6), facing * CFrame.new(0, top + 16.5, 0), Theme.Magenta, Enum.Material.Neon)
	end

	-- вертикальная вывеска
	if signsLeft > 0 and i % 5 == 2 then
		signsLeft -= 1
		local board = cityPart(
			Vector3.new(width * 0.8, 9, 0.4),
			facing * CFrame.new(0, math.min(top - 8, 14), -width / 2 - 0.5),
			DARK,
			Enum.Material.SmoothPlastic
		)
		local word = SIGN_WORDS[rng:NextInteger(1, #SIGN_WORDS)]
		addText(addSurface(board, 12), word, color, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8))
	end
end

-- летающие машины
local cars = {}
for i = 1, CAR_COUNT do
	local model = Instance.new("Model")
	model.Name = "Car"
	model.Parent = city

	local body = newPart(model, BLOCK, Vector3.new(2.4, 1.2, 5.5), CFrame.new(), DARK, Enum.Material.Metal)
	newPart(model, BLOCK, Vector3.new(2.5, 0.25, 4), CFrame.new(0, -0.6, 0), NEON[i % #NEON + 1], Enum.Material.Neon)
	newPart(model, BLOCK, Vector3.new(1.8, 0.4, 0.2), CFrame.new(0, 0, 2.8), Color3.fromRGB(255, 40, 80), Enum.Material.Neon)
	newPart(model, BLOCK, Vector3.new(1.8, 0.4, 0.2), CFrame.new(0, 0, -2.8), WHITE, Enum.Material.Neon)
	model.PrimaryPart = body

	table.insert(cars, {
		Model = model,
		Radius = RADIUS + rng:NextNumber(12, 24),
		Height = rng:NextNumber(-8, 28),
		Speed = rng:NextNumber(0.12, 0.3) * (i % 2 == 0 and 1 or -1),
		Phase = rng:NextNumber(0, 6.28),
	})
end

----------------------------------------------------------------------
-- Анимация
----------------------------------------------------------------------

RunService.Heartbeat:Connect(function()
	local t = os.clock()

	for _, s in ipairs(spinners) do
		local lift = Vector3.new(0, math.sin(t * 2 + s.Phase) * s.Bob, 0)
		local turn = CFrame.Angles(0, t * s.Spin, 0)
		if s.Model then
			s.Model:PivotTo((s.Base + lift) * turn)
		elseif s.Offset then
			s.Part.CFrame = (s.Base + lift) * turn * s.Offset
		else
			-- вращаем вокруг мировой вертикали, сохраняя наклон
			local base = s.Base
			s.Part.CFrame = CFrame.new(base.Position + lift) * turn * (base - base.Position)
		end
	end

	for _, blade in ipairs(blades) do
		blade.Part.CFrame = CFrame.new(portalCenter) * CFrame.Angles(0, 0, t * 1.4 + blade.Phase)
	end

	for _, car in ipairs(cars) do
		local angle = t * car.Speed + car.Phase
		local position = at(math.cos(angle) * car.Radius, car.Height, math.sin(angle) * car.Radius)
		local forward = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * math.sign(car.Speed)
		car.Model:PivotTo(CFrame.lookAt(position, position + forward))
	end
end)

----------------------------------------------------------------------
-- Перемещение игроков между хабом и ареной
----------------------------------------------------------------------

-- Где появляться на арене: часть "ArenaSpawn", иначе старый SpawnLocation,
-- иначе середина между площадками для башен
local function findArenaPosition()
	local marker = workspace:FindFirstChild("ArenaSpawn")
	if not (marker and marker:IsA("BasePart")) then
		marker = arenaSpawn
	end
	if marker then
		return marker.Position + Vector3.new(0, marker.Size.Y / 2 + 4, 0)
	end

	local pads = workspace:WaitForChild("TowerPads"):GetChildren()
	local sum, count = Vector3.zero, 0
	for _, pad in ipairs(pads) do
		if pad:IsA("BasePart") then
			sum += pad.Position
			count += 1
		end
	end
	assert(count > 0, "Hub: нет площадок в TowerPads, добавьте часть ArenaSpawn в Workspace")
	return sum / count + Vector3.new(0, 8, 0)
end

local function placeCharacter(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local inArena = player:GetAttribute("InArena")
	local offset = Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
	local target
	if inArena then
		target = CFrame.new(findArenaPosition() + offset)
	else
		local position = at(0, 4, 32) + offset
		target = CFrame.lookAt(position, position + Vector3.new(0, 0, -1)) -- лицом к порталу
	end

	-- при StreamingEnabled сначала подгружаем карту в месте назначения
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 5)
	end)

	-- пока грузили, игрок мог переродиться или передумать
	if player.Character ~= character or player:GetAttribute("InArena") ~= inArena then
		return
	end
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(target)
end

local function setupPlayer(player)
	player:SetAttribute("InArena", false)
	player.RespawnLocation = spawnPad

	player:GetAttributeChangedSignal("InArena"):Connect(function()
		placeCharacter(player)
	end)

	local function onCharacter(character)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1) -- даём игре закончить обычное появление
		placeCharacter(player)
	end

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end

returnRemote.OnServerEvent:Connect(function(player)
	player:SetAttribute("InArena", false)
end)

local function countFighters()
	local fighters = 0
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("InArena") then
			fighters += 1
		end
	end
	return fighters
end

-- Выбор сложности и режима. Менять можно, только пока арена свободна
settingsRemote.OnServerEvent:Connect(function(_, kind, value)
	if countFighters() > 0 or workspace:GetAttribute("GameState") then
		return
	end
	if typeof(value) ~= "string" then
		return
	end
	if (kind == "Difficulty" and Config.Difficulties[value]) or (kind == "Mode" and Config.Modes[value]) then
		workspace:SetAttribute(kind, value)
	end
end)

-- Вход в портал
local trigger = newPart(hub, BLOCK, Vector3.new(13, 14, 3), CFrame.new(at(0, 7, -42)), WHITE)
trigger.Name = "PortalTrigger"
trigger.Transparency = 1
trigger.CanQuery = false

trigger.Touched:Connect(function(hit)
	if workspace:GetAttribute("GameState") then
		return -- матч только что закончился, вход закрыт
	end
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player or player:GetAttribute("InArena") then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		player:SetAttribute("InArena", true)
	end
end)

----------------------------------------------------------------------
-- Статус арены на табло над порталом
----------------------------------------------------------------------

while true do
	local fighters = countFighters()
	local closed = workspace:GetAttribute("GameState") ~= nil
	workspace:SetAttribute("SettingsLocked", closed or fighters > 0)

	local difficulty = Config.Difficulties[workspace:GetAttribute("Difficulty")].Name
	local modeName = workspace:GetAttribute("Mode")
	local wave = tostring(workspace:GetAttribute("Wave") or 0)
	if modeName ~= "Endless" then
		wave ..= " / " .. #Config.Waves
	end

	if closed then
		statusLabel.Text = "МАТЧ ЗАВЕРШАЕТСЯ — ПОДОЖДИТЕ"
	elseif fighters == 0 then
		statusLabel.Text = string.format("Свободно  |  %s  |  %s", difficulty, Config.Modes[modeName].Name)
	else
		statusLabel.Text = string.format("Бой  |  %s  |  Волна %s  |  Бойцов: %d", difficulty, wave, fighters)
	end

	for _, part in ipairs(portalNeon) do
		local color = closed and Color3.fromRGB(255, 30, 60) or (part == disc and Theme.Purple or Theme.Magenta)
		if part.Color ~= color then
			part.Color = color
		end
	end

	task.wait(0.5)
end
