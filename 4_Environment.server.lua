-- Script (обычный Script, не ModuleScript) (НОВЫЙ)
-- Куда положить: ServerScriptService
-- Название скрипта: Environment
-- Строит всё оформление карты кодом при старте игры:
-- освещение, траву, дорогу, портал врагов, кристалл-базу, площадки и декор.
-- Результат виден только после нажатия Play.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local waypointsFolder = workspace:WaitForChild("Waypoints")
local padsFolder = workspace:WaitForChild("TowerPads")

----------------------------------------------------------------------
-- Настройки (можно менять)
----------------------------------------------------------------------

local ROAD_WIDTH = 9 -- ширина дороги
local BORDER = 1.3 -- ширина бордюра с каждой стороны
local MARGIN = 70 -- насколько далеко от пути строится декор

local TREE_COUNT = 40
local ROCK_COUNT = 25
local BUSH_COUNT = 25
local FLOWER_COUNT = 60

local BLOCK = Enum.PartType.Block
local BALL = Enum.PartType.Ball
local CYLINDER = Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- ставит цилиндр вертикально

----------------------------------------------------------------------
-- Освещение и атмосфера
----------------------------------------------------------------------

local function getOrCreate(className)
	local object = Lighting:FindFirstChildOfClass(className)
	if not object then
		object = Instance.new(className)
		object.Parent = Lighting
	end
	return object
end

Lighting.ClockTime = 15.5
Lighting.Brightness = 2.5
Lighting.GlobalShadows = true
Lighting.Ambient = Color3.fromRGB(70, 75, 90)
Lighting.OutdoorAmbient = Color3.fromRGB(105, 115, 135)
Lighting.ColorShift_Top = Color3.fromRGB(255, 235, 200)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.4
Lighting.ExposureCompensation = 0.2

local atmosphere = getOrCreate("Atmosphere")
atmosphere.Density = 0.3
atmosphere.Offset = 0.25
atmosphere.Color = Color3.fromRGB(199, 210, 230)
atmosphere.Decay = Color3.fromRGB(106, 112, 125)
atmosphere.Glare = 0.2
atmosphere.Haze = 1

local bloom = getOrCreate("BloomEffect")
bloom.Intensity = 0.5
bloom.Size = 24
bloom.Threshold = 0.95

local colorCorrection = getOrCreate("ColorCorrectionEffect")
colorCorrection.Saturation = 0.12
colorCorrection.Contrast = 0.08
colorCorrection.TintColor = Color3.fromRGB(255, 248, 240)

local sunRays = getOrCreate("SunRaysEffect")
sunRays.Intensity = 0.12
sunRays.Spread = 0.8

----------------------------------------------------------------------
-- Читаем путь и площадки
----------------------------------------------------------------------

local waypoints = {}
for i = 1, #waypointsFolder:GetChildren() do
	local wp = waypointsFolder:FindFirstChild(tostring(i))
	if wp then
		table.insert(waypoints, wp)
	end
end

local pads = {}
for _, pad in ipairs(padsFolder:GetChildren()) do
	if pad:IsA("BasePart") then
		table.insert(pads, pad)
	end
end

if #waypoints < 2 then
	warn("Environment: нужно минимум 2 вейпоинта, оформление пропущено")
	return
end

-- Точка на верхней грани вейпоинта
local function topPoint(wp)
	return Vector3.new(wp.Position.X, wp.Position.Y + wp.Size.Y / 2, wp.Position.Z)
end

local points = {}
for _, wp in ipairs(waypoints) do
	table.insert(points, topPoint(wp))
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
	part.Parent = parent
	return part
end

----------------------------------------------------------------------
-- Границы области и земля
----------------------------------------------------------------------

local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
local function includePoint(position)
	minX = math.min(minX, position.X)
	maxX = math.max(maxX, position.X)
	minZ = math.min(minZ, position.Z)
	maxZ = math.max(maxZ, position.Z)
end
for _, point in ipairs(points) do
	includePoint(point)
end
for _, pad in ipairs(pads) do
	includePoint(pad.Position)
end
minX -= MARGIN
maxX += MARGIN
minZ -= MARGIN
maxZ += MARGIN

