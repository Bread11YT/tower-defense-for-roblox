-- ModuleScript (НОВЫЙ)
-- Куда положить: ReplicatedStorage
-- Название скрипта: Theme
-- Общая киберпанк-палитра для интерфейса, врагов и башен.

local Theme = {}

Theme.Cyan = Color3.fromRGB(0, 255, 240)
Theme.Magenta = Color3.fromRGB(255, 0, 170)
Theme.Yellow = Color3.fromRGB(255, 235, 0)
Theme.Purple = Color3.fromRGB(160, 70, 255)
Theme.Panel = Color3.fromRGB(12, 8, 28)
Theme.Font = Enum.Font.SciFi

-- Неоновая рамка вокруг элемента интерфейса
function Theme.neonStroke(object, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Cyan
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = object
	return stroke
end

return Theme
