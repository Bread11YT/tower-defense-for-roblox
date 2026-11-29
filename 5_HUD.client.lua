-- LocalScript (именно LocalScript!)
-- Куда положить: StarterPlayer -> StarterPlayerScripts
-- Название скрипта: HUD
-- (ЗАМЕНИТЕ старый код целиком)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Theme = require(ReplicatedStorage:WaitForChild("Theme"))
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.Parent = playerGui

-- Панель со статистикой (левый верхний угол)
local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(230, 120)
panel.Position = UDim2.fromOffset(16, 16)
panel.BackgroundColor3 = Theme.Panel
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 2) -- острые углы
corner.Parent = panel

Theme.neonStroke(panel, Theme.Cyan)

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 14)
padding.PaddingTop = UDim.new(0, 10)
padding.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = panel

local function makeLabel(color)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 30)
	label.BackgroundTransparency = 1
	label.Font = Theme.Font
	label.TextSize = 22
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = panel
	return label
end

local livesLabel = makeLabel(Theme.Magenta)
local moneyLabel = makeLabel(Theme.Yellow)
local waveLabel = makeLabel(Theme.Cyan)

-- Большая надпись по центру (победа / поражение)
local banner = Instance.new("TextLabel")
banner.Size = UDim2.fromOffset(600, 90)
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.35)
banner.BackgroundTransparency = 1
banner.Font = Theme.Font
banner.TextSize = 64
banner.TextStrokeColor3 = Theme.Magenta
banner.TextStrokeTransparency = 0.3
banner.Visible = false
banner.Parent = gui

-- Подпись под ней: обратный отсчёт до новой игры
local subBanner = Instance.new("TextLabel")
subBanner.Size = UDim2.fromOffset(600, 40)
subBanner.AnchorPoint = Vector2.new(0.5, 0.5)
subBanner.BackgroundTransparency = 1
subBanner.Font = Theme.Font
subBanner.TextSize = 28
subBanner.TextColor3 = Color3.new(1, 1, 1)
subBanner.TextStrokeColor3 = Theme.Purple
subBanner.TextStrokeTransparency = 0.3
subBanner.Visible = false
subBanner.Parent = gui
subBanner.Position = UDim2.new(0.5, 0, 0.35, 70)

-- Обновление интерфейса из атрибутов Workspace
local function refresh()
	livesLabel.Text = "Жизни: " .. (workspace:GetAttribute("Lives") or 0)
	moneyLabel.Text = "Деньги: $" .. (workspace:GetAttribute("Money") or 0)
	waveLabel.Text = string.format("Волна: %d / %d", workspace:GetAttribute("Wave") or 0, #Config.Waves)

	local state = workspace:GetAttribute("GameState")
	if state == "Victory" then
		banner.Text = "ПОБЕДА!"
		banner.TextColor3 = Theme.Cyan
		banner.Visible = true
	elseif state == "Defeat" then
		banner.Text = "ПОРАЖЕНИЕ"
		banner.TextColor3 = Color3.fromRGB(255, 0, 110)
		banner.Visible = true
	else
		banner.Visible = false
	end

	local restartIn = workspace:GetAttribute("RestartIn")
	if state and restartIn then
		subBanner.Text = "Новая игра через " .. restartIn
		subBanner.Visible = true
	else
		subBanner.Visible = false
	end
end

for _, name in ipairs({ "Lives", "Money", "Wave", "GameState", "RestartIn" }) do
	workspace:GetAttributeChangedSignal(name):Connect(refresh)
end

refresh()
