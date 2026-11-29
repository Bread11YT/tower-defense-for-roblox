-- ModuleScript
-- Куда положить: ServerScriptService
-- Название скрипта: Effects
-- (ЗАМЕНИТЕ старый код целиком)
-- Киберпанк-эффекты: электрические лучи, осколки, ударные кольца.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Effects = {}

-- Папка для временных эффектов
local folder = workspace:FindFirstChild("Effects")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = workspace
end

local function segment(from, to, color, size, transparency)
	local distance = (to - from).Magnitude
	if distance < 0.05 then
		return
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = Vector3.new(size, size, distance)
	part.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	part.Parent = folder
	Debris:AddItem(part, 0.1)
end

-- Луч: цветной "электрический" зигзаг + прямое белое ядро
function Effects.beam(from, to, color, thickness)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end
	local size = thickness or 0.25

	local pieces = math.clamp(math.floor(distance / 5), 2, 8)
	local previous = from
	for i = 1, pieces do
		local point = from:Lerp(to, i / pieces)
		if i < pieces then
			point += Vector3.new(
				(math.random() - 0.5) * 1.2,
				(math.random() - 0.5) * 1.2,
				(math.random() - 0.5) * 1.2
			)
		end
		segment(previous, point, color, size * 2.2, 0.45)
		previous = point
	end

	segment(from, to, Color3.new(1, 1, 1), size * 0.5, 0)
end

-- Вспышка частиц в точке: count - сколько частиц, speed - скорость разлёта
function Effects.burst(position, color, count, speed, size)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Parent = folder

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Lifetime = NumberRange.new(0.3, 0.7)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Squash = NumberSequence.new(-0.6) -- вытянутые "осколки"
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size or 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = anchor
	emitter:Emit(count)

	Debris:AddItem(anchor, 1.5)
end

-- Расширяющееся неоновое кольцо (ударная волна)
function Effects.pulse(position, color, radius)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.15, 1, 1)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = folder

	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.5)
end

return Effects