local GRASS_COLOR = Color3.fromRGB(86, 150, 74)
local baseplate = workspace:FindFirstChild("Baseplate")
local groundY

if baseplate and baseplate:IsA("BasePart") then
	-- перекрашиваем стандартный Baseplate в траву
	groundY = baseplate.Position.Y + baseplate.Size.Y / 2
	baseplate.Material = Enum.Material.Grass
	baseplate.Color = GRASS_COLOR
	for _, child in ipairs(baseplate:GetChildren()) do
		if child:IsA("Texture") or child:IsA("Decal") then
			child:Destroy()
		end
	end

	-- декор не должен выходить за края Baseplate
	local center = baseplate.Position
	minX = math.max(minX, center.X - baseplate.Size.X / 2 + 8)
	maxX = math.min(maxX, center.X + baseplate.Size.X / 2 - 8)
	minZ = math.max(minZ, center.Z - baseplate.Size.Z / 2 + 8)
	maxZ = math.min(maxZ, center.Z + baseplate.Size.Z / 2 - 8)
else
	-- Baseplate нет: создаём землю сами
	groundY = math.huge
	for _, wp in ipairs(waypoints) do
		groundY = math.min(groundY, wp.Position.Y - wp.Size.Y / 2)
	end
	local ground = newPart(
		workspace,
		BLOCK,
		Vector3.new(maxX - minX, 4, maxZ - minZ),
		CFrame.new((minX + maxX) / 2, groundY - 2, (minZ + maxZ) / 2),
		GRASS_COLOR,
		Enum.Material.Grass
	)
	ground.Name = "Ground"
end

----------------------------------------------------------------------
-- Дорога
----------------------------------------------------------------------

local roadFolder = Instance.new("Folder")
roadFolder.Name = "Road"
roadFolder.Parent = workspace

local ROAD_COLOR = Color3.fromRGB(165, 142, 110)
local BORDER_COLOR = Color3.fromRGB(92, 78, 64)

local function thicknessAt(topY)
	return math.max(topY - groundY, 0.4)
end

-- прямые участки между вейпоинтами
for i = 1, #points - 1 do
	local a, b = points[i], points[i + 1]
	local direction = b - a
	local length = direction.Magnitude

	if length > 0.1 then
		local thickness = thicknessAt((a.Y + b.Y) / 2)
		local middle = (a + b) / 2 - Vector3.new(0, thickness / 2, 0)
		local cframe = CFrame.lookAt(middle, middle + direction)

		-- бордюр чуть ниже и шире самой дороги
		newPart(
			roadFolder,
			BLOCK,
			Vector3.new(ROAD_WIDTH + BORDER * 2, thickness - 0.15, length),
			cframe * CFrame.new(0, -0.075, 0),
			BORDER_COLOR,
			Enum.Material.Slate
		)
		newPart(
			roadFolder,
			BLOCK,
			Vector3.new(ROAD_WIDTH, thickness, length),
			cframe,
			ROAD_COLOR,
			Enum.Material.Cobblestone
		)
	end
end

-- круглые "заплатки" на поворотах, чтобы углы были скруглёнными
for _, point in ipairs(points) do
	local thickness = thicknessAt(point.Y)
	local center = point - Vector3.new(0, thickness / 2, 0)

	newPart(
		roadFolder,
		CYLINDER,
		Vector3.new(thickness - 0.15, ROAD_WIDTH + BORDER * 2, ROAD_WIDTH + BORDER * 2),
		CFrame.new(center + Vector3.new(0, -0.075, 0)) * UPRIGHT,
		BORDER_COLOR,
		Enum.Material.Slate
	)
	newPart(
		roadFolder,
		CYLINDER,
		Vector3.new(thickness + 0.02, ROAD_WIDTH, ROAD_WIDTH),
		CFrame.new(center + Vector3.new(0, 0.01, 0)) * UPRIGHT,
		ROAD_COLOR,
		Enum.Material.Cobblestone
	)
end

-- сами вейпоинты больше не нужны глазу (но остаются для логики)
for _, wp in ipairs(waypoints) do
	wp.Transparency = 1
	wp.CanCollide = false
end

----------------------------------------------------------------------
-- Портал, из которого выходят враги, и кристалл-база в конце пути
----------------------------------------------------------------------

