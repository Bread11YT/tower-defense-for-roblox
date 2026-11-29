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
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(90, 60, 150)
Lighting.OutdoorAmbient = Color3.fromRGB(90, 60, 150)
Lighting.ColorShift_Top = Color3.fromRGB(255, 80, 200)
Lighting.ExposureCompensation = 0.3
Lighting.EnvironmentDiffuseScale = 0.8
Lighting.EnvironmentSpecularScale = 0.5

-- Своё небо: чёрный фон (без текстур) и много звёзд
local sky = get("Sky")
sky.SkyboxBk = ""
sky.SkyboxDn = ""
sky.SkyboxFt = ""
sky.SkyboxLf = ""
sky.SkyboxRt = ""
sky.SkyboxUp = ""
sky.StarCount = 5000
sky.SunAngularSize = 0
sky.MoonAngularSize = 0

local atmosphere = get("Atmosphere")
atmosphere.Density = 0.25
atmosphere.Offset = 0.1
atmosphere.Color = Color3.fromRGB(150, 70, 255)
atmosphere.Decay = Color3.fromRGB(255, 0, 170)
atmosphere.Glare = 0.2
atmosphere.Haze = 1

local bloom = get("BloomEffect")
bloom.Intensity = 0.9
bloom.Size = 24
bloom.Threshold = 0.9

local cc = get("ColorCorrectionEffect")
cc.Brightness = 0.03
cc.Contrast = 0.12
cc.Saturation = 0.35
cc.TintColor = Color3.fromRGB(235, 210, 255)

local rays = get("SunRaysEffect")
rays.Intensity = 0