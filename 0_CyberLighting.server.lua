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
Lighting.Brightness = 3
Lighting.Ambient = Color3.fromRGB(110, 80, 170)
Lighting.OutdoorAmbient = Color3.fromRGB(110, 80, 170)
Lighting.ColorShift_Top = Color3.fromRGB(255, 80, 200)
Lighting.ExposureCompensation = 0.7
Lighting.EnvironmentDiffuseScale = 0.8
Lighting.EnvironmentSpecularScale = 0.5

local atmosphere = get("Atmosphere")
atmosphere.Density = 0.2
atmosphere.Offset = 0.1
atmosphere.Color = Color3.fromRGB(170, 110, 255)
atmosphere.Decay = Color3.fromRGB(255, 60, 190)
atmosphere.Glare = 0.3
atmosphere.Haze = 0.8

local bloom = get("BloomEffect")
bloom.Intensity = 0.9
bloom.Size = 24
bloom.Threshold = 0.9

local cc = get("ColorCorrectionEffect")
cc.Brightness = 0.06
cc.Contrast = 0.1
cc.Saturation = 0.35
cc.TintColor = Color3.fromRGB(235, 210, 255)

local rays = get("SunRaysEffect")
rays.Intensity = 0.05