local landmarks = Instance.new("Folder")
landmarks.Name = "Landmarks"
landmarks.Parent = workspace

do
	local start = points[1]
	local toNext = points[2] - points[1]
	local direction = Vector3.new(toNext.X, 0, toNext.Z)
	direction = direction.Magnitude > 0.01 and direction.Unit or Vector3.new(0, 0, -1)

	local center = start + Vector3.new(0, 4.5, 0)
	local portal = newPart(
		landmarks,
		CYLINDER,
		Vector3.new(0.8, 9, 9),
		CFrame.lookAt(center, center + direction) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(170, 80, 255),
		Enum.Material.Neon
	)
	portal.Name = "Portal"
	portal.Transparency = 0.4

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(170, 80, 255)
	light.Range = 18
	light.Brightness = 2
	light.Parent = portal

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 25
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 130, 255))
	emitter.LightEmission = 1
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = portal
end

do
	local finish = points[#points]

	local pedestal = newPart(
		landmarks,
		CYLINDER,
		Vector3.new(1.2, 8, 8),
		CFrame.new(finish + Vector3.new(0, 0.6, 0)) * UPRIGHT,
		Color3.fromRGB(100, 104, 115),
		Enum.Material.Slate
	)
	pedestal.Name = "Pedestal"

	local crystalPos = finish + Vector3.new(0, 4, 0)
	local crystal = newPart(
		landmarks,
		BLOCK,
		Vector3.new(3, 3, 3),
		CFrame.new(crystalPos),
		Color3.fromRGB(90, 220, 255),
		Enum.Material.Neon
	)
	crystal.Name = "BaseCrystal"

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(90, 220, 255)
	light.Range = 22
	light.Brightness = 2
	light.Parent = crystal

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 12
	emitter.Color = ColorSequence.new(Color3.fromRGB(150, 235, 255))
	emitter.LightEmission = 1
	emitter.Lifetime = NumberRange.new(1.2, 1.8)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = crystal

	-- кристалл медленно вращается и парит
	local tilt = CFrame.Angles(math.rad(45), math.rad(45), 0)
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		crystal.CFrame = CFrame.new(crystalPos + Vector3.new(0, math.sin(t * 2) * 0.4, 0))
			* CFrame.Angles(0, t, 0)
			* tilt
	end)
end

----------------------------------------------------------------------
-- Площадки для башен
----------------------------------------------------------------------

for _, pad in ipairs(pads) do
	pad.Material = Enum.Material.Slate
	pad.Color = Color3.fromRGB(110, 120, 140)

	-- светящаяся обводка
	local outline = Instance.new("SelectionBox")
	outline.Adornee = pad
	outline.LineThickness = 0.05
	outline.Color3 = Color3.fromRGB(90, 210, 255)
	outline.SurfaceColor3 = Color3.fromRGB(90, 210, 255)
	outline.SurfaceTransparency = 0.85
	outline.Parent = pad

	-- плюсик над свободной площадкой
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(40, 40)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 250
	gui.Parent = pad

	local plus = Instance.new("TextLabel")
	plus.Size = UDim2.fromScale(1, 1)
	plus.BackgroundTransparency = 1
	plus.Font = Enum.Font.GothamBlack
	plus.TextSize = 36
	plus.Text = "+"
	plus.TextColor3 = Color3.new(1, 1, 1)
	plus.TextStrokeTransparency = 0.3
	plus.Parent = gui

	-- когда площадка занята, обводка и плюс прячутся
	pad:GetAttributeChangedSignal("TowerType"):Connect(function()
		local free = pad:GetAttribute("TowerType") == nil
		outline.Visible = free
		gui.Enabled = free
	end)
end

----------------------------------------------------------------------
-- Декор: деревья, камни, кусты, цветы
----------------------------------------------------------------------

