-- Script (обычный Script, не ModuleScript) (НОВЫЙ)
-- Куда положить: ServerScriptService
-- Название скрипта: CyberLighting
-- Ночной город: тёмное небо, пурпурная дымка, свечение неона.

local Lighting = game:GetService("Lighting")

local function get(className)
	local obj = Lighting:FindFirstChildOfClass(className)
	if not obj then
		obj = Instance.new(className)
		obj.Parent = Lighting
	end
	return obj
end

Lighting.ClockTime = 0
Lighting.Brightness = 1
Lighting.Ambient = Color3.fromRGB(40, 20, 80)
Lighting.OutdoorAmbient = Color3.fromRGB(30, 15, 70)
Lighting.ColorShift_Top = Color3.fromRGB(255, 0, 170)
Lighting.EnvironmentDiffuseScale = 0.5
Lighting.EnvironmentSpecularScale = 0.5

local atmosphere = get("Atmosphere")
atmosphere.Density = 0.35
atmosphere.Offset = 0.25
atmosphere.Color = Color3.fromRGB(150, 60, 255)
atmosphere.Decay = Color3.fromRGB(255, 0, 170)
atmosphere.Glare = 0.4
atmosphere.Haze = 1.5

local bloom = get("BloomEffect")
bloom.Intensity = 1.2
bloom.Size = 28
bloom.Threshold = 0.8

local cc = get("ColorCorrectionEffect")
cc.Contrast = 0.15
cc.Saturation = 0.3
cc.TintColor = Color3.fromRGB(230, 200, 255)

local rays = get("SunRaysEffect")
rays.Intensity = 0.05
