-- ModuleScript (НОВЫЙ)
-- Куда положить: ServerScriptService
-- Название скрипта: Effects
-- Общие визуальные эффекты: лучи выстрелов и вспышки частиц.

local Debris = game:GetService("Debris")

local Effects = {}

-- Папка для временных эффектов
local folder = workspace:FindFirstChild("Effects")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = workspace
end

-- Короткий светящийся луч от точки from до точки to
function Effects.beam(from, to, color, thickness)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end

	local size = thickness or 0.25
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(size, size, distance)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	beam.Parent = folder
	Debris:AddItem(beam, 0.08)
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
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.7
	emitter.Lifetime = NumberRange.new(0.3, 0.7)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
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

return Effects