if maxX > minX and maxZ > minZ then
	local rng = Random.new(1337) -- фиксированное зерно: карта выглядит одинаково
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = workspace

	-- расстояние от точки до отрезка (вид сверху)
	local function distanceToSegment(px, pz, a, b)
		local abx, abz = b.X - a.X, b.Z - a.Z
		local apx, apz = px - a.X, pz - a.Z
		local lengthSq = abx * abx + abz * abz
		local t = 0
		if lengthSq > 0 then
			t = math.clamp((apx * abx + apz * abz) / lengthSq, 0, 1)
		end
		local cx, cz = a.X + abx * t, a.Z + abz * t
		return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
	end

	-- свободно ли место (не на дороге и не на площадке)
	local function isFree(x, z, clearance)
		for i = 1, #points - 1 do
			if distanceToSegment(x, z, points[i], points[i + 1]) < ROAD_WIDTH / 2 + BORDER + clearance then
				return false
			end
		end
		for _, pad in ipairs(pads) do
			local dx, dz = x - pad.Position.X, z - pad.Position.Z
			local radius = math.max(pad.Size.X, pad.Size.Z) / 2 + clearance
			if math.sqrt(dx * dx + dz * dz) < radius then
				return false
			end
		end
		return true
	end

	-- пробуем найти свободную точку (до 20 попыток)
	local function findSpot(clearance)
		for _ = 1, 20 do
			local x = rng:NextNumber(minX, maxX)
			local z = rng:NextNumber(minZ, maxZ)
			if isFree(x, z, clearance) then
				return x, z
			end
		end
		return nil
	end

	local function makeTree(x, z)
		local scale = rng:NextNumber(0.8, 1.5)
		local trunkHeight = 5 * scale

		local model = Instance.new("Model")
		model.Name = "Tree"
		model.Parent = decor

		newPart(
			model,
			CYLINDER,
			Vector3.new(trunkHeight, 1.1 * scale, 1.1 * scale),
			CFrame.new(x, groundY + trunkHeight / 2, z) * UPRIGHT,
			Color3.fromRGB(105, 72, 45),
			Enum.Material.Wood
		)

		local green = Color3.fromRGB(rng:NextInteger(45, 70), rng:NextInteger(120, 150), rng:NextInteger(45, 70))
		local layers = {
			{ size = 7, height = 1.5 },
			{ size = 5.5, height = 3.3 },
			{ size = 3.8, height = 5 },
		}
		for _, layer in ipairs(layers) do
			local size = layer.size * scale
			newPart(
				model,
				BALL,
				Vector3.new(size, size, size),
				CFrame.new(x, groundY + trunkHeight + layer.height * scale * 0.7, z),
				green,
				Enum.Material.SmoothPlastic
			)
		end
	end

	local function makeRock(x, z)
		local size = rng:NextNumber(2, 5)
		local gray = rng:NextInteger(95, 135)
		newPart(
			decor,
			BALL,
			Vector3.new(size, size * 0.7, size * 0.9),
			CFrame.new(x, groundY + size * 0.2, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			Color3.fromRGB(gray, gray, gray + 8),
			Enum.Material.Slate
		)
	end

	local function makeBush(x, z)
		local width = rng:NextNumber(3, 4.5)
		local height = width * 0.6
		newPart(
			decor,
			BALL,
			Vector3.new(width, height, width),
			CFrame.new(x, groundY + height * 0.35, z),
			Color3.fromRGB(rng:NextInteger(50, 80), rng:NextInteger(130, 165), rng:NextInteger(50, 75)),
			Enum.Material.SmoothPlastic
		)
	end

	local flowerColors = {
		Color3.fromRGB(235, 90, 100),
		Color3.fromRGB(250, 220, 80),
		Color3.fromRGB(245, 245, 245),
		Color3.fromRGB(240, 150, 200),
	}
	local function makeFlower(x, z)
		newPart(
			decor,
			BALL,
			Vector3.new(0.7, 0.7, 0.7),
			CFrame.new(x, groundY + 0.4, z),
			flowerColors[rng:NextInteger(1, #flowerColors)],
			Enum.Material.SmoothPlastic
		)
	end

	local function scatter(count, clearance, builder)
		for _ = 1, count do
			local x, z = findSpot(clearance)
			if x then
				builder(x, z)
			end
		end
	end

	scatter(TREE_COUNT, 6, makeTree)
	scatter(ROCK_COUNT, 3, makeRock)
	scatter(BUSH_COUNT, 3, makeBush)
	scatter(FLOWER_COUNT, 1.5, makeFlower)
end